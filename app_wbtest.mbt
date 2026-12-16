///|
test "example-synthez engine, viewport zoom, W3C Web Audio synth, TEA UI, and CoLayer mount" {
  let song = black_glass_song()
  assert_eq(song_steps(song), 64 * 16)
  assert_true((seconds_per_step(song) - 60.0 / 126.0 / 4.0).abs() < 0.0001)
  let pulse_notes = notes_at(song, 160, [], None)
  assert_true(pulse_notes.length() > 0)
  let muted_pulse = notes_at(song, 160, [0], None)
  assert_true(!muted_pulse.iter().any(fn(n) { n.track == 0 }))

  // Viewport pointer-anchored zoom math
  let vp : ViewportState = {
    bar_px: 12.0,
    scroll_x: 120.0,
    viewport_width: 300.0,
  }
  let pointer = 140.0
  let song_bar = (pointer + vp.scroll_x) / vp.bar_px
  let after = zoom_at(vp, -200.0, pointer, 100)
  let after_bar = (pointer + after.scroll_x) / after.bar_px
  assert_true((after_bar - song_bar).abs() < 0.00001)
  assert_eq(clamp_scroll(-20.0, 100, 12.0, 300.0), 0.0)
  assert_eq(clamp_scroll(9999.0, 100, 12.0, 300.0), 900.0)
  assert_eq(
    hit_step(25.0, { bar_px: 10.0, scroll_x: 50.0, viewport_width: 300.0, }),
    120,
  )

  // Real W3C Web Audio 1.1 AudioContext + AnalyserNode + OfflineAudioContext DSP render
  let transport = SynthTransport::new(song)
  transport.seek(160.0)
  assert_true(transport.toggle())
  let step_notes = transport.pump(0.0, [], None)
  assert_true(step_notes.length() > 0)
  assert_eq(transport.pump(0.0, [], None).length(), 0)
  let peak = transport.render_peak(512)
  assert_true(peak > 0.01)
  transport.close()

  let offline_peak = render_step_offline_peak(song, 160, frames=512)
  assert_true(offline_peak > 0.01)

  // Effect UI runtime + mute/solo/page interaction
  let engine = @effect_ui.TestEngine::new()
  let rt = engine.mount(synthez_comp())
  assert_true(engine.find_by_test_id("synthez-title") is Some(_))
  assert_true(engine.click("mute-0"))
  assert_true(rt.current_model().muted.contains(0))
  assert_true(engine.click("btn-step"))
  assert_eq(rt.current_model().step, 161)
  assert_true(engine.click("tab-insts"))
  assert_true(engine.find_by_test_id("inst-0") is Some(_))
  rt.unmount()

  @theme.reset_app_theme()
  let mock = @testing.MockNativeHost::new(viewport_w=960.0, viewport_h=640.0)
  let session = @testing.NativeSession::mount_view(mock.host_ops(), fn() {
    app()
  })
  ignore(session.step_frame(16.0))
  assert_true(mock.snapshot_json().stringify().contains("Synthez"))
  session.close()
}
