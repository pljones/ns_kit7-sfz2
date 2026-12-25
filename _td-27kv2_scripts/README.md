# Creating ns_kit7 mappings
Before you start, read this:

| **THE MIDI MAPPING IS WHAT WILL SURPRISE YOU** |
|-|

```mermaid
---
title: Creating ns_kit7 mappings
---
flowchart

  samples[(_samples/\*\*
  directory containing all the samples)]
  --> |"<code>sox $f -n stats 2>&1 | grep '^Pk lev' | (reformat)</code>"| all_samples-db([ns_kits7-all_samples-db.txt])
  --> |"<code>./_td-27kv2_scripts/to_ranges.sh | (filter)</code>"| all_samples-db_ranges([ns_kits7-all_samples-db_ranges.txt])
  --> |"<code>./to_velocity.sh</code>"| kit_pieces[(kit_pieces/\*\*
  <code>&lt;region&gt;</code> mappings for samples)]
  kit_pieces --> |"<code>./mk_cymbals.sh</code>"| cymbals[(triggers/cymbals/\*\*, triggers/\*/cymbals/\*\*)]
  kit_pieces --> |"<code>./mk_hihats.sh</code>"| hihats[(triggers/hihats/\*\*, triggers/\*/hihats/\*\*)]
  kit_pieces --> |"<code>./mk_kicks.sh</code>"| kicks[(triggers/kicks/\*\*, triggers/\*/kicks/\*\*)]
  kit_pieces --> |"<code>./mk_percussion.sh</code>"| percussion[(triggers/percussion/\*\*, triggers/\*/percussion/\*\*)]
  kit_pieces --> |"<code>./mk_snares.sh</code>"| snares[(triggers/snares/\*\*, triggers/\*/snares/\*\*)]
  kit_pieces --> |"<code>./mk_toms.sh</code>"| toms[(triggers/toms/\*\*, triggers/\*/toms/\*\*)]
  cymbals & hihats & kicks & percussion & snares & toms
  --> all_triggers@{ shape: f-circ, label: "Summary" }
  all_triggers --> |"<code>./mk_kits.sh</code>"| kits[(_kits/\*
  Common kit definitions and trigger includes)]
  all_triggers --> |"<code>./mk_kit_piece_groups.sh</code>"| kit_piece_groups[(_kit_piece_groups/\* Shared kit piece groups used to make kits)]
```
First, we need the "true peak" (more accurately: highest sampled value) levels of each sample
(not RMS or whatever I got from VelLeveler originally).
(Or use the RMS... I'm still not sure which I prefer...
Try each - run the script and dump the kit piece groups in place, no need to swap anything else.)

Assuming the current working directory contains this `README.md`,
in `..`, link `_samples` to wherever the samples live.

Get `sox` installed and run the following in `..`:
```bash
find _samples/ -type f -name \*.wav | sort | while read f
do
    echo $f $(sox $f -n stats 2>&1 | grep '^Pk lev')
done | while read f x x x pk y
do
    echo $pk ${f#_samples/}
done > ns_kits7-all_samples-db.txt
```

If you want to run with RMS levels:
```bash
find _samples/ -type f -name \*.wav | sort | while read f
do
    echo $f $(sox $f -n stats 2>&1 | grep '^RMS lev dB')
done | while read f x x x pk y
do
    echo $pk ${f#_samples/}
done > ns_kits7-all_samples-db.txt-RMS
```
and then use `ns_kits7-all_samples-db.txt-RMS` to create `ns_kits7-all_samples-db_ranges.txt-RMS`
and use those two files in place of the peak files everywhere below.

Next, the `to_ranges.sh` script needs running against these raw values.  Run the folowing in `..`:
```bash
{
    grep '_[0-9][0-9][0-9]\.wav$' ns_kits7-all_samples-db.txt | grep -v _misc/    | ./_td-27kv2_scripts/to_ranges.sh;
    for x in a b c;
    do
        grep '_'$x'[0-9][0-9][0-9]\.wav$' ns_kits7-all_samples-db.txt | grep -v _misc/ | ./_td-27kv2_scripts/to_ranges.sh | sed -e 's!^[^;]*;[^;]*; !&'$x'_!';
    done;
    for x in p r x;
    do
        grep '_[0-9][0-9][0-9]'$x'\.wav$' ns_kits7-all_samples-db.txt | grep -v _misc/    | ./_td-27kv2_scripts/to_ranges.sh | sed -e 's!^[^;]*;[^;]*; !&'$x'_!';
    done;
} > ns_kits7-all_samples-db_ranges.txt
```

Then run `to_velocity.sh` (here) to create `kit_pieces/` from scratch:
```bash
./to_velocity.sh ../ns_kits7-all_samples-db_ranges.txt ../ns_kits7-all_samples-db.txt
```

The velocity scale is shared by each instrument and beater across articulations,
hands, tunings and states, including hi-hat openness and snare wires on or off.
For drums, tunings of the same size share the scale; different cymbal and
percussion types remain separate. Each articulation retains its own samples
and round robins. Layer boundaries use the shared loudness range, while the
quietest and loudest available layers extend to velocities 1 and 127.
The default scale reaches louder samples earlier: the midpoint of the recorded
dB range falls at velocity 64 for a linear scale, but at about 33 for the
default squared scale. The whole range of supported samples is still used;
samples are not discarded or individually normalised.

Ordinary tom hands are pooled before velocity clustering only when their
quietest samples differ by at least 12 dB and that difference is at least
half their combined recorded range. This is checked from the range file;
it does not read WAVs or affect other articulations. Both hand triggers
receive identical velocity layers and round robins, including samples from
both hands. The 14-inch Metal tom (`noreso`, sticks, wires off) qualifies.

The kit-wide velocity boost is the same for every piece: it is +6 dB at
velocity 1, +3 dB at 64 and 0 dB at 127. It fades linearly in dB, rather
than boosting each piece relative to its own loudest sample. This preserves
the relative mix of kick, snare, toms, hi-hat, cymbals and percussion at the
same velocity; a quieter instrument is not boosted more simply because it is
quieter. The boost uses a shared global velocity curve, referenced from every region;
it is not an extra 6 dB at full velocity. The assembled
kit uses Aria's `master_volume` for its existing mixer levels, independently
of that region volume. The first layer also starts at about -3 dB relative to
its local top, and subsequent layers are softened relative to the previous
cluster, with a minimum local gain of 0.5 (about -6 dB). The gain eases into
and out of each layer. Round robins retain their recorded variation; no
articulation is independently normalised.

To tune the response, set these environment variables when running the script
(defaults shown):

| Variable | Default | Meaning |
| --- | --- | --- |
| `VELOCITY_CURVE_POWER` | `2` | `0 < power <= 4`; `1` restores linear layer placement; below `1` delays louder samples. |
| `VELOCITY_GAIN_DB` | `6` | `0..6`; kit-wide boost at velocity 1, fading to zero at 127; `0` disables it. |
| `VELOCITY_LAYER_SOFTNESS` | `0.5` | `0..1`; `0` restores the original local layer gain and linear interpolation; `1` gives flat local gain within each layer. |

Run the focused generator and kit assembly checks from the repository root:
```bash
bash _td-27kv2_scripts/tests/test_to_velocity.sh
bash _td-27kv2_scripts/tests/test_tom_pooling.sh
bash _td-27kv2_scripts/tests/test_kit_piece_groups.sh
bash _td-27kv2_scripts/tests/test_snare_overrides.sh
bash _td-27kv2_scripts/tests/test_velocity_curves.sh
bash _td-27kv2_scripts/tests/test_hihat_splash.sh
```

The optional hi-hat playback checks are separate:
```bash
bash _td-27kv2_scripts/tests/test_hihat_splash_render.sh
RUN_HIHAT_REAPER_TEST=1 bash _td-27kv2_scripts/tests/test_hihat_splash_reaper.sh
```
The render check discovers the installed Sforzando bank from `_samples` or accepts
`HIHAT_SFZ_BANK`, compares available generated pedal/splash includes with that bank,
and renders the installed `hh13` stick mapping in `sfizz_render` (with Python 3).
It checks pedal and splash output and that the splash tail survives note-off; it
does not verify Sforzando itself. The REAPER probe verifies the 44-to-42 and
97-to-43 MIDI mapping, not sample playback; it needs REAPER, `xvfb-run`,
`xdotool` and Python 3. Set `REAPER_BIN` if REAPER is not in its usual location.

The kit assembly also corrects stick-snare rimshots that have no quiet
samples. It compares the quietest available sample for `sn_rim` (only when
it falls back to `rms`), `sn_rmh` and `sn_rms` with the quietest `sn_head`
sample for the same snare and wire state. The default allows an 8 dB
difference, attenuates any excess up to 12 dB, holds it through velocity 32,
and fades it to zero by velocity 96. The ordinary head and dedicated `rim`
articulations are unchanged. Shared sample includes use the same correction
across triggers, so Rock wires on does not jump between `sn_rmh` and `sn_rms`.
The TD-27 position thresholds are unchanged. The correction is applied to
copies of the affected kit-piece includes, leaving the generic velocity
generator and other beaters untouched.

Use `SNARE_RIM_LEVELS_FILE` to select the same loudness file used to generate
the kit pieces; it defaults to `../ns_kits7-all_samples-db.txt` from the
script directory. For RMS, use `../ns_kits7-all_samples-db.txt-RMS`. The
optional `SNARE_RIM_ALLOWANCE_DB`, `SNARE_RIM_MAX_DB`,
`SNARE_RIM_HOLD_VELOCITY` and `SNARE_RIM_END_VELOCITY` variables override the
defaults above. Re-run `mk_kit_piece_groups.sh` (or `mk_kits.sh`) after changing
these settings; the generated includes are written in place.
The global velocity curve library is emitted once per assembled instrument.
It uses 239 explicit Aria curve IDs (including 48 rimshot correction curves),
below Aria's 256-ID limit. Rimshot corrections are rounded to 0.5 dB;
the maximum supported correction is 24 dB.
The assembly scripts emit the `<global>` header after the shared curve
definitions; it sets `amp_veltrack=0`.

For each of the kit pieces, the triggers need to be created.
These define what can be used in a kit.
Each script has a standard output - i.e. a fixed set of trigger notes - from `1` to `n`,
depending on the maximum number of articulations.
The results are in `triggers/`.
```bash
for t in cymbals hihats kicks percussion snares toms
do
  ./mk_${t}.sh
done
```
The "kit" files I produced follow the "original" ns_kit7 drum kits.
Each "kit" file, therefore, pulls in a set of cymbals and toms, a hihat, kick, snare and percussion for each beater and tuning from the original layouts.

However, like the triggers,
each of the kits starts from note 1 and runs through, renumbering the triggers
-- and, because the triggers are consistent, each kit is consistent (i.e. trigger define `$tambourine_thm`, for example, is present in each kit and has the same MIDI Note number).
```bash
./mk_kits.sh
```
If you compare `rock_stx_snare_on.sfz` with my original mapping (that directly followed)
Douglas's, including the articulations, you will see that each articulation now gets
its own MIDI Note number instead of using MIDI CC values.

Whilst this means it's easier to trigger the articulations,
it does mean you will need to do some remapping --
either to set up your controller to follow my weird mapping scheme
or to put a MIDI Mapper in between.

Under `jsfx`, you will find `TD-27-to-ns_kit7.jsfx`, which maps the default TD-27
triggers to this layout.
The mapper recognises note 97 as the hi-hat splash trigger, matching the TD-27's
undocumented splash note. `TD-27_hihat_splash.jsfx` defaults to emitting 97;
place it before the mapper and keep its splash note at 97.
The chick note still passes through separately; pedal and splash mute each other,
but a splash must not mute itself. If you already generated the hi-hat triggers
with the self-muting behaviour, rerun `./mk_hihats.sh` from this directory.

You don't need to use `./mk_kits.sh`.
The way I have done it is quite memory intensive as duplicate copies of samples are used.

Also provided is `./mk_kit_piece_groups.sh`.
This creates each _set_ (or "group") of samples that is needed to assemble a kit
(trigger keys numbered the same way as `./mk_kits.sh`).
This way you can load all the samples just once (more or less),
then set up a full kit using host routing logic.

Of course, there are many other ways to do it.
You could load all the triggers and
use `<master>` and `loccNN/hiccNN` to select kits, for example.
Or split into each beater and do the same.
You could even reconstruct the original way
the articulations are handled and triggers are numbered.
Whatever you do,
it is a good idea to renumber into a complete set all of the triggers,
rather than having each `1` to `n` at kit piece level.
Otherwise it makes mapping from an incoming trigger signal
to a kit piece articulation much more difficult.
