#!/usr/bin/env bash
set -euo pipefail
unset SNARE_RIM_LEVELS_FILE SNARE_RIM_ALLOWANCE_DB SNARE_RIM_MAX_DB SNARE_RIM_HOLD_VELOCITY SNARE_RIM_END_VELOCITY

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d)
cleanup() {
	rm -f "$tmp"/triggers/stx/snares/*.sfzh "$tmp"/triggers/stx/*.sfzh \
		"$tmp"/kit_pieces/snares/*.sfzh "$tmp"/{levels,output,output2}
	rmdir "$tmp/triggers/stx/snares" "$tmp/triggers/stx" "$tmp/triggers" \
		"$tmp/kit_pieces/snares" "$tmp/kit_pieces" "$tmp"
}
trap cleanup EXIT
mkdir -p "$tmp/triggers/stx/snares" "$tmp/kit_pieces/snares"
cd "$tmp"
source "$script_dir/mk_kit_piece_groups.sh"
export SNARE_RIM_LEVELS_FILE="$tmp/levels"

cat > "$tmp/levels" <<'EOF'
-50 head.wav
-52 head2.wav
-39 near.wav
-30 rimshot.wav
-29 rimshot2.wav
-55 dedicated.wav
EOF

for name in head head2 near rimshot rimshot2 dedicated
do
	printf '<region> lovel=1 hivel=127 volume=6 amp_velcurve_1=0.75 amp_velcurve_64=0.6 amp_velcurve_127=0.5 seq_position=1 seq_length=1 sample=../samples/%s.wav\n' "$name" > "$tmp/kit_pieces/snares/$name.sfzh"
done

function outer() {
	printf '#define $sn_head 001\n#define $sn_rim 002\n#define $sn_rmh 003\n#define $sn_rms 004\n#include "triggers/stx/snares/%s.sfzh"\n' "$1" > "$tmp/triggers/stx/$1.sfzh"
}
function group() {
	printf '<group> key=$sn_%s group_label=sn_%s_%s\n#include "kit_pieces/snares/%s.sfzh"\n' "$1" "$1" "$2" "$3"
}
outer rock
{
	group head ord head; group head ord head2
	group rim rms rimshot; group rim rms rimshot2
	group rmh rms rimshot; group rmh rms rimshot2
	group rms rms rimshot; group rms rms rimshot2
} > "$tmp/triggers/stx/snares/rock.sfzh"

key=46
snare_overrides triggers/stx/rock.sfzh key stx > "$tmp/output"
[[ $key == 50 ]]
grep -q '#define $sn_rmh 048' "$tmp/output"
grep -q '#include "triggers/stx/snares/rock__snare_rim.sfzh"' "$tmp/output"
[[ -r $tmp/triggers/stx/snares/rock__snare_rim.sfzh &&
	$(stat -c %a "$tmp/triggers/stx/snares/rock__snare_rim.sfzh") == "$(stat -c %a "$tmp/triggers/stx/snares/rock.sfzh")" &&
	$(( (8#$(stat -c %a "$tmp/triggers/stx/snares/rock__snare_rim.sfzh") & 0444) == 0444 )) == 1 ]]
[[ -r $tmp/kit_pieces/snares/rimshot__snare_rim_12.00.sfzh &&
	$(stat -c %a "$tmp/kit_pieces/snares/rimshot__snare_rim_12.00.sfzh") == "$(stat -c %a "$tmp/kit_pieces/snares/rimshot.sfzh")" &&
	$(( (8#$(stat -c %a "$tmp/kit_pieces/snares/rimshot__snare_rim_12.00.sfzh") & 0444) == 0444 )) == 1 ]]
chmod 600 "$tmp/kit_pieces/snares/rimshot.sfzh"
snare_overrides triggers/stx/rock.sfzh key stx > "$tmp/output"
[[ $(stat -c %a "$tmp/kit_pieces/snares/rimshot__snare_rim_12.00.sfzh") == 644 ]]
chmod 644 "$tmp/kit_pieces/snares/rimshot.sfzh"
[[ $(grep -c 'rimshot__snare_rim_12.00.sfzh' "$tmp/triggers/stx/snares/rock__snare_rim.sfzh") == 3 ]]
[[ $(grep -c 'rimshot2__snare_rim_12.00.sfzh' "$tmp/triggers/stx/snares/rock__snare_rim.sfzh") == 3 ]]
! grep -q 'head__snare_rim' "$tmp/triggers/stx/snares/rock__snare_rim.sfzh"
grep -q 'amp_velcurve_1=0.18839148' "$tmp/kit_pieces/snares/rimshot__snare_rim_12.00.sfzh"
grep -q 'amp_velcurve_32=0.16985137' "$tmp/kit_pieces/snares/rimshot__snare_rim_12.00.sfzh"
grep -q 'amp_velcurve_64=0.30071234' "$tmp/kit_pieces/snares/rimshot__snare_rim_12.00.sfzh"
grep -q 'amp_velcurve_96=0.54920635' "$tmp/kit_pieces/snares/rimshot__snare_rim_12.00.sfzh"
grep -q 'amp_velcurve_127=0.50000000' "$tmp/kit_pieces/snares/rimshot__snare_rim_12.00.sfzh"
grep -q 'volume=6.*seq_position=1 seq_length=1 sample=../samples/rimshot.wav' "$tmp/kit_pieces/snares/rimshot__snare_rim_12.00.sfzh"
grep -q 'amp_velcurve_48=0.22640473' "$tmp/kit_pieces/snares/rimshot__snare_rim_12.00.sfzh"
! grep -q 'amp_velcurve_33=' "$tmp/kit_pieces/snares/rimshot__snare_rim_12.00.sfzh"

outer separate
{
	group head ord head
	group rim rim dedicated
	group rmh rmh near
	group rms rms rimshot
} > "$tmp/triggers/stx/snares/separate.sfzh"
key=1
snare_overrides triggers/stx/separate.sfzh key stx > "$tmp/output"
[[ $key == 5 ]]
grep -q '#include "kit_pieces/snares/dedicated.sfzh"' "$tmp/triggers/stx/snares/separate__snare_rim.sfzh"
! grep -q 'dedicated__snare_rim' "$tmp/triggers/stx/snares/separate__snare_rim.sfzh"
grep -q 'near__snare_rim_3.00.sfzh' "$tmp/triggers/stx/snares/separate__snare_rim.sfzh"
grep -q 'rimshot__snare_rim_12.00.sfzh' "$tmp/triggers/stx/snares/separate__snare_rim.sfzh"

outer unchanged
{
	group head ord head
	group rim rim dedicated
	group rmh rmh near
} > "$tmp/triggers/stx/snares/unchanged.sfzh"
SNARE_RIM_MAX_DB=0 snare_overrides triggers/stx/unchanged.sfzh key stx > "$tmp/output"
grep -q '#include "triggers/stx/snares/unchanged.sfzh"' "$tmp/output"
key=1
snare_overrides triggers/stx/rock.sfzh key brs > "$tmp/output2"
grep -q '#include "triggers/stx/snares/rock.sfzh"' "$tmp/output2"
[[ $key == 5 ]]
echo "Stick snare rimshot correction checks passed"
