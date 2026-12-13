local M = {}

local SURFACE_PREFIX = "bpb-editor-"
local FORCE_PREFIX = "bpb-sandbox-"

--- Ensure root tables in `storage` exist.
function M.init_storage()
  storage.sandboxes = storage.sandboxes or {}
  storage.sandbox_surfaces = storage.sandbox_surfaces or {}
  storage.sandbox_forces = storage.sandbox_forces or {}
  storage.players = storage.players or {}
end

--- Resolve the player state table, creating defaults if absent.
--- @param player_index uint
--- @return table
function M.get_player_state(player_index)
  M.init_storage()
  local state = storage.players[player_index]
  if not state then
    state = {
      in_editor = false,
      origin_force_name = nil,
      character = nil,
      saved_controller_type = nil,
      saved_surface_name = nil,
      saved_position = nil,
      saved_cheat_mode = false,
      last_editor_position = { x = 0, y = 0 },
      brush = {
        kind = "tile",
        name = "water",
        ore_amount = 1000000,
        infinite_yield_pct = 1000,
      },
      palette_open = false,
      clear_confirm_tick = 0,
    }
    storage.players[player_index] = state
  end
  return state
end

--- Return true if `surface` (LuaSurface or surface name) is a blueprint editor surface.
--- @param surface LuaSurface|string|nil
--- @return boolean
function M.is_sandbox_surface(surface)
  if not surface then
    return false
  end
  local name = type(surface) == "string" and surface or (surface.valid and surface.name or nil)
  return name ~= nil and storage.sandbox_surfaces[name] ~= nil
end

--- Return the sandbox record for a given surface, or nil.
--- @param surface LuaSurface|string|nil
--- @return table?
function M.get_sandbox_by_surface(surface)
  if not surface then
    return nil
  end
  local name = type(surface) == "string" and surface or (surface.valid and surface.name or nil)
  if not name then
    return nil
  end
  local origin_name = storage.sandbox_surfaces[name]
  return origin_name and storage.sandboxes[origin_name] or nil
end

--- Return true if `force` is a blueprint editor sandbox force.
--- @param force LuaForce|string|nil
--- @return boolean
function M.is_sandbox_force(force)
  if not force then
    return false
  end
  local name = type(force) == "string" and force or (force.valid and force.name or nil)
  return name ~= nil and storage.sandbox_forces[name] ~= nil
end

--- Return the sandbox record for an origin or sandbox force.
--- @param force LuaForce|string|nil
--- @return table?
function M.get_sandbox_for_force(force)
  if not force then
    return nil
  end
  local name = type(force) == "string" and force or (force.valid and force.name or nil)
  if not name then
    return nil
  end
  local origin_name = storage.sandbox_forces[name] or name
  return storage.sandboxes[origin_name]
end

--- Resolve the real origin force from either an origin force or a sandbox force.
--- @param force LuaForce
--- @return LuaForce
function M.resolve_origin_force(force)
  local origin_name = storage.sandbox_forces[force.name]
  if origin_name and game.forces[origin_name] and game.forces[origin_name].valid then
    return game.forces[origin_name]
  end
  return force
end

--- Return true if `tech` can be researched in labs using science packs.
--- @param tech LuaTechnology?
--- @return boolean
function M.is_lab_researchable_tech(tech)
  if not (tech and tech.valid) then
    return false
  end
  local proto = tech.prototype
  if proto.research_trigger ~= nil then
    return false
  end
  local ingredients = tech.research_unit_ingredients
  return ingredients ~= nil and #ingredients > 0
end

--- Unlock all recipes, qualities, and space features on `sandbox_force`, and mirror bonuses from `origin_force`.
--- @param origin_force LuaForce
--- @param sandbox_force LuaForce
function M.sync_bonuses(origin_force, sandbox_force)
  if not (origin_force and origin_force.valid and sandbox_force and sandbox_force.valid) then
    return
  end

  sandbox_force.enable_all_recipes()
  for _, q in pairs(prototypes.quality) do
    sandbox_force.unlock_quality(q)
  end
  sandbox_force.unlock_space_platforms()
  sandbox_force.unlock_logistic_network = true

  local fields = {
    "inserter_stack_size_bonus",
    "bulk_inserter_capacity_bonus",
    "belt_stack_size_bonus",
    "laboratory_speed_modifier",
    "laboratory_productivity_bonus",
    "mining_drill_productivity_bonus",
    "worker_robots_speed_modifier",
    "worker_robots_storage_bonus",
    "worker_robots_battery_modifier",
    "train_braking_force_bonus",
    "beacon_distribution_modifier",
  }
  for _, field in ipairs(fields) do
    sandbox_force[field] = origin_force[field]
  end

  for name, origin_recipe in pairs(origin_force.recipes) do
    local sb_recipe = sandbox_force.recipes[name]
    if sb_recipe and origin_recipe.productivity_bonus then
      sb_recipe.productivity_bonus = origin_recipe.productivity_bonus
    end
  end
end

--- Keep sandbox surfaces hidden from normal forces and normal surfaces hidden from sandbox forces.
function M.refresh_surface_visibility()
  M.init_storage()
  for _, force in pairs(game.forces) do
    if force.valid then
      local is_sb_force = storage.sandbox_forces[force.name] ~= nil
      for _, surface in pairs(game.surfaces) do
        if surface.valid then
          local is_sb_surface = storage.sandbox_surfaces[surface.name] ~= nil
          if is_sb_force then
            -- Sandbox force only sees its own editor surface (and hides real surfaces)
            local owned = (storage.sandbox_forces[force.name] == storage.sandbox_surfaces[surface.name])
            force.set_surface_hidden(surface, not owned)
          elseif is_sb_surface then
            force.set_surface_hidden(surface, true)
          end
        end
      end
    end
  end
end

--- Recursively ensure all prerequisites of `tech` are marked researched on the sandbox force.
--- @param tech LuaTechnology
--- @param visited table<string, boolean>
local function ensure_prerequisites_researched(tech, visited)
  for _, prereq in pairs(tech.prerequisites) do
    if prereq and prereq.valid and not visited[prereq.name] then
      visited[prereq.name] = true
      ensure_prerequisites_researched(prereq, visited)
      if not prereq.researched then
        prereq.researched = true
      end
    end
  end
end

--- Unlock all finite technologies on `sandbox_force` silently without raising `on_research_finished`.
--- @param sandbox_force LuaForce
local function unlock_sandbox_technologies(sandbox_force)
  for _, tech in pairs(sandbox_force.technologies) do
    if tech.valid and not tech.researched and tech.prototype.max_level == tech.level then
      tech.researched = true
    end
  end
end

--- Set the active lab test research on a sandbox force without affecting the origin force.
--- @param sandbox table
--- @param tech_name string
--- @return boolean
function M.set_sandbox_research(sandbox, tech_name)
  local sandbox_force = game.forces[sandbox.sandbox_force_name]
  local origin_force = game.forces[sandbox.origin_force_name]
  if not (sandbox_force and sandbox_force.valid and tech_name) then
    return false
  end

  local tech = sandbox_force.technologies[tech_name]
  if not M.is_lab_researchable_tech(tech) then
    return false
  end

  if sandbox.active_tech_name and sandbox.active_tech_name ~= tech_name then
    local old_tech = sandbox_force.technologies[sandbox.active_tech_name]
    if old_tech and old_tech.valid and old_tech.prototype.max_level == old_tech.level then
      old_tech.researched = true
    end
  end

  sandbox_force.cancel_current_research()
  sandbox_force.research_queue = {}

  ensure_prerequisites_researched(tech, {})
  tech.enabled = true
  if tech.researched then
    tech.researched = false
  end

  if origin_force and origin_force.valid then
    M.sync_bonuses(origin_force, sandbox_force)
  end

  local added = sandbox_force.add_research(tech)
  if added and sandbox_force.current_research ~= nil then
    sandbox_force.research_progress = 0
    sandbox.active_tech_name = tech_name
    return true
  end

  return false
end

--- Ensure the sandbox force always has a valid active technology queued so labs can run.
--- @param sandbox table
function M.ensure_active_research(sandbox)
  local sandbox_force = game.forces[sandbox.sandbox_force_name]
  local origin_force = game.forces[sandbox.origin_force_name]
  if not (sandbox_force and sandbox_force.valid) then
    return
  end

  if sandbox_force.current_research and M.is_lab_researchable_tech(sandbox_force.current_research) then
    sandbox.active_tech_name = sandbox_force.current_research.name
    return
  end

  if sandbox.active_tech_name and M.set_sandbox_research(sandbox, sandbox.active_tech_name) then
    return
  end

  if origin_force and origin_force.valid and origin_force.current_research then
    if M.set_sandbox_research(sandbox, origin_force.current_research.name) then
      return
    end
  end

  if M.set_sandbox_research(sandbox, "automation") then
    return
  end

  for name, tech in pairs(sandbox_force.technologies) do
    if M.is_lab_researchable_tech(tech) then
      if M.set_sandbox_research(sandbox, name) then
        return
      end
    end
  end
end

--- Ensure an isolated surface and companion sandbox force exist for `origin_force`.
--- @param origin_force LuaForce
--- @return table, LuaSurface, LuaForce
function M.ensure_sandbox(origin_force)
  M.init_storage()
  origin_force = M.resolve_origin_force(origin_force)

  local sandbox = storage.sandboxes[origin_force.name]
  if not sandbox then
    sandbox = {
      origin_force_name = origin_force.name,
      sandbox_force_name = FORCE_PREFIX .. origin_force.name,
      surface_name = SURFACE_PREFIX .. origin_force.name,
      active_tech_name = nil,
      instant_build = true,
      requester_chests = {},
      paused = false,
      paused_entities = {},
      paused_trains = {},
      saved_freeze_daytime = nil,
    }
    storage.sandboxes[origin_force.name] = sandbox
  else
    if sandbox.paused == nil then
      sandbox.paused = false
    end
    sandbox.paused_entities = sandbox.paused_entities or {}
    sandbox.paused_trains = sandbox.paused_trains or {}
  end

  storage.sandbox_surfaces[sandbox.surface_name] = origin_force.name
  storage.sandbox_forces[sandbox.sandbox_force_name] = origin_force.name

  local surface = game.get_surface(sandbox.surface_name)
  if not surface then
    surface = game.create_surface(sandbox.surface_name, {
      width = 0,
      height = 0,
      default_enable_all_autoplace_controls = false,
      autoplace_controls = {},
      autoplace_settings = {
        tile = { treat_missing_as_default = false, settings = {} },
        entity = { treat_missing_as_default = false, settings = {} },
        decorative = { treat_missing_as_default = false, settings = {} },
      },
      no_enemies_mode = true,
      peaceful_mode = true,
      cliff_settings = { richness = 0 },
      property_expression_names = {},
    })
    surface.generate_with_lab_tiles = true
    surface.always_day = true
    surface.show_clouds = false
    surface.ignore_surface_conditions = true
    surface.request_to_generate_chunks({ 0, 0 }, 6)
    surface.force_generate_chunk_requests()
  else
    surface.generate_with_lab_tiles = true
    surface.ignore_surface_conditions = true
  end

  local sandbox_force = game.forces[sandbox.sandbox_force_name]
  if not sandbox_force then
    sandbox_force = game.create_force(sandbox.sandbox_force_name)
    unlock_sandbox_technologies(sandbox_force)
  end

  origin_force.set_friend(sandbox_force, true)
  sandbox_force.set_friend(origin_force, true)
  origin_force.set_cease_fire(sandbox_force, true)
  sandbox_force.set_cease_fire(origin_force, true)
  sandbox_force.share_chart = false

  M.sync_bonuses(origin_force, sandbox_force)
  sandbox_force.chart(surface, { { -200, -200 }, { 200, 200 } })
  M.refresh_surface_visibility()
  if not sandbox.paused then
    M.ensure_active_research(sandbox)
  end

  return sandbox, surface, sandbox_force
end

--- Return true if at least one connected player is currently on `sandbox`'s surface.
--- @param sandbox table?
--- @return boolean
function M.has_active_players(sandbox)
  if not sandbox then
    return false
  end
  for _, player in pairs(game.connected_players) do
    if player.valid and player.surface.name == sandbox.surface_name then
      return true
    end
  end
  return false
end

--- Pause all simulation activity on `sandbox` while no players are viewing it.
--- @param sandbox table?
function M.pause_sandbox(sandbox)
  if not sandbox or sandbox.paused then
    return
  end

  sandbox.paused = true
  sandbox.paused_entities = {}
  sandbox.paused_trains = {}

  local surface = game.get_surface(sandbox.surface_name)
  if surface and surface.valid then
    for _, entity in pairs(surface.find_entities()) do
      if entity.valid and entity.is_updatable and not entity.disabled_by_script then
        entity.disabled_by_script = true
        if entity.disabled_by_script then
          sandbox.paused_entities[#sandbox.paused_entities + 1] = entity
        end
      end
    end

    for _, train in pairs(game.train_manager.get_trains({ surface = surface })) do
      if train.valid and not train.manual_mode then
        sandbox.paused_trains[train.id] = train
        train.manual_mode = true
        train.speed = 0
      end
    end

    sandbox.saved_freeze_daytime = surface.freeze_daytime
    surface.freeze_daytime = true
  end

  local sandbox_force = game.forces[sandbox.sandbox_force_name]
  if sandbox_force and sandbox_force.valid then
    sandbox_force.disable_research()
  end
end

--- Resume all previously paused entities, trains, and research on `sandbox`.
--- @param sandbox table?
function M.resume_sandbox(sandbox)
  if not sandbox or not sandbox.paused then
    return
  end

  sandbox.paused = false

  if sandbox.paused_entities then
    for _, entity in ipairs(sandbox.paused_entities) do
      if entity and entity.valid then
        entity.disabled_by_script = false
      end
    end
    sandbox.paused_entities = {}
  end

  if sandbox.paused_trains then
    for _, train in pairs(sandbox.paused_trains) do
      if train and train.valid then
        train.manual_mode = false
      end
    end
    sandbox.paused_trains = {}
  end

  local surface = game.get_surface(sandbox.surface_name)
  if surface and surface.valid and sandbox.saved_freeze_daytime ~= nil then
    surface.freeze_daytime = sandbox.saved_freeze_daytime
  end
  sandbox.saved_freeze_daytime = nil

  local sandbox_force = game.forces[sandbox.sandbox_force_name]
  if sandbox_force and sandbox_force.valid then
    sandbox_force.enable_research()
    M.ensure_active_research(sandbox)
  end
end

--- Pause or resume `sandbox` based on whether any connected players are inside it.
--- @param sandbox table?
function M.update_sandbox_pause_state(sandbox)
  if not sandbox then
    return
  end
  if M.has_active_players(sandbox) then
    M.resume_sandbox(sandbox)
  else
    M.pause_sandbox(sandbox)
  end
end

--- Re-evaluate pause state across all sandboxes.
function M.update_all_pause_states()
  M.init_storage()
  for _, sandbox in pairs(storage.sandboxes) do
    M.update_sandbox_pause_state(sandbox)
  end
end

--- Keep sandbox research looping cleanly without completing or affecting the real force.
function M.tick_research_isolation()
  M.init_storage()
  for _, sandbox in pairs(storage.sandboxes) do
    if not sandbox.paused then
      local sandbox_force = game.forces[sandbox.sandbox_force_name]
      if sandbox_force and sandbox_force.valid then
        local current = sandbox_force.current_research
        if current and current.valid then
          local threshold = (current.research_unit_count <= 20) and 0.50 or 0.90
          if sandbox_force.research_progress >= threshold then
            sandbox_force.research_progress = 0
          end
        end
      end
    end
  end
end

--- Handle `on_research_finished` as a safety net for sandbox forces and bonus syncing for origin forces.
--- @param event EventData.on_research_finished
function M.on_research_finished(event)
  M.init_storage()
  local tech = event.research
  if not (tech and tech.valid) then
    return
  end
  local force = tech.force
  if not (force and force.valid) then
    return
  end

  if storage.sandbox_forces[force.name] then
    if event.by_script then
      return
    end
    local sandbox = M.get_sandbox_for_force(force)
    if tech.researched then
      tech.researched = false
    elseif tech.level > 1 then
      tech.level = tech.level - 1
    end
    if sandbox then
      local origin_force = game.forces[sandbox.origin_force_name]
      if origin_force and origin_force.valid then
        M.sync_bonuses(origin_force, force)
      end
      force.cancel_current_research()
      force.research_queue = {}
      tech.enabled = true
      force.add_research(tech)
      if force.current_research then
        force.research_progress = 0
      end
      sandbox.active_tech_name = tech.name
    end
    return
  end

  local sandbox = storage.sandboxes[force.name]
  if sandbox then
    local sandbox_force = game.forces[sandbox.sandbox_force_name]
    if sandbox_force and sandbox_force.valid then
      M.sync_bonuses(force, sandbox_force)
    end
  end
end

--- Fill a newly generated sandbox chunk with clean checkerboard lab tiles if needed.
--- @param event EventData.on_chunk_generated
function M.on_chunk_generated(event)
  if not M.is_sandbox_surface(event.surface) then
    return
  end
  local surface = event.surface
  local area = event.area
  local tiles = {}
  local min_x = math.floor(area.left_top.x)
  local min_y = math.floor(area.left_top.y)
  local max_x = math.floor(area.right_bottom.x) - 1
  local max_y = math.floor(area.right_bottom.y) - 1
  for x = min_x, max_x do
    for y = min_y, max_y do
      tiles[#tiles + 1] = {
        name = ((x + y) % 2 == 0) and "lab-dark-1" or "lab-dark-2",
        position = { x, y },
      }
    end
  end
  if #tiles > 0 then
    surface.set_tiles(tiles, false, false, false, false)
  end
end

--- Clear all entities and restore clean lab floor tiles across all generated chunks of `sandbox`.
--- @param sandbox table
function M.clear_sandbox_surface(sandbox)
  local surface = game.get_surface(sandbox.surface_name)
  if not (surface and surface.valid) then
    return
  end

  for _, entity in pairs(surface.find_entities()) do
    if entity.valid and entity.type ~= "character" then
      entity.destroy()
    end
  end
  sandbox.requester_chests = {}
  sandbox.paused_entities = {}
  sandbox.paused_trains = {}

  for chunk in surface.get_chunks() do
    if surface.is_chunk_generated({ chunk.x, chunk.y }) then
      local tiles = {}
      local base_x = chunk.x * 32
      local base_y = chunk.y * 32
      for dx = 0, 31 do
        for dy = 0, 31 do
          local x = base_x + dx
          local y = base_y + dy
          tiles[#tiles + 1] = {
            name = ((x + y) % 2 == 0) and "lab-dark-1" or "lab-dark-2",
            position = { x, y },
          }
        end
      end
      surface.set_tiles(tiles, true, false, true, true)
    end
  end
end

--- Transport `player` into their force's Blueprint Editor sandbox surface.
--- @param player LuaPlayer
function M.enter_editor(player)
  if not (player and player.valid) then
    return
  end
  local state = M.get_player_state(player.index)
  if state.in_editor then
    return
  end

  local origin_force = M.resolve_origin_force(player.force)

  -- Close Blueprint Library or other windows before switching surfaces/controllers.
  player.opened = nil

  state.origin_force_name = origin_force.name
  state.saved_controller_type = player.physical_controller_type
  state.character = player.character
  state.saved_surface_name = player.physical_surface.name
  state.saved_position = { x = player.physical_position.x, y = player.physical_position.y }
  state.saved_cheat_mode = player.cheat_mode

  local sandbox, surface, sandbox_force = M.ensure_sandbox(origin_force)
  M.sync_bonuses(origin_force, sandbox_force)
  M.ensure_active_research(sandbox)

  player.clear_cursor()
  if player.controller_type ~= defines.controllers.god then
    player.set_controller({ type = defines.controllers.god })
  end

  player.force = sandbox_force
  player.teleport(state.last_editor_position or { x = 0, y = 0 }, surface)
  M.resume_sandbox(sandbox)
  player.cheat_mode = true

  state.in_editor = true
  player.set_shortcut_toggled("bpb-toggle-editor", true)
end

--- Return `player` from the Blueprint Editor sandbox back to the real game.
--- @param player LuaPlayer
function M.exit_editor(player)
  if not (player and player.valid) then
    return
  end
  local state = M.get_player_state(player.index)
  if not state.in_editor then
    return
  end

  if M.is_sandbox_surface(player.surface) then
    state.last_editor_position = { x = player.position.x, y = player.position.y }
  end

  if player.cursor_stack and player.cursor_stack.valid_for_read and player.cursor_stack.name == "bpb-resource-brush" then
    player.clear_cursor()
  end
  player.opened = nil

  local origin_force = (state.origin_force_name and game.forces[state.origin_force_name]) or game.forces["player"]
  local restore_cheat = state.saved_cheat_mode or false
  player.cheat_mode = restore_cheat
  if origin_force and origin_force.valid then
    player.force = origin_force
  end

  if state.saved_controller_type == defines.controllers.character then
    if state.character and state.character.valid then
      player.teleport(state.character.position, state.character.surface)
      player.set_controller({ type = defines.controllers.character, character = state.character })
    else
      local target_surface = (state.saved_surface_name and game.get_surface(state.saved_surface_name)) or game.surfaces[1]
      local target_pos = state.saved_position or { x = 0, y = 0 }
      player.teleport(target_pos, target_surface)
      player.set_controller({ type = defines.controllers.character })
    end
  else
    local target_surface = (state.saved_surface_name and game.get_surface(state.saved_surface_name)) or game.surfaces[1]
    local target_pos = state.saved_position or { x = 0, y = 0 }
    player.teleport(target_pos, target_surface)
    if state.saved_controller_type and state.saved_controller_type ~= defines.controllers.god then
      pcall(function()
        player.set_controller({ type = state.saved_controller_type })
      end)
    end
  end

  player.cheat_mode = restore_cheat
  state.in_editor = false
  player.set_shortcut_toggled("bpb-toggle-editor", false)
  M.update_sandbox_pause_state(state.origin_force_name and storage.sandboxes[state.origin_force_name])
end

--- Guard against unexpected surface exits (e.g. another mod teleporting the player).
--- @param player LuaPlayer
function M.on_player_changed_surface(player)
  if not (player and player.valid) then
    return
  end
  local state = M.get_player_state(player.index)
  if state.in_editor and not M.is_sandbox_surface(player.surface) then
    if player.cursor_stack and player.cursor_stack.valid_for_read and player.cursor_stack.name == "bpb-resource-brush" then
      player.clear_cursor()
    end
    local origin_force = (state.origin_force_name and game.forces[state.origin_force_name]) or game.forces["player"]
    if origin_force and origin_force.valid and M.is_sandbox_force(player.force) then
      player.force = origin_force
    end
    player.cheat_mode = state.saved_cheat_mode or false
    state.in_editor = false
    player.set_shortcut_toggled("bpb-toggle-editor", false)
  end
  M.update_all_pause_states()
end

return M
