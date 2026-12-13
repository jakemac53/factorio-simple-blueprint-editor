local sandbox = require("scripts.sandbox")

local M = {}

local LIQUID_PRIORITY = {
  ["water"] = 1,
  ["deepwater"] = 2,
  ["water-shallow"] = 3,
  ["water-mud"] = 4,
  ["lava"] = 5,
  ["lava-hot"] = 6,
  ["oil-ocean-shallow"] = 7,
  ["oil-ocean-deep"] = 8,
  ["ammoniacal-ocean"] = 9,
  ["ammoniacal-ocean-2"] = 10,
  ["wetland-yumako"] = 11,
  ["wetland-jellynut"] = 12,
}

local RESOURCE_PRIORITY = {
  ["iron-ore"] = 1,
  ["copper-ore"] = 2,
  ["coal"] = 3,
  ["stone"] = 4,
  ["uranium-ore"] = 5,
  ["crude-oil"] = 6,
}

local MAX_SPAN = 200

local function lab_tile_at(x, y)
  return ((x + y) % 2 == 0) and "lab-dark-1" or "lab-dark-2"
end

--- Return sorted list of all tile prototypes that produce a fluid (water, lava, etc.).
--- @return table[]
function M.get_liquid_tiles()
  local list = {}
  for name, proto in pairs(prototypes.tile) do
    if proto.fluid ~= nil then
      list[#list + 1] = {
        name = name,
        localised_name = proto.localised_name,
        fluid_name = proto.fluid.name,
        order = proto.order or "",
        priority = LIQUID_PRIORITY[name] or 1000,
      }
    end
  end
  table.sort(list, function(a, b)
    if a.priority ~= b.priority then
      return a.priority < b.priority
    end
    if a.order ~= b.order then
      return a.order < b.order
    end
    return a.name < b.name
  end)
  return list
end

--- Return sorted list of all resource entity prototypes (ores, crude oil, modded resources).
--- @return table[]
function M.get_resources()
  local list = {}
  for name, proto in pairs(prototypes.get_entity_filtered({ { filter = "type", type = "resource" } })) do
    list[#list + 1] = {
      name = name,
      localised_name = proto.localised_name,
      infinite = proto.infinite_resource,
      order = proto.order or "",
      priority = RESOURCE_PRIORITY[name] or 1000,
    }
  end
  table.sort(list, function(a, b)
    if a.priority ~= b.priority then
      return a.priority < b.priority
    end
    if a.order ~= b.order then
      return a.order < b.order
    end
    return a.name < b.name
  end)
  return list
end

--- Give the resource/liquid brush tool to `player` configured for `kind` and `name`.
--- @param player LuaPlayer
--- @param kind string  "tile"|"resource"|"erase"
--- @param name string?
function M.give_brush(player, kind, name)
  if not (player and player.valid) then
    return
  end
  local state = sandbox.get_player_state(player.index)
  state.brush.kind = kind
  if name then
    state.brush.name = name
  end

  player.clear_cursor()
  if player.cursor_stack then
    player.cursor_stack.set_stack({ name = "bpb-resource-brush", count = 1 })
  end
end

--- Erase resources and restore checkerboard lab tiles in the given inclusive integer tile bounds.
--- @param surface LuaSurface
--- @param min_x integer
--- @param min_y integer
--- @param max_x integer
--- @param max_y integer
function M.erase_area(surface, min_x, min_y, max_x, max_y)
  if not (surface and surface.valid) then
    return
  end
  local existing = surface.find_entities_filtered({
    type = "resource",
    area = { { min_x - 0.5, min_y - 0.5 }, { max_x + 1.5, max_y + 1.5 } },
  })
  for _, ent in ipairs(existing) do
    if ent.valid then
      ent.destroy()
    end
  end

  local tiles = {}
  for x = min_x, max_x do
    for y = min_y, max_y do
      tiles[#tiles + 1] = {
        name = lab_tile_at(x, y),
        position = { x, y },
      }
    end
  end
  if #tiles > 0 then
    surface.set_tiles(tiles, true, false, true, true)
  end
end

local function clamp_bounds(area)
  local min_x = math.floor(area.left_top.x)
  local min_y = math.floor(area.left_top.y)
  local max_x = math.floor(area.right_bottom.x)
  local max_y = math.floor(area.right_bottom.y)
  if max_x - min_x + 1 > MAX_SPAN then
    max_x = min_x + MAX_SPAN - 1
  end
  if max_y - min_y + 1 > MAX_SPAN then
    max_y = min_y + MAX_SPAN - 1
  end
  return min_x, min_y, max_x, max_y
end

local function ensure_solid_ground_for_spot(surface, cx, cy, half_w, half_h)
  local tiles = {}
  local x0 = math.floor(cx - half_w)
  local y0 = math.floor(cy - half_h)
  local x1 = math.floor(cx + half_w)
  local y1 = math.floor(cy + half_h)
  for x = x0, x1 do
    for y = y0, y1 do
      local t = surface.get_tile(x, y)
      if t and t.valid and t.prototype.fluid ~= nil then
        tiles[#tiles + 1] = { name = lab_tile_at(x, y), position = { x, y } }
      end
    end
  end
  if #tiles > 0 then
    surface.set_tiles(tiles, true, false, true, true)
  end
end

--- Paint the selected area with the player's currently configured brush.
--- @param player LuaPlayer
--- @param surface LuaSurface
--- @param area BoundingBox
function M.paint_area(player, surface, area)
  if not sandbox.is_sandbox_surface(surface) then
    if player.cursor_stack and player.cursor_stack.valid_for_read and player.cursor_stack.name == "bpb-resource-brush" then
      player.clear_cursor()
    end
    player.print({ "bpb.msg-surface-only" })
    return
  end

  local state = sandbox.get_player_state(player.index)
  local min_x, min_y, max_x, max_y = clamp_bounds(area)
  local kind = state.brush.kind

  if kind == "erase" then
    M.erase_area(surface, min_x, min_y, max_x, max_y)
    return
  end

  if kind == "tile" then
    local tile_name = state.brush.name
    if not (tile_name and prototypes.tile[tile_name]) then
      return
    end
    local existing = surface.find_entities_filtered({
      type = "resource",
      area = { { min_x, min_y }, { max_x + 1, max_y + 1 } },
    })
    for _, ent in ipairs(existing) do
      if ent.valid then
        ent.destroy()
      end
    end
    local tiles = {}
    for x = min_x, max_x do
      for y = min_y, max_y do
        tiles[#tiles + 1] = {
          name = tile_name,
          position = { x, y },
        }
      end
    end
    if #tiles > 0 then
      surface.set_tiles(tiles, true, true, true, true)
    end
    return
  end

  if kind == "resource" then
    local res_name = state.brush.name
    local proto = res_name and prototypes.entity[res_name]
    if not proto then
      return
    end

    local box = proto.collision_box or proto.selection_box
    local w = 1
    local h = 1
    if box then
      w = math.max(1, math.ceil(box.right_bottom.x - box.left_top.x))
      h = math.max(1, math.ceil(box.right_bottom.y - box.left_top.y))
    end

    if proto.infinite_resource or w > 1 or h > 1 then
      local normal = proto.normal_resource_amount or 300000
      local min_amt = proto.minimum_resource_amount or 1
      local yield_pct = state.brush.infinite_yield_pct or 1000
      local amount = math.max(min_amt, math.floor(normal * (yield_pct / 100)))

      local step_x = math.max(w, 3)
      local step_y = math.max(h, 3)
      local span_x = max_x - min_x + 1
      local span_y = max_y - min_y + 1

      if span_x < step_x and span_y < step_y then
        local cx = math.floor((min_x + max_x) / 2) + 0.5
        local cy = math.floor((min_y + max_y) / 2) + 0.5
        ensure_solid_ground_for_spot(surface, cx, cy, step_x / 2, step_y / 2)
        local overlap = surface.find_entities_filtered({
          type = "resource",
          area = { { cx - step_x / 2, cy - step_y / 2 }, { cx + step_x / 2, cy + step_y / 2 } },
        })
        for _, ent in ipairs(overlap) do
          if ent.valid then
            ent.destroy()
          end
        end
        surface.create_entity({
          name = res_name,
          position = { cx, cy },
          amount = amount,
        })
      else
        local existing = surface.find_entities_filtered({
          type = "resource",
          area = { { min_x - 0.5, min_y - 0.5 }, { max_x + 1.5, max_y + 1.5 } },
        })
        for _, ent in ipairs(existing) do
          if ent.valid then
            ent.destroy()
          end
        end
        for x = min_x + math.floor(step_x / 2), max_x, step_x do
          for y = min_y + math.floor(step_y / 2), max_y, step_y do
            local cx = x + 0.5
            local cy = y + 0.5
            ensure_solid_ground_for_spot(surface, cx, cy, step_x / 2, step_y / 2)
            surface.create_entity({
              name = res_name,
              position = { cx, cy },
              amount = amount,
            })
          end
        end
      end
    else
      local amount = state.brush.ore_amount or 1000000
      local existing = surface.find_entities_filtered({
        type = "resource",
        area = { { min_x, min_y }, { max_x + 1, max_y + 1 } },
      })
      for _, ent in ipairs(existing) do
        if ent.valid then
          ent.destroy()
        end
      end
      for x = min_x, max_x do
        for y = min_y, max_y do
          local tile = surface.get_tile(x, y)
          if tile and tile.valid and tile.prototype.fluid == nil then
            surface.create_entity({
              name = res_name,
              position = { x + 0.5, y + 0.5 },
              amount = amount,
            })
          end
        end
      end
    end
  end
end

--- Handle reverse / alt area selection to erase resources and restore lab floor.
--- @param player LuaPlayer
--- @param surface LuaSurface
--- @param area BoundingBox
function M.handle_erase_selection(player, surface, area)
  if not sandbox.is_sandbox_surface(surface) then
    if player.cursor_stack and player.cursor_stack.valid_for_read and player.cursor_stack.name == "bpb-resource-brush" then
      player.clear_cursor()
    end
    player.print({ "bpb.msg-surface-only" })
    return
  end
  local min_x, min_y, max_x, max_y = clamp_bounds(area)
  M.erase_area(surface, min_x, min_y, max_x, max_y)
end

return M
