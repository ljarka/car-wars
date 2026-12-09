# T-027b — Garage: import a `.glb` as a custom car (skin on a base car)

- **Status:** queued (after T-027a)
- **Read first (context budget):** [ADR 0023](../decisions/0023-vehicle-packs-and-chassis-types.md), `game/vehicles/AGENTS.md` (pack API from T-027a), `game/ui/AGENTS.md`, `android-plugin/AGENTS.md`, `game/platform/` `AndroidBridge` header
- **Touch ONLY:** `game/ui/` (garage, new import screen, `lobby_car_picker.gd`), `android-plugin/` (file picker), `game/platform/android_bridge.gd` (+ shared files: `strings.csv`, `game/tests/`)

## Goal
A player picks a `.glb` on the phone, chooses a base car, sees it on the Garage turntable,
names it and saves it as a local pack that appears in Garage, solo battle and the 2P lobby.

## Requirements
1. **File picker:** Android: plugin method using `ACTION_OPEN_DOCUMENT` (`*/*`, filter `.glb`),
   copies the file into the app files dir and returns the path via a signal (cancel = empty);
   desktop: `FileDialog`. Prefer Godot's native `DisplayServer.file_dialog_show` if the pinned
   version supports Android — then skip the plugin change and note it here.
2. **Import flow (`ui:car_import`):** pick file → choose base car (roster carousel) → preview
   on the turntable with the fitted model → `FLIP FORWARD` toggle → name → `SAVE`. Physics =
   base car's current values (no editing in v1). Errors from the loader (size, triangles,
   textures, bad file) shown as readable messages (EN + PL).
3. **Garage:** custom cars after the roster with a `CUSTOM` badge, base car's stat bars,
   `DELETE` with confirmation (removes the pack folder and unregisters it).
4. **Pickers:** solo battle and `lobby_car_picker.gd` list packs; the bot keeps roster cars.
5. **Thumbnails:** custom cars render their carousel thumbnail at runtime (SubViewport) and
   cache it as `thumb.png` in the pack folder.
6. **Tests:** UI test creates a pack from a fixture `.glb` (no picker), it appears in the Garage
   and the solo picker, delete removes it; capture the import preview and the Garage.

## Done when
- Size caps: `garage_screen.gd` is at 299 lines — split the carousel / custom-car parts out first.
- `./scripts/verify.sh` green; captures inspected; on the emulator a `.glb` copied with
  `adb push` imports and drives in a solo match (`waiting for owner`: a real model on a phone).
