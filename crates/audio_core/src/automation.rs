use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, Serialize, Deserialize, PartialEq)]
pub enum CurveKind {
    Step,
    Linear,
}

#[derive(Debug, Clone, Copy, Serialize, Deserialize, PartialEq)]
pub struct AutomationPoint {
    pub sample_time: u64,
    pub value: f32,
    pub curve: CurveKind,
}

#[derive(Debug, Default, Clone, Serialize, Deserialize, PartialEq)]
pub struct AutomationLane {
    pub points: Vec<AutomationPoint>,
}

impl AutomationLane {
    pub fn value_at(&self, sample_time: u64) -> f32 {
        if self.points.is_empty() {
            return 0.0;
        }

        let mut prev = self.points[0];
        if sample_time <= prev.sample_time {
            return prev.value;
        }

        for point in self.points.iter().copied().skip(1) {
            if sample_time <= point.sample_time {
                return match point.curve {
                    CurveKind::Step => prev.value,
                    CurveKind::Linear => {
                        let span = (point.sample_time - prev.sample_time) as f32;
                        if span == 0.0 {
                            point.value
                        } else {
                            let t = (sample_time - prev.sample_time) as f32 / span;
                            prev.value + (point.value - prev.value) * t
                        }
                    }
                };
            }
            prev = point;
        }

        prev.value
    }
}
