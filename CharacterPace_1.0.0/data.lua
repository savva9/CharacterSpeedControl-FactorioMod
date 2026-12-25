data:extend{{
  type = "shortcut",
  name = "character-pace",
  localised_name = {"pace.title"},
  order = "c[toggles]-b[exoskeleton]-b",
  action = "lua",
  toggleable = true,
  icon = "__CharacterPace__/graphics/gauge56.png",
  icon_size = 56,
  small_icon = "__CharacterPace__/graphics/gauge24.png",
  small_icon_size = 24
}}

for _, direction in ipairs{"up", "down"} do
  data:extend{{
    type = "custom-input",
    name = "pace-wheel-" .. direction,
    key_sequence = "mouse-wheel-" .. direction,
    consuming = "none",
    include_selected_prototype = true
  }}
end
