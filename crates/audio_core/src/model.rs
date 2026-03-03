use serde::{Deserialize, Serialize};

use crate::automation::AutomationLane;

pub const PROJECT_FORMAT_VERSION: u32 = 1;

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct Project {
    pub format_version: u32,
    pub name: String,
    pub sample_rate: u32,
    pub tempo_bpm: f64,
    pub tracks: Vec<Track>,
    pub buses: Vec<Bus>,
    pub routes: Vec<Route>,
}

impl Project {
    pub fn new(name: impl Into<String>) -> Self {
        Self {
            format_version: PROJECT_FORMAT_VERSION,
            name: name.into(),
            sample_rate: 48_000,
            tempo_bpm: 120.0,
            tracks: Vec::new(),
            buses: Vec::new(),
            routes: Vec::new(),
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "snake_case")]
pub enum TrackKind {
    Audio,
    Midi,
    Aux,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct Track {
    pub id: String,
    pub name: String,
    pub kind: TrackKind,
    pub clips: Vec<Clip>,
    pub plugins: Vec<PluginRef>,
    pub automation: Vec<AutomationTarget>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "snake_case")]
pub enum ClipKind {
    Audio,
    Midi,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct Clip {
    pub id: String,
    pub kind: ClipKind,
    pub start_samples: u64,
    pub duration_samples: u64,
    pub source: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "snake_case")]
pub enum PluginType {
    Auv2,
    Auv3,
    Vst3,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct PluginRef {
    pub id: String,
    pub manufacturer: String,
    pub version: String,
    pub plugin_type: PluginType,
    pub state_blob_path: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct AutomationTarget {
    pub param_id: String,
    pub lane: AutomationLane,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct Bus {
    pub id: String,
    pub name: String,
    pub channels: u16,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct Route {
    pub source_id: String,
    pub destination_id: String,
    pub gain_db: f32,
}
