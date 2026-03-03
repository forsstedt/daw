# macOS App Shell

SwiftUI shell with unidirectional state flow.

## Current bootstrap

- `AppState` + `AppAction` + reducer/store.
- Launcher window + separate Studio window flow.
- Basic transport + arrangement controls in `ContentView`.
- Typed `EngineBridge` over dynamic Rust FFI loading.

## Native FFI loading

`EngineBridge` now attempts to load `engine_ffi` dynamically via:

1. `DAW_ENGINE_FFI_DYLIB` environment variable (recommended).
2. `libengine_ffi.dylib` on library search path.
3. `./target/debug/libengine_ffi.dylib`
4. `./target/release/libengine_ffi.dylib`

Build the Rust dylib:

```bash
cargo build -p engine_ffi
```

## Live dev reload

`ContentView` contains a `Dev Engine Panel` with `Reload Engine`.

Recommended loop:

1. Run `cargo watch -w crates -x "build -p engine_ffi"`.
2. Keep the app running.
3. Press `Reload Engine` after each Rust rebuild.

## Project files

The app now supports native file dialogs for `.dawproj` packages:

- `New/Open/Save/Save As` are available in the macOS menu bar
- shortcuts: `Cmd+N`, `Cmd+O`, `Cmd+S`, `Shift+Cmd+S`
- open/save use native `NSOpenPanel`/`NSSavePanel`
- autosave runs every 10 seconds when there are unsaved changes and an active project path

## Studio arrangement controls

Studio view currently includes lightweight arrangement CRUD controls:

- Add/Rename/Delete tracks (audio/midi)
- Add/Move/Trim/Delete clips
- Snapshot refresh from engine via `project_updated` events

## Dev menu

A dedicated `Dev` menu in the macOS menu bar includes:

- Reload Engine
- Load Demo Project
- Refresh Arrangement
- Tick Engine +128
