#!/usr/bin/env bash
set -euo pipefail
unset SNARE_RIM_ALLOWANCE_DB SNARE_RIM_MAX_DB SNARE_RIM_HOLD_VELOCITY SNARE_RIM_END_VELOCITY

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d)
cleanup() {
	rm -f "$tmp"/triggers/{ped,stx,spl}/*.sfzh "$tmp"/{global,kick,snare,hihat}.sfz
	rm -f "$tmp"/triggers/stx/snares/*.sfzh "$tmp"/kit_pieces/snares/*.sfzh "$tmp/levels"
	rmdir "$tmp/triggers/stx/snares" "$tmp"/triggers/{ped,stx,spl} "$tmp/triggers" \
		"$tmp/kit_pieces/snares" "$tmp/kit_pieces" "$tmp"
}
trap cleanup EXIT
mkdir -p "$tmp"/triggers/{ped,stx,spl} "$tmp/triggers/stx/snares" "$tmp/kit_pieces/snares"

for entry in ped/kd14_bop_snare_on stx/sn14_rock_snare_on stx/hh13 ped/hh13 spl/hh13
do
	printf '#define $test 001\n#include "triggers/%s.sfzh"\n' "$entry" > "$tmp/triggers/$entry.sfzh"
done
printf '#define $sn_head 001\n#define $sn_rim 002\n#include "triggers/stx/snares/sn14_rock_snare_on.sfzh"\n' > "$tmp/triggers/stx/sn14_rock_snare_on.sfzh"
cat > "$tmp/triggers/stx/snares/sn14_rock_snare_on.sfzh" <<'EOF'
<group> key=$sn_head group_label=sn_head_ord
#include "kit_pieces/snares/head.sfzh"
<group> key=$sn_rim group_label=sn_rim_rim
#include "kit_pieces/snares/rim.sfzh"
EOF
printf '<region> lovel=1 hivel=127 amp_velcurve_1=0.5 amp_velcurve_127=1 sample=../samples/head.wav\n' > "$tmp/kit_pieces/snares/head.sfzh"
printf '<region> lovel=1 hivel=127 amp_velcurve_1=0.5 amp_velcurve_127=1 sample=../samples/rim.wav\n' > "$tmp/kit_pieces/snares/rim.sfzh"
printf '%s\n' '-50 head.wav' '-40 rim.wav' > "$tmp/levels"
export SNARE_RIM_LEVELS_FILE="$tmp/levels"

source "$script_dir/mk_kit_piece_groups.sh"
cd "$tmp"
echo_global_header > "$tmp/global.sfz"
awk '
	/^<curve>/ { if (global) exit 1; curves++ }
	/^<global>$/ { if (curves != 239 || global++) exit 1 }
	/^ amp_veltrack=0$/ { if (!global || tracking++) exit 1 }
	/^ gain_cc7=0$/ { if (!global || controls++) exit 1 }
	END { if (curves != 239 || global != 1 || tracking != 1 || controls != 1) exit 1 }
' "$tmp/global.sfz"
declare -A gain_cc k=([kicks]=kd14_bop [snares]=sn14_rock [hihats]=hh13)
btr=stx
snare=on
cc=14
key=1
do_kick_group cc key > "$tmp/kick.sfz"
do_snare_group cc key > "$tmp/snare.sfz"
do_hihat_group - cc key > "$tmp/hihat.sfz"

for group in kick snare hihat
do
	grep -q '^<control>$' "$tmp/$group.sfz"
	awk '
		/^<global>$/ { if (global++) exit 1 }
		/^ amp_veltrack=0$/ { if (!global || tracking++) exit 1 }
		/^<master>$/ { if (!global || !tracking) exit 1; master=1 }
		END { if (global != 1 || tracking != 1 || !master) exit 1 }
	' "$tmp/$group.sfz"
	grep -q 'master_volume=' "$tmp/$group.sfz"
	! grep -q ' volume=' "$tmp/$group.sfz"
	grep -q 'gain_cc[0-9]*=24 volume_curvecc[0-9]*=1' "$tmp/$group.sfz"
done
awk '/^<control>$/ { control=NR } /set_hdcc14/ { if (!control || control >= NR) exit 1; found=1 }
	END { if (!found) exit 1 }' "$tmp/kick.sfz"
grep -q 'master_volume=-6.00 gain_cc14=24' "$tmp/kick.sfz"
grep -q '#include "triggers/ped/kd14_bop_snare_on.sfzh"' "$tmp/kick.sfz"
grep -q 'master_volume=-6.00 gain_cc15=24' "$tmp/snare.sfz"
grep -q '#include "triggers/stx/snares/sn14_rock_snare_on.sfzh"' "$tmp/snare.sfz"
grep -q 'master_volume=-6.00 gain_cc17=24' "$tmp/hihat.sfz"
grep -q 'master_volume=3.00 gain_cc17=24' "$tmp/hihat.sfz"
grep -q 'master_volume=9.00 gain_cc17=24' "$tmp/hihat.sfz"
grep -q '#include "triggers/spl/hh13.sfzh"' "$tmp/hihat.sfz"
grep -q '^<curve> curve_index=7 v1=1 v127=0' "$tmp/hihat.sfz"
grep -q '^ amp_veltrack=0' "$tmp/hihat.sfz"
! grep -q ' volume=' "$script_dir/mk_kits.sh"
[[ $(report_kit_piece_group stx pn9_tambourine "$tmp/missing.sfz") == "Making stx pn9_tambourine: $tmp/missing.sfz ..." ]]
[[ $(report_kit_piece_group stx pn9_tambourine "$tmp/kick.sfz") == "Reusing stx pn9_tambourine: $tmp/kick.sfz ..." ]]
echo "Kit-piece assembly and mixer checks passed"
