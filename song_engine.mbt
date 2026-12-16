///|
/// Pure-MoonBit Synthez step engine (`example-synthez/engine.ts` port).

///|
#derive(Eq)
pub(all) struct ScaleKey {
  root : Int32
  scale : String
}

///|
pub(all) struct SongSection {
  name : String
  bars : Int32
  chords : Array[Int32]
  key : ScaleKey
}

///|
pub(all) struct SongNote {
  deg : Int32
  len : Int32
  vel : Double
  acc : Int32
}

///|
pub(all) struct SongPattern {
  steps : Array[Array[SongNote]]
}

///|
pub(all) struct SongClip {
  pattern : Int32
  start : Int32
  len : Int32
  offset : Int32
}

///|
pub(all) struct SongTrack {
  name : String
  kind : String
  instrument : Int32
  kit : Array[Int32]
  patterns : Array[SongPattern]
  clips : Array[SongClip]
}

///|
pub(all) struct SongOsc {
  wave : String
  pitch : Int32
  level : Double
}

///|
pub(all) struct SongInstrument {
  name : String
  osc : Array[SongOsc]
  volume : Double
  filter_type : String
  cutoff : Double
  resonance : Double
  attack : Double
  decay : Double
  sustain : Double
  release : Double
}

///|
pub(all) struct Song {
  title : String
  bpm : Double
  sections : Array[SongSection]
  tracks : Array[SongTrack]
  instruments : Array[SongInstrument]
}

///|
pub(all) struct Sounding {
  track : Int32
  instrument : Int32
  midi : Int32
  vel : Double
  len : Int32
}

///|
pub fn wrap_index(value : Int32, length : Int32) -> Int32 {
  if length <= 0 {
    return 0
  }
  let m = value % length
  if m < 0 {
    m + length
  } else {
    m
  }
}

///|
fn floor_div_pos(value : Int32, denom : Int32) -> Int32 {
  if denom <= 0 {
    return 0
  }
  if value >= 0 {
    value / denom
  } else {
    (value - denom + 1) / denom
  }
}

///|
pub fn seconds_per_step(song : Song) -> Double {
  60.0 / song.bpm / 4.0
}

///|
pub fn song_steps(song : Song) -> Int32 {
  let mut sum = 0
  for s in song.sections {
    sum = sum + s.bars * 16
  }
  sum
}

///|
pub fn section_starts(song : Song) -> Array[Int32] {
  let out : Array[Int32] = []
  let mut step = 0
  for s in song.sections {
    out.push(step)
    step = step + s.bars * 16
  }
  out
}

///|
pub fn key_label(key : ScaleKey) -> String {
  let names = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]
  let name = if key.root >= 0 && key.root < names.length() {
    names[key.root]
  } else {
    "C"
  }
  let code = if key.scale.length() >= 3 {
    key.scale[:3].to_owned().to_upper()
  } else {
    key.scale.to_upper()
  }
  "\{name} \{code}"
}

///|
pub fn section_at_step(song : Song, step : Int32) -> Int32 {
  let starts = section_starts(song)
  let mut index = 0
  for i = 0; i < starts.length(); i = i + 1 {
    if step >= starts[i] {
      index = i
    }
  }
  index
}

///|
fn scale_intervals(scale : String) -> Array[Int32] {
  match scale {
    "major" => [0, 2, 4, 5, 7, 9, 11]
    "dorian" => [0, 2, 3, 5, 7, 9, 10]
    "lydian" => [0, 2, 4, 6, 7, 9, 11]
    "mixolydian" => [0, 2, 4, 5, 7, 9, 10]
    _ => [0, 2, 3, 5, 7, 8, 10]
  }
}

///|
fn kind_octave(kind : String) -> Int32 {
  match kind {
    "lead" | "harmony" | "arp" | "pad" => 5
    "bass" => 2
    _ => 4
  }
}

///|
fn degree_to_midi(key : ScaleKey, octave : Int32, degree : Int32) -> Int32 {
  let scale = scale_intervals(key.scale)
  let wrapped = wrap_index(degree, 7)
  let octaves = floor_div_pos(degree, 7)
  12 * (octave + 1) + key.root + scale[wrapped] + 12 * octaves
}

///|
fn section_and_local(song : Song, step : Int32) -> (SongSection, Int32) {
  let total = song_steps(song)
  let mut cursor = wrap_index(step, total)
  for s in song.sections {
    let span = s.bars * 16
    if cursor < span {
      return (s, cursor)
    }
    cursor = cursor - span
  }
  (song.sections[0], 0)
}

///|
pub fn notes_at(
  song : Song,
  step : Int32,
  muted : Array[Int32],
  solo : Int32?,
) -> Array[Sounding] {
  let length = song_steps(song)
  if length <= 0 || song.sections.length() == 0 {
    return []
  }
  let at = wrap_index(step, length)
  let (section, local_step) = section_and_local(song, at)
  let chord = if section.chords.length() > 0 {
    section.chords[wrap_index(local_step / 16, section.chords.length())]
  } else {
    0
  }
  let drum_midi = [36, 38, 42]
  let out : Array[Sounding] = []
  for track_idx = 0; track_idx < song.tracks.length(); track_idx = track_idx + 1 {
    if muted.contains(track_idx) {
      continue
    }
    match solo {
      Some(sidx) if sidx != track_idx => continue
      _ => ()
    }
    let track = song.tracks[track_idx]
    let mut hit : (SongClip, SongPattern, Int32)? = None
    for clip in track.clips {
      if at >= clip.start && at < clip.start + clip.len {
        if clip.pattern >= 0 && clip.pattern < track.patterns.length() {
          let pat = track.patterns[clip.pattern]
          if pat.steps.length() > 0 {
            let pstep = wrap_index(
              clip.offset + at - clip.start,
              pat.steps.length(),
            )
            hit = Some((clip, pat, pstep))
          }
        }
        break
      }
    }
    match hit {
      None => ()
      Some((clip, pat, pstep)) => {
        let r1 = clip.start + clip.len - at
        let r2 = pat.steps.length() - pstep
        let r3 = length - at
        let remain = if r1 < r2 {
          if r1 < r3 {
            r1
          } else {
            r3
          }
        } else if r2 < r3 {
          r2
        } else {
          r3
        }
        for note in pat.steps[pstep] {
          let len = if note.len < remain { note.len } else { remain }
          let inst = if track.kind == "drums" &&
            note.deg >= 0 &&
            note.deg < track.kit.length() {
            track.kit[note.deg]
          } else {
            track.instrument
          }
          let midi = if track.kind == "drums" {
            if note.deg >= 0 && note.deg < drum_midi.length() {
              drum_midi[note.deg]
            } else {
              36
            }
          } else {
            degree_to_midi(
              section.key,
              kind_octave(track.kind),
              chord + note.deg,
            ) +
            note.acc
          }
          out.push({
            track: track_idx,
            instrument: inst,
            midi,
            vel: note.vel,
            len,
          })
        }
      }
    }
  }
  out
}
