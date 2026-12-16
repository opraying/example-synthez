///|
/// Pure-MoonBit Synthez timeline viewport math (`example-synthez/viewport.ts` port).

///|
pub const MIN_BAR_PX : Double = 4.0

///|
pub const MAX_BAR_PX : Double = 48.0

///|
pub(all) struct ViewportState {
  bar_px : Double
  scroll_x : Double
  viewport_width : Double
}

///|
pub fn content_width(total_bars : Int32, bar_px : Double) -> Double {
  total_bars.to_double() * bar_px
}

///|
pub fn max_scroll(
  total_bars : Int32,
  bar_px : Double,
  viewport_width : Double,
) -> Double {
  let vw = if viewport_width > 0.0 { viewport_width } else { 0.0 }
  let raw = content_width(total_bars, bar_px) - vw
  if raw > 0.0 {
    raw
  } else {
    0.0
  }
}

///|
pub fn clamp_scroll(
  scroll_x : Double,
  total_bars : Int32,
  bar_px : Double,
  viewport_width : Double,
) -> Double {
  let max_s = max_scroll(total_bars, bar_px, viewport_width)
  if scroll_x < 0.0 {
    0.0
  } else if scroll_x > max_s {
    max_s
  } else {
    scroll_x
  }
}

///|
pub fn resize_viewport(
  state : ViewportState,
  viewport_width : Double,
  total_bars : Int32,
) -> ViewportState {
  let width = if viewport_width > 0.0 { viewport_width } else { 0.0 }
  {
    ..state,
    viewport_width: width,
    scroll_x: clamp_scroll(state.scroll_x, total_bars, state.bar_px, width),
  }
}

///|
pub fn zoom_at(
  state : ViewportState,
  wheel_delta : Double,
  pointer_x : Double,
  total_bars : Int32,
) -> ViewportState {
  if wheel_delta == 0.0 {
    return state
  }
  let old_bar_px = state.bar_px
  let raw_next = old_bar_px * @math.pow(2.0, -wheel_delta / 200.0)
  let next_bar_px = if raw_next < MIN_BAR_PX {
    MIN_BAR_PX
  } else if raw_next > MAX_BAR_PX {
    MAX_BAR_PX
  } else {
    raw_next
  }
  let x = if pointer_x < 0.0 {
    0.0
  } else if pointer_x > state.viewport_width {
    state.viewport_width
  } else {
    pointer_x
  }
  let content_bar = (x + state.scroll_x) / old_bar_px
  {
    ..state,
    bar_px: next_bar_px,
    scroll_x: clamp_scroll(
      content_bar * next_bar_px - x,
      total_bars,
      next_bar_px,
      state.viewport_width,
    ),
  }
}

///|
pub fn scroll_by(
  state : ViewportState,
  delta : Double,
  total_bars : Int32,
) -> ViewportState {
  {
    ..state,
    scroll_x: clamp_scroll(
      state.scroll_x + delta / 2.0,
      total_bars,
      state.bar_px,
      state.viewport_width,
    ),
  }
}

///|
pub fn hit_bar(local_x : Double, state : ViewportState) -> Double {
  let b = (local_x + state.scroll_x) / state.bar_px
  if b > 0.0 {
    b
  } else {
    0.0
  }
}

///|
pub fn hit_step(local_x : Double, state : ViewportState) -> Int32 {
  (hit_bar(local_x, state) * 16.0).floor().to_int()
}
