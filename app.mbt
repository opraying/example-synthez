///|
/// Synthez workstation UI built on `@tea` + W3C `@WebAudio.AudioContext` (`native+js`).

///|
pub(all) enum SynthezMsg {
  TogglePlay
  StepAdvance
  ToggleMute(Int32)
  ToggleSolo(Int32)
  SelectInstrument(Int32)
  SetPage(Int32) // 0=Arrangement, 1=Instruments
  SeekSection(Int32)
  AuditionNote(Int32)
  ZoomTimeline(Double)
}

///|
pub(all) struct SynthezModel {
  song : Song
  playing : Bool
  step : Int32
  muted : Array[Int32]
  solo : Int32?
  selected_inst : Int32
  page : Int32
  viewport : ViewportState
  last_notes : Int32
}

///|
pub fn initial_synthez_model() -> SynthezModel {
  {
    song: black_glass_song(),
    playing: false,
    step: 160,
    muted: [],
    solo: None,
    selected_inst: 0,
    page: 0,
    viewport: { bar_px: 12.0, scroll_x: 0.0, viewport_width: 640.0, },
    last_notes: 0,
  }
}

///|
fn format_clock(song : Song, step : Int32) -> String {
  let total_sec = (step.to_double() * seconds_per_step(song)).to_int()
  let min = total_sec / 60
  let sec = total_sec % 60
  let sec_str = if sec < 10 { "0\{sec}" } else { "\{sec}" }
  let bar = step / 16 + 1
  "\{min}:\{sec_str} · bar \{bar}"
}

///|
pub fn update_synthez(
  ctx : @effect_ui.UpdateCtx[Unit, SynthezModel, SynthezMsg, @effect_ui.NoEnv],
  msg : SynthezMsg,
) -> @effect_ui.UpdateStep[SynthezModel, SynthezMsg, @effect_ui.NoEnv] {
  let model = ctx.model()
  let total = song_steps(model.song)
  match msg {
    TogglePlay => ctx.set({ ..model, playing: !model.playing, })
    StepAdvance => {
      let next_step = wrap_index(model.step + 1, total)
      let hits = notes_at(model.song, next_step, model.muted, model.solo)
      ctx.set({ ..model, step: next_step, last_notes: hits.length(), })
    }
    ToggleMute(idx) => {
      let next = model.muted.copy()
      if next.contains(idx) {
        next.retain(fn(x) { x != idx })
      } else {
        next.push(idx)
      }
      ctx.set({ ..model, muted: next, })
    }
    ToggleSolo(idx) => {
      let next_solo = match model.solo {
        Some(s) if s == idx => None
        _ => Some(idx)
      }
      ctx.set({ ..model, solo: next_solo, })
    }
    SelectInstrument(idx) => ctx.set({ ..model, selected_inst: idx, })
    SetPage(p) => ctx.set({ ..model, page: p, })
    SeekSection(sec_idx) => {
      let starts = section_starts(model.song)
      let target = if sec_idx >= 0 && sec_idx < starts.length() {
        starts[sec_idx]
      } else {
        0
      }
      ctx.set({ ..model, step: target, })
    }
    AuditionNote(_midi) => {
      let hits = notes_at(model.song, model.step, model.muted, model.solo)
      ctx.set({ ..model, last_notes: hits.length(), })
    }
    ZoomTimeline(delta) => {
      let next_vp = zoom_at(model.viewport, delta, 140.0, 64)
      ctx.set({ ..model, viewport: next_vp, })
    }
  }
}

///|

///|

///|
pub fn view_synthez(
  model : SynthezModel,
  dispatch : (SynthezMsg) -> Unit,
) -> @view.ViewNode[SynthezMsg, @view.NoEnv] {
  let pal = @theme.resolve_palette(Synth, Dark)
  let sec_idx = section_at_step(model.song, model.step)
  let cur_sec = model.song.sections[sec_idx]

  let sec_chips : Array[@view.ViewNode[SynthezMsg, @view.NoEnv]] = []
  for i = 0; i < model.song.sections.length(); i = i + 1 {
    let idx = i
    let s = model.song.sections[idx]
    let sel = idx == sec_idx
    sec_chips.push(
      @components.button(
        s.name,
        size="sm",
        variant=if sel { "primary" } else { "secondary" },
        on_press=fn(_) { dispatch(SeekSection(idx)) },
        testid="sec-" + s.name,
      ),
    )
  }

  let body_rows : Array[@view.ViewNode[SynthezMsg, @view.NoEnv]] = []
  if model.page == 0 {
    for t_idx = 0; t_idx < model.song.tracks.length(); t_idx = t_idx + 1 {
      let ti = t_idx
      let trk = model.song.tracks[ti]
      let is_muted = model.muted.contains(ti)
      let is_solo = model.solo == Some(ti)
      body_rows.push(
        @view.hstack(
          testid="track-row-\{ti}",
          class="h-8 w-full px-3 rounded items-center justify-between bg-slate-900",
          [
            @view.hstack(class="items-center gap-2", [
              @components.badge(label=trk.kind, tone="info"),
              @view.label(trk.name, class="text-xs font-semibold text-white"),
            ]),
            @view.hstack(class="gap-1", [
              @components.button(
                "M",
                size="sm",
                variant=if is_muted { "primary" } else { "secondary" },
                on_press=fn(_) { dispatch(ToggleMute(ti)) },
                testid="mute-\{ti}",
              ),
              @components.button(
                "S",
                size="sm",
                variant=if is_solo { "primary" } else { "secondary" },
                on_press=fn(_) { dispatch(ToggleSolo(ti)) },
                testid="solo-\{ti}",
              ),
            ]),
          ],
        ),
      )
    }
  } else {
    for i = 0; i < model.song.instruments.length(); i = i + 1 {
      let idx = i
      let inst = model.song.instruments[idx]
      body_rows.push(
        @view.row_button(
          testid="inst-\{idx}",
          class="p-2 rounded bg-slate-900 flex-row items-center justify-between",
          on_press=SelectInstrument(idx),
          [
            @view.label(inst.name, class="text-xs font-bold text-white"),
            @view.label(
              "\{inst.filter_type} · cutoff=\{inst.cutoff} res=\{inst.resonance}",
              class="text-xs text-slate-400",
            ),
          ],
        ),
      )
    }
  }

  let panel_bg = "bg-[\{@components.hex6(pal.panel)}]"
  @view.vstack(
    testid="synthez-root",
    class="w-full h-full flex-col bg-[\{@components.hex6(pal.canvas)}]",
    [
      @view.hstack(
        class="h-10 w-full px-3 items-center justify-between \{panel_bg}",
        [
          @view.label(
            "Synthez · \{model.song.title}",
            class="text-xs font-bold text-white",
            testid="synthez-title",
          ),
          @view.label(
            "\{model.song.bpm} BPM · \{key_label(cur_sec.key)} · \{format_clock(model.song, model.step)}",
            class="text-xs text-slate-300",
            testid="synthez-clock",
          ),
          @view.hstack(class="gap-1", [
            @components.button(
              "Arrange",
              size="sm",
              variant=if model.page == 0 { "primary" } else { "secondary" },
              on_press=fn(_) { dispatch(SetPage(0)) },
              testid="tab-arrange",
            ),
            @components.button(
              "Instruments",
              size="sm",
              variant=if model.page == 1 { "primary" } else { "secondary" },
              on_press=fn(_) { dispatch(SetPage(1)) },
              testid="tab-insts",
            ),
          ]),
        ],
      ),
      @view.hstack(
        class="w-full px-3 py-1 gap-1 flex-wrap bg-[\{@components.hex6(pal.surface)}]",
        sec_chips,
      ),
      @view.scroll(class="flex-1 w-full p-3 gap-2", body_rows),
      @view.hstack(
        class="h-9 w-full px-3 items-center justify-between \{panel_bg}",
        [
          @view.hstack(class="gap-2", [
            @components.button(
              if model.playing {
                "Pause"
              } else {
                "Play"
              },
              size="sm",
              variant="primary",
              on_press=fn(_) { dispatch(TogglePlay) },
              testid="btn-play",
            ),
            @components.button(
              "Step +1",
              size="sm",
              variant="secondary",
              on_press=fn(_) { dispatch(StepAdvance) },
              testid="btn-step",
            ),
            @components.button(
              "Audition",
              size="sm",
              variant="secondary",
              on_press=fn(_) { dispatch(AuditionNote(60)) },
              testid="btn-audition",
            ),
          ]),
          @view.label(
            "step=\{model.step} hits=\{model.last_notes}",
            class="text-xs text-slate-400",
            testid="synthez-status",
          ),
        ],
      ),
    ],
  )
}

///|
pub fn synthez_comp() -> @effect_ui.UiComp[
  Unit,
  SynthezModel,
  SynthezMsg,
  @effect_ui.NoEnv,
] {
  let dispatch_ref : Ref[((SynthezMsg) -> Unit)?] = { val: None, }
  let dispatch : (SynthezMsg) -> Unit = fn(msg) {
    match dispatch_ref.val {
      Some(d) => d(msg)
      None => ()
    }
  }
  @effect_ui.unit_component(
    "Synthez",
    shares=[@components.app_kit_env_share()],
    init=fn(ctx) { ctx.set(initial_synthez_model()) },
    update=update_synthez,
    view=fn(_ctx, model) { view_synthez(model, dispatch) },
    subscriptions=fn(_model) {
      [
        @effect_ui.sub_sync("synthez-dispatch", fn(d) {
          dispatch_ref.val = Some(d)
          fn() { dispatch_ref.val = None }
        }),
      ]
    },
  )
}

///|
pub fn app() -> @view.ViewNode[Unit, @view.NoEnv] {
  let init_m = initial_synthez_model()
  let transport : SynthTransport? = Some(SynthTransport::new(init_m.song)) catch {
    _ => None
  }
  match transport {
    Some(tr) => tr.seek(init_m.step.to_double())
    None => ()
  }
  let dispatch_ref : Ref[((SynthezMsg) -> Unit)?] = { val: None, }
  let dispatch : (SynthezMsg) -> Unit = fn(msg) {
    match dispatch_ref.val {
      Some(d) => d(msg)
      None => ()
    }
  }
  let live_comp : @effect_ui.UiComp[
    Unit,
    SynthezModel,
    SynthezMsg,
    @effect_ui.NoEnv,
  ] = @effect_ui.unit_component(
    "SynthezLive",
    shares=[@components.app_kit_env_share()],
    init=fn(ctx) { ctx.set(init_m) },
    update=fn(ctx, msg) {
      let step = update_synthez(ctx, msg)
      let cur = ctx.model()
      match transport {
        Some(tr) =>
          match msg {
            TogglePlay => {
              ignore(tr.toggle())
              if tr.playing {
                ignore(tr.pump(0.0, cur.muted, cur.solo))
                ignore(tr.ctx.pump(max_quanta=4))
              }
            }
            StepAdvance => {
              let next_step = wrap_index(cur.step + 1, song_steps(cur.song))
              tr.seek(next_step.to_double())
              let was_playing = tr.playing
              tr.playing = true
              ignore(tr.pump(0.0, cur.muted, cur.solo))
              tr.playing = was_playing
              ignore(tr.ctx.pump(max_quanta=4))
            }
            SeekSection(sec_idx) => {
              let starts = section_starts(cur.song)
              let target = if sec_idx >= 0 && sec_idx < starts.length() {
                starts[sec_idx]
              } else {
                0
              }
              tr.seek(target.to_double())
            }
            AuditionNote(midi) => {
              tr.audition(cur.selected_inst, midi~)
              ignore(tr.ctx.pump(max_quanta=4))
            }
            _ => ()
          }
        None => ()
      }
      step
    },
    view=fn(_ctx, model) { view_synthez(model, dispatch) },
    subscriptions=fn(_model) {
      [
        @effect_ui.sub_sync("synthez-live-dispatch", fn(d) {
          dispatch_ref.val = Some(d)
          fn() { dispatch_ref.val = None }
        }),
      ]
    },
  )
  @effect_ui.ViewCtx::make(()).child(live_comp, ())
}
