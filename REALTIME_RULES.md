# Realtime Rules

## Hard constraints

1. No `Mutex`/`RwLock` access on audio callback thread.
2. No heap allocation on callback (`Vec::push`, `String` creation, etc.).
3. No file/network I/O on callback.
4. No plugin discovery/scanning on callback.

## Allowed patterns

- Pre-allocated buffers.
- Lock-free ring buffers/channels for command/event handoff.
- Atomic flags/counters for lightweight shared state.

## Verification

- Add targeted tests for timing behavior.
- Run sanitizer jobs in CI for non-realtime paths.
- Keep callback-time instrumentation lightweight and sampling-based.
