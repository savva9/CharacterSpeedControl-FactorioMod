local key = "character-speed-control"
local events = defines.events

local function release(s)
  local c = s.character
  if c and c.valid and c.character_running_speed_modifier == s.applied then
    c.character_running_speed_modifier = s.original
  end
  s.character, s.original, s.applied = nil, nil, nil
end

local function update(p, s)
  local c = p.character
  if s.character and s.character ~= c then release(s) end
  local maximum, selected = 1, 1
  if c then
    local current = c.character_running_speed_modifier
    -- An absolute write by another mod becomes the new unrestricted value.
    if current ~= s.applied then s.original = current end
    s.character = c
    local grid = c.grid
    local factor = (1 + c.force.character_running_speed_modifier) *
                   (1 + (grid and grid.movement_bonus or 0))
    maximum = (1 + s.original) * factor
    -- Preserve penalties, including zero speed, and leave stickers to the engine.
    selected = maximum - math.max(0, maximum - 1) * (1 - s.percent / 100)
    local pavement = 1
    if not s.concrete then
      local tile = c.surface.get_tile(c.position)
      if tile.name:find("concrete", 1, true) then
        pavement = math.max(1, tile.prototype.walking_speed_modifier)
      end
    end
    local target = s.original
    if factor > 0 and (selected ~= maximum or pavement ~= 1) then
      target = selected / (factor * pavement) - 1
    end
    if math.abs(current - target) > 1e-8 then c.character_running_speed_modifier = target end
    s.applied = c.character_running_speed_modifier
  end
  if s.label and s.label.valid and (s.max ~= maximum or s.speed ~= selected) then
    s.max, s.speed = maximum, selected
    s.label.caption = {"csc.value", string.format("%.2f", selected), string.format("%.2f", maximum)}
  end
end

local function position(p, frame)
  local res, scale = p.display_resolution, p.display_scale
  local saved = storage[p.index].location
  local x = saved and saved.x or res.width / 2 + p.quick_bar_width * 20 * scale
  local y = saved and saved.y or res.height - 322 * scale
  -- Keep the title bar accessible after a resolution or UI scale change.
  frame.location = {
    math.max(0, math.floor(math.min(x, res.width - 312 * scale))),
    math.max(0, math.floor(math.min(y, res.height - 152 * scale)))
  }
end

local function state(p)
  local s = storage[p.index]
  if not s then
    s = {percent = 100, concrete = true}
    storage[p.index] = s
  end
  return s
end

local function toggle(p)
  local s = state(p)
  local screen = p.gui.screen
  if screen[key] then
    s.location = screen[key].location
    screen[key].destroy()
    s.label, s.speed = nil, nil
    p.set_shortcut_toggled(key, false)
    return
  end
  local frame = screen.add{type="frame", name=key, direction="vertical"}
  frame.style.width = 312
  local header = frame.add{type="flow"}
  header.drag_target = frame
  local title = header.add{type="label", caption={"csc.title"}, style="frame_title"}
  title.ignored_by_interaction = true
  local drag = header.add{type="empty-widget", style="draggable_space_header"}
  drag.style.horizontally_stretchable = true
  drag.style.height = 24
  drag.drag_target = frame
  header.add{type="sprite-button", name="csc_close", sprite="utility/close", style="frame_action_button"}
  local row = frame.add{type="flow"}
  local left = row.add{type="label", caption={"csc.walk"}}
  left.style.horizontally_stretchable = true
  s.label = row.add{type="label"}
  row.add{type="label", caption={"csc.max"}}
  local slider = frame.add{type="slider", name="csc_speed", minimum_value=0,
    maximum_value=100, value=s.percent, value_step=1, discrete_slider=true,
    tooltip={"csc.percent", s.percent}}
  slider.style.horizontally_stretchable = true
  frame.add{type="checkbox", name="csc_concrete", state=s.concrete,
    caption={"csc.concrete"}, tooltip={"csc.hint"}}
  position(p, frame)
  p.set_shortcut_toggled(key, true)
  update(p, s)
end

script.on_event(events.on_lua_shortcut, function(e)
  if e.prototype_name == key then toggle(game.get_player(e.player_index)) end
end)

local function interact(e)
  local el = e.element
  if not el or not el.valid or el.get_mod() ~= script.mod_name then return end
  local p, s = game.get_player(e.player_index), storage[e.player_index]
  if el.name == "csc_close" then return toggle(p) end
  if el.name == "csc_speed" then
    s.percent = el.slider_value
    el.tooltip = {"csc.percent", s.percent}
  elseif el.name == "csc_concrete" then
    s.concrete = el.state
  else return end
  update(p, s)
end
script.on_event({events.on_gui_click, events.on_gui_value_changed, events.on_gui_checked_state_changed}, interact)

script.on_event(events.on_gui_location_changed, function(e)
  local frame = e.element
  if frame.valid and frame.name == key and frame.get_mod() == script.mod_name then
    storage[e.player_index].location = frame.location
  end
end)

script.on_event({events.on_player_display_resolution_changed, events.on_player_display_scale_changed}, function(e)
  local p = game.get_player(e.player_index)
  if p.gui.screen[key] then position(p, p.gui.screen[key]) end
end)

-- Factorio can apply wheel zoom before delivering the custom input.
-- Keep the previous tick's zoom per controller and only undo a shortcut scroll.
local function wheel(e)
  local proto = e.selected_prototype
  if not e.in_gui or not proto or proto.base_type ~= "shortcut" or proto.name ~= key then return end
  local p = game.get_player(e.player_index)
  local step = settings.get_player_settings(p)["character-speed-control-wheel-step"].value
  if step == 0 then return end
  local s = state(p)
  if s.controller == p.controller_type and s.zoom then
    p.zoom = s.zoom
    s.restore_zoom = true
  end
  local delta = e.input_name == "character-speed-control-wheel-up" and step or -step
  s.percent = math.max(0, math.min(100, s.percent + delta))
  local frame = p.gui.screen[key]
  if frame then
    frame.csc_speed.slider_value = s.percent
    frame.csc_speed.tooltip = {"csc.percent", s.percent}
  end
  update(p, s)
end
script.on_event({"character-speed-control-wheel-up", "character-speed-control-wheel-down"}, wheel)

script.on_event(events.on_tick, function()
  for _, p in pairs(game.connected_players) do
    local s = state(p)
    if s.restore_zoom and s.controller == p.controller_type then p.zoom = s.zoom end
    s.restore_zoom = nil
    s.controller, s.zoom = p.controller_type, p.zoom
    if s.label or s.percent < 100 or not s.concrete then update(p, s)
    elseif s.character then release(s) end
  end
end)

script.on_event({events.on_pre_player_left_game, events.on_pre_player_died, events.on_player_removed}, function(e)
  local s = storage[e.player_index]
  if s then release(s) end
  if e.name == events.on_player_removed then storage[e.player_index] = nil end
end)
