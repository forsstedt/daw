#[derive(Debug, Clone, Copy, PartialEq)]
pub struct TransportState {
    pub bpm: f64,
    pub sample_rate: f64,
    pub sample_position: u64,
    pub playing: bool,
}

impl TransportState {
    pub fn new(sample_rate: f64) -> Self {
        Self {
            bpm: 120.0,
            sample_rate,
            sample_position: 0,
            playing: false,
        }
    }

    pub fn play(&mut self) {
        self.playing = true;
    }

    pub fn stop(&mut self) {
        self.playing = false;
    }

    pub fn seek_samples(&mut self, sample_position: u64) {
        self.sample_position = sample_position;
    }

    pub fn advance_samples(&mut self, n: u64) {
        if self.playing {
            self.sample_position = self.sample_position.saturating_add(n);
        }
    }

    pub fn samples_per_beat(&self) -> f64 {
        self.sample_rate * 60.0 / self.bpm
    }

    pub fn ppq_position(&self) -> f64 {
        self.sample_position as f64 / self.samples_per_beat()
    }
}
