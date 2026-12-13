local sandbox = require("scripts.sandbox")
local requester = require("scripts.requester")
local instant_build = require("scripts.instant_build")
local placer = require("scripts.placer")
local gui = require("scripts.gui")

local function toggle_editor_for_player(player_index)
  local player = game.get_player(player_index)
  if not (player and player.valid) then
    return
  end
  local state = sandbox.get_player_state(player.index)
  if state.in_editor then
    sandbox.exit_editor(player)
  else
    sandbox.enter_editor(player)
  end
  gui.refresh_all(player)
end

local function refresh_all_players()
  for _, player in pairs(game.players) do
    if player.valid then
      local state = sandbox.get_player_state(player.index)
      player.set_shortcut_toggled("bpb-toggle-editor", state.in_editor and true or false)
      gui.refresh_all(player)
    end
  end
end

script.on_init(function()
  sandbox.init_storage()
  sandbox.refresh_surface_visibility()
  refresh_all_players()
end)

script.on_configuration_changed(function()
  sandbox.init_storage()
  for _, sb in pairs(storage.sandboxes) do
    local origin = game.forces[sb.origin_force_name]
    if origin and origin.valid then
      sandbox.ensure_sandbox(origin)
    end
  end
  sandbox.refresh_surface_visibility()
  requester.rebuild_all()
  sandbox.update_all_pause_states()
  refresh_all_players()
end)

script.on_event(defines.events.on_player_created, function(event)
  local player = game.get_player(event.player_index)
  if player and player.valid then
    sandbox.get_player_state(player.index)
    gui.refresh_all(player)
  end
end)

script.on_event(defines.events.on_player_joined_game, function(event)
  local player = game.get_player(event.player_index)
  if player and player.valid then
    local state = sandbox.get_player_state(player.index)
    player.set_shortcut_toggled("bpb-toggle-editor", state.in_editor and true or false)
    gui.refresh_all(player)
  end
  sandbox.update_all_pause_states()
end)

script.on_event(defines.events.on_player_left_game, function()
  sandbox.update_all_pause_states()
end)

script.on_event(defines.events.on_player_changed_surface, function(event)
  local player = game.get_player(event.player_index)
  if player and player.valid then
    sandbox.on_player_changed_surface(player)
    gui.refresh_all(player)
  end
end)

script.on_event(defines.events.on_surface_created, function()
  sandbox.refresh_surface_visibility()
end)

script.on_event(defines.events.on_force_created, function()
  sandbox.refresh_surface_visibility()
end)

script.on_event(defines.events.on_chunk_generated, sandbox.on_chunk_generated)

script.on_event(defines.events.on_gui_click, gui.on_gui_click)
script.on_event(defines.events.on_gui_checked_state_changed, gui.on_gui_checked_state_changed)
script.on_event(defines.events.on_gui_elem_changed, gui.on_gui_elem_changed)

script.on_event(defines.events.on_lua_shortcut, function(event)
  if event.prototype_name == "bpb-toggle-editor" then
    toggle_editor_for_player(event.player_index)
  end
end)

script.on_event("bpb-toggle-editor-input", function(event)
  toggle_editor_for_player(event.player_index)
end)

script.on_event(defines.events.on_built_entity, instant_build.on_built_entity)
script.on_event(defines.events.on_robot_built_entity, instant_build.on_built_entity)
script.on_event(defines.events.script_raised_built, instant_build.on_built_entity)
script.on_event(defines.events.script_raised_revive, instant_build.on_built_entity)
script.on_event(defines.events.on_entity_cloned, instant_build.on_built_entity)

script.on_event(defines.events.on_entity_settings_pasted, function(event)
  requester.register_entity(event.destination)
end)

script.on_event(defines.events.on_marked_for_deconstruction, instant_build.on_marked_for_deconstruction)
script.on_event(defines.events.on_marked_for_upgrade, instant_build.on_marked_for_upgrade)

script.on_event(defines.events.on_research_finished, sandbox.on_research_finished)

script.on_event(defines.events.on_player_selected_area, function(event)
  if event.item ~= "bpb-resource-brush" then
    return
  end
  local player = game.get_player(event.player_index)
  if player and player.valid then
    placer.paint_area(player, event.surface, event.area)
  end
end)

local function on_erase_area_event(event)
  if event.item ~= "bpb-resource-brush" then
    return
  end
  local player = game.get_player(event.player_index)
  if player and player.valid then
    placer.handle_erase_selection(player, event.surface, event.area)
  end
end

script.on_event(defines.events.on_player_alt_selected_area, on_erase_area_event)
script.on_event(defines.events.on_player_reverse_selected_area, on_erase_area_event)

script.on_nth_tick(5, function()
  requester.tick_all()
  sandbox.tick_research_isolation()
end)
