#!/usr/bin/env bash
set -euo pipefail

: <<-'COMMENT'
Stick-snare rimshot tuning
--------------------------
Sourced by mk_kit_piece_groups.sh and mk_kits.sh. Run either from this
directory; there is no need to run this file directly.

The correction compares the quietest available sample for each affected
trigger with the quietest sn_head sample for the same snare and wire state.
It covers sn_rmh, sn_rms and sn_rim when that trigger falls back to rms.
Dedicated rim samples, ordinary heads and non-stick beaters are unchanged.
If triggers share a sample include, they use the same correction.

Set these environment variables before running the kit assembly script:
  SNARE_RIM_LEVELS_FILE       ../ns_kits7-all_samples-db.txt (default)
                              Use the same loudness file that generated the
                              kit pieces; for RMS, use
                              ../ns_kits7-all_samples-db.txt-RMS.
  SNARE_RIM_ALLOWANCE_DB      8 dB (default); the allowed rim/head difference
                              at the quiet end. Increase to leave rimshots
                              louder, or decrease to bring them closer to heads.
  SNARE_RIM_MAX_DB            12 dB (default); maximum attenuation. Set to 0
                              to disable the correction.
  SNARE_RIM_HOLD_VELOCITY     32 (default); keep the full attenuation from
                              velocity 1 through this velocity.
  SNARE_RIM_END_VELOCITY      96 (default); attenuation is zero from here
                              through 127. It fades linearly in dB between
                              HOLD and END; 1 <= HOLD < END <= 127.

Example (a gentler low-velocity correction):
  SNARE_RIM_ALLOWANCE_DB=10 SNARE_RIM_MAX_DB=8 ./mk_kit_piece_groups.sh

The correction is applied to generated copies of the affected kit-piece
includes. Re-run the kit assembly after tuning; do not edit those copies.
COMMENT

function snare_rim_settings () {
	snare_rim_levels_file=${SNARE_RIM_LEVELS_FILE:-../ns_kits7-all_samples-db.txt}
	snare_rim_allowance=${SNARE_RIM_ALLOWANCE_DB:-8}
	snare_rim_max=${SNARE_RIM_MAX_DB:-12}
	snare_rim_hold=${SNARE_RIM_HOLD_VELOCITY:-32}
	snare_rim_end=${SNARE_RIM_END_VELOCITY:-96}
	[[ $snare_rim_allowance =~ ^[0-9]+([.][0-9]+)?$ &&
		$snare_rim_max =~ ^[0-9]+([.][0-9]+)?$ &&
		$snare_rim_hold =~ ^[0-9]+$ && $snare_rim_end =~ ^[0-9]+$ ]] &&
		awk -v allowance="$snare_rim_allowance" -v max="$snare_rim_max" \
			-v hold="$snare_rim_hold" -v end="$snare_rim_end" \
			'BEGIN { exit !(allowance <= 144 && max <= 144 && hold >= 1 && hold < end && end <= 127) }' || {
		echo "Invalid snare rim settings: allowance/max must be 0..144 dB; velocities must satisfy 1 <= hold < end <= 127" >&2
		return 1
	}
}

function snare_rim_load_levels () {
	[[ -r $snare_rim_levels_file ]] || { echo "Cannot read snare rim levels: $snare_rim_levels_file" >&2; return 1; }
	[[ ${snare_rim_loaded_file:-} == "$snare_rim_levels_file" ]] && return 0
	snare_rim_levels=()
	local level path rest
	while read -r level path rest
	do
		[[ -n $path ]] || continue
		snare_rim_levels["$path"]=$level
	done < "$snare_rim_levels_file"
	snare_rim_loaded_file=$snare_rim_levels_file
}

function snare_rim_minimum () {
	local include=$1 line path level minimum="" count=0
	[[ -r $include ]] || { echo "Cannot read snare rim include: $include" >&2; return 1; }
	while IFS= read -r line
	do
		[[ $line =~ sample=\.\./samples/([^[:space:]]+) ]] || continue
		path=${BASH_REMATCH[1]}
		[[ -v snare_rim_levels[$path] ]] || { echo "No snare rim level for $path in $snare_rim_levels_file" >&2; return 1; }
		level=${snare_rim_levels[$path]}
		[[ $level =~ ^-?[0-9]+([.][0-9]+)?$ ]] || { echo "Invalid snare rim level for $path: $level" >&2; return 1; }
		if [[ -z $minimum ]] || awk -v a="$level" -v b="$minimum" 'BEGIN { exit !(a < b) }'; then minimum=$level; fi
		(( count += 1 ))
	done < "$include"
	(( count > 0 )) || { echo "No samples in snare rim include: $include" >&2; return 1; }
	printf '%s\n' "$minimum"
}

function snare_rim_publish () {
	local temp=$1 target=$2 source=$3
	# mktemp is private; generated includes must remain readable by the sampler.
	chmod --reference="$source" "$temp" && chmod a+r "$temp" && mv -f "$temp" "$target"
}

function snare_rim_correct_include () {
	local source=$1 db=$2 target=${1%.sfzh}__snare_rim_${2}.sfzh
	local temp
	[[ -r $source ]] || { echo "Cannot read snare rim include: $source" >&2; return 1; }
	temp=$(mktemp "${target}.XXXXXX")
	awk -v db="$db" -v hold="$snare_rim_hold" -v end="$snare_rim_end" '
	function base(v,    a,b) {
		if (v in points) return points[v];
		if (v <= first) return points[first];
		if (v >= last) return points[last];
		for (a = v - 1; a >= first; a--) if (a in points) break;
		for (b = v + 1; b <= last; b++) if (b in points) break;
		return points[a] + (points[b] - points[a]) * (v - a) / (b - a);
	}
	function factor(v) {
		if (v <= hold) return 10 ^ (-db / 20);
		if (v >= end) return 1;
		return 10 ^ (-db * (end - v) / ((end - hold) * 20));
	}
	/^[[:space:]]*<region>/ {
		for (v = 0; v <= 127; v++) delete points[v];
		first = 128; last = -1; lo = -1; hi = -1; emitted = 0;
		for (i = 1; i <= NF; i++) {
			if ($i ~ /^lovel=/) { split($i, a, "="); lo = a[2] }
			if ($i ~ /^hivel=/) { split($i, a, "="); hi = a[2] }
			if ($i ~ /^amp_velcurve_/) {
				split($i, a, "[_=]"); v = a[3]; points[v] = a[4];
				if (v < first) first = v;
				if (v > last) last = v;
			}
		}
		if (lo < 0 || hi < lo || first > last) { print "Missing velocity curve in " FILENAME > "/dev/stderr"; exit 1 }
		for (v = lo; v <= hi; v++) if (v == hold || v == end || (v > hold && v < end && v % 16 == 0)) {
			if (!(v in points)) points[v] = base(v);
			if (v < first) first = v;
			if (v > last) last = v;
		}
		for (i = 1; i <= NF; i++) {
			if ($i ~ /^amp_velcurve_/) {
				if (emitted) continue;
				for (v = 0; v <= 127; v++) if (v in points) printf "%samp_velcurve_%d=%.8f", (i > 1 || v > 0 ? " " : ""), v, points[v] * factor(v);
				emitted = 1;
			} else printf "%s%s", (i > 1 ? " " : ""), $i;
		}
		printf "\n"; next;
	}
	{ print }
	' "$source" > "$temp" || { rm -f "$temp"; return 1; }
	snare_rim_publish "$temp" "$target" "$source" || { rm -f "$temp"; return 1; }
	printf '%s\n' "$target"
}

function snare_overrides () {
	local trigger_file=$1; shift || { echo "snare_overrides: Missing trigger file" >&2; return 1; }
	local -n snare_key_ref=$1; shift || { echo "snare_overrides: Missing key reference" >&2; return 1; }
	local beater=$1; shift || { echo "snare_overrides: Missing beater" >&2; return 1; }
	if [[ $beater != stx ]]; then override_defines "$trigger_file" snare_key_ref; return; fi

	local my_key=$snare_key_ref nested="" nested_line="" line trigger="" art="" include=""
	local head="" minimum="" db="" correction=0 found=0
	local -A trigger_includes=() trigger_art=() corrections=() include_correction=()
	local -a parts=()
	common_override "$trigger_file" my_key
	snare_key_ref=$my_key
	while IFS= read -r line
	do
		if [[ $line =~ ^#include[[:space:]]+\"([^\"]+)\" ]]; then
			[[ -z $nested ]] || { echo "Multiple snare trigger includes in $trigger_file" >&2; return 1; }
			nested=${BASH_REMATCH[1]}; nested_line=$line
		fi
	done < "$trigger_file"
	[[ -n $nested && -r $nested ]] || { echo "Cannot read snare trigger include: $nested" >&2; return 1; }
	snare_rim_settings
	snare_rim_load_levels
	while IFS= read -r line
	do
		if [[ $line =~ group_label=sn_(head|rim|rmh|rms)_([[:alnum:]_]+) ]]; then
			trigger=${BASH_REMATCH[1]}; art=${BASH_REMATCH[2]}
			if [[ $trigger != head && ( $trigger != rim || $art == rms ) ]]; then
				[[ -z ${trigger_art[$trigger]:-} || ${trigger_art[$trigger]} == "$art" ]] || { echo "Conflicting snare articulations for $trigger in $nested" >&2; return 1; }
				trigger_art[$trigger]=$art
			fi
		elif [[ $line =~ ^#include[[:space:]]+\"([^\"]+)\" && -n $trigger ]]; then
			include=${BASH_REMATCH[1]}
			if [[ $trigger == head ]]; then
				minimum=$(snare_rim_minimum "$include") || return 1
				if [[ -z $head ]] || awk -v a="$minimum" -v b="$head" 'BEGIN { exit !(a < b) }'; then head=$minimum; fi
			elif [[ -v trigger_art[$trigger] ]]; then
				trigger_includes[$trigger]+="$include "
			fi
			trigger=""
		elif [[ $line =~ ^\<group\> ]]; then
			trigger=""
		fi
	done < "$nested"
	[[ -n $head ]] || { echo "No snare head samples in $nested" >&2; return 1; }
	for trigger in rim rmh rms
	do
		[[ -v trigger_includes[$trigger] ]] || continue
		minimum=""
		read -ra parts <<<"${trigger_includes[$trigger]}"
		for include in "${parts[@]}"
		do
			db=$(snare_rim_minimum "$include") || return 1
			if [[ -z $minimum ]] || awk -v a="$db" -v b="$minimum" 'BEGIN { exit !(a < b) }'; then minimum=$db; fi
		done
		correction=$(awk -v head="$head" -v rim="$minimum" -v allowance="$snare_rim_allowance" -v max="$snare_rim_max" \
			'BEGIN { d = rim - head - allowance; if (d < 0) d = 0; if (d > max) d = max; printf "%.2f", d }')
		[[ $correction != 0.00 ]] || continue
		corrections[$trigger]=$correction
		found=1
	done
	if (( ! found )); then printf '%s\n' "$nested_line"; return 0; fi
	# Shared includes must not jump when different TD-27 triggers select them.
	for trigger in rim rmh rms
	do
		[[ -v corrections[$trigger] ]] || continue
		read -ra parts <<<"${trigger_includes[$trigger]}"
		for include in "${parts[@]}"
		do
			if [[ ! -v include_correction[$include] ]] || awk -v a="${corrections[$trigger]}" -v b="${include_correction[$include]}" 'BEGIN { exit !(a > b) }'
			then include_correction[$include]=${corrections[$trigger]}; fi
		done
	done
	for include in "${!include_correction[@]}"
	do
		snare_rim_correct_include "$include" "${include_correction[$include]}" > /dev/null || return 1
	done
	local corrected=${nested%.sfzh}__snare_rim.sfzh temp
	temp=$(mktemp "${corrected}.XXXXXX")
	{
		trigger=""
		while IFS= read -r line
		do
			if [[ $line =~ group_label=sn_(head|rim|rmh|rms)_([[:alnum:]_]+) ]]; then trigger=${BASH_REMATCH[1]}
			elif [[ $line =~ ^#include[[:space:]]+\"([^\"]+)\" && -n $trigger ]]; then
				include=${BASH_REMATCH[1]}
				if [[ -v corrections[$trigger] && -v include_correction[$include] ]]; then
					line="#include \"${include%.sfzh}__snare_rim_${include_correction[$include]}.sfzh\""
				fi
				trigger=""
			elif [[ $line =~ ^\<group\> ]]; then trigger=""; fi
			printf '%s\n' "$line"
		done < "$nested"
	} > "$temp" || { rm -f "$temp"; return 1; }
	snare_rim_publish "$temp" "$corrected" "$nested" || { rm -f "$temp"; return 1; }
	printf '#include "%s"\n' "$corrected"
}

declare -A snare_rim_levels=()
