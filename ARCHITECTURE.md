# Architecture

## Layers

1. SwiftUI app shell (`apps/macos`) for document handling, timeline/mixer/editor UI, and unidirectional state management.
2. Rust engine (`crates/audio_core`) for transport, timeline model, command processing, and deterministic project persistence.
3. Plugin host (`crates/plugin_host`) defining stable plugin contracts (AUv2/AUv3 first, VST3 beta).
4. C ABI facade (`crates/engine_ffi`) exposing a minimal, stable bridge to Swift.

## Realtime rules

- No heap allocations in the audio callback path.
- No locks or blocking syscalls in realtime code.
- UI/core interactions must happen over lock-free queues.

## Process isolation

Plugin execution is isolated from the app UI process. In v1 bootstrap, trait contracts and failure events are in place; process orchestration will be expanded in plugin runner milestones.
