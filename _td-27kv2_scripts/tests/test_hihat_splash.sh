#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d)
cleanup() {
	rm -f "$tmp/work/kit_pieces/hihats/"*.sfzh "$tmp/hihats/"*.sfz "$tmp/"*.sfzh
	rmdir "$tmp/work/kit_pieces/hihats" "$tmp/work/kit_pieces" "$tmp/work" "$tmp/hihats" "$tmp"
}
trap cleanup EXIT
mkdir -p "$tmp/work/kit_pieces/hihats" "$tmp/hihats"

source "$script_dir/mk_hihats.sh"
group=501
declare -A triggers

do_off_by 000 hh_spl - 000 127 > "$tmp/splash.sfzh"
grep -Fxq '<region> key=$hh_ped' "$tmp/splash.sfzh"
! grep -Fxq '<region> key=$hh_spl' "$tmp/splash.sfzh"

do_off_by 000 hh_ped - 000 127 > "$tmp/pedal.sfzh"
grep -Fxq '<region> key=$hh_spl' "$tmp/pedal.sfzh"
! grep -Fxq '<region> key=$hh_ped' "$tmp/pedal.sfzh"

do_off_by 000 hh_top_l free 000 047 > "$tmp/strike.sfzh"
grep -Fxq '<region> key=$hh_ped' "$tmp/strike.sfzh"
grep -Fxq '<region> key=$hh_spl' "$tmp/strike.sfzh"
grep -Fq 'key=$hh_top_l' "$tmp/strike.sfzh"
grep -Fq 'locc4=000      hicc4=047' "$tmp/strike.sfzh"
grep -Fxq '#include "triggers/hihat-grab-mutes.sfzh"' "$tmp/strike.sfzh"

for openness in j m p
do
	touch "$tmp/hihats/hh13_spl_$openness.sfz"
	printf '<region> sample=../samples/splash.wav\n' > "$tmp/work/kit_pieces/hihats/hh13_spl_$openness.sfzh"
done
get_durations() { :; }
(
	cd "$tmp/work"
	get_hihat stx hh13 spl
	index=0
	write_articulation stx hh13 hi_to_lo 501 spl - - index > "$tmp/generated.sfzh"
)
grep -Fq 'key=$hh_spl group=501$hh_spl000' "$tmp/generated.sfzh"
grep -Fq 'off_by=601$hh_spl000' "$tmp/generated.sfzh"
grep -Fq 'group=601$hh_spl000' "$tmp/generated.sfzh"
[[ $(grep -Fc '<region> key=$hh_ped' "$tmp/generated.sfzh") == 3 ]]
! grep -Fq '<region> key=$hh_spl' "$tmp/generated.sfzh"
grep -Fq 'locc4=048 hicc4=127' "$tmp/generated.sfzh"
grep -Fq 'locc4=024 hicc4=047' "$tmp/generated.sfzh"
grep -Fq 'locc4=000 hicc4=023' "$tmp/generated.sfzh"

mapper="$script_dir/jsfx/TD-27-to-ns_kit7.jsfx"
grep -Fq 'noteHiHatSplash    = 97;' "$mapper"
grep -Fq '(msg2 == noteHiHatSplash) ? (' "$mapper"
grep -Fq 'noteMap[msg2] = trigger_hh + zone_hh_spl;' "$mapper"
grep -Fq 'slider2:splashNote=97<' "$script_dir/jsfx/TD-27_hihat_splash.jsfx"
grep -Fq 'Splash Note (Note 97)' "$script_dir/jsfx/TD-27_hihat_splash.jsfx"
grep -Fq '44 97 1 30 8' "$script_dir/mk_reaper_project.sh"

echo "Hi-hat splash mute and MIDI mapping checks passed"
