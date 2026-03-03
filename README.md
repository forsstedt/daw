# DAW (macOS)

Native macOS DAW bootstrap with SwiftUI shell + Rust real-time engine core.

## Repository layout

- `apps/macos`: Swift package/app shell and FFI wrappers.
- `crates/audio_core`: Real-time oriented engine domain and serialization.
- `crates/plugin_host`: Plugin abstraction and host process contracts.
- `crates/engine_ffi`: Stable C ABI for Swift <-> Rust bridge.
- `schemas`: Versioned project schema (`project-v1.schema.json`).

## Current status

This repository implements Foundation phase artifacts and an executable skeleton:

- Versioned project model + JSON schema.
- Engine command/event contracts.
- C ABI entry points for lifecycle + command dispatch.
- Deterministic serialization tests and transport/automation baseline tests.
- CI checks for format/lint/test.

## Build and test

```bash
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace
```

## Dev commands

Run app + Rust auto-rebuild loop (like `npm run dev`):

```bash
make dev
```

`make dev` now launches the GUI app via macOS `open` and keeps the terminal session alive for `cargo watch`.

Other useful targets:

```bash
make watch        # only Rust watch build loop
make app          # one-off engine build + launch app
make dev-full     # Rust watch + Swift watch + auto relaunch app
make test         # run Rust workspace tests
```
