# Release Process

## Branching

- `main`: releasable trunk.
- short-lived feature branches.

## Release gates

1. `cargo fmt`, `clippy`, and full `cargo test` green.
2. Critical bugs (`P0`, `P1`) resolved.
3. Migration compatibility tests green for project format.

## Artifacts

- Rust static/dynamic libs for FFI.
- macOS app bundle (future pipeline stage).
- Changelog and signed tags.
