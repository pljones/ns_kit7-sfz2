# TD-27 hi-hat splash: diagnosis and correction

**Date:** 20 December 2026

**Repository:** `pljones/ns_kit7-sfz2`

**Environment:** GitHub Copilot SDK in VS Code, Linux

**Scope:** Diagnose why the ns_kit7 splash was cut off; correct the source and preserve the lessons for future work.

## Summary

The user reported that [TD-27_hihat_splash.jsfx](../_td-27kv2_scripts/jsfx/TD-27_hihat_splash.jsfx) worked very well with Native Instruments kits when its emitted note was matched to the target sound, but that the splash was cut off in ns_kit7 with the same detector settings.

Two distinct issues were found:

1. The hi-hat trigger generator emitted a silence region keyed to the **same** splash note as the splash sample. That region belonged to the splash sample's own `off_by` group. The same comparison error also made pedal notes mute themselves. This was a real mapping defect; pedal and splash should mute **each other**, not themselves.
2. The detector default and saved REAPER project used MIDI note **96**, while the ns_kit7 mapper expected **97**. The user clarified that 97 is the correct TD-27 splash note, emitted very rarely when the pedal triggers a splash just right. The 96 default was a mistake, not an alternative mapping. The detector default and project generator were corrected to 97; the temporary 96 alias in the mapper was removed.

The chick remains MIDI note **44**, passes through the detector, and maps to ns_kit7 pedal trigger **42**. MIDI splash note **97** maps to ns_kit7 splash trigger **43**. The detector settings themselves were not changed apart from the default splash note; the user's saved project was corrected by the user, not by the agent.

## Investigation and changes

### 1. Trace the detector, mapper and generated SFZ

- Read the repository's [agent instructions](../AGENTS.md) and [Copilot instructions](../.github/copilot-instructions.md), then the Mermaid flowchart and surrounding commands under **Creating ns_kit7 mappings** in the [workflow README](../_td-27kv2_scripts/README.md).
- Inspected [TD-27_hihat_splash.jsfx](../_td-27kv2_scripts/jsfx/TD-27_hihat_splash.jsfx), [TD-27-to-ns_kit7.jsfx](../_td-27kv2_scripts/jsfx/TD-27-to-ns_kit7.jsfx), the older chick/splash/zing detector, [mk_hihats.sh](../_td-27kv2_scripts/mk_hihats.sh), and the generated hi-hat groups under `_td-27kv2_scripts/triggers/`.
- The detector passes through incoming MIDI, stores the chick note's velocity and channel, emits a splash when CC4 moves sufficiently toward open within the configured window, and emits a note-off at the start of the next block. The chick note is not converted or suppressed by the detector.
- The mapper's hi-hat base is 37: pedal is offset 5 (42), and splash is offset 6 (43). Its original splash input was 97. The detector default and saved REAPER project were 96.
- The generated splash group contained a sample with `off_by=601$hh_spl000` and a silence region with `group=601$hh_spl000` and `key=$hh_spl`. The same pattern was present in the pedal groups. The generator's `do_off_by` function was meant to exclude the current trigger, but compared the unprefixed value `hh_spl` to the literal string `'$hh_spl'`; the same mistake occurred for `hh_ped`.
- Checked the available SFZ documentation for `group`, `off_by` and `off_mode`. The generated kit-piece files include the trigger output; they did not need to be regenerated to pick up the corrected includes.

### 2. Fix the generator and add focused tests

- Changed the comparisons to `hh_ped` and `hh_spl` in [mk_hihats.sh](../_td-27kv2_scripts/mk_hihats.sh). Ordinary hi-hat strikes still get both pedal and splash mute regions; pedal and splash each get the other as a mute trigger, but not themselves.
- Added executable-only guards so tests can source the generator's functions without running setup or deleting generated output. Direct execution still loads `utils.sh` and generates the triggers as before. Added comments explaining the guard and the missing SFZ `$` prefix in the stored trigger names.
- Added [test_hihat_splash.sh](../_td-27kv2_scripts/tests/test_hihat_splash.sh). It checks pedal/splash cross-muting and no self-muting, ordinary strikes and their grab/CC4 muting, generated `hh13` splash openness groups, and agreement between the detector, mapper and REAPER project template.
- Updated the [workflow README](../_td-27kv2_scripts/README.md) with the focused test command and the corrected splash-note behaviour.

The test design used a temporary fixture, not the real outputs: it sourced the generator, called `do_off_by` directly, and asserted that the cross-trigger is present and the self-trigger absent. It also checked an ordinary strike as an unchanged control. A small `hh13` splash fixture exercised `write_articulation` and checked generated group IDs, `off_by` IDs and CC4 ranges; a no-op `get_durations` stub was sufficient for that assertion. The test did not need external samples. The original generated files were inspected to confirm the incorrect self-mute regions, but an automated red/green run against the original code was not recorded.

### 3. Correct the mistaken 96 default

- Initially, the agent treated 96 as an intentional supported default and added a temporary 96 alias to the mapper. The user corrected that assumption: **97 is the right note**; 96 was a mistake in the detector default and saved project.
- Reverted the mapper to its original 97-only behaviour. The final mapper diff is empty.
- Changed the detector default and description to 97 in [TD-27_hihat_splash.jsfx](../_td-27kv2_scripts/jsfx/TD-27_hihat_splash.jsfx), and changed the hard-coded project preset to `44 97 1 30 8 -1 0 0` in [mk_reaper_project.sh](../_td-27kv2_scripts/mk_reaper_project.sh).
- The user separately corrected the saved `TD-27KV2 wip.rpp` with:

  ```bash
  sed -i -e 's/44 96 1 30 8 -1 0 0/44 97 1 30 8 -1 0 0/' TD-27KV2\ wip.rpp
  ```

  The agent did not modify that file. The repository ignores `*.rpp`; changing a generated project template is separate from changing an existing saved project.

### 4. Verify safely and refresh the local generated triggers

- The sample symlink was present and contained the hi-hat sample directories. No sample-derived kit pieces were regenerated.
- First ran `mk_hihats.sh` in a temporary fixture with symlinks to the real `utils.sh`, `kit_pieces` and sample-duration data. Compared the resulting files against the local ignored `triggers/` output.
- Only the eight pedal/splash includes for `hh13` and `hh14`, in both CC4 directions, differed; the differences were the self-muting regions. The other hi-hat includes, trigger wrappers and grab-mute include were unchanged. The obsolete `hihat-mutes.sfzh` removal target did not exist.
- With that comparison complete, ran `./mk_hihats.sh` from `_td-27kv2_scripts/` to refresh the local ignored triggers, then checked that they exactly matched the isolated generation.
- Ran `bash -n` on the changed shell scripts, `bash _td-27kv2_scripts/tests/test_hihat_splash.sh`, `bash _td-27kv2_scripts/tests/test_kit_piece_groups.sh`, and `git diff --check`. They passed.
- An isolated REAPER render tested the mapper while the temporary 96 alias existed: chick 44 mapped to 42, and both 96 and 97 mapped to 43. The 97 mapping was already present in the original mapper and was restored unchanged after the user's clarification. The final default/template and 97-only mapper were checked by the focused shell test; a second REAPER render was not run after removing the temporary alias.
- No Sforzando audition was performed. The REAPER probe verified MIDI mapping, not whether the sampled splash was still perceptibly shortened in Sforzando.

### 5. Follow-up: confirm deployment and render the installed splash (25 December 2026)

- The user reported still not hearing the splash and mentioned a separate agent's snare fix: 103 generated snare includes had `0600` permissions from `mktemp`, and that agent had repaired them and rendered the assembled Rock stick snare in sfizz. That was a separate snare finding; it did not establish anything about the installed hi-hat.
- On inspection, Sforzando's installed bank and the repository's generated triggers were **separate copies**. The repository had been corrected on 20 December, but all eight installed pedal/splash includes for `hh13` and `hh14`, in both CC4 directions, still contained the old self-mute regions. The installed splash and pedal files were dated 12 December; the corrected repository files were dated 20 December. The only differences were those self-mute lines. The earlier handoff had said "regenerated locally" but had not made clear that deployment to the installed bank was still required.
- The user asked whether they had simply forgotten to copy the files over. The agent confirmed that this appeared to be the case and supplied a `for part in ped spl` loop using `rsync -av` from the repository to the matching installed `triggers/$part/hihats/` directory. The first suggested command would have merged the two source directories at the wrong destination; it was immediately corrected before the user copied anything.
- The user copied the files. The agent verified that all eight installed pedal/splash includes then matched the repository byte-for-byte. The focused hi-hat and kit-piece assembly tests also passed again.
- Rendered the **installed** `stx_hh13_invcc4.sfz` through `sfizz_render`, with MIDI note 43 at velocity 100 and CC4=100 (the inverse CC4 range for the `j` splash). The splash produced non-silent stereo output; the peak was **-22.75 dB**. A pedal-only render on note 42 also produced output (peak not separately reported).
- The first splash MIDI fixture ended at the note-off and produced only 0.11 seconds, despite an end-of-track event placed 1,440 ticks after it. A second fixture added an explicit, harmless CC1 event at tick 4,800 (five seconds at 480 PPQN and default 120 BPM). The resulting WAV was 5.01 seconds, and the splash continued to decay after note-off:

  | Time after note-on | Combined RMS |
  | --- | --- |
  | 0.0 s | -36.05 dB |
  | 0.1 s | -43.63 dB |
  | 0.3 s | -46.19 dB |
  | 0.5 s | -49.52 dB |
  | 1.0 s | -65.82 dB |
  | 2.0 s | -84.70 dB |
  | 3.0 s | -92.76 dB |
  | 4.0 s | -95.39 dB |

- This confirms the installed `hh13` splash can play without being cut off in **sfizz**. `hh14` and Sforzando itself were not tested in this follow-up; no claim is made about the user's current Sforzando playback. If it remains silent there, reload the hi-hat mapping and check the detector's `Splash sent` indicator to distinguish a detector issue from a sampler/mapping issue.
- The user asked whether all reusable tests had been captured. The focused shell test covered generator and source mapping checks, but the installed-bank comparison, sfizz playback and REAPER MIDI probe had previously only been run manually. They were subsequently saved as [test_hihat_splash_render.sh](../_td-27kv2_scripts/tests/test_hihat_splash_render.sh) (installed comparison plus pedal/splash/tail render) and [test_hihat_splash_reaper.sh](../_td-27kv2_scripts/tests/test_hihat_splash_reaper.sh) (opt-in REAPER MIDI probe), with commands in the workflow README. Both were then run successfully: sfizz rendered non-silent installed pedal and splash, and REAPER mapped chick 44 to 42 and splash 97 to 43.

### 6. Other work visible on 25 December 2026

- The user also reported a separate agent's snare diagnosis: the correction helper's `mktemp` output had `0600` permissions; the agent reported repairing 103 generated includes and rendering the assembled Rock stick snare in sfizz (head and all three rim triggers produced output). This was not a Sforzando verification and did not replace the hi-hat deployment fix. The current [snare helper](../_td-27kv2_scripts/snare_overrides.sh) publishes with `chmod --reference` plus `chmod a+r`; its focused test covers `0600` and `0644` source includes.
- The worktree also contained related velocity work: [velocity_curves.sh](../_td-27kv2_scripts/velocity_curves.sh) emits shared Aria curves once per assembled instrument; generated regions reference those curves, and snare rim corrections use separate curve IDs. The README records 239 explicit IDs, including 48 rimshot correction curves, with 0.5 dB rounding and a 24 dB maximum. These changes were in the worktree, not assumed to be deployed to Sforzando.
- Ordinary tom hand pooling was present in [to_velocity.sh](../_td-27kv2_scripts/to_velocity.sh): it pools hands only when their quietest samples differ by at least 12 dB and that difference is at least half their combined recorded range; the 14-inch Metal tom (`noreso`, sticks, wires off) qualifies. The [tom pooling test](../_td-27kv2_scripts/tests/test_tom_pooling.sh) and [velocity-curve test](../_td-27kv2_scripts/tests/test_velocity_curves.sh) were added. The velocity, tom, snare and kit-piece focused tests were rerun and passed; no Sforzando audition was performed for those changes here.

## What went wrong and how it was recovered

| Mis-step | Recovery and lesson |
| --- | --- |
| The agent initially assumed 96 was an intentional default because it appeared in both the detector and saved project, and added a mapper alias. | The user identified 97 as the correct, rarely emitted TD-27 splash note. The agent removed the alias, corrected the detector and generator preset, and left the saved project to the user. Treat the module/mapper contract as authoritative; a repeated bad value is not confirmation. |
| The first focused test hit Bash's `circular name reference` warning and an unbound associative-array entry. | The test's caller variable had the same name as the generator's nameref parameter (`off_by_index`); it was renamed to `index`. The test also declared `triggers` before calling `write_articulation`. The guards and fixture now allow the test to run without destructive setup. |
| The first REAPER render was silent and appeared to hang. | REAPER displayed an audio-device error and a project-load warning. The render was retried with an isolated `-cfgfile`, an `Effects/` directory containing symlinks to the mapper and probe, and effect filenames in the project; the device warning was dismissed, and the probe produced audio. The initial attempt had used absolute effect paths and the global REAPER configuration. |
| The first Python audio inspection decoded a 24-bit WAV as 16-bit and misleadingly showed zeroes. | `sox` independently confirmed the first render was silent. The successful retry was then decoded using the WAV's actual sample width and channel count. The probe showed roughly 220 Hz for chick and 440 Hz for each splash input; the early measurement also included zero samples around note-off boundaries. |
| Existing generated outputs were Git-ignored, so `git status` alone could not reveal whether local triggers still had the bug. | Generated in an isolated directory first, compared all affected outputs, then refreshed only after confirming that the existing differences were the expected self-mute regions. Other generated outputs were unchanged. |
| The corrected local triggers were not the installed Sforzando bank; the earlier handoff did not flag that deployment gap. | Compared all eight repository and installed pedal/splash includes, found that only the self-mute lines differed, and confirmed a byte-for-byte match after the user copied them. Verify the actual bank if a user reports still not hearing a sound. |
| The first sfizz splash fixture produced only 0.11 seconds: the EOT event alone did not extend rendering past note-off in this test. | Added a harmless CC1 event at tick 4,800, then an EOT event. The subsequent render lasted 5.01 seconds and demonstrated the splash tail. |

## Tooling and gotchas

| Tool | How it was used and what to watch for |
| --- | --- |
| `sox` / `soxi` | `soxi` reported the diagnostic WAV as stereo, 44,100 Hz, 24-bit PCM. `sox input.wav -n stats 2>&1` reported `-inf` for the first, silent render and non-zero levels for the successful render. `sox` is also used by the workflow to measure sample loudness, but that is a different use from inspecting a rendered test. |
| `sfizz_render` | On 20 December only `sfizz_render --help` was run; on 25 December the installed `hh13` mapping was actually rendered. The CLI accepts `--sfz mapping.sfz --midi notes.mid --wav output.wav`. With `--use-eot`, this binary still ended at note-off when only an EOT followed; an explicit harmless CC event extended the render to measure the tail. This is a separate SFZ engine, not proof of Sforzando playback. |
| REAPER | Used `/opt/REAPER/reaper` with `-newinst -nosplash -ignoreerrors -renderproject project.rpp`. The working retry added `-cfgfile` pointing to a temporary `reaper.ini`, symlinks under that resource directory's `Effects/`, and effect filenames in the project. The initial attempt with absolute effect paths/global configuration produced silence and a project-load warning. `xvfb-run -a` supplied an isolated display; `xdotool` dismissed an audio-device dialog that otherwise blocked rendering. Confirm actual WAV output rather than trusting a zero process exit. |
| Python `wave` | The first decoding attempt assumed 16-bit samples (`array('h')`), although the render was 24-bit; it was corrected to use `getsampwidth()` and `getnchannels()`. Python's `mido` package was unavailable, so the test project used REAPER's inline `<SOURCE MIDI>` events instead of installing a dependency. |

## Local knowledge added

The durable lessons were added to [Copilot instructions](../.github/copilot-instructions.md): canonical note 97, the unprefixed Bash trigger names and self-mute invariant, the generator's sourcing guard and nameref pitfall, and the REAPER effect-path and WAV bit-depth checks. The same file was subsequently expanded with the general design and test method: trace the behaviour contract, keep generator setup executable-only, use isolated fixtures and positive/negative/unchanged assertions, and distinguish shell, REAPER and Sforzando verification. It also records the `sox`, `sfizz_render` and REAPER tooling above, including what was actually run and what was only inspected. The 25 December follow-up adds the installed-bank deployment distinction and sfizz tail-event gotcha. These are project guidance rather than a dependency on this chat history.
