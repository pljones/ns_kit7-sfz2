# Copilot instructions

These notes supplement the general Copilot instructions for this repository.
For further general guidance, consult [`.github/instructions/`](instructions/)
when available. It is a local, Git-ignored symlink to shared guidance and may
not exist in every checkout; the instructions in this file remain authoritative
for this repository.

## Project

This repository contains tools and SFZ 2.0 mappings with Aria Extensions for the Natural Drum Kits 7 (ns_kit7) sample library. The target sampler is Sforzando; the REAPER/JSFX tools are for a Roland TD-27KV2. The commercial WAV samples are not included; `_samples/` is expected to point to a local copy. Do not assume samples are available when investigating or testing changes.

## Repository layout

- `cymbals/`, `hihats/`, `kicks/`, `percussion/`, `snares/`, and `toms/` contain SFZ mappings and includes.
- `_kits/` contains assembled kit mappings.
- `_td-27kv2_scripts/` contains the current sample-processing and mapping-generation scripts, their detailed workflow in `README.md`, and TD-27 JSFX mappings in `jsfx/`. The older `_scripts/` directory is not the current TD-27 workflow.
- `com.Plogue.Aria-ns_kit7/` contains AriaX mappings.

Use the relevant script or mapping as the source of truth; do not infer naming, paths, or MIDI assignments from a filename alone.

## Generation workflow

Before changing or running the pipeline, agents (including delegated agents) must read and understand the [generation workflow README](../_td-27kv2_scripts/README.md). In particular, read the Mermaid `flowchart` under **Creating ns_kit7 mappings** (the `flowchart` block immediately below that heading), not just this summary. When delegating pipeline work, direct the delegated agent to read that same section and follow the README's commands and working directories.

The flowchart shows these dependencies:

- Raw sample loudness (`ns_kits7-all_samples-db.txt`) is grouped into ranges by `to_ranges.sh`, then converted into velocity-layered kit pieces by `to_velocity.sh`.
- The kit pieces feed all six trigger generators: `mk_cymbals.sh`, `mk_hihats.sh`, `mk_kicks.sh`, `mk_percussion.sh`, `mk_snares.sh` and `mk_toms.sh`. Their outputs live under `triggers/`.
- The combined triggers feed two alternative kit assembly paths. `mk_kit_piece_groups.sh` produces shared kit-piece groups under `_kit_piece_groups/` and is the current workflow; `mk_kits.sh` produces assembled kits under `_kits/` and is shown for historical context only. It is superseded and is not a prerequisite for `mk_kit_piece_groups.sh`.

Generation scripts use relative paths and may delete and recreate output directories or files. Before running one, confirm its expected working directory and outputs, inspect the worktree, and preserve existing user changes. Do not regenerate sample-derived files unless the task calls for it and the local sample data is available. Generated output directories are mostly Git-ignored; do not mistake their absence from `git status` for an absence of generated changes. The scripts require Bash 4.3 or newer.

## Mapping invariants

- Keep MIDI trigger assignments consistent across kits and dependent mappings. Check the trigger definitions and generated includes before changing assignments.
- Articulations are mapped as triggers; do not reintroduce CC-based articulation selection without an explicit requirement.
- Hi-hat behaviour, including splash, has special handling in the TD-27 JSFX. Inspect the relevant JSFX and its comments before changing it.
- SFZ files use Aria Extensions. Preserve existing include paths and conventions, and consult the [SFZ/Aria documentation](../_td-27kv2_scripts/docs/sfz_markdown/15-aria-extensions.md) when changing engine-specific opcodes.

## Hi-hat splash and diagnostic pitfalls

- MIDI note **97** is the canonical TD-27 hi-hat splash; chick is **44**. The detector, mapper and REAPER project template must agree on 97. Do not treat 96 as an alternative just because it appeared in a saved project or an old default. The ns_kit7 triggers are separate: chick/pedal is **42** and splash is **43**.
- In `mk_hihats.sh`, the `trigger` variable stores names without the SFZ `$` prefix (`hh_ped`, `hh_spl`). Do not compare it with quoted literals such as `'$hh_spl'`. Pedal and splash should mute each other, but neither should mute itself. The focused check is `bash _td-27kv2_scripts/tests/test_hihat_splash.sh` from the repository root.
- The generator can be sourced to test its functions without deleting or generating outputs. Keep the executable-only setup and generation guards in place; when testing a nameref, use a different caller variable name from the function's local reference name to avoid Bash's circular-name warning.
- If a REAPER diagnostic project is silent, check that JSFX effects actually loaded and check WAV bit depth before decoding it. See **Tooling and gotchas** below. A MIDI mapping probe is not an audition of Sforzando: state that distinction explicitly.
- The repository's generated triggers and Sforzando's installed bank are separate copies. After a hi-hat fix, compare the actual installed pedal/splash includes before assuming a local regeneration reached the sampler; confirm the deployed files, not just `git status`.

## Designing and testing changes

- Start from the behaviour contract: identify the input, the expected output and what must remain unchanged. Trace the actual path from controller/JSFX through the generator and emitted SFZ to the sampler; use the relevant scripts and generated includes as evidence, not filenames or assumptions. For a bug, identify the smallest responsible layer before changing downstream mappings to compensate for it.
- Keep a generator testable without making it destructive when sourced. Put function definitions before a single executable-only guard; put setup, directory deletion/creation, file writes and generation after that guard. Direct execution must retain its existing working-directory and output behaviour. Comment why the guard exists; tests should source the functions rather than copy their logic.
- Follow the existing Bash tests under `_td-27kv2_scripts/tests/`: `set -euo pipefail`, a temporary fixture, explicit cleanup and direct assertions on generated text. Use minimal fake kit-piece/trigger files when the test concerns generation logic, not sample audio. Stub sample-duration lookup only when it is unrelated to the assertion. Declare associative arrays and use distinct caller names for Bash namerefs.
- For a regression, assert both what must be present and what must be absent, plus a nearby unchanged case. For hi-hat muting, for example, assert pedal and splash cross-mute, neither self-mutes, and an ordinary strike still emits both mute triggers. When several surfaces share a MIDI assignment, assert their agreement (detector default, mapper and REAPER project template) rather than checking only the edited file.
- Where practical, demonstrate that the focused test fails on the original behaviour before applying the fix, then passes afterward; state if that baseline was only inspected rather than run. Run `bash -n` and the focused test from the repository root, plus the nearest assembly test when generated includes are affected. Keep host verification separate: a REAPER MIDI probe checks mapping; it does not demonstrate Sforzando sample playback or audibility.

## Tooling and gotchas

- `sox`/`soxi`: use `soxi input.wav` to inspect sample rate, channels and bit depth; `sox input.wav -n stats 2>&1` reports levels (`-inf` means silence). Do not assume 16-bit PCM: this REAPER diagnostic rendered 24-bit stereo, so Python's `wave` decoding must use `getsampwidth()` and `getnchannels()` rather than a fixed `array('h')`. The workflow README also uses `sox` to measure sample loudness; that is distinct from checking a rendered diagnostic WAV.
- `sfizz_render`: use `sfizz_render --help` to discover the available options. The rendering form is `sfizz_render --sfz mapping.sfz --midi notes.mid --wav output.wav`. `--use-eot` did not extend a render past note-off when only an end-of-track event followed; add a harmless later MIDI event (for example, CC1=0) to measure a sample tail. The installed `hh13` splash was rendered with sfizz on 25 December 2026; it is not Sforzando and must not be presented as Sforzando verification. Report which engine actually ran.
- REAPER: for offline diagnostics, use an isolated `-cfgfile` pointing at a temporary `reaper.ini`, plus `-newinst -nosplash -ignoreerrors -renderproject project.rpp`. Put JSFX files or symlinks under that resource directory's `Effects/` and reference them by effect filename in the project; absolute effect paths with the global configuration produced a silent render in this session. Headless Linux runs can use `xvfb-run -a`; REAPER may still show an audio-device dialog, which can block rendering until dismissed (here, `xdotool` sent Return). Verify the resulting WAV is non-silent, not just that REAPER exited.

## Velocity decisions

- The velocity scale is shared by instrument and beater across articulations, hands, tunings and states, including hi-hat openness and snare wires. Drums of the same size share a scale across tunings; different cymbal and percussion types remain separate. Each articulation retains its samples and round robins; recorded levels between articulations are not normalised independently.
- Layer boundaries use the shared loudness range. The quietest and loudest available layers extend to velocities 1 and 127. The README documents the velocity tuning variables and the distinction between peak and RMS input; the preference between peak and RMS is not settled by auditioning.
- The TD-27 and TrapKAT have different velocity responses; do not assume a controller-specific fix belongs in the generic SFZ generator.

## Verification

- For shell-script changes, run `bash -n` on the changed scripts and use focused checks where possible. The velocity generator's focused check is `bash _td-27kv2_scripts/tests/test_to_velocity.sh` from the repository root.
- Avoid claiming sample-derived behaviour is verified when the external WAV samples are unavailable.
- For SFZ or JSFX behaviour changes, validate in Sforzando or the REAPER/JSFX host when available; otherwise state what could not be exercised.
- If a helper publishes generated includes with `mktemp`, preserve the source permissions and ensure public readability before moving the file into place (`chmod --reference="$source" "$temp" && chmod a+r "$temp"`). A `0600` snare include was unreadable by a sampler running as another user. Test with restrictive and public source modes.
- The velocity curve library is shared by assembled instruments; check it with `bash _td-27kv2_scripts/tests/test_velocity_curves.sh`. Ordinary tom hand pooling is checked separately with `bash _td-27kv2_scripts/tests/test_tom_pooling.sh`. Keep these checks distinct from any Sforzando deployment or audition.
