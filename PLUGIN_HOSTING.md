# Plugin Hosting

## Supported formats roadmap

- v1 stable: AUv2, AUv3
- v1 beta: VST3

## Contract

`crates/plugin_host` defines:

- `PluginDescriptor`
- `PluginInstance` lifecycle (`prepare`, `process`, `set_parameter`, `get_state`, `set_state`)
- `ProcessContext`

## Crash containment strategy

1. Host plugin instances in isolated processes.
2. Heartbeat/watchdog from host coordinator.
3. On crash: emit `plugin_crash` event, disable instance, preserve project state, continue transport.

## Compatibility notes

- Store plugin IDs + vendor + version + type in project state.
- Persist opaque state blobs in `plugins/` directory inside `.dawproj`.
