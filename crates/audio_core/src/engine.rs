use crossbeam_channel::{Receiver, Sender, TryRecvError};
use serde::{Deserialize, Serialize};

use crate::{
    model::{Clip, Project, Track, TrackKind, PROJECT_FORMAT_VERSION},
    transport::TransportState,
};

#[derive(Debug, Clone, Copy, Serialize, Deserialize, PartialEq)]
pub struct AudioDeviceConfig {
    pub sample_rate: u32,
    pub buffer_size: u32,
    pub input_channels: u16,
    pub output_channels: u16,
}

impl Default for AudioDeviceConfig {
    fn default() -> Self {
        Self {
            sample_rate: 48_000,
            buffer_size: 128,
            input_channels: 2,
            output_channels: 2,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
#[serde(tag = "type", content = "payload", rename_all = "snake_case")]
pub enum EngineCommand {
    Play,
    Stop,
    SeekSamples(u64),
    SetTempo(f64),
    LoadProject(Project),
    ArmTrack {
        track_id: String,
        armed: bool,
    },
    InsertPlugin {
        track_id: String,
        plugin_id: String,
        plugin_type: String,
    },
    CreateTrack {
        track_id: String,
        name: String,
        kind: TrackKind,
    },
    RenameTrack {
        track_id: String,
        name: String,
    },
    DeleteTrack {
        track_id: String,
    },
    InsertClip {
        track_id: String,
        clip: Clip,
    },
    MoveClip {
        track_id: String,
        clip_id: String,
        start_samples: u64,
    },
    TrimClip {
        track_id: String,
        clip_id: String,
        duration_samples: u64,
    },
    DeleteClip {
        track_id: String,
        clip_id: String,
    },
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
#[serde(tag = "type", content = "payload", rename_all = "snake_case")]
pub enum EngineEvent {
    TransportUpdate {
        sample_position: u64,
        ppq_position: f64,
        playing: bool,
    },
    XRun,
    PluginCrash {
        plugin_id: String,
        reason: String,
    },
    CommandRejected {
        reason: String,
    },
    ProjectUpdated {
        project_json: String,
    },
}

#[derive(Debug, Clone, Copy, PartialEq)]
pub struct AudioCallbackMetrics {
    pub frames: usize,
    pub xrun: bool,
}

pub struct Engine {
    config: AudioDeviceConfig,
    transport: TransportState,
    command_rx: Receiver<EngineCommand>,
    event_tx: Sender<EngineEvent>,
    current_project: Option<Project>,
}

impl Engine {
    pub fn new(
        config: AudioDeviceConfig,
        command_rx: Receiver<EngineCommand>,
        event_tx: Sender<EngineEvent>,
    ) -> Self {
        Self {
            config,
            transport: TransportState::new(config.sample_rate as f64),
            command_rx,
            event_tx,
            current_project: None,
        }
    }

    pub fn process_control(&mut self) {
        loop {
            match self.command_rx.try_recv() {
                Ok(cmd) => self.apply_command(cmd),
                Err(TryRecvError::Empty) => break,
                Err(TryRecvError::Disconnected) => break,
            }
        }
    }

    pub fn tick(&mut self, samples: u64) {
        self.transport.advance_samples(samples);
        self.emit_transport_event();
    }

    pub fn load_project_json(&mut self, project_json: &str) -> Result<(), String> {
        let project: Project =
            serde_json::from_str(project_json).map_err(|err| format!("invalid project json: {err}"))?;
        self.load_project(project)
    }

    pub fn export_project_json(&self) -> Option<String> {
        self.current_project
            .as_ref()
            .and_then(|project| serde_json::to_string_pretty(project).ok())
    }

    /// Realtime-safe callback entrypoint for block processing.
    /// Current bootstrap path performs passthrough mixing and transport progression.
    pub fn process_audio_block(
        &mut self,
        inputs: &[&[f32]],
        outputs: &mut [&mut [f32]],
        frames: usize,
    ) -> AudioCallbackMetrics {
        let mut xrun = false;

        if frames != self.config.buffer_size as usize {
            xrun = true;
            let _ = self.event_tx.send(EngineEvent::XRun);
        }

        for (in_ch, out_ch) in inputs.iter().zip(outputs.iter_mut()) {
            if in_ch.len() < frames || out_ch.len() < frames {
                xrun = true;
                let _ = self.event_tx.send(EngineEvent::XRun);
                continue;
            }

            out_ch[..frames].copy_from_slice(&in_ch[..frames]);
        }

        self.transport.advance_samples(frames as u64);
        self.emit_transport_event();

        AudioCallbackMetrics { frames, xrun }
    }

    fn emit_transport_event(&self) {
        let _ = self.event_tx.send(EngineEvent::TransportUpdate {
            sample_position: self.transport.sample_position,
            ppq_position: self.transport.ppq_position(),
            playing: self.transport.playing,
        });
    }

    fn apply_command(&mut self, cmd: EngineCommand) {
        match cmd {
            EngineCommand::Play => self.transport.play(),
            EngineCommand::Stop => self.transport.stop(),
            EngineCommand::SeekSamples(pos) => self.transport.seek_samples(pos),
            EngineCommand::SetTempo(bpm) => {
                if bpm > 0.0 {
                    self.transport.bpm = bpm;
                } else {
                    let _ = self.event_tx.send(EngineEvent::CommandRejected {
                        reason: "Tempo must be > 0".to_owned(),
                    });
                }
            }
            EngineCommand::LoadProject(project) => {
                let _ = self.load_project(project);
            }
            EngineCommand::ArmTrack { .. } => {}
            EngineCommand::InsertPlugin { .. } => {}
            EngineCommand::CreateTrack {
                track_id,
                name,
                kind,
            } => {
                let result = self.with_project_mut(|project| {
                    if project.tracks.iter().any(|t| t.id == track_id) {
                        return Err(format!("track_id already exists: {track_id}"));
                    }
                    project.tracks.push(Track {
                        id: track_id,
                        name,
                        kind,
                        clips: Vec::new(),
                        plugins: Vec::new(),
                        automation: Vec::new(),
                    });
                    Ok(())
                });
                self.handle_project_mutation_result(result);
            }
            EngineCommand::RenameTrack { track_id, name } => {
                let result = self.with_project_mut(|project| {
                    let Some(track) = project.tracks.iter_mut().find(|t| t.id == track_id) else {
                        return Err(format!("track not found: {track_id}"));
                    };
                    track.name = name;
                    Ok(())
                });
                self.handle_project_mutation_result(result);
            }
            EngineCommand::DeleteTrack { track_id } => {
                let result = self.with_project_mut(|project| {
                    let before = project.tracks.len();
                    project.tracks.retain(|t| t.id != track_id);
                    if project.tracks.len() == before {
                        return Err(format!("track not found: {track_id}"));
                    }
                    Ok(())
                });
                self.handle_project_mutation_result(result);
            }
            EngineCommand::InsertClip { track_id, clip } => {
                let result = self.with_project_mut(|project| {
                    if clip.duration_samples == 0 {
                        return Err("clip duration_samples must be > 0".to_owned());
                    }
                    let Some(track) = project.tracks.iter_mut().find(|t| t.id == track_id) else {
                        return Err(format!("track not found: {track_id}"));
                    };
                    if track.clips.iter().any(|c| c.id == clip.id) {
                        return Err(format!("clip_id already exists on track: {}", clip.id));
                    }
                    track.clips.push(clip);
                    Ok(())
                });
                self.handle_project_mutation_result(result);
            }
            EngineCommand::MoveClip {
                track_id,
                clip_id,
                start_samples,
            } => {
                let result = self.with_project_mut(|project| {
                    let Some(track) = project.tracks.iter_mut().find(|t| t.id == track_id) else {
                        return Err(format!("track not found: {track_id}"));
                    };
                    let Some(clip) = track.clips.iter_mut().find(|c| c.id == clip_id) else {
                        return Err(format!("clip not found: {clip_id}"));
                    };
                    clip.start_samples = start_samples;
                    Ok(())
                });
                self.handle_project_mutation_result(result);
            }
            EngineCommand::TrimClip {
                track_id,
                clip_id,
                duration_samples,
            } => {
                let result = self.with_project_mut(|project| {
                    if duration_samples == 0 {
                        return Err("duration_samples must be > 0".to_owned());
                    }
                    let Some(track) = project.tracks.iter_mut().find(|t| t.id == track_id) else {
                        return Err(format!("track not found: {track_id}"));
                    };
                    let Some(clip) = track.clips.iter_mut().find(|c| c.id == clip_id) else {
                        return Err(format!("clip not found: {clip_id}"));
                    };
                    clip.duration_samples = duration_samples;
                    Ok(())
                });
                self.handle_project_mutation_result(result);
            }
            EngineCommand::DeleteClip { track_id, clip_id } => {
                let result = self.with_project_mut(|project| {
                    let Some(track) = project.tracks.iter_mut().find(|t| t.id == track_id) else {
                        return Err(format!("track not found: {track_id}"));
                    };
                    let before = track.clips.len();
                    track.clips.retain(|c| c.id != clip_id);
                    if track.clips.len() == before {
                        return Err(format!("clip not found: {clip_id}"));
                    }
                    Ok(())
                });
                self.handle_project_mutation_result(result);
            }
        }
    }

    fn load_project(&mut self, project: Project) -> Result<(), String> {
        if project.format_version != PROJECT_FORMAT_VERSION {
            let reason = format!(
                "unsupported project format_version={}, expected {}",
                project.format_version, PROJECT_FORMAT_VERSION
            );
            let _ = self
                .event_tx
                .send(EngineEvent::CommandRejected { reason: reason.clone() });
            return Err(reason);
        }

        self.transport.bpm = project.tempo_bpm;
        self.current_project = Some(project);
        self.emit_project_updated();
        Ok(())
    }

    fn with_project_mut<F>(&mut self, mutator: F) -> Result<(), String>
    where
        F: FnOnce(&mut Project) -> Result<(), String>,
    {
        if self.current_project.is_none() {
            self.current_project = Some(Project::new("Untitled"));
        }
        let project = self
            .current_project
            .as_mut()
            .expect("project must exist after lazy initialization");
        mutator(project)
    }

    fn handle_project_mutation_result(&mut self, result: Result<(), String>) {
        if let Err(reason) = result {
            let _ = self.event_tx.send(EngineEvent::CommandRejected { reason });
            return;
        }
        self.emit_project_updated();
    }

    fn emit_project_updated(&self) {
        if let Some(project_json) = self.export_project_json() {
            let _ = self.event_tx.send(EngineEvent::ProjectUpdated { project_json });
        }
    }
}
