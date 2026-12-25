#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
repo_dir=$(cd "$script_dir/.." && pwd)
bank=${HIHAT_SFZ_BANK:-}
if [[ -z $bank && -e "$repo_dir/_samples" ]]
then
	bank=$(dirname "$(readlink -f "$repo_dir/_samples")")/ns_kit7_td-27
fi
if [[ -z $bank || ! -d $bank ]]
then
	[[ -z ${HIHAT_SFZ_BANK:-} ]] || { echo "Hi-hat bank not found: $HIHAT_SFZ_BANK" >&2; exit 1; }
	echo "SKIP: installed hi-hat bank not found (set HIHAT_SFZ_BANK to enable)"
	exit 0
fi
if ! command -v sfizz_render >/dev/null || ! command -v python3 >/dev/null
then
	echo "SKIP: sfizz_render and Python 3 are required for the installed hi-hat render"
	exit 0
fi

for part in ped spl
do
	for hh in hh13 hh13_invcc4 hh14 hh14_invcc4
	do
		relative="triggers/$part/hihats/$hh.sfzh"
		if [[ -f "$script_dir/$relative" ]]
		then
			cmp "$script_dir/$relative" "$bank/$relative"
		fi
	done
done
[[ -f "$bank/stx_hh13_invcc4.sfz" ]] || { echo "Hi-hat mapping not found: $bank/stx_hh13_invcc4.sfz" >&2; exit 1; }

tmp=$(mktemp -d)
trap 'rm -f "$tmp/notes.mid" "$tmp/output.wav" "$tmp/render.log" "$tmp/render.stdout"; rmdir "$tmp"' EXIT
python3 - "$tmp/notes.mid" <<'PY'
import struct
import sys

def variable(value):
    data = [value & 127]
    value >>= 7
    while value:
        data.insert(0, (value & 127) | 128)
        value >>= 7
    return bytes(data)

events = [
    (0, [0xB9, 4, 100]),
    (0, [0x99, 42, 100]),
    (96, [0x89, 42, 0]),
    (4800, [0x99, 43, 100]),
    (4896, [0x89, 43, 0]),
    (9600, [0xB9, 1, 0]),  # An actual MIDI event keeps sfizz rendering past note-off.
]
data = b""
last = 0
for tick, event in events:
    data += variable(tick - last) + bytes(event)
    last = tick
data += b"\x00\xff\x2f\x00"
header = b"MThd" + struct.pack(">IHHH", 6, 0, 1, 480)
track = b"MTrk" + struct.pack(">I", len(data)) + data
with open(sys.argv[1], "wb") as midi:
    midi.write(header + track)
PY

sfizz_render --sfz "$bank/stx_hh13_invcc4.sfz" --midi "$tmp/notes.mid" \
	--wav "$tmp/output.wav" --use-eot --log "$tmp/render.log" > "$tmp/render.stdout" 2>&1 || {
	cat "$tmp/render.stdout" >&2
	exit 1
}
python3 - "$tmp/output.wav" <<'PY'
import math
import sys
import wave

with wave.open(sys.argv[1]) as audio:
    rate = audio.getframerate()
    channels = audio.getnchannels()
    width = audio.getsampwidth()
    data = audio.readframes(audio.getnframes())

def level(start, end):
    samples = [int.from_bytes(data[p:p + width], "little", signed=True)
               for p in range(int(start * rate) * width * channels,
                              int(end * rate) * width * channels, width)]
    peak = 2 ** (width * 8 - 1)
    return math.sqrt(sum((sample / peak) ** 2 for sample in samples) / len(samples))

assert len(data) / (rate * channels * width) >= 9.5, "render ended before the explicit MIDI tail"
assert level(0, 0.1) > 0.0001, "pedal (42) is silent"
assert level(5, 5.1) > 0.001, "splash (43) is silent"
assert level(5.3, 5.5) > 0.001, "splash is cut off shortly after note-off"
assert level(6, 6.2) > 0.00005, "splash tail is absent"
print("Installed hi-hat pedal and splash rendered non-silently in sfizz")
PY
