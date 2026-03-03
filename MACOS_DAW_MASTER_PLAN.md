# Masterplan: Native macOS DAW (AU-first, VST3 beta)

## Sammanfattning
Bygg en native DAW för macOS 13+ med `SwiftUI`-appskal och en realtidsäker `Rust`-kärna.  
V1 riktas mot singer/songwriter & producers med stark “core DAW”-funktionalitet: audio/MIDI recording, editing, mixing, automation, plugin-hosting (AUv2/AUv3 + VST3 beta), freeze/bounce, stem/master-export.  
Produkten planeras som helt open source, lokal-först (ingen cloud/realtime-collab i v1).

## Scope (In/Out)

### In scope för v1
1. Multitrack audio + MIDI (record/overdub/punch-in, low-latency monitoring).
2. Editering: split/trim/fade/crossfade, slip/slide, takes + comping.
3. MIDI-editor: piano roll, velocity/CC, quantize (grund), loopning.
4. Mixer: inserts/sends, bussar, pan/volym, pre/post, solo/mute, metering.
5. Automation: volume/pan/plugin params (read/write/touch/latch).
6. Plugins:
   1. AUv2/AUv3 produktionklara.
   2. VST3 markerat som beta i v1.
7. Render: freeze, bounce in place, export stereo master + stems.
8. Projektformat, autosave, crash recovery, undo/redo.
9. Prestanda/stabilitet: glitch-resiliens, plugin-sandboxing/isolering.

### Out of scope för v1
1. Realtime cloud collaboration.
2. Video/timeline för postproduktion.
3. Surround/Atmos.
4. Notation-score editor.
5. ARA-integration.
6. iPad-version.

## Målarkitektur

### 1) App-lager (Swift/SwiftUI)
1. Fönster, transport, arrangemangsvy, mixer, editorvyer.
2. Dokumentbaserad app (`.dawproj` package).
3. UI-state + commands via unidirectional data flow (Store/Reducer).
4. Bridging till core via C ABI + typed Swift wrappers.

### 2) Audio/MIDI Core (Rust)
1. Realtime audio engine:
   1. lock-free messaging mellan UI-tråd och audio-tråd,
   2. sample-accurate transport,
   3. graph scheduler för tracks/buses/plugins.
2. Clip/region model, takes/comp lanes, automation curves.
3. Render pipeline (offline/online bounce).
4. Deterministisk projektserialisering.

### 3) Plugin Hosting
1. AU host i native process med separat plugin-runner per plugin-familj.
2. VST3 host i isolerad process (beta flagg i UI + telemetry events).
3. Plugin state snapshot + restore per projekt.
4. Fail-safe:
   1. plugin watchdog,
   2. crash containment,
   3. disable-and-recover flow utan app-crash.

### 4) Storage & Filformat
1. `*.dawproj` (directory package):
   1. `project.json` (arrangement, tracks, routing, automation refs),
   2. `media/` (audiofiler),
   3. `plugins/` (state blobs + metadata),
   4. `cache/` (waveform/peaks, regenererbar).
2. Forward-compatible schema med `format_version`.

## Viktiga publika interfaces / typer

### Swift ⇄ Rust FFI
1. `EngineHandle` (opaque pointer).
2. `EngineCommand` enum (play/stop/seek/arm/insert_plugin/...).
3. `EngineEvent` enum (xruns, plugin_crash, transport_update, meter_frame).
4. `ProjectDTO` (serde JSON schema, strict versioning).
5. `AudioDeviceConfig` (sample rate, buffer size, I/O map).

### Plugin Host API (intern men stabil mellan moduler)
1. `PluginDescriptor`:
   1. id/vendor/version/type/io layout/latency/report capabilities.
2. `PluginInstance` lifecycle:
   1. create/prepare/process/set_param/get_state/set_state/release.
3. `ProcessContext`:
   1. tempo, time signature, PPQ, transport flags, sample position.
4. `AutomationPoint`:
   1. timestamp (sample/beat), value, curve type.

### Projekt-scheman (versionerade)
1. `Project v1`:
   1. global settings,
   2. track list,
   3. routing graph,
   4. timeline regions,
   5. automation lanes,
   6. plugin chains,
   7. media references.
2. Migrations:
   1. `v1 -> v2` migrator interface definieras från start.

## Icke-funktionella krav (NFR)
1. Audio dropout target: inga dropouts i definierad referenssession (M1/M2 testprofiler) vid 128 samples.
2. Startup < 3 s för tomt projekt på referenshårdvara.
3. Crash-free sessions > 99.5% (med plugin-crash isolerad).
4. Realtime-säker kodpolicy:
   1. inga heap allocations/locks på audio callback,
   2. inga blocking syscalls i RT path.

## Leveransplan (decision-complete roadmap)

### Fas 0: Foundations (4 veckor)
1. Repo-struktur:
   1. `apps/macos`,
   2. `crates/audio_core`,
   3. `crates/plugin_host`,
   4. `schemas/`.
2. CI:
   1. build/test matrix,
   2. clippy/rustfmt/swiftlint (check-only),
   3. ASan/TSan nightly lane.
3. Kontrakt:
   1. FFI ABI,
   2. JSON schema v1,
   3. error codes/events.

### Fas 1: Core Engine MVP (8 veckor)
1. Audio device I/O + transport + metronom.
2. Track playback graph + basic recording.
3. Undo/redo command stack.
4. Grundläggande arrangemangsvy i UI.

### Fas 2: MIDI + Editing (8 veckor)
1. MIDI record/playback, piano roll, quantize basic.
2. Audio edit operations (trim/split/fade/crossfade).
3. Takes/comp lanes v1.
4. Autosave + crash recovery.

### Fas 3: Mixer + Automation (8 veckor)
1. Bussar/sends/inserts/meters.
2. Automation write/read/touch/latch.
3. Freeze + bounce in place + stem export.
4. Latency compensation (PDC) baseline.

### Fas 4: Plugin Hosting (10 veckor)
1. AUv2/AUv3 production readiness.
2. VST3 beta integration + sandbox runner.
3. Preset/state recall, plugin scan/index/cache.
4. Plugin crash UX + safe recovery.

### Fas 5: Stabilisering & Beta (6 veckor)
1. Regression/performance pass.
2. Projektkompatibilitet och migrationsprov.
3. Beta-program + issue triage + release checklist.

## Testplan och acceptanskriterier

### Enhetstester
1. Transport timing, loop boundaries, automation interpolation.
2. Project schema serialize/deserialize + migration tests.
3. MIDI quantize rules + edge cases.

### Integrationstester
1. End-to-end:
   1. create project -> record audio/midi -> edit -> mix -> export.
2. Plugin lifecycle:
   1. scan/load/process/save/restore.
3. Crash containment:
   1. plugin process crashar, host återhämtar utan dataförlust.

### Prestanda/stresstester
1. 50+ tracks, 100+ plugins synthetic session.
2. Buffer-size sweep (32/64/128/256/512).
3. Long-session soak test (2-4 timmar).

### Manuella QA-scenarier
1. Punch in/out med takes + comping.
2. Tempo change + automation alignment.
3. Device hot-plug (audio interface/byten) under session.

### Definition of Done för v1
1. Alla v1 in-scope features implementerade och dokumenterade.
2. Kritiska buggar (P0/P1) = 0 inför release.
3. Regression suite grön i 2 på varandra följande release candidates.
4. Crash recovery verifierad i scripted testfall.

## Säkerhet, kvalitet, governance (open source)
1. Licens: `GPLv3` eller `MPL-2.0` (default: `MPL-2.0` för plugin-ekosystemvänlighet).
2. CONTRIBUTING, CODEOWNERS, issue templates, triage-SLA.
3. Security policy + responsible disclosure.
4. Reproducerbara builds och signerade release artifacts.

## Dokumentation som ska finnas i repo
1. `ARCHITECTURE.md`
2. `PLUGIN_HOSTING.md`
3. `PROJECT_FORMAT.md`
4. `REALTIME_RULES.md`
5. `RELEASE_PROCESS.md`

## Outputfil
Planen ska sparas som:  
`/Users/martinforsstedt/Documents/Develop/daw/MACOS_DAW_MASTER_PLAN.md`

## Antaganden och valda defaults
1. Plattform: macOS 13+.
2. Produkt: open source, lokal-först.
3. Målgrupp: singer/songwriter & producers.
4. Stack: SwiftUI frontend + Rust audio core via C ABI.
5. Pluginstrategi: AUv2/AUv3 stabilt i v1, VST3 beta i v1.
6. v1-omfång: “solid core DAW”, ej post/live-specialisering.
