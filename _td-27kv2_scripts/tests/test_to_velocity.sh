#!/usr/bin/env bash
set -euo pipefail
unset VELOCITY_CURVE_POWER VELOCITY_GAIN_DB VELOCITY_LAYER_SOFTNESS

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d)
cleanup() {
	rm -f "$tmp"/{snares,kicks,hihats,toms,cymbals,percussion}/*.sfz \
		"$tmp"/work/kit_pieces/{snares,kicks,hihats,toms,cymbals,percussion}/*.sfzh \
		"$tmp/ranges" "$tmp/samples"
	rmdir "$tmp"/work/kit_pieces/{snares,kicks,hihats,toms,cymbals,percussion} "$tmp/work/kit_pieces" \
		"$tmp/work" "$tmp"/{snares,kicks,hihats,toms,cymbals,percussion} "$tmp"
}
trap cleanup EXIT
mkdir -p "$tmp"/{snares,kicks,hihats,toms,cymbals,percussion} "$tmp/work"
touch "$tmp/snares/sn14_rock_stx_snare_on_ord_l.sfz" \
	"$tmp/snares/sn14_rock_stx_snare_on_rms_l.sfz" \
	"$tmp/snares/sn14_metal_stx_snare_off_ord_r.sfz" \
	"$tmp/snares/sn14_rock_brs_snare_on_cls_l.sfz" \
	"$tmp/snares/sn12_rock_stx_snare_on_ord_l.sfz" \
	"$tmp/snares/sn10_jungle_stx_snare_on_ord_l.sfz" \
	"$tmp/kicks/kd14_bop_snare_on_ord.sfz" \
	"$tmp/hihats/hh13_stx_ord_l_a.sfz" \
	"$tmp/toms/tm12_rock_stx_snare_on_ord_l.sfz" \
	"$tmp/cymbals/crash_cy15_stx_ord.sfz" \
	"$tmp/percussion/tambourine_pn9_hnd_ord.sfz"

cat > "$tmp/ranges" <<'EOF'
-20; -50; snares/sn14rock/stx/snare_on/ord/sn14wrock_stxl_ord; 003.wav 001.wav
-10; -40; snares/sn14rock/stx/snare_on/rms/sn14wrock_stxl_rms; 002.wav 001.wav
-5; -90; snares/sn14metal/stx/snare_off/ord/sn14metal_stxr_ord; 002.wav 001.wav
0; -120; snares/sn14rock/brs/snare_on/cls/sn14wrock_brsl_cls; 002.wav 001.wav
0; -120; snares/sn12rock/stx/snare_on/ord/sn12wrock_stxl_ord; 002.wav 001.wav
-30; -30; snares/sn10jungle/stx/snare_on/ord/sn10wjungle_stxl_ord; 002.wav 001.wav
-10; -10; kicks/kd14bop/snare_on/ord/kd14wbop_ord; 001.wav 001.wav
-25; -25; hihats/hh13/stx/a/ord/hh13_stxl_ord; 001.wav 001.wav
-40; -40; toms/tm12rock/stx/snare_on/ord/tm12rock_stxl_ord; 001.wav 001.wav
-55; -55; cymbals/cy15crash/stx/ord/cy15crash_stx_ord; 001.wav 001.wav
-70; -70; percussion/pn9tambourine/hnd/ord/pn9tambourine_hnd_ord; 001.wav 001.wav
EOF
cat > "$tmp/samples" <<'EOF'
-50 snares/sn14rock/stx/snare_on/ord/sn14wrock_stxl_ord_001.wav
-20 snares/sn14rock/stx/snare_on/ord/sn14wrock_stxl_ord_002.wav
-20.1 snares/sn14rock/stx/snare_on/ord/sn14wrock_stxl_ord_003.wav
-40 snares/sn14rock/stx/snare_on/rms/sn14wrock_stxl_rms_001.wav
-10 snares/sn14rock/stx/snare_on/rms/sn14wrock_stxl_rms_002.wav
-90 snares/sn14metal/stx/snare_off/ord/sn14metal_stxr_ord_001.wav
-5 snares/sn14metal/stx/snare_off/ord/sn14metal_stxr_ord_002.wav
-120 snares/sn14rock/brs/snare_on/cls/sn14wrock_brsl_cls_001.wav
0 snares/sn14rock/brs/snare_on/cls/sn14wrock_brsl_cls_002.wav
-120 snares/sn12rock/stx/snare_on/ord/sn12wrock_stxl_ord_001.wav
0 snares/sn12rock/stx/snare_on/ord/sn12wrock_stxl_ord_002.wav
-30 snares/sn10jungle/stx/snare_on/ord/sn10wjungle_stxl_ord_001.wav
-30 snares/sn10jungle/stx/snare_on/ord/sn10wjungle_stxl_ord_002.wav
-10 kicks/kd14bop/snare_on/ord/kd14wbop_ord_001.wav
-25 hihats/hh13/stx/a/ord/hh13_stxl_ord_001.wav
-40 toms/tm12rock/stx/snare_on/ord/tm12rock_stxl_ord_001.wav
-55 cymbals/cy15crash/stx/ord/cy15crash_stx_ord_001.wav
-70 percussion/pn9tambourine/hnd/ord/pn9tambourine_hnd_ord_001.wav
EOF

(
	cd "$tmp/work"
	bash "$script_dir/to_velocity.sh" "$tmp/ranges" "$tmp/samples" > /dev/null
)

awk '
	{
		split($2, lo, "="); split($3, hi, "=")
		if (NR == 1 && (lo[2] != 1 || hi[2] != expected)) exit 1
		if (NR > 1 && (lo[2] != expected + 1 || hi[2] != 127)) exit 1
	}
	END { if (NR != count) exit 1 }
' expected=57 count=3 "$tmp/work/kit_pieces/snares/sn14_rock_stx_snare_on_ord_l.sfzh"
awk '
	{
		split($2, lo, "="); split($3, hi, "=")
		if (NR == 1 && (lo[2] != 1 || hi[2] != 78)) exit 1
		if (NR == 2 && (lo[2] != 79 || hi[2] != 127)) exit 1
	}
	END { if (NR != 2) exit 1 }
' "$tmp/work/kit_pieces/snares/sn14_rock_stx_snare_on_rms_l.sfzh"
grep -q 'seq_position=1 seq_length=2' "$tmp/work/kit_pieces/snares/sn14_rock_stx_snare_on_ord_l.sfzh"
grep -q 'seq_position=2 seq_length=2' "$tmp/work/kit_pieces/snares/sn14_rock_stx_snare_on_ord_l.sfzh"
grep -q 'lovel=1 hivel=127 .*seq_position=1 seq_length=2' "$tmp/work/kit_pieces/snares/sn10_jungle_stx_snare_on_ord_l.sfzh"
grep -q 'lovel=1 hivel=127 .*seq_position=2 seq_length=2' "$tmp/work/kit_pieces/snares/sn10_jungle_stx_snare_on_ord_l.sfzh"

awk '
	{
		split($2, lo, "="); split($3, hi, "=")
		if (NR == 1 && (lo[2] != 1 || hi[2] != 64)) exit 1
		if (NR == 2 && (lo[2] != 65 || hi[2] != 127)) exit 1
	}
	END { if (NR != 2) exit 1 }
' "$tmp/work/kit_pieces/snares/sn14_metal_stx_snare_off_ord_r.sfzh"
grep -q 'amplitude=70.71070000 amplitude_oncc131=29.28930000 amplitude_curvecc131=16 gain_cc131=6.00 volume_curvecc131=7' "$tmp/work/kit_pieces/snares/sn14_rock_stx_snare_on_ord_l.sfzh"
grep -q 'amplitude=50.00000000 amplitude_oncc131=50.00000000 amplitude_curvecc131=142 gain_cc131=6.00 volume_curvecc131=7' "$tmp/work/kit_pieces/snares/sn14_rock_stx_snare_on_ord_l.sfzh"
grep -q 'gain_cc131=6.00 volume_curvecc131=7' "$tmp/work/kit_pieces/snares/sn14_rock_stx_snare_on_rms_l.sfzh"
! grep -q 'amp_velcurve_' "$tmp"/work/kit_pieces/{snares,kicks,hihats,toms,cymbals,percussion}/*.sfzh
awk '/gain_cc131=/ { if ($0 !~ /gain_cc131=6.00 volume_curvecc131=7/ || $0 !~ /amplitude_curvecc131=/) exit 1; found++ }
	END { if (found != 18) exit 1 }' "$tmp"/work/kit_pieces/{snares,kicks,hihats,toms,cymbals,percussion}/*.sfzh

(
	cd "$tmp/work"
	VELOCITY_CURVE_POWER=1 VELOCITY_GAIN_DB=0 VELOCITY_LAYER_SOFTNESS=0 \
		bash "$script_dir/to_velocity.sh" "$tmp/ranges" "$tmp/samples" > /dev/null
)
grep -q 'lovel=1 hivel=82 amplitude=50.00000000 amplitude_oncc131=50.00000000 .*gain_cc131=0.00 volume_curvecc131=7' "$tmp/work/kit_pieces/snares/sn14_rock_stx_snare_on_ord_l.sfzh"
grep -q 'lovel=83 hivel=127 amplitude=3.180500.*amplitude_oncc131=96.819500.*gain_cc131=0.00 volume_curvecc131=7' "$tmp/work/kit_pieces/snares/sn14_rock_stx_snare_on_ord_l.sfzh"
grep -q 'lovel=1 hivel=97 amplitude=50.00000000 amplitude_oncc131=50.00000000 .*gain_cc131=0.00 volume_curvecc131=7' "$tmp/work/kit_pieces/snares/sn14_rock_stx_snare_on_rms_l.sfzh"

for setting in VELOCITY_CURVE_POWER=0 VELOCITY_CURVE_POWER=4.1 VELOCITY_GAIN_DB=7 VELOCITY_LAYER_SOFTNESS=-1
do
	if (cd "$tmp/work" && env "$setting" bash "$script_dir/to_velocity.sh" "$tmp/ranges" "$tmp/samples" > /dev/null 2>&1)
	then
		echo "Unexpected success for $setting" >&2
		exit 1
	fi
done
echo "Shared velocity scale and loudness checks passed"
