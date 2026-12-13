local backend = require("scripts.backend")
local gui = require("scripts.gui")

local function on_init()
  backend.init_storage()
end

local function on_configuration_changed()
  backend.init_storage()
end

script.on_init(on_init)
script.on_configuration_changed(on_configuration_changed)

script.on_event(defines.events.on_tick, function(event)
  backend.on_tick(event)
  if event.tick % 10 == 0 then
    gui.sync_open_guis()
  end
end)

script.on_event(defines.events.on_gui_opened, gui.on_gui_opened)
script.on_event(defines.events.on_gui_closed, gui.on_gui_closed)
script.on_event(defines.events.on_gui_checked_state_changed, gui.on_gui_checked_state_changed)
script.on_event(defines.events.on_gui_selection_state_changed, gui.on_gui_selection_state_changed)
script.on_event(defines.events.on_gui_elem_changed, gui.on_gui_elem_changed)

script.on_event(defines.events.on_object_destroyed, backend.on_object_destroyed)
script.on_event(defines.events.on_rocket_launched, backend.on_rocket_launched)

for _, evt in ipairs({
  defines.events.on_player_mined_entity,
  defines.events.on_robot_mined_entity,
  defines.events.on_space_platform_mined_entity,
}) do
  script.on_event(evt, backend.on_entity_mined)
end

for _, evt in ipairs({
  defines.events.on_entity_died,
  defines.events.script_raised_destroy,
}) do
  script.on_event(evt, backend.on_entity_removed)
end

for _, evt in ipairs({
  defines.events.on_built_entity,
  defines.events.on_robot_built_entity,
  defines.events.on_space_platform_built_entity,
  defines.events.script_raised_built,
  defines.events.script_raised_revive,
}) do
  script.on_event(evt, backend.on_entity_built)
end

script.on_event(defines.events.on_entity_cloned, backend.on_entity_cloned)
script.on_event(defines.events.on_entity_settings_pasted, backend.on_entity_settings_pasted)
script.on_event(defines.events.on_blueprint_settings_pasted, backend.on_blueprint_settings_pasted)
script.on_event(defines.events.on_player_setup_blueprint, backend.on_player_setup_blueprint)
