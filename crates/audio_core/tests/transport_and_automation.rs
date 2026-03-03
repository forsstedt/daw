use audio_core::{
    automation::{AutomationLane, AutomationPoint, CurveKind},
    transport::TransportState,
};

#[test]
fn transport_advances_only_while_playing() {
    let mut state = TransportState::new(48_000.0);
    state.advance_samples(128);
    assert_eq!(state.sample_position, 0);

    state.play();
    state.advance_samples(128);
    assert_eq!(state.sample_position, 128);

    state.stop();
    state.advance_samples(128);
    assert_eq!(state.sample_position, 128);
}

#[test]
fn automation_linear_interpolation_works() {
    let lane = AutomationLane {
        points: vec![
            AutomationPoint {
                sample_time: 0,
                value: 0.0,
                curve: CurveKind::Linear,
            },
            AutomationPoint {
                sample_time: 100,
                value: 1.0,
                curve: CurveKind::Linear,
            },
        ],
    };

    let v = lane.value_at(50);
    assert!((v - 0.5).abs() < 1e-6);
}
