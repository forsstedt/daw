use audio_core::{AudioDeviceConfig, Engine, EngineCommand, EngineEvent};
use crossbeam_channel::unbounded;

#[test]
fn callback_copies_audio_and_advances_transport_when_playing() {
    let (cmd_tx, cmd_rx) = unbounded();
    let (evt_tx, evt_rx) = unbounded();
    let mut engine = Engine::new(
        AudioDeviceConfig {
            buffer_size: 4,
            ..AudioDeviceConfig::default()
        },
        cmd_rx,
        evt_tx,
    );

    cmd_tx.send(EngineCommand::Play).unwrap();
    engine.process_control();

    let input = vec![0.1_f32, -0.2, 0.3, 0.4];
    let mut output = vec![0.0_f32; 4];

    let metrics = engine.process_audio_block(&[&input], &mut [&mut output], 4);
    assert!(!metrics.xrun);
    assert_eq!(output, input);

    let events: Vec<_> = evt_rx.try_iter().collect();
    let has_transport = events.into_iter().any(|evt| {
        matches!(
            evt,
            EngineEvent::TransportUpdate {
                sample_position: 4,
                playing: true,
                ..
            }
        )
    });
    assert!(has_transport);
}

#[test]
fn callback_emits_xrun_on_buffer_mismatch() {
    let (_cmd_tx, cmd_rx) = unbounded();
    let (evt_tx, evt_rx) = unbounded();
    let mut engine = Engine::new(AudioDeviceConfig::default(), cmd_rx, evt_tx);

    let input = vec![0.1_f32; 32];
    let mut output = vec![0.0_f32; 32];

    let metrics = engine.process_audio_block(&[&input], &mut [&mut output], 32);
    assert!(metrics.xrun);

    let events: Vec<_> = evt_rx.try_iter().collect();
    assert!(events.iter().any(|e| matches!(e, EngineEvent::XRun)));
}
