# Contributing

## Workflow

1. Open an issue for significant design changes.
2. Create a feature branch from `main`.
3. Add or update tests with every code change.
4. Run local checks before opening a PR.

## Required checks

```bash
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace
```

## Realtime code policy

Any change touching realtime/audio callback paths must document memory and lock behavior in the PR description.
