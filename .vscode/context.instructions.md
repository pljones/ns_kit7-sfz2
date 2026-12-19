---
applyTo: "**"
---

# ns_kit7-sfz2 project context

## Purpose and sources of truth

This repository generates SFZ 2.0 mappings with Aria Extensions for the
commercial Natural Drum Kits 7 sample library. The target sampler is
Sforzando; the REAPER/JSFX tools are for a Roland TD-27KV2. The WAV samples
are not in Git. `_samples/` is expected to point to a local copy; check that
it is available before relying on it or regenerating sample-derived files.

- [Project overview](../README.md)
- [Generation workflow](../_td-27kv2_scripts/README.md)
- [Archived AI discussions](../AI_Chats/)
- [SFZ/Aria documentation](../_td-27kv2_scripts/docs/sfz_markdown/15-aria-extensions.md)
- [JSFX documentation](../_td-27kv2_scripts/docs/jsfx_documentation.md)
- [REAPER Lua documentation](../_td-27kv2_scripts/lua/README.md)

Use the relevant generator or mapping as the source of truth for naming,
include paths and MIDI assignments. Do not infer them from filenames.
The older `_scripts/` directory is not the current TD-27 workflow.

## Generation and mappings

- The pipeline is: raw sample loudness -> `to_ranges.sh` ->
  `to_velocity.sh` -> `mk_{cymbals,hihats,kicks,percussion,snares,toms}.sh`
  -> `mk_kit_piece_groups.sh`.
- `mk_kit_piece_groups.sh` is the current kit assembly workflow;
  `mk_kits.sh` is superseded. Kit-piece groups share samples through REAPER
  routing rather than loading duplicate samples in assembled kits.
- The workflow README lists commands and working directories. Several
  generators use relative paths and delete/recreate outputs. Inspect the
  worktree and confirm the working directory and outputs before running them.
  Do not regenerate sample-derived files unless requested and the data is
  available. The scripts require Bash 4.3 or newer.
- Keep MIDI trigger notes and gain-CC assignments consistent across kits and
  dependent mappings. Articulations are separate triggers, not CC-selected
  articulations. Mixer controls must stay in the same top-level SFZ file as
  the kit-piece group they control (or be included there), once per file.
- Cymbals and hi-hats do not depend on the snare state. Toms, kicks and
  snares depend on their tunings; hi-hats depend on size and pedal direction.
  Cowbell varies by beater; tambourine is always hand-played.
- The generated output directories are mostly Git-ignored; do not mistake
  their absence from `git status` for an absence of generated changes.

## Velocity and playback decisions

- The latest velocity work shares a scale for the same instrument and beater
  across articulations, hands, states and tunings. Drums of the same size
  share a scale across tunings; different cymbal and percussion types remain
  separate. Each articulation retains its samples and round robins. This
  does not normalise recorded levels between articulations.
- Layer boundaries use the shared loudness range. The quietest and loudest
  available layers extend to velocities 1 and 127. The prior discussion
  considered peak loudness preferable to RMS as a starting point for
  drum-trigger velocity, but the choice was not settled by auditioning.
- The TD-27 and TrapKAT have different velocity responses; do not assume
  a controller-specific fix belongs in the generic SFZ generator.
- Rolls exist for cymbal mallets, stick snares and tambourine; brush snare
  `swc` is a circular sweep with similar long-duration concerns. Kicks, toms
  and hi-hats have no rolls. The user preferred separate roll durations so
  long rolls do not distort other articulations' cross-mute timings; this
  is a design decision, not a guarantee that it is implemented.
- Cymbal mallet rolls share a common mute group (`600000000`), have
  polyphony 1 and can be muted by other cymbal articulations. Tambourine
  jingle is muted by other tambourine articulations, not by itself.
- The hi-hat model distinguishes chick (on close), splash (fast release
  after a shorter hold) and zing (fast release after a longer hold).
  The chick position is the last CC4 value before the chick note, not a
  user slider. Earlier archived approaches were superseded; consult the
  current `TD-27_hihat_chick_splash_zing.jsfx` and its comments.
- TD-27 brush behaviour is separately mapped and sensitive to its MIDI
  sequence and velocity. The history notes that sweep retriggers were
  stuttery; do not assume the brush logic or cross-fades are settled.

## Verification

- For shell changes, run `bash -n` and focused checks. The velocity
  regression script is `bash _td-27kv2_scripts/tests/test_to_velocity.sh`
  from the repository root.
- For SFZ or JSFX behaviour, validate in Sforzando or REAPER/JSFX when
  available; otherwise state what could not be exercised. Do not claim
  sample-derived playback was verified when samples or the host were
  unavailable. Preserve existing user changes and do not commit unless asked.
