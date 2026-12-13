local sandbox = require("scripts.sandbox")
local placer = require("scripts.placer")

local M = {}

local LIB_TAB_FRAME = "bpb_library_tab_frame"
local TOOLBAR_FRAME = "bpb_editor_toolbar"
local PALETTE_FRAME = "bpb_placer_palette"

local ORE_AMOUNTS = {
  { label = "10k", value = 10000 },
  { label = "100k", value = 100000 },
  { label = "1M", value = 1000000 },
  { label = "10M", value = 10000000 },
}

local INFINITE_YIELDS = {
  { label = "100%", value = 100 },
  { label = "500%", value = 500 },
  { label = "1000%", value = 1000 },
  { label = "5000%", value = 5000 },
}

local function destroy_if_valid(parent, name)
  if parent and parent.valid then
    local child = parent[name]
    if child and child.valid then
      child.destroy()
    end
  end
end

local function resolve_sprite(candidates)
  for _, path in ipairs(candidates) do
    if path and helpers.is_valid_sprite_path(path) then
      return path
    end
  end
  return nil
end

--- Destroy any leftover relative tab in the Blueprint Library GUI.
--- @param player LuaPlayer
function M.destroy_library_tab(player)
  if not (player and player.valid) then
    return
  end
  destroy_if_valid(player.gui.relative, LIB_TAB_FRAME)
end

--- Build or remove the Blueprint Editor top toolbar based on whether `player` is in the editor.
--- @param player LuaPlayer
function M.rebuild_toolbar(player)
  if not (player and player.valid) then
    return
  end
  destroy_if_valid(player.gui.top, TOOLBAR_FRAME)

  local state = sandbox.get_player_state(player.index)
  if not state.in_editor then
    return
  end

  local sb = sandbox.get_sandbox_by_surface(player.surface) or sandbox.get_sandbox_for_force(player.force)
  local surface = sb and game.get_surface(sb.surface_name) or player.surface

  local frame = player.gui.top.add({
    type = "frame",
    name = TOOLBAR_FRAME,
    style = "bpb_toolbar_frame",
    direction = "horizontal",
  })

  local flow = frame.add({
    type = "flow",
    direction = "horizontal",
  })
  flow.style.horizontal_spacing = 6
  flow.style.vertical_align = "center"

  local exit_btn = flow.add({
    type = "button",
    name = "bpb_btn_exit_editor",
    style = "red_back_button",
    caption = { "bpb.return-to-game" },
    tooltip = { "bpb.return-to-game-tooltip" },
    tags = { bpb_action = "exit_editor" },
  })
  exit_btn.style.height = 28

  local palette_btn = flow.add({
    type = "button",
    name = "bpb_btn_toggle_palette",
    caption = { "bpb.toolbar-resources-water" },
    tooltip = { "bpb.toolbar-resources-water-tooltip" },
    tags = { bpb_action = "toggle_palette" },
  })
  palette_btn.toggled = state.palette_open and true or false
  palette_btn.style.height = 28

  flow.add({ type = "line", direction = "vertical" })

  flow.add({
    type = "label",
    caption = { "bpb.toolbar-research-label" },
    tooltip = { "bpb.toolbar-research-tooltip" },
  })

  flow.add({
    type = "choose-elem-button",
    name = "bpb_tech_picker",
    elem_type = "technology",
    technology = sb and sb.active_tech_name or nil,
    elem_filters = { { filter = "hidden", invert = true } },
    tooltip = { "bpb.toolbar-research-tooltip" },
    tags = { bpb_action = "pick_tech" },
  })

  flow.add({ type = "line", direction = "vertical" })

  local quick_items = {
    { name = "electric-energy-interface", tooltip = { "bpb.spawn-eei-tooltip" } },
    { name = "infinity-pipe", tooltip = { "bpb.spawn-infinity-pipe-tooltip" } },
    { name = "infinity-chest", tooltip = { "bpb.spawn-infinity-chest-tooltip" } },
  }
  for _, item in ipairs(quick_items) do
    if prototypes.item[item.name] then
      local btn = flow.add({
        type = "sprite-button",
        sprite = "item/" .. item.name,
        style = "slot_button",
        tooltip = item.tooltip,
        tags = { bpb_action = "spawn_item", item_name = item.name },
      })
      btn.style.size = 28
    end
  end

  flow.add({ type = "line", direction = "vertical" })

  flow.add({
    type = "checkbox",
    name = "bpb_chk_instant_build",
    caption = { "bpb.instant-build" },
    tooltip = { "bpb.instant-build-tooltip" },
    state = (sb and sb.instant_build ~= false) and true or false,
    tags = { bpb_action = "toggle_instant_build" },
  })

  flow.add({
    type = "checkbox",
    name = "bpb_chk_always_day",
    caption = { "bpb.always-day" },
    tooltip = { "bpb.always-day-tooltip" },
    state = (surface and surface.valid and surface.always_day) and true or false,
    tags = { bpb_action = "toggle_always_day" },
  })

  local confirming = state.clear_confirm_tick and game.tick <= state.clear_confirm_tick
  local clear_btn = flow.add({
    type = "button",
    name = "bpb_btn_clear_surface",
    style = confirming and "red_button" or "button",
    caption = confirming and { "bpb.clear-surface-confirm" } or { "bpb.clear-surface" },
    tooltip = { "bpb.clear-surface-tooltip" },
    tags = { bpb_action = "clear_surface" },
  })
  clear_btn.style.height = 28
end

--- Build or remove the Resource & Water Placer palette on `player.gui.left`.
--- @param player LuaPlayer
function M.rebuild_palette(player)
  if not (player and player.valid) then
    return
  end
  destroy_if_valid(player.gui.left, PALETTE_FRAME)

  local state = sandbox.get_player_state(player.index)
  if not (state.in_editor and state.palette_open) then
    return
  end

  local frame = player.gui.left.add({
    type = "frame",
    name = PALETTE_FRAME,
    direction = "vertical",
  })
  frame.style.maximal_width = 372

  local titlebar = frame.add({ type = "flow", direction = "horizontal" })
  titlebar.style.horizontal_spacing = 8
  titlebar.style.vertical_align = "center"
  local title = titlebar.add({
    type = "label",
    caption = { "bpb.palette-title" },
    style = "frame_title",
  })
  title.style.horizontally_stretchable = true
  titlebar.add({
    type = "sprite-button",
    style = "close_button",
    sprite = "utility/close",
    tags = { bpb_action = "close_palette" },
  })

  local inside = frame.add({
    type = "frame",
    style = "inside_shallow_frame_with_padding",
    direction = "vertical",
  })

  local scroll = inside.add({
    type = "scroll-pane",
    horizontal_scroll_policy = "never",
    vertical_scroll_policy = "auto",
  })
  scroll.style.maximal_height = 560

  local content = scroll.add({
    type = "flow",
    direction = "vertical",
  })
  content.style.vertical_spacing = 8

  local hint = content.add({
    type = "label",
    caption = { "bpb.palette-hint" },
  })
  hint.style.font_color = { 0.85, 0.85, 0.85 }

  -- Liquids & Water section
  content.add({ type = "label", caption = { "bpb.palette-liquids" }, style = "caption_label" })
  local liquid_tbl = content.add({ type = "table", column_count = 8 })
  liquid_tbl.style.horizontal_spacing = 2
  liquid_tbl.style.vertical_spacing = 2

  for _, liq in ipairs(placer.get_liquid_tiles()) do
    local selected = (state.brush.kind == "tile" and state.brush.name == liq.name)
    local sprite = resolve_sprite({ "tile/" .. liq.name, "fluid/" .. liq.fluid_name })
    liquid_tbl.add({
      type = "sprite-button",
      sprite = sprite,
      caption = sprite and "" or liq.name,
      tooltip = liq.localised_name,
      style = selected and "bpb_palette_slot_button_selected" or "bpb_palette_slot_button",
      tags = { bpb_action = "select_brush", brush_kind = "tile", brush_name = liq.name },
    })
  end

  local erase_selected = (state.brush.kind == "erase")
  liquid_tbl.add({
    type = "sprite-button",
    sprite = resolve_sprite({ "utility/trash", "tile/lab-dark-1" }),
    tooltip = { "bpb.palette-erase-tooltip" },
    style = erase_selected and "bpb_palette_slot_button_selected" or "bpb_palette_slot_button",
    tags = { bpb_action = "select_brush", brush_kind = "erase" },
  })

  -- Resources section
  content.add({ type = "label", caption = { "bpb.palette-resources" }, style = "caption_label" })
  local res_tbl = content.add({ type = "table", column_count = 8 })
  res_tbl.style.horizontal_spacing = 2
  res_tbl.style.vertical_spacing = 2

  for _, res in ipairs(placer.get_resources()) do
    local selected = (state.brush.kind == "resource" and state.brush.name == res.name)
    local sprite = resolve_sprite({ "entity/" .. res.name, "item/" .. res.name })
    res_tbl.add({
      type = "sprite-button",
      sprite = sprite,
      caption = sprite and "" or res.name,
      tooltip = res.localised_name,
      style = selected and "bpb_palette_slot_button_selected" or "bpb_palette_slot_button",
      tags = { bpb_action = "select_brush", brush_kind = "resource", brush_name = res.name },
    })
  end

  -- Ore richness row
  local ore_flow = content.add({ type = "flow", direction = "horizontal" })
  ore_flow.style.horizontal_spacing = 4
  ore_flow.style.vertical_align = "center"
  ore_flow.add({ type = "label", caption = { "bpb.palette-ore-amount" } })
  for _, opt in ipairs(ORE_AMOUNTS) do
    local btn = ore_flow.add({
      type = "button",
      caption = opt.label,
      tags = { bpb_action = "set_ore_amount", amount = opt.value },
    })
    btn.toggled = (state.brush.ore_amount == opt.value)
    btn.style.minimal_width = 48
    btn.style.height = 24
  end

  -- Infinite yield row
  local inf_flow = content.add({ type = "flow", direction = "horizontal" })
  inf_flow.style.horizontal_spacing = 4
  inf_flow.style.vertical_align = "center"
  inf_flow.add({ type = "label", caption = { "bpb.palette-infinite-yield" } })
  for _, opt in ipairs(INFINITE_YIELDS) do
    local btn = inf_flow.add({
      type = "button",
      caption = opt.label,
      tags = { bpb_action = "set_infinite_yield", yield_pct = opt.value },
    })
    btn.toggled = (state.brush.infinite_yield_pct == opt.value)
    btn.style.minimal_width = 48
    btn.style.height = 24
  end
end

--- Refresh all Simple Blueprint Editor GUIs for `player`.
--- @param player LuaPlayer
function M.refresh_all(player)
  M.destroy_library_tab(player)
  M.rebuild_toolbar(player)
  M.rebuild_palette(player)
end

--- Handle GUI button clicks for Blueprint Builder elements.
--- @param event EventData.on_gui_click
function M.on_gui_click(event)
  local elem = event.element
  if not (elem and elem.valid and elem.tags and elem.tags.bpb_action) then
    return
  end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then
    return
  end

  local action = elem.tags.bpb_action
  local state = sandbox.get_player_state(player.index)

  if action == "exit_editor" then
    sandbox.exit_editor(player)
    M.refresh_all(player)
  elseif action == "toggle_palette" then
    state.palette_open = not state.palette_open
    M.rebuild_toolbar(player)
    M.rebuild_palette(player)
  elseif action == "close_palette" then
    state.palette_open = false
    M.rebuild_toolbar(player)
    M.rebuild_palette(player)
  elseif action == "spawn_item" then
    local item_name = elem.tags.item_name
    if item_name and prototypes.item[item_name] then
      player.clear_cursor()
      if player.cursor_stack then
        player.cursor_stack.set_stack({ name = item_name, count = 1 })
      end
    end
  elseif action == "clear_surface" then
    local sb = sandbox.get_sandbox_by_surface(player.surface) or sandbox.get_sandbox_for_force(player.force)
    if not sb then
      return
    end
    if state.clear_confirm_tick and game.tick <= state.clear_confirm_tick then
      state.clear_confirm_tick = 0
      sandbox.clear_sandbox_surface(sb)
      player.print({ "bpb.msg-surface-cleared" })
    else
      state.clear_confirm_tick = game.tick + 300
      player.print({ "bpb.msg-click-again-to-clear" })
    end
    M.rebuild_toolbar(player)
  elseif action == "select_brush" then
    local kind = elem.tags.brush_kind
    local name = elem.tags.brush_name
    placer.give_brush(player, kind, name)
    if kind == "erase" then
      player.print({ "bpb.brush-erase-selected" })
    elseif kind == "tile" and name and prototypes.tile[name] then
      player.print({ "bpb.brush-selected", prototypes.tile[name].localised_name })
    elseif kind == "resource" and name and prototypes.entity[name] then
      player.print({ "bpb.brush-selected", prototypes.entity[name].localised_name })
    end
    M.rebuild_palette(player)
  elseif action == "set_ore_amount" then
    state.brush.ore_amount = elem.tags.amount
    M.rebuild_palette(player)
  elseif action == "set_infinite_yield" then
    state.brush.infinite_yield_pct = elem.tags.yield_pct
    M.rebuild_palette(player)
  end
end

--- Handle checkbox state changes for Blueprint Builder elements.
--- @param event EventData.on_gui_checked_state_changed
function M.on_gui_checked_state_changed(event)
  local elem = event.element
  if not (elem and elem.valid and elem.tags and elem.tags.bpb_action) then
    return
  end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then
    return
  end
  local sb = sandbox.get_sandbox_by_surface(player.surface) or sandbox.get_sandbox_for_force(player.force)
  if not sb then
    return
  end

  local action = elem.tags.bpb_action
  if action == "toggle_instant_build" then
    sb.instant_build = elem.state
  elseif action == "toggle_always_day" then
    local surface = game.get_surface(sb.surface_name)
    if surface and surface.valid then
      surface.always_day = elem.state
    end
  end
end

--- Handle technology picker selection changes in the Blueprint Editor toolbar.
--- @param event EventData.on_gui_elem_changed
function M.on_gui_elem_changed(event)
  local elem = event.element
  if not (elem and elem.valid and elem.tags and elem.tags.bpb_action == "pick_tech") then
    return
  end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then
    return
  end
  local sb = sandbox.get_sandbox_by_surface(player.surface) or sandbox.get_sandbox_for_force(player.force)
  if not sb then
    return
  end

  local chosen = elem.elem_value
  if chosen and sandbox.set_sandbox_research(sb, chosen) then
    return
  end

  if chosen then
    player.print({ "bpb.msg-invalid-tech" })
  end
  elem.elem_value = sb.active_tech_name
end

return M
