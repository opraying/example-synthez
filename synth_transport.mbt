///|
/// Pure-MoonBit W3C Web Audio 1.1 polyphonic synth transport (`opraying/webaudio/WebAudio`).
/// Runs identically on `native` (headless unless the host passes a device-backed `ctx`)
/// and `js` (direct browser `window.AudioContext` pass-through via `@WebAudioBrowser`).

///|
pub fn midi_hz(midi : Int32) -> Double {
  440.0 * @math.pow(2.0, (midi - 69).to_double() / 12.0)
}

///|
pub fn cutoff_hz(norm : Double) -> Double {
  let c = if norm < 0.0 { 0.0 } else if norm > 1.0 { 1.0 } else { norm }
  80.0 * @math.pow(250.0, c)
}

///|
fn osc_type_from_str(wave : String) -> @WebAudio.OscillatorType {
  match wave {
    "square" => Square
    "sawtooth" | "table" => Sawtooth
    "triangle" => Triangle
    _ => Sine
  }
}

///|
fn biquad_type_from_str(kind : String) -> @WebAudio.BiquadFilterType {
  match kind {
    "highpass" => Highpass
    "bandpass" => Bandpass
    _ => Lowpass
  }
}

///|
fn clamp_double(v : Double, lo : Double, hi : Double) -> Double {
  if v < lo {
    lo
  } else if v > hi {
    hi
  } else {
    v
  }
}

///|
pub struct SynthTransport {
  song : Song
  ctx : @WebAudio.AudioContext
  master : @WebAudio.GainNode
  compressor : @WebAudio.DynamicsCompressorNode
  analyser : @WebAudio.AnalyserNode
  analyser_buf : FixedArray[Float]
  mut playing : Bool
  mut playhead : Double
  mut scheduled_step : Int32
  mut triggered_notes : Int32
}

///|
pub fn SynthTransport::new(
  song : Song,
  ctx? : @WebAudio.AudioContext,
) -> SynthTransport raise @WebAudio.AudioError {
  let c = match ctx {
    Some(existing) => existing
    // Headless software backend unless the host hands in an OS/browser-backed
    // context (caps no longer exposes a process-wide AudioContext factory).
    None => @WebAudio.AudioContext::new(sample_rate=48000.0, channels=2)
  }
  let master = c.create_gain()
  master.gain().set_value(0.85)
  let compressor = c.create_dynamics_compressor()
  compressor.threshold().set_value(-14.0)
  compressor.ratio().set_value(4.0)
  let analyser = c.create_analyser()
  analyser.set_fft_size(256)
  master.connect(compressor)
  compressor.connect(analyser)
  analyser.connect(c.destination())
  {
    song,
    ctx: c,
    master,
    compressor,
    analyser,
    analyser_buf: FixedArray::make(256, Float::from_double(0.0)),
    playing: false,
    playhead: 0.0,
    scheduled_step: -1,
    triggered_notes: 0,
  }
}

///|
pub fn SynthTransport::close(self : SynthTransport) -> Unit {
  self.playing = false
  self.ctx.close_sync()
}

///|
pub fn SynthTransport::toggle(self : SynthTransport) -> Bool {
  self.playing = !self.playing
  if self.playing {
    self.ctx.resume_sync() catch {
      _ => ()
    }
  } else {
    self.scheduled_step = -1
  }
  self.playing
}

///|
pub fn SynthTransport::seek(self : SynthTransport, step : Double) -> Unit {
  let total = song_steps(self.song)
  if total <= 0 {
    self.playhead = 0.0
    self.scheduled_step = -1
    return
  }
  let s = wrap_index(step.floor().to_int(), total)
  self.playhead = s.to_double()
  self.scheduled_step = -1
}

///|
fn schedule_voice(
  base : @WebAudio.BaseAudioContext,
  bus : @WebAudio.GainNode,
  inst : SongInstrument,
  midi : Int32,
  vel : Double,
  dur_sec : Double,
  start_time : Double,
) -> Unit {
  let filter = base.create_biquad_filter()
  filter.set_type(biquad_type_from_str(inst.filter_type))
  filter.frequency().set_value(cutoff_hz(inst.cutoff))
  filter.q().set_value(0.7 + inst.resonance * 12.0)

  let env = base.create_gain()
  let peak = clamp_double(vel * inst.volume * 0.28, 0.0002, 1.0)
  let atk = if inst.attack > 0.002 { inst.attack } else { 0.002 }
  let dec = if inst.decay > 0.01 { inst.decay } else { 0.01 }
  let sus_lvl = clamp_double(
    peak * clamp_double(inst.sustain, 0.05, 1.0),
    0.0002,
    peak,
  )
  let min_hold = start_time + atk + dec
  let raw_end = start_time + (if dur_sec > 0.04 { dur_sec } else { 0.04 })
  let hold_end = if raw_end > min_hold { raw_end } else { min_hold }
  let rel_end = hold_end +
    (if inst.release > 0.02 { inst.release } else { 0.02 })

  let gain_param = env.gain()
  gain_param.set_value(0.0001)
  try {
    ignore(gain_param.set_value_at_time(0.0001, start_time))
    ignore(gain_param.linear_ramp_to_value_at_time(peak, start_time + atk))
    ignore(
      gain_param.linear_ramp_to_value_at_time(sus_lvl, start_time + atk + dec),
    )
    ignore(gain_param.set_value_at_time(sus_lvl, hold_end))
    ignore(gain_param.exponential_ramp_to_value_at_time(0.0001, rel_end))
  } catch {
    _ => gain_param.set_value(peak)
  }

  filter.connect(env)
  env.connect(bus)

  for osc_spec in inst.osc {
    let osc = base.create_oscillator()
    osc.set_type(osc_type_from_str(osc_spec.wave))
    osc.frequency().set_value(midi_hz(midi + osc_spec.pitch))
    let osc_gain = base.create_gain()
    osc_gain.gain().set_value(osc_spec.level)
    osc.connect(osc_gain)
    osc_gain.connect(filter)
    osc.start(when=start_time) catch {
      _ => ()
    }
    osc.stop(when=rel_end + 0.01) catch {
      _ => ()
    }
  }
}

///|
pub fn SynthTransport::trigger_note(
  self : SynthTransport,
  inst_idx : Int32,
  midi : Int32,
  vel : Double,
  dur_sec : Double,
) -> Unit {
  if inst_idx < 0 || inst_idx >= self.song.instruments.length() {
    return
  }
  let inst = self.song.instruments[inst_idx]
  schedule_voice(
    self.ctx.as_base(),
    self.master,
    inst,
    midi,
    vel,
    dur_sec,
    self.ctx.current_time(),
  )
  self.triggered_notes = self.triggered_notes + 1
}

///|
pub fn SynthTransport::audition(
  self : SynthTransport,
  inst_idx : Int32,
  midi~ : Int32 = 60,
) -> Unit {
  self.ctx.resume_sync() catch {
    _ => ()
  }
  self.trigger_note(inst_idx, midi, 0.85, 0.35)
}

///|
pub fn SynthTransport::pump(
  self : SynthTransport,
  dt_ms : Double,
  muted : Array[Int32],
  solo : Int32?,
) -> Array[Sounding] {
  if !self.playing {
    return []
  }
  let step_sec = seconds_per_step(self.song)
  if dt_ms > 0.0 {
    let adv = dt_ms / 1000.0 / step_sec
    let total = song_steps(self.song).to_double()
    if total > 0.0 {
      let mut next = self.playhead + adv
      while next >= total {
        next = next - total
      }
      self.playhead = next
    }
  }
  let cur_step = self.playhead.floor().to_int()
  if cur_step == self.scheduled_step {
    return []
  }
  self.scheduled_step = cur_step
  let notes = notes_at(self.song, cur_step, muted, solo)
  for n in notes {
    self.trigger_note(n.instrument, n.midi, n.vel, n.len.to_double() * step_sec)
  }
  notes
}

///|
/// Pump `frames` worth of 128-frame quanta through the live W3C `AudioContext`
/// and read peak amplitude from the master `AnalyserNode` (`0.0 .. 1.0+`).
pub fn SynthTransport::render_peak(
  self : SynthTransport,
  frames : Int32,
) -> Double {
  self.ctx.resume_sync() catch {
    _ => ()
  }
  let quanta = {
    let q = (frames + 127) / 128
    if q > 0 {
      q
    } else {
      1
    }
  }
  ignore(self.ctx.pump(max_quanta=quanta))
  self.analyser.get_float_time_domain_data(self.analyser_buf)
  let mut peak = 0.0
  for i = 0; i < self.analyser_buf.length(); i = i + 1 {
    let a = self.analyser_buf[i].to_double().abs()
    if a > peak {
      peak = a
    }
  }
  peak
}

///|
/// Deterministically render a song step via W3C `OfflineAudioContext` and
/// return stereo peak amplitude `(0.0 .. 1.0+)`.
pub fn render_step_offline_peak(
  song : Song,
  step : Int32,
  frames~ : Int32 = 512,
) -> Double raise @WebAudio.AudioError {
  let offline = @WebAudio.OfflineAudioContext::new(
    number_of_channels=2,
    length=frames,
    sample_rate=48000.0,
  )
  let master = offline.create_gain()
  master.gain().set_value(0.85)
  master.connect(offline.destination())
  let step_sec = seconds_per_step(song)
  let notes = notes_at(song, step, [], None)
  for n in notes {
    if n.instrument >= 0 && n.instrument < song.instruments.length() {
      schedule_voice(
        offline.as_base(),
        master,
        song.instruments[n.instrument],
        n.midi,
        n.vel,
        n.len.to_double() * step_sec,
        0.0,
      )
    }
  }
  let buf = offline.start_rendering_sync()
  let mut peak = 0.0
  for ch = 0; ch < buf.number_of_channels(); ch = ch + 1 {
    let plane = buf.get_channel_data(ch)
    for i = 0; i < plane.length(); i = i + 1 {
      let a = plane[i].to_double().abs()
      if a > peak {
        peak = a
      }
    }
  }
  peak
}
