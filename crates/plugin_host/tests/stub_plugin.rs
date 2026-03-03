use plugin_host::{PluginDescriptor, PluginInstance, PluginType, ProcessContext, StubPlugin};

#[test]
fn stub_plugin_passthrough_copies_samples() {
    let mut plugin = StubPlugin::new(PluginDescriptor {
        id: "stub".to_owned(),
        vendor: "daw".to_owned(),
        version: "0.1.0".to_owned(),
        plugin_type: PluginType::Auv2,
        inputs: 1,
        outputs: 1,
        latency_samples: 0,
        supports_midi: false,
    });

    let in_data = vec![0.1_f32, 0.2, -0.5, 1.0];
    let mut out_data = vec![0.0_f32; 4];

    let ctx = ProcessContext {
        tempo: 120.0,
        time_sig_num: 4,
        time_sig_den: 4,
        ppq_position: 0.0,
        sample_position: 0,
        playing: true,
    };

    plugin
        .process(&ctx, &[&in_data], &mut [&mut out_data])
        .unwrap();

    assert_eq!(in_data, out_data);
}
