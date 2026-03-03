use audio_core::{
    model::{Clip, ClipKind, Project, TrackKind},
    AudioDeviceConfig, Engine, EngineCommand, EngineEvent,
};
use crossbeam_channel::unbounded;

fn make_engine() -> (crossbeam_channel::Sender<EngineCommand>, Engine, crossbeam_channel::Receiver<EngineEvent>) {
    let (cmd_tx, cmd_rx) = unbounded();
    let (evt_tx, evt_rx) = unbounded();
    let engine = Engine::new(AudioDeviceConfig::default(), cmd_rx, evt_tx);
    (cmd_tx, engine, evt_rx)
}

#[test]
fn create_rename_delete_track_emits_project_updates() {
    let (cmd_tx, mut engine, evt_rx) = make_engine();

    cmd_tx
        .send(EngineCommand::LoadProject(Project::new("Arrangement")))
        .unwrap();
    cmd_tx
        .send(EngineCommand::CreateTrack {
            track_id: "track-1".to_owned(),
            name: "Drums".to_owned(),
            kind: TrackKind::Audio,
        })
        .unwrap();
    cmd_tx
        .send(EngineCommand::RenameTrack {
            track_id: "track-1".to_owned(),
            name: "Drums Main".to_owned(),
        })
        .unwrap();
    cmd_tx
        .send(EngineCommand::DeleteTrack {
            track_id: "track-1".to_owned(),
        })
        .unwrap();

    engine.process_control();

    let events: Vec<_> = evt_rx.try_iter().collect();
    let updates: Vec<_> = events
        .into_iter()
        .filter_map(|e| match e {
            EngineEvent::ProjectUpdated { project_json } => Some(project_json),
            _ => None,
        })
        .collect();

    assert!(updates.iter().any(|j| j.contains("Drums Main")));
    let last = updates.last().expect("at least one project update");
    assert!(last.contains("\"tracks\": []"));
}

#[test]
fn insert_move_trim_delete_clip_roundtrip() {
    let (cmd_tx, mut engine, evt_rx) = make_engine();

    cmd_tx
        .send(EngineCommand::LoadProject(Project::new("Arrangement")))
        .unwrap();
    cmd_tx
        .send(EngineCommand::CreateTrack {
            track_id: "track-1".to_owned(),
            name: "Synth".to_owned(),
            kind: TrackKind::Midi,
        })
        .unwrap();
    cmd_tx
        .send(EngineCommand::InsertClip {
            track_id: "track-1".to_owned(),
            clip: Clip {
                id: "clip-1".to_owned(),
                kind: ClipKind::Midi,
                start_samples: 0,
                duration_samples: 48_000,
                source: "midi://clip-1".to_owned(),
            },
        })
        .unwrap();
    cmd_tx
        .send(EngineCommand::MoveClip {
            track_id: "track-1".to_owned(),
            clip_id: "clip-1".to_owned(),
            start_samples: 24_000,
        })
        .unwrap();
    cmd_tx
        .send(EngineCommand::TrimClip {
            track_id: "track-1".to_owned(),
            clip_id: "clip-1".to_owned(),
            duration_samples: 12_000,
        })
        .unwrap();
    cmd_tx
        .send(EngineCommand::DeleteClip {
            track_id: "track-1".to_owned(),
            clip_id: "clip-1".to_owned(),
        })
        .unwrap();

    engine.process_control();

    let events: Vec<_> = evt_rx.try_iter().collect();
    let updates: Vec<_> = events
        .into_iter()
        .filter_map(|e| match e {
            EngineEvent::ProjectUpdated { project_json } => Some(project_json),
            _ => None,
        })
        .collect();

    assert!(updates.iter().any(|j| j.contains("\"start_samples\": 24000")));
    assert!(updates.iter().any(|j| j.contains("\"duration_samples\": 12000")));
    let last = updates.last().expect("project updates expected");
    assert!(last.contains("\"clips\": []"));
}

#[test]
fn rejecting_invalid_trim_emits_command_rejected() {
    let (cmd_tx, mut engine, evt_rx) = make_engine();

    cmd_tx
        .send(EngineCommand::LoadProject(Project::new("Arrangement")))
        .unwrap();
    cmd_tx
        .send(EngineCommand::CreateTrack {
            track_id: "track-1".to_owned(),
            name: "Audio".to_owned(),
            kind: TrackKind::Audio,
        })
        .unwrap();
    cmd_tx
        .send(EngineCommand::InsertClip {
            track_id: "track-1".to_owned(),
            clip: Clip {
                id: "clip-1".to_owned(),
                kind: ClipKind::Audio,
                start_samples: 0,
                duration_samples: 100,
                source: "media/kick.wav".to_owned(),
            },
        })
        .unwrap();
    cmd_tx
        .send(EngineCommand::TrimClip {
            track_id: "track-1".to_owned(),
            clip_id: "clip-1".to_owned(),
            duration_samples: 0,
        })
        .unwrap();

    engine.process_control();

    let events: Vec<_> = evt_rx.try_iter().collect();
    assert!(events.iter().any(|e| matches!(e, EngineEvent::CommandRejected { reason } if reason.contains("duration_samples"))));
}

#[test]
fn mutations_without_explicit_load_create_default_project() {
    let (cmd_tx, mut engine, evt_rx) = make_engine();

    cmd_tx
        .send(EngineCommand::CreateTrack {
            track_id: "track-1".to_owned(),
            name: "Audio 1".to_owned(),
            kind: TrackKind::Audio,
        })
        .unwrap();

    engine.process_control();

    let events: Vec<_> = evt_rx.try_iter().collect();
    let updated = events.into_iter().find_map(|e| match e {
        EngineEvent::ProjectUpdated { project_json } => Some(project_json),
        _ => None,
    });

    let json = updated.expect("project_updated event expected");
    assert!(json.contains("\"name\": \"Untitled\""));
    assert!(json.contains("Audio 1"));
}
