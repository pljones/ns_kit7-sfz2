#!/usr/bin/env bash
set -euo pipefail

if [[ ${RUN_HIHAT_REAPER_TEST:-0} != 1 ]]
then
	echo "SKIP: set RUN_HIHAT_REAPER_TEST=1 to run the REAPER MIDI mapper probe"
	exit 0
fi
script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
reaper=${REAPER_BIN:-}
if [[ -z $reaper && -x /opt/REAPER/reaper ]]; then reaper=/opt/REAPER/reaper; fi
if [[ -z $reaper ]]; then reaper=$(command -v reaper); fi
for tool in xvfb-run xdotool python3
do
	command -v "$tool" >/dev/null || { echo "Missing tool: $tool" >&2; exit 1; }
done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp/resource"; rm -f "$tmp/probe.rpp" "$tmp/output.wav" "$tmp/reaper.log"; rmdir "$tmp"' EXIT
mkdir -p "$tmp/resource/Effects"
touch "$tmp/resource/reaper.ini"
ln -s "$script_dir/jsfx/TD-27-to-ns_kit7.jsfx" "$tmp/resource/Effects/TD-27-to-ns_kit7.jsfx"
cat > "$tmp/resource/Effects/hihat_probe.jsfx" <<'EOF'
desc:Hi-hat mapping probe
@init
phase = 0;
level = 0;
frequency = 0;
@block
while (midirecv(offset, msg1, msg2, msg3)) (
  status = msg1 & 0xF0;
  status == 0x90 && msg3 > 0 ? (
    msg2 == 42 ? (level = 0.15; frequency = 220;);
    msg2 == 43 ? (level = 0.3; frequency = 440;);
    msg2 == 44 || msg2 == 97 ? (level = 0.5; frequency = 880;);
  );
  status == 0x80 || (status == 0x90 && msg3 == 0) ? level = 0;
);
@sample
spl0 = sin(phase) * level;
spl1 = spl0;
phase += 2 * $pi * frequency / srate;
EOF
cat > "$tmp/probe.rpp" <<EOF
<REAPER_PROJECT 0.1 "7.0/linux-x86_64" 0
  RENDER_FILE "$tmp/output.wav"
  RENDER_PATTERN ""
  RENDER_FMT 0 2 0
  RENDER_RANGE 1 0 0 0 1000
  RENDER_BOUNDSFLAG 1
  RENDER_TAILFLAG 0
  SAMPLERATE 48000 0 0
  TEMPO 120 4 4
  <TRACK
    NAME "Hi-hat mapper probe"
    MAINSEND 1 0
    <FXCHAIN
      BYPASS 0 0 0
      <JS "TD-27-to-ns_kit7.jsfx" ""
      >
      WAK 0 0
      BYPASS 0 0 0
      <JS "hihat_probe.jsfx" ""
      >
      WAK 0 0
    >
    <ITEM
      POSITION 0
      LENGTH 4
      LOOP 0
      <SOURCE MIDI
        HASDATA 1 960 QN
        E 0 90 2c 64
        E 480 80 2c 00
        E 480 90 61 64
        E 480 80 61 00
      >
    >
  >
>
EOF
xvfb-run -a sh -c '
	"$1" -newinst -nosplash -ignoreerrors -cfgfile "$2/resource/reaper.ini" -renderproject "$2/probe.rpp" > "$2/reaper.log" 2>&1 &
	pid=$!
	sleep 4
	for i in 1 2 3 4 5 6 7 8; do
		for id in $(xdotool search --name "Error opening devices|Project Load Warning" 2>/dev/null); do
			xdotool key --window "$id" Return
		done
		sleep 2
	done
	wait "$pid"
' sh "$reaper" "$tmp" || { cat "$tmp/reaper.log" >&2; exit 1; }
python3 - "$tmp/output.wav" <<'PY'
import math
import sys
import wave

with wave.open(sys.argv[1]) as audio:
    rate = audio.getframerate()
    width = audio.getsampwidth()
    channels = audio.getnchannels()
    data = audio.readframes(audio.getnframes())

def frequency(start):
    samples = [int.from_bytes(data[p:p + width], "little", signed=True)
               for p in range(int(start * rate) * width * channels,
                              int((start + 0.1) * rate) * width * channels, width * channels)]
    rms = math.sqrt(sum(sample * sample for sample in samples) / len(samples))
    crossings = sum((a < 0) != (b < 0) for a, b in zip(samples, samples[1:]))
    assert rms > 100, f"silent probe at {start}s"
    return crossings / (2 * len(samples) / rate)

assert abs(frequency(0.05) - 220) < 20, "chick 44 did not map to pedal 42"
assert abs(frequency(0.55) - 440) < 20, "splash 97 did not map to splash 43"
print("REAPER mapped chick 44 to 42 and splash 97 to 43")
PY
