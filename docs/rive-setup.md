# Rive Setup (FlowPoke)

This setup keeps your personal project separate from work accounts and gets Rive running with the smallest possible first pass.

## 1) Account + billing mode

- Create or use a personal Rive account/workspace.
- Use monthly Cadet while you are actively editing/exporting.
- Cancel/pause when not editing, then reactivate when needed.

## 2) Runtime wiring in this repo

Rive runtime is already wired into the Xcode project as a Swift Package:

- Package URL: `https://github.com/rive-app/rive-ios`
- Product: `RiveRuntime`
- Requirement: `upToNextMajorVersion` from `6.13.0`

## 3) Asset naming conventions this build supports

FlowPoke now prefers `.riv` assets over the procedural mascot.

Recommended state-specific names:

- `poke-resting.riv`
- `poke-lightfocus.riv`
- `poke-deepflow.riv`
- `poke-disturbed.riv`
- `poke-brokenflow.riv`

Single-file fallback name:

- `flowpoke-mascot.riv`

Any `.riv` name also works for first-pass testing: if no state-specific/fallback names match, FlowPoke will auto-load the first `.riv` found in `RiveMascotAssets`.

If no `.riv` exists at all, it falls back to the current procedural mascot.

## 4) Recommended first export strategy

Use 5 files first (one per state). This avoids state-machine wiring on day one.

- In Rive editor, create each state animation.
- Export each as its own runtime `.riv` file with the recommended names above.
- Add the files to `Flowpoke/Resources/RiveMascotAssets/`.
- This folder is already wired as an Xcode folder reference, so no manual “Add Files to Xcode” step is needed.

### Exact first export (beginner flow)

1. Open your personal Rive workspace and create a new file.
2. Import your mascot artwork (`SVG`/`PNG`) as the base character.
3. Keep the first pass simple:
   - one artboard
   - one idle timeline (for resting)
   - optional: tiny blink loop
4. In export, choose runtime export and save it as any name (example: `flowpoke_mascot.riv`).
5. Move that `.riv` into `Flowpoke/Resources/RiveMascotAssets/`.
6. Rebuild/relaunch:
   ```bash
   ./scripts/rebuild_relaunch_flowpoke.sh
   ```
7. Confirm it appears in app, then repeat for:
   - `poke-lightfocus.riv`
   - `poke-deepflow.riv`
   - `poke-disturbed.riv`
   - `poke-brokenflow.riv`

If you want one file first, any filename works. `flowpoke-mascot.riv` is the recommended single-file fallback name.

## 5) Next upgrade after first visual sign-off

After we like the silhouette/motion, move to one `.riv` file with a state machine:

- inputs for `state`, `blink`, `lookX`, `lookY`, `tap`
- app maps FlowPoke state to those inputs

That reduces maintenance and gives better transitions/interactivity.

## 6) Rebuild and relaunch without Xcode UI

Use the included script:

```bash
./scripts/rebuild_relaunch_flowpoke.sh
```

This will:

- build via `xcodebuild`
- copy the built app to `~/Applications/FlowPoke.app`
- ad-hoc sign it
- relaunch a single FlowPoke instance
