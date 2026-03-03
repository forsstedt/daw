use audio_core::{
    automation::{AutomationLane, AutomationPoint, CurveKind},
    model::{AutomationTarget, Clip, ClipKind, PluginRef, PluginType, Project, Track, TrackKind},
};

#[test]
fn project_roundtrip_is_deterministic() {
    let mut project = Project::new("demo");
    project.tracks.push(Track {
        id: "track-1".to_owned(),
        name: "Lead Vox".to_owned(),
        kind: TrackKind::Audio,
        clips: vec![Clip {
            id: "clip-1".to_owned(),
            kind: ClipKind::Audio,
            start_samples: 0,
            duration_samples: 48_000,
            source: "media/lead.wav".to_owned(),
        }],
        plugins: vec![PluginRef {
            id: "com.vendor.comp".to_owned(),
            manufacturer: "Vendor".to_owned(),
            version: "1.0.0".to_owned(),
            plugin_type: PluginType::Auv2,
            state_blob_path: Some("plugins/track-1-comp.bin".to_owned()),
        }],
        automation: vec![AutomationTarget {
            param_id: "volume".to_owned(),
            lane: AutomationLane {
                points: vec![AutomationPoint {
                    sample_time: 0,
                    value: 0.8,
                    curve: CurveKind::Step,
                }],
            },
        }],
    });

    let serialized = serde_json::to_string_pretty(&project).unwrap();
    let parsed: Project = serde_json::from_str(&serialized).unwrap();
    assert_eq!(project, parsed);
}
