local function _make_swipe_step(axis, axis_sign, step_px, max_steps, pos_cmd, neg_cmd)
  local acc = 0
  local last_ms = 0
  return {
    start = function()
      acc = 0
      last_ms = 0
    end,
    update = function(ev)
      if not ev or not ev.delta then return end
      local raw = (axis == "y") and ev.delta.y or ev.delta.x
      acc = acc + (raw * axis_sign)
      local now = ev.time_ms or 0
      if acc >= step_px and (now == 0 or now - last_ms >= 20) then
        local steps = math.min(max_steps, math.floor(acc / step_px))
        acc = acc - steps * step_px
        last_ms = now
        local cmd = string.find(pos_cmd, "%%d") and string.format(pos_cmd, steps) or pos_cmd
        hl.dispatch(hl.dsp.exec_cmd(cmd))
      elseif acc <= -step_px and (now == 0 or now - last_ms >= 20) then
        local steps = math.min(max_steps, math.floor((-acc) / step_px))
        acc = acc + steps * step_px
        last_ms = now
        local cmd = string.find(neg_cmd, "%%d") and string.format(neg_cmd, steps) or neg_cmd
        hl.dispatch(hl.dsp.exec_cmd(cmd))
      end
    end,
  }
end

hl.config({
  gestures = {
    workspace_swipe_distance = 250,
    workspace_swipe_create_new = true,
    workspace_swipe_invert = true,
  },
})

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
hl.gesture({
  fingers = 4,
  direction = "up",
  action = _make_swipe_step("y", -1, 6, 5, "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ %d%%+", "wpctl set-volume @DEFAULT_AUDIO_SINK@ %d%%-"),
})
hl.gesture({
  fingers = 4,
  direction = "down",
  action = _make_swipe_step("y", -1, 6, 5, "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ %d%%+", "wpctl set-volume @DEFAULT_AUDIO_SINK@ %d%%-"),
})
