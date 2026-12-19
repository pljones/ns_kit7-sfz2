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

## Velocity decisions

- The velocity scale is shared by instrument and beater across articulations, hands, tunings and states, including hi-hat openness and snare wires. Drums of the same size share a scale across tunings; different cymbal and percussion types remain separate. Each articulation retains its samples and round robins; recorded levels between articulations are not normalised independently.
- Layer boundaries use the shared loudness range. The quietest and loudest available layers extend to velocities 1 and 127. The README documents the velocity tuning variables and the distinction between peak and RMS input; the preference between peak and RMS is not settled by auditioning.
- The TD-27 and TrapKAT have different velocity responses; do not assume a controller-specific fix belongs in the generic SFZ generator.

## Verification

- For shell-script changes, run `bash -n` on the changed scripts and use focused checks where possible. The velocity generator's focused check is `bash _td-27kv2_scripts/tests/test_to_velocity.sh` from the repository root.
- Avoid claiming sample-derived behaviour is verified when the external WAV samples are unavailable.
- For SFZ or JSFX behaviour changes, validate in Sforzando or the REAPER/JSFX host when available; otherwise state what could not be exercised.
