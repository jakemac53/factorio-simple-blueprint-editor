local sandbox = require("scripts.sandbox")

local M = {}

--- Register `entity` if it is a requester chest on a blueprint editor sandbox surface, and refill it immediately.
--- @param entity LuaEntity?
function M.register_entity(entity)
  if not (entity and entity.valid) then
    return
  end
  if not sandbox.is_sandbox_surface(entity.surface) then
    return
  end
  if entity.prototype.logistic_mode ~= "requester" then
    return
  end
  local sb = sandbox.get_sandbox_by_surface(entity.surface)
  if not sb then
    return
  end
  if entity.unit_number then
    sb.requester_chests[entity.unit_number] = entity
  end
  M.refill_chest(entity)
end

--- Keep a single requester chest stocked to match all of its active logistic requests.
--- @param chest LuaEntity?
function M.refill_chest(chest)
  if not (chest and chest.valid) then
    return
  end
  local lp = chest.get_logistic_point(defines.logistic_member_index.logistic_container)
  if not (lp and lp.valid and lp.enabled) then
    return
  end
  local inv = chest.get_inventory(defines.inventory.chest)
  if not (inv and inv.valid) then
    return
  end

  local filters = lp.filters
  local requested = {}

  if filters then
    for _, filter in ipairs(filters) do
      if filter and filter.name and (filter.type == nil or filter.type == "item") then
        local quality = filter.quality or "normal"
        local key = filter.name .. "\0" .. quality
        requested[key] = true

        local current = inv.get_item_count({ name = filter.name, quality = quality })
        local target_min = filter.count or 0
        if target_min > 0 and current < target_min then
          inv.insert({ name = filter.name, count = target_min - current, quality = quality })
        elseif filter.max_count and current > filter.max_count then
          inv.remove({ name = filter.name, count = current - filter.max_count, quality = quality })
        end
      end
    end
  end

  if lp.trash_not_requested then
    for _, item in ipairs(inv.get_contents()) do
      local quality = item.quality or "normal"
      local key = item.name .. "\0" .. quality
      if not requested[key] then
        inv.remove({ name = item.name, count = item.count, quality = quality })
      end
    end
  end
end

--- Scan all sandbox surfaces and rebuild the tracked requester chest registry.
function M.rebuild_all()
  sandbox.init_storage()
  for _, sb in pairs(storage.sandboxes) do
    sb.requester_chests = {}
    local surface = game.get_surface(sb.surface_name)
    if surface and surface.valid then
      for _, entity in pairs(surface.find_entities_filtered({ type = "logistic-container" })) do
        if entity.valid and entity.prototype.logistic_mode == "requester" and entity.unit_number then
          sb.requester_chests[entity.unit_number] = entity
          M.refill_chest(entity)
        end
      end
    end
  end
end

--- Periodically refill all tracked requester chests on every sandbox surface.
function M.tick_all()
  sandbox.init_storage()
  for _, sb in pairs(storage.sandboxes) do
    if not sb.paused and sb.requester_chests then
      for unit_number, chest in pairs(sb.requester_chests) do
        if chest and chest.valid then
          M.refill_chest(chest)
        else
          sb.requester_chests[unit_number] = nil
        end
      end
    end
  end
end

return M
