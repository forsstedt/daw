use serde::{Deserialize, Serialize};
use thiserror::Error;

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "snake_case")]
pub enum PluginType {
    Auv2,
    Auv3,
    Vst3,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct PluginDescriptor {
    pub id: String,
    pub vendor: String,
    pub version: String,
    pub plugin_type: PluginType,
    pub inputs: u16,
    pub outputs: u16,
    pub latency_samples: u32,
    pub supports_midi: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct ProcessContext {
    pub tempo: f64,
    pub time_sig_num: u8,
    pub time_sig_den: u8,
    pub ppq_position: f64,
    pub sample_position: u64,
    pub playing: bool,
}

#[derive(Debug, Error)]
pub enum HostError {
    #[error("plugin process is unavailable")]
    ProcessUnavailable,
    #[error("unsupported operation: {0}")]
    Unsupported(&'static str),
}

pub trait PluginInstance: Send {
    fn descriptor(&self) -> &PluginDescriptor;
    fn prepare(&mut self, sample_rate: f64, block_size: usize) -> Result<(), HostError>;
    fn set_parameter(&mut self, param_id: &str, value: f32) -> Result<(), HostError>;
    fn get_state(&self) -> Result<Vec<u8>, HostError>;
    fn set_state(&mut self, state: &[u8]) -> Result<(), HostError>;
    fn process(
        &mut self,
        context: &ProcessContext,
        audio_in: &[&[f32]],
        audio_out: &mut [&mut [f32]],
    ) -> Result<(), HostError>;
}

pub struct StubPlugin {
    descriptor: PluginDescriptor,
}

impl StubPlugin {
    pub fn new(descriptor: PluginDescriptor) -> Self {
        Self { descriptor }
    }
}

impl PluginInstance for StubPlugin {
    fn descriptor(&self) -> &PluginDescriptor {
        &self.descriptor
    }

    fn prepare(&mut self, _sample_rate: f64, _block_size: usize) -> Result<(), HostError> {
        Ok(())
    }

    fn set_parameter(&mut self, _param_id: &str, _value: f32) -> Result<(), HostError> {
        Ok(())
    }

    fn get_state(&self) -> Result<Vec<u8>, HostError> {
        Ok(Vec::new())
    }

    fn set_state(&mut self, _state: &[u8]) -> Result<(), HostError> {
        Ok(())
    }

    fn process(
        &mut self,
        _context: &ProcessContext,
        audio_in: &[&[f32]],
        audio_out: &mut [&mut [f32]],
    ) -> Result<(), HostError> {
        for (in_ch, out_ch) in audio_in.iter().zip(audio_out.iter_mut()) {
            for (i, sample) in in_ch.iter().enumerate() {
                out_ch[i] = *sample;
            }
        }
        Ok(())
    }
}
