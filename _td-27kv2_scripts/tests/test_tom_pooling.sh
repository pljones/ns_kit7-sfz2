#!/usr/bin/env bash
set -euo pipefail
unset VELOCITY_CURVE_POWER VELOCITY_GAIN_DB VELOCITY_LAYER_SOFTNESS

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d)
cleanup() {
	rm -f "$tmp"/toms/*.sfz "$tmp"/work/kit_pieces/toms/*.sfzh "$tmp/ranges" "$tmp/samples"
	rmdir "$tmp/work/kit_pieces/toms" "$tmp/work/kit_pieces" "$tmp/work" "$tmp/toms" "$tmp"
}
trap cleanup EXIT
mkdir -p "$tmp/toms" "$tmp/work"
for name in tm14_noreso_stx_snare_off_ord_l tm14_noreso_stx_snare_off_ord_r \
	tm10_rock_stx_snare_off_ord_l tm10_rock_stx_snare_off_ord_r \
	tm12_bop_stx_snare_off_ord_l tm12_bop_stx_snare_off_ord_r \
	tm12_bop_stx_snare_off_rms_l tm12_bop_stx_snare_off_rms_r \
	tm16_bop_stx_snare_off_ord_l tm8_rock_stx_snare_off_ord_l tm8_rock_stx_snare_off_ord_r
do
	touch "$tmp/toms/$name.sfz"
done

cat > "$tmp/ranges" <<'EOF'
-5.90; -20.80; toms/tm14noreso/stx/snare_off/ord/tm14noreso_stxl_ord; 004.wav 001.wav
-6.02; -36.28; toms/tm14noreso/stx/snare_off/ord/tm14noreso_stxr_ord; 004.wav 001.wav
-20; -40; toms/tm10rock/stx/snare_off/ord/tm10rock_stxl_ord; 002.wav 001.wav
-20; -29; toms/tm10rock/stx/snare_off/ord/tm10rock_stxr_ord; 002.wav 001.wav
-20; -45; toms/tm12bop/stx/snare_off/ord/tm12bop_stxl_ord; 002.wav 001.wav
-20; -33; toms/tm12bop/stx/snare_off/ord/tm12bop_stxr_ord; 002.wav 001.wav
-5; -20; toms/tm12bop/stx/snare_off/rms/tm12bop_stxl_rms; 002.wav 001.wav
-5; -35; toms/tm12bop/stx/snare_off/rms/tm12bop_stxr_rms; 002.wav 001.wav
-20; -50; toms/tm16bop/stx/snare_off/ord/tm16bop_stxl_ord; 002.wav 001.wav
-20; -44; toms/tm8rock/stx/snare_off/ord/tm8rock_stxl_ord; 002.wav 001.wav
-20; -32; toms/tm8rock/stx/snare_off/ord/tm8rock_stxr_ord; 002.wav 001.wav
EOF
cat > "$tmp/samples" <<'EOF'
-20.80 toms/tm14noreso/stx/snare_off/ord/tm14noreso_stxl_ord_001.wav
-19.19 toms/tm14noreso/stx/snare_off/ord/tm14noreso_stxl_ord_002.wav
-18.41 toms/tm14noreso/stx/snare_off/ord/tm14noreso_stxl_ord_003.wav
-5.90 toms/tm14noreso/stx/snare_off/ord/tm14noreso_stxl_ord_004.wav
-36.28 toms/tm14noreso/stx/snare_off/ord/tm14noreso_stxr_ord_001.wav
-28.13 toms/tm14noreso/stx/snare_off/ord/tm14noreso_stxr_ord_002.wav
-25.51 toms/tm14noreso/stx/snare_off/ord/tm14noreso_stxr_ord_003.wav
-21.55 toms/tm14noreso/stx/snare_off/ord/tm14noreso_stxr_ord_004.wav
-40 toms/tm10rock/stx/snare_off/ord/tm10rock_stxl_ord_001.wav
-20 toms/tm10rock/stx/snare_off/ord/tm10rock_stxl_ord_002.wav
-29 toms/tm10rock/stx/snare_off/ord/tm10rock_stxr_ord_001.wav
-20 toms/tm10rock/stx/snare_off/ord/tm10rock_stxr_ord_002.wav
-45 toms/tm12bop/stx/snare_off/ord/tm12bop_stxl_ord_001.wav
-20 toms/tm12bop/stx/snare_off/ord/tm12bop_stxl_ord_002.wav
-33 toms/tm12bop/stx/snare_off/ord/tm12bop_stxr_ord_001.wav
-20 toms/tm12bop/stx/snare_off/ord/tm12bop_stxr_ord_002.wav
-20 toms/tm12bop/stx/snare_off/rms/tm12bop_stxl_rms_001.wav
-5 toms/tm12bop/stx/snare_off/rms/tm12bop_stxl_rms_002.wav
-35 toms/tm12bop/stx/snare_off/rms/tm12bop_stxr_rms_001.wav
-5 toms/tm12bop/stx/snare_off/rms/tm12bop_stxr_rms_002.wav
-50 toms/tm16bop/stx/snare_off/ord/tm16bop_stxl_ord_001.wav
-20 toms/tm16bop/stx/snare_off/ord/tm16bop_stxl_ord_002.wav
-44 toms/tm8rock/stx/snare_off/ord/tm8rock_stxl_ord_001.wav
-20 toms/tm8rock/stx/snare_off/ord/tm8rock_stxl_ord_002.wav
-32 toms/tm8rock/stx/snare_off/ord/tm8rock_stxr_ord_001.wav
-20 toms/tm8rock/stx/snare_off/ord/tm8rock_stxr_ord_002.wav
EOF

(
	cd "$tmp/work"
	bash "$script_dir/to_velocity.sh" "$tmp/ranges" "$tmp/samples" > /dev/null
)

left="$tmp/work/kit_pieces/toms/tm14_noreso_stx_snare_off_ord_l.sfzh"
right="$tmp/work/kit_pieces/toms/tm14_noreso_stx_snare_off_ord_r.sfzh"
cmp "$left" "$right"
[[ $(grep -c '^<region>' "$left") == 8 ]]
grep -q 'lovel=1 .*sample=../samples/toms/tm14noreso/stx/snare_off/ord/tm14noreso_stxr_ord_001.wav' "$left"
! grep -q 'lovel=1 .*sample=../samples/toms/tm14noreso/stx/snare_off/ord/tm14noreso_stxl_ord_001.wav' "$left"
grep -q 'seq_position=2 seq_length=2 .*sample=../samples/toms/tm14noreso/stx/snare_off/ord/tm14noreso_stxl_ord_001.wav' "$left"
grep -q 'seq_position=1 seq_length=2 .*sample=../samples/toms/tm14noreso/stx/snare_off/ord/tm14noreso_stxr_ord_004.wav' "$left"
awk '/lovel=1 / { if ($0 !~ /hivel=([1-9]|10) /) exit 1; found=1 } END { if (!found) exit 1 }' "$left"

for pair in tm10_rock_stx_snare_off_ord tm12_bop_stx_snare_off_ord tm12_bop_stx_snare_off_rms
do
	! cmp -s "$tmp/work/kit_pieces/toms/${pair}_l.sfzh" "$tmp/work/kit_pieces/toms/${pair}_r.sfzh"
	! grep -q '_stxr_' "$tmp/work/kit_pieces/toms/${pair}_l.sfzh"
	! grep -q '_stxl_' "$tmp/work/kit_pieces/toms/${pair}_r.sfzh"
done
[[ -f "$tmp/work/kit_pieces/toms/tm16_bop_stx_snare_off_ord_l.sfzh" ]]
[[ ! -f "$tmp/work/kit_pieces/toms/tm16_bop_stx_snare_off_ord_r.sfzh" ]]
cmp "$tmp/work/kit_pieces/toms/tm8_rock_stx_snare_off_ord_l.sfzh" \
	"$tmp/work/kit_pieces/toms/tm8_rock_stx_snare_off_ord_r.sfzh"
echo "Ordinary tom hand pooling checks passed"
