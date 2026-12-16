///|
/// Black Glass (ktiays Remake) score, section catalog, tracks & instruments.

///|
fn make_pulse_lead_pattern() -> SongPattern {
  let steps : Array[Array[SongNote]] = []
  for s = 0; s < 16; s = s + 1 {
    if s % 4 == 0 {
      steps.push([{ deg: s / 4, len: 3, vel: 0.85, acc: 0, }])
    } else {
      steps.push([])
    }
  }
  { steps, }
}

///|
fn make_bass_pattern() -> SongPattern {
  let steps : Array[Array[SongNote]] = []
  for s = 0; s < 16; s = s + 1 {
    if s % 2 == 0 {
      steps.push([{ deg: 0, len: 2, vel: 0.9, acc: 0, }])
    } else {
      steps.push([])
    }
  }
  { steps, }
}

///|
fn make_drum_pattern() -> SongPattern {
  let steps : Array[Array[SongNote]] = []
  for s = 0; s < 16; s = s + 1 {
    let notes : Array[SongNote] = []
    if s % 4 == 0 {
      notes.push({ deg: 0, len: 1, vel: 0.95, acc: 0, })
    }
    if s % 8 == 4 {
      notes.push({ deg: 1, len: 1, vel: 0.8, acc: 0, })
    }
    if s % 2 == 1 {
      notes.push({ deg: 2, len: 1, vel: 0.65, acc: 0, })
    }
    steps.push(notes)
  }
  { steps, }
}

///|
pub fn black_glass_song() -> Song {
  let ab_lydian : ScaleKey = { root: 8, scale: "lydian", }
  let ab_minor : ScaleKey = { root: 8, scale: "minor", }
  let sections : Array[SongSection] = [
    { name: "Opening", bars: 2, chords: [0, 3], key: ab_lydian, },
    { name: "Pulse", bars: 8, chords: [0, 5, 3, 4], key: ab_lydian, },
    { name: "Pressure", bars: 8, chords: [0, 4, 5, 2], key: ab_minor, },
    { name: "Signal", bars: 8, chords: [0, 3, 4, 5], key: ab_lydian, },
    { name: "Peak", bars: 8, chords: [0, 5, 4, 3], key: ab_lydian, },
    { name: "Drive", bars: 8, chords: [0, 2, 5, 4], key: ab_minor, },
    { name: "Break", bars: 2, chords: [5, 3], key: ab_lydian, },
    { name: "Groove", bars: 12, chords: [0, 3, 5, 4], key: ab_lydian, },
    { name: "Return", bars: 4, chords: [0, 4], key: ab_lydian, },
    { name: "Outro", bars: 4, chords: [0, 0], key: ab_lydian, },
  ]
  let lead_pat = make_pulse_lead_pattern()
  let bass_pat = make_bass_pattern()
  let drum_pat = make_drum_pattern()
  let tracks : Array[SongTrack] = [
    {
      name: "Soft Pulse",
      kind: "lead",
      instrument: 0,
      kit: [],
      patterns: [lead_pat],
      clips: [{ pattern: 0, start: 32, len: 256, offset: 0, }],
    },
    {
      name: "Bright Unison Lead",
      kind: "lead",
      instrument: 1,
      kit: [],
      patterns: [lead_pat],
      clips: [{ pattern: 0, start: 160, len: 256, offset: 0, }],
    },
    {
      name: "Warm Poly Synth",
      kind: "chords",
      instrument: 2,
      kit: [],
      patterns: [lead_pat],
      clips: [{ pattern: 0, start: 32, len: 256, offset: 0, }],
    },
    {
      name: "Resonant Poly",
      kind: "pad",
      instrument: 3,
      kit: [],
      patterns: [lead_pat],
      clips: [{ pattern: 0, start: 160, len: 128, offset: 0, }],
    },
    {
      name: "Deep Resonant Bass",
      kind: "bass",
      instrument: 4,
      kit: [],
      patterns: [bass_pat],
      clips: [{ pattern: 0, start: 32, len: 512, offset: 0, }],
    },
    {
      name: "Drum Kit",
      kind: "drums",
      instrument: 5,
      kit: [5, 6, 7],
      patterns: [drum_pat],
      clips: [{ pattern: 0, start: 160, len: 512, offset: 0, }],
    },
  ]
  let instruments : Array[SongInstrument] = [
    {
      name: "Soft Pulse",
      osc: [
        { wave: "sine", pitch: 0, level: 0.85, },
        { wave: "square", pitch: 0, level: 0.22, },
      ],
      volume: 0.8,
      filter_type: "lowpass",
      cutoff: 0.43,
      resonance: 0.05,
      attack: 0.04,
      decay: 0.24,
      sustain: 0.68,
      release: 0.17,
    },
    {
      name: "Bright Unison Lead",
      osc: [
        { wave: "sawtooth", pitch: 0, level: 0.7, },
        { wave: "sawtooth", pitch: 12, level: 0.55, },
      ],
      volume: 0.75,
      filter_type: "lowpass",
      cutoff: 0.84,
      resonance: 0.2,
      attack: 0.01,
      decay: 0.2,
      sustain: 0.8,
      release: 0.2,
    },
    {
      name: "Warm Poly Synth",
      osc: [
        { wave: "sawtooth", pitch: 0, level: 0.6, },
        { wave: "triangle", pitch: 0, level: 0.4, },
      ],
      volume: 0.7,
      filter_type: "lowpass",
      cutoff: 0.49,
      resonance: 0.12,
      attack: 0.02,
      decay: 0.3,
      sustain: 0.7,
      release: 0.3,
    },
    {
      name: "Resonant Poly",
      osc: [
        { wave: "square", pitch: 0, level: 0.5, },
        { wave: "sine", pitch: 12, level: 0.35, },
      ],
      volume: 0.65,
      filter_type: "lowpass",
      cutoff: 0.22,
      resonance: 0.45,
      attack: 0.01,
      decay: 0.4,
      sustain: 0.55,
      release: 0.25,
    },
    {
      name: "Deep Resonant Bass",
      osc: [
        { wave: "triangle", pitch: 0, level: 0.9, },
        { wave: "sine", pitch: -12, level: 0.4, },
      ],
      volume: 0.9,
      filter_type: "lowpass",
      cutoff: 0.25,
      resonance: 0.3,
      attack: 0.01,
      decay: 0.2,
      sustain: 0.75,
      release: 0.15,
    },
    {
      name: "Kick",
      osc: [{ wave: "sine", pitch: -24, level: 1.0, }],
      volume: 1.0,
      filter_type: "lowpass",
      cutoff: 0.9,
      resonance: 0.0,
      attack: 0.005,
      decay: 0.2,
      sustain: 0.0,
      release: 0.1,
    },
    {
      name: "Snare",
      osc: [{ wave: "triangle", pitch: 0, level: 0.7, }],
      volume: 0.85,
      filter_type: "bandpass",
      cutoff: 0.55,
      resonance: 0.2,
      attack: 0.005,
      decay: 0.15,
      sustain: 0.0,
      release: 0.08,
    },
    {
      name: "Hat",
      osc: [{ wave: "square", pitch: 24, level: 0.6, }],
      volume: 0.6,
      filter_type: "highpass",
      cutoff: 0.81,
      resonance: 0.05,
      attack: 0.002,
      decay: 0.08,
      sustain: 0.0,
      release: 0.05,
    },
  ]
  {
    title: "Black Glass (ktiays Remake)",
    bpm: 126.0,
    sections,
    tracks,
    instruments,
  }
}
