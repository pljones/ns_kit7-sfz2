#!/usr/bin/env bash
set -euo pipefail

# Require bash >= 4.3 for associative arrays and mapfile
if (( BASH_VERSINFO[0] < 4 || (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 3) )); then
  echo "This script requires bash >= 4.3" >&2
  exit 1
fi

. "$(dirname "${BASH_SOURCE[0]}")/velocity_curves.sh"

# Supply two parameters:
# - ranges:  ns_kits7-all_samples-db_ranges.txt - the output of the to_ranges.sh script
#            Format: dB_hi dB_lo base_path hi_num lo_num
# - samples: ns_kits7-all_samples-db.txt        - the output of VelLeveler or similar
#            Format: dB_sample sample_path

[[ $# -eq 2 ]] || { echo "Usage: $0 ranges samples" >&2; exit 1; }
ranges=$1
samples=$2
[[ -r "$ranges" && -r "$samples" ]] || {
	echo "Cannot read ranges or samples file" >&2
	exit 1
}

velocity_power=${VELOCITY_CURVE_POWER:-2}
gain_db=${VELOCITY_GAIN_DB:-6}
layer_softness=${VELOCITY_LAYER_SOFTNESS:-0.5}
if [[ ! $velocity_power =~ ^[0-9]+([.][0-9]+)?$ || ! $gain_db =~ ^[0-9]+([.][0-9]+)?$ ||
	! $layer_softness =~ ^[0-9]+([.][0-9]+)?$ ]] ||
	! awk -v power="$velocity_power" -v gain="$gain_db" -v softness="$layer_softness" \
		'BEGIN { exit !(power > 0 && power <= 4 && gain >= 0 && gain <= 6 && softness >= 0 && softness <= 1) }'
then
	echo "Invalid velocity settings: VELOCITY_CURVE_POWER must be > 0 and <= 4; VELOCITY_GAIN_DB must be 0..6; VELOCITY_LAYER_SOFTNESS must be 0..1" >&2
	exit 1
fi

# Each instrument and beater shares a dB-to-velocity scale across its
# articulations, hands, tunings and states. Samples remain in their own output
# groups; the shared scale determines where each group changes layers.
# Reads "dB_sample sample_path" lines in ascending dB order on stdin.
# Writes "dB_sample sample_path vel hi_vel amp_veltrack lo_vel seq_position seq_length volume curve" lines.
# 1. Samples closer than GAP dB to their neighbour form a cluster ("more or less the same loudness").
#    If that gives too many clusters, the gap is widened until at most MAXC clusters remain.
# 2. Cluster means are placed on the shared dB scale, raised to velocity_power to reach louder samples earlier.
#    Boundaries lie halfway between neighbouring means, with the end bands extending to 1 and 127.
# 3. Every sample in a cluster shares the band and is a round robin member.
# 4. All regions receive the same kit-wide velocity boost, fading from gain_db at velocity 1 to 0 at 127.
#    The band bottom is relative to the previous cluster; layer_softness reduces that gain change
#    and smooths the curve towards the band edges. The band top has full local gain.
function cluster_velocity() {
	local dB_lo=$1 dB_hi=$2

	awk -v dB_lo="$dB_lo" -v dB_hi="$dB_hi" -v power="$velocity_power" -v gain_db="$gain_db" \
		-v softness="$layer_softness" -v GAP=1.5 -v MAXC=24 '
	function point(v, amp,    t, eased, boost) {
		t = (bhi[c] > blo[c]) ? (v - blo[c]) / (bhi[c] - blo[c]) : 1;
		eased = t + softness * (3 * t * t - 2 * t * t * t - t);
		boost = 10 ^ (-gain_db * (v - 1) / (126 * 20));
		return sprintf(" amp_velcurve_%d=%.6f", v, (amp + (1 - amp) * eased) * boost);
	}
	function quarter(fraction) {
		return int(blo[c] + fraction * (bhi[c] - blo[c]) + 0.5);
	}
	{ db[NR] = $1; path[NR] = $2 }
	END {
		n = NR; if (n == 0) exit;
		gap = GAP;
		for (;;) {
			k = 1; start[1] = 1;
			for (i = 2; i <= n; i++) if (db[i] - db[i-1] > gap) { k++; start[k] = i }
			if (k <= MAXC) break;
			gap *= 1.25;
		}
		for (c = 1; c <= k; c++) {
			e = (c < k) ? start[c+1] - 1 : n;
			cnt[c] = e - start[c] + 1; sum = 0;
			for (i = start[c]; i <= e; i++) sum += db[i];
			mean[c] = sum / cnt[c];
			pos[c] = (dB_hi > dB_lo) ? 1 + 126 * ((mean[c] - dB_lo) / (dB_hi - dB_lo)) ^ power : 64;
		}
		prev = 0;
		for (c = 1; c <= k; c++) {
			cum = (c == k) ? 127 : int((pos[c] + pos[c+1]) / 2);
			if (cum < prev + 1) cum = prev + 1;
			if (cum > 127 - (k - c)) cum = 127 - (k - c);
			bhi[c] = cum; blo[c] = prev + 1; prev = cum;
		}
		for (c = 1; c <= k; c++) {
			e = (c < k) ? start[c+1] - 1 : n;
			amp = (c > 1) ? 10 ^ ((mean[c-1] - mean[c]) * (1 - softness) / 20) : 0.5 ^ (1 - softness);
			if (amp < softness) amp = softness;
			curve = ""; for (v in knots) delete knots[v];
			knots[blo[c]] = 1; knots[bhi[c]] = 1;
			if (gain_db > 0) {
				for (v = 1; v <= 127; v += 16) if (v > blo[c] && v < bhi[c]) knots[v] = 1;
				if (64 > blo[c] && 64 < bhi[c]) knots[64] = 1;
			}
			if (bhi[c] - blo[c] >= 4 && softness > 0) {
				knots[quarter(0.25)] = 1; knots[quarter(0.5)] = 1; knots[quarter(0.75)] = 1;
			}
			for (v = blo[c]; v <= bhi[c]; v++) if (v in knots) {
				if (curve == "") {
					curve = substr(point(v, amp), 2);
				} else {
					curve = curve point(v, amp);
				}
			}
			for (i = start[c]; i <= e; i++)
				printf("%s %s %d %d %.6f %d %d %d %.2f %s\n", db[i], path[i], bhi[c], bhi[c], amp, blo[c], i - start[c] + 1, cnt[c], gain_db, curve);
		}
	}'
}

function tom_pool_key () {
	local base=$1
	[[ $base =~ ^toms/[^/]+/[^/]+/snare_(off|on)/ord/.*[lr]_ord$ ]] || return 1
	printf '%s\n' "${base%[lr]_ord}_ord"
}

declare -A pooled_toms=() pool_outputs=()
while IFS= read -r pool_key
do
	pooled_toms["$pool_key"]=1
done < <(awk '
	{
		gsub(/;/, "", $3);
		n = split($3, path, "/");
		if (n != 6 || path[1] != "toms" || path[4] !~ /^snare_(off|on)$/ || path[5] != "ord") next;
		hand = substr(path[6], length(path[6]) - 4, 1);
		if (hand != "l" && hand != "r") next;
		if (path[6] !~ /[lr]_ord$/) next;
		key = $3; sub(/[lr]_ord$/, "_ord", key);
		hi = $1 + 0; lo = $2 + 0;
		low[key,hand] = lo; high[key,hand] = hi; seen[key] = 1;
	}
	END {
		for (key in seen) {
			if (!((key,"l") in low) || !((key,"r") in low)) continue;
			lo = low[key,"l"] < low[key,"r"] ? low[key,"l"] : low[key,"r"];
			hi = high[key,"l"] > high[key,"r"] ? high[key,"l"] : high[key,"r"];
			gap = low[key,"l"] - low[key,"r"]; if (gap < 0) gap = -gap;
			if (gap >= 12 && hi > lo && gap >= (hi - lo) / 2) print key;
		}
	}' "$ranges")

work_file=$(mktemp)
trap 'rm -f -- "$work_file"' EXIT

rm -rf kit_pieces
mkdir -p kit_pieces

while read dB_hi dB_lo base_path hi_num lo_num
do
	dB_hi=${dB_hi//;}
	dB_lo=${dB_lo//;}
	base_path=${base_path//;}
	hi_num=${hi_num%.wav}
	lo_num=${lo_num%.wav}

	mishit=""
	ns_rr=""
	group_sfx=""
	if [[ $base_path =~ ^x_ ]]
	then
		mishit="x"
		filter=".*_[0-9][0-9][0-9]x\.wav"
		split=( $(IFS="/"; split=(${base_path#x_}); echo "${split[@]}") )
		group_sfx="_x"
	elif [[ $base_path =~ ^([abcrp])_ ]]
	then
		if [[ "${BASH_REMATCH[1]}" == "r" ]]
		then
			ns_rr="rls"
			filter=".*_[0-9][0-9][0-9]r\.wav"
		elif [[ "${BASH_REMATCH[1]}" == "p" ]]
		then
			ns_rr="rpt"
			filter=".*_[0-9][0-9][0-9]p\.wav"
		else
			ns_rr="${BASH_REMATCH[1]}"
			filter="_.*${BASH_REMATCH[1]}[0-9][0-9][0-9]\.wav"
		fi
		split=( $(IFS="/"; split=(${base_path#${BASH_REMATCH[1]}_}); echo "${split[@]}") )
		group_sfx="_$ns_rr"
	else
		filter="_.*[0-9][0-9][0-9]\.wav"
		split=( $(IFS="/"; split=($base_path); echo "${split[@]}") )
	fi

	[[ "$mishit" != "" && "$ns_rr" != "" ]] && {
		echo "Both mishit {$mishit} and ns_rr {$ns_rr} set; this should never happen!" >&2
		exit 1
	} || true

	[[ ${split[0]} == _nsmr ]] && {
		case "${split[1]:0:2}" in
			cy) instrument=cymbals; split=( "${split[@]:1}" ) ;;
			sn) instrument=snares; split=( "${split[@]:1}" ) ;;
			pr) echo "pre-roll: $base_path" >&2; continue;;
			hh) echo "hi-hat 't'? $base_path" >&2; continue;;
			*)
				echo "Unsupported _nsmr: $base_path; this should never happen!" >&2
				;;
		esac
	} || {
		instrument="${split[0]}"; split=( "${split[@]:1}" )
	}
	[[ "${split[0]}" =~ ^([a-z][a-z][0-9]*)(.*)$ ]] || true
	size="${BASH_REMATCH[1]}"    ;# Will contain something
	tuning="${BASH_REMATCH[2]}"  ;# May be empty
	split=( "${split[@]:1}" )
	[[ "$instrument" == "kicks" ]] && beater="" || { beater="${split[0]}"; split=( "${split[@]:1}" ); }
	curve_beater="$beater"
	openness=""
	snare=""
	left_right=""
		
	case "$instrument" in
		cymbals)
			size="${tuning}_${size}"
			tuning=""
		;;
		hihats)
			openness="a"
			[[ ${split[0]} =~ ^[a-z]$ ]] && { openness="${split[0]}"; split=( "${split[@]:1}" ); } || true
			[[ "$base_path" =~ ^hihats/hh14/stx/e/ord/hh14_stxr_ebel ]] && { split=( bel "${split[@]:1}" ); } || true
		;;
		kicks)
			snare="${split[0]}"; split=( "${split[@]:1}" )
			[[ "$ns_rr" == "" ]] || ns_rr="_$ns_rr"
		;;
		percussion)
			[[ "$tuning" == "cowbell" && $beater =~ ^mlt|stx$ ]] && { beater="${beater}_${split[0]}"; split=( "${split[@]:1}" ); } || true
			size="${tuning}_${size}"
			tuning=""
		;;
		snares)
			[[ "$tuning" == "bop" && "$beater" == "stx" ]] && { tuning="${tuning}_${split[0]}"; split=( "${split[@]:1}" ); } || true
			snare="${split[0]}"; split=( "${split[@]:1}" )
		;;
		toms)
			snare="${split[0]}"; split=( "${split[@]:1}" )
		;;
		*)
			echo "Unsupported instrument {$instrument}; this should never happen!" >&2
			exit 1
		;;
	esac
	articulation="${split[0]}"; split=( "${split[@]:1}" )
	[[ "${split[0]}" =~ _${beater}([lr]) ]] && left_right=${BASH_REMATCH[1]} || true
	[[ ${#split[@]} -eq 1 ]] || {
		echo "Unprocessed path data: ${split[@]} -- base_path {$base_path}" >&2
		exit 1
	}

	if [[ "$instrument" == "hihats" ]]
	then
		[[ "$size" == "hh14" && "$articulation" == "bel" ]] && left_right="" || true
		[[ "$articulation" =~ ped|spl ]] && beater="" || true
	fi

	f="$instrument/$size"
	f="$f$([[ "$tuning" != "" ]] && echo "_$tuning" || true)"
	f="$f$([[ "$beater" != "" ]] && echo "_$beater" || true)"
	f="$f$([[ "$snare" != "" ]] && echo "_$snare" || true)"
	f="$f$([[ "$articulation" != "" ]] && echo "_$articulation" || true)"
	f="$f$([[ "$ns_rr" != "" ]] && echo "$ns_rr" || true)"
	f="$f$([[ "$left_right" != "" ]] && { echo "_$left_right$mishit"; } || { [[ "$mishit" != "" ]] && echo "_$mishit" || true; })"
	f="$f$([[ "$openness" != "" ]] && echo "_$openness" || true)"
	[[ -f "../${f}.sfz" ]] || {
		echo "base_path {$base_path}; mishit {$mishit}; ns_rr {$ns_rr}; group_sfx {$group_sfx}; filter {$filter}; split {${split[@]}}; f {$f}" >&2
		echo "unexpected filename {../${f}.sfz}" >&2
		exit 1
	}

	if [[ $instrument == toms && $articulation == ord && -z $mishit && -n $left_right ]] &&
		pool_key=$(tom_pool_key "$base_path") && [[ -v pooled_toms[$pool_key] ]]
	then
		if [[ $left_right == l ]]
		then
			pool_outputs["$f"]="${f%_l}_r"
		else
			pool_outputs["${f%_r}_l"]="$f"
			f="${f%_r}_l"
		fi
	fi

	mkdir -p "kit_pieces/$instrument"
	curve_group="$instrument/$size/$curve_beater"
	matched=0
	while read dB_sample sample_path
	do
		printf '%s %s %s %s\n' "$curve_group" "$f" "$dB_sample" "$sample_path"
		(( matched += 1 ))
	done < <(grep "${base_path#[abcprx]_}$filter" "$samples" | sort -k1,1n) >> "$work_file"
	(( matched > 0 )) || {
		echo "No samples found for {$base_path}" >&2
		exit 1
	}
echo >&2 "base_path {$base_path}; f {$f}"
done < "$ranges"

[[ -s "$work_file" ]] || {
	echo "No supported samples found in ranges file" >&2
	exit 1
}

declare -A curve_lo curve_hi
while read -r curve_group dB_lo dB_hi
do
	curve_lo["$curve_group"]=$dB_lo
	curve_hi["$curve_group"]=$dB_hi
done < <(awk '{
	if (!($1 in lo) || $3 < lo[$1]) lo[$1] = $3
	if (!($1 in hi) || $3 > hi[$1]) hi[$1] = $3
} END { for (g in lo) print g, lo[g], hi[g] }' "$work_file")

function write_group() {
	local curve_group=$1 f=$2
	local dB_sample sample_path vel hi_vel amp_veltrack lo_vel seq_position seq_length volume curve line
	local -a group_seq=()
	mapfile -t group_seq < <(printf '%s\n' "${group[@]}" | cluster_velocity "${curve_lo[$curve_group]}" "${curve_hi[$curve_group]}")
	[[ ${#group_seq[@]} -eq ${#group[@]} ]] || {
		echo "Clustering dropped samples for {$f}" >&2
		exit 1
	}
	for line in "${group_seq[@]}"
	do
		read -r dB_sample sample_path vel hi_vel amp_veltrack lo_vel seq_position seq_length volume curve <<<"$line"
		curve=$(velocity_curve_opcodes "$lo_vel" "$hi_vel" "$amp_veltrack" "$gain_db")
		echo "<region> lovel=$lo_vel hivel=$hi_vel $curve seq_position=$seq_position seq_length=$seq_length sample=../samples/$sample_path"
	done > "kit_pieces/${f}.sfzh"
}

declare -a group=()
previous_group="" previous_file=""
while read -r curve_group f dB_sample sample_path
do
	if [[ -n "$previous_file" && ( "$f" != "$previous_file" || "$curve_group" != "$previous_group" ) ]]
	then
		write_group "$previous_group" "$previous_file"
		group=()
	fi
	group+=("$dB_sample $sample_path")
	previous_group="$curve_group"
	previous_file="$f"
done < <(LC_ALL=C sort -k1,1 -k2,2 -k3,3n "$work_file")
[[ -z "$previous_file" ]] || write_group "$previous_group" "$previous_file"

for f in "${!pool_outputs[@]}"
do
	[[ -f "kit_pieces/${f}.sfzh" ]] || { echo "Missing pooled tom mapping: $f" >&2; exit 1; }
	cp "kit_pieces/${f}.sfzh" "kit_pieces/${pool_outputs[$f]}.sfzh"
done
