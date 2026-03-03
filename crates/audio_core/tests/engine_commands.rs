use audio_core::{AudioDeviceConfig, Engine, EngineCommand, EngineEvent};
use crossbeam_channel::unbounded;

#[test]
fn play_tick_emits_transport_update() {
    let (cmd_tx, cmd_rx) = unbounded();
    let (evt_tx, evt_rx) = unbounded();

    let mut engine = Engine::new(AudioDeviceConfig::default(), cmd_rx, evt_tx);

    cmd_tx.send(EngineCommand::Play).unwrap();
    engine.process_control();
    engine.tick(128);

    let event = evt_rx.try_recv().unwrap();
    match event {
        EngineEvent::TransportUpdate {
            sample_position,
            playing,
            ..
        } => {
            assert_eq!(sample_position, 128);
            assert!(playing);
        }
        _ => panic!("unexpected event kind"),
    }
}

#[test]
fn invalid_tempo_is_rejected() {
    let (cmd_tx, cmd_rx) = unbounded();
    let (evt_tx, evt_rx) = unbounded();

    let mut engine = Engine::new(AudioDeviceConfig::default(), cmd_rx, evt_tx);

    cmd_tx.send(EngineCommand::SetTempo(0.0)).unwrap();
    engine.process_control();

    let event = evt_rx.try_recv().unwrap();
    match event {
        EngineEvent::CommandRejected { reason } => {
            assert!(reason.contains("Tempo"));
        }
        _ => panic!("expected rejection"),
    }
}
