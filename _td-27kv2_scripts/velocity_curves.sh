#!/usr/bin/env bash

# Aria reserves 0..6 and allows 255; 7 is the kit boost, 8..197 are layer
# shapes and 198..245 are rimshot corrections. Define them once per instrument.
function velocity_curve_header () {
	local softness=${VELOCITY_LAYER_SOFTNESS:-0.5} gain=${VELOCITY_GAIN_DB:-6} hold=${SNARE_RIM_HOLD_VELOCITY:-32} end=${SNARE_RIM_END_VELOCITY:-96}
	awk -v softness="$softness" -v gain="$gain" -v hold="$hold" -v end="$end" '
	function edge(i) { return i == 18 ? 127 : 1 + 7 * i }
	function eased(t) { return t + softness * (3 * t * t - 2 * t * t * t - t) }
	function id(a,b) { return 8 + a * (39 - a) / 2 + b - a }
	BEGIN {
		print "<curve> curve_index=7 v1=1 v127=0";
		for (a = 0; a < 19; a++) for (b = a; b < 19; b++) {
			lo = edge(a); hi = edge(b);
			printf "<curve> curve_index=%d", id(a,b);
			if (a == b) printf " v1=0 v127=1";
			else {
				l = lo + 3; h = hi - 3;
				printf " v1=0";
				if (l > 1) printf " v%d=0", l;
				for (v = l + 1; v < h; v++) if ((v - l) % 7 == 0) printf " v%d=%.8f", v, eased((v-l)/(h-l));
				printf " v%d=1 v127=1", h;
			}
			printf "\n";
		}
		for (i = 1; i <= 48; i++) {
			db = i / 2;
			printf "<curve> curve_index=%d v1=%.8f", 197+i, (gain-db)/24;
			if (hold > 1) printf " v%d=%.8f", hold, (gain-db)/24;
			for (v = hold + 1; v < end; v++) if (v % 16 == 0)
				printf " v%d=%.8f", v, gain/24*(1-(v-1)/126)-db/24*(end-v)/(end-hold);
			printf " v%d=%.8f v127=0\n", end, gain/24*(1-(end-1)/126);
		}
	}'
}

function velocity_curve_opcodes () {
	local lo=$1 hi=$2 amp=$3 gain=$4
	awk -v lo="$lo" -v hi="$hi" -v amp="$amp" -v gain="$gain" -v softness="${VELOCITY_LAYER_SOFTNESS:-0.5}" '
	function edge(i) { return i == 18 ? 127 : 1 + 7 * i }
	function eased(t) { return t + softness * (3 * t * t - 2 * t * t * t - t) }
	function curve(v,l,h) {
		if (v <= l) return 0; if (v >= h) return 1;
		return eased((v-l)/(h-l));
	}
	BEGIN {
		a = int((lo-1)/7 + 0.5); b = int((hi-1)/7 + 0.5);
		if (a == b) {
			if (hi-lo <= 6) {
				printf "amplitude=%.8f amplitude_oncc131=0 gain_cc131=%.2f volume_curvecc131=7", (hi == lo ? 100 : 100*(amp+1)/2), gain;
				exit;
			}
			if (a < 18) b++; else a--;
		}
		if (a > 18) a = 18; if (b > 18) b = 18;
		l = edge(a)+3; h = edge(b)-3;
		if (b-a == 1 && (hi-lo <= 6) && (curve(lo,l,h) == curve(hi,l,h))) {
			printf "amplitude=%.8f amplitude_oncc131=0 gain_cc131=%.2f volume_curvecc131=7", 100*(amp+1)/2, gain;
			exit;
		}
		c1=curve(lo,l,h); c2=curve(hi,l,h);
		depth=(c2-c1 > 0) ? (1-amp)/(c2-c1) : 0;
		base=amp-depth*c1;
		if (base < -0.00001 || depth > 1.00001) {
			printf "amplitude=%.8f amplitude_oncc131=0 gain_cc131=%.2f volume_curvecc131=7", 100*(amp+1)/2, gain;
			exit;
		}
		if (base < 0) base=0; if (depth > 1) depth=1;
		id=8+a*(39-a)/2+b-a;
		printf "amplitude=%.8f amplitude_oncc131=%.8f amplitude_curvecc131=%d gain_cc131=%.2f volume_curvecc131=7", 100*base, 100*depth, id, gain;
	}'
}
