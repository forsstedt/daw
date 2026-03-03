use audio_core::{AudioDeviceConfig, Engine, EngineEvent};
use crossbeam_channel::unbounded;

#[test]
fn load_and_export_project_json_roundtrip() {
    let (_cmd_tx, cmd_rx) = unbounded();
    let (evt_tx, _evt_rx) = unbounded();
    let mut engine = Engine::new(AudioDeviceConfig::default(), cmd_rx, evt_tx);

    let json = r#"{
      "format_version": 1,
      "name": "Song A",
      "sample_rate": 48000,
      "tempo_bpm": 128.0,
      "tracks": [],
      "buses": [],
      "routes": []
    }"#;

    engine.load_project_json(json).expect("project should load");
    let exported = engine.export_project_json().expect("project should export");
    assert!(exported.contains("Song A"));
    assert!(exported.contains("128.0"));
}

#[test]
fn load_project_rejects_unknown_format_version() {
    let (_cmd_tx, cmd_rx) = unbounded();
    let (evt_tx, evt_rx) = unbounded();
    let mut engine = Engine::new(AudioDeviceConfig::default(), cmd_rx, evt_tx);

    let json = r#"{
      "format_version": 999,
      "name": "Bad",
      "sample_rate": 48000,
      "tempo_bpm": 120.0,
      "tracks": [],
      "buses": [],
      "routes": []
    }"#;

    let err = engine.load_project_json(json).expect_err("project should reject format version");
    assert!(err.contains("unsupported project format_version"));

    let event = evt_rx.try_recv().expect("should emit rejection event");
    assert!(matches!(event, EngineEvent::CommandRejected { .. }));
}
