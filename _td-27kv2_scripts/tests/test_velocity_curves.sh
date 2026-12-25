#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
source "$script_dir/velocity_curves.sh"

velocity_curve_header | awk '
	/^<curve>/ { if (count++ == 0) start=1; split($2,a,"="); if (a[2] != 7+count-1) exit 1 }
	/^<global>/ { exit 1 }
	/amp_veltrack=0/ { exit 1 }
	!/^<curve>/ { exit 1 }
	END { if (count != 239) exit 1 }
'
velocity_curve_header | grep '^<curve> curve_index=7 v1=1 v127=0$' >/dev/null
velocity_curve_header | grep '^<curve> curve_index=221 v1=-0.25000000 v32=-0.25000000' >/dev/null
[[ $(velocity_curve_opcodes 1 127 0.707107 6) == 'amplitude=70.71070000 amplitude_oncc131=29.28930000 amplitude_curvecc131=26 gain_cc131=6.00 volume_curvecc131=7' ]]
[[ $(velocity_curve_opcodes 58 127 0.5 6) == 'amplitude=50.00000000 amplitude_oncc131=50.00000000 amplitude_curvecc131=142 gain_cc131=6.00 volume_curvecc131=7' ]]
[[ $(velocity_curve_opcodes 1 3 0.5 6) == 'amplitude=75.00000000 amplitude_oncc131=0 gain_cc131=6.00 volume_curvecc131=7' ]]
echo "Global Aria velocity curve checks passed"
