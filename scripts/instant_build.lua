local sandbox = require("scripts.sandbox")
local requester = require("scripts.requester")

local M = {}

local function configure_built_entity(entity)
  if not (entity and entity.valid) then
    return
  end
  if entity.type == "electric-energy-interface" and entity.power_production == 0 then
    entity.power_production = 1e12 / 60
    entity.electric_buffer_size = 1e12
  end
  requester.register_entity(entity)
end

--- Fulfill an `item-request-proxy` (modules, fuel, ammo, equipment) immediately and remove the proxy.
--- @param proxy LuaEntity?
function M.fulfill_item_request_proxy(proxy)
  if not (proxy and proxy.valid) then
    return
  end
  local target = proxy.proxy_target
  if not (target and target.valid) then
    proxy.destroy()
    return
  end

  local plans = proxy.insert_plan
  if plans then
    for _, plan in ipairs(plans) do
      local item_name = plan.id and plan.id.name
      local quality = (plan.id and plan.id.quality) or "normal"
      if item_name and plan.items then
        if plan.items.in_inventory then
          for _, pos in ipairs(plan.items.in_inventory) do
            local inv = target.get_inventory(pos.inventory)
            if inv and inv.valid then
              local count = pos.count or 1
              -- InventoryPosition.stack uses 0-based indexing.
              local slot_index = (pos.stack or 0) + 1
              local slot = (slot_index >= 1 and slot_index <= #inv) and inv[slot_index] or nil
              if slot and slot.valid and not slot.valid_for_read then
                slot.set_stack({ name = item_name, count = count, quality = quality })
              else
                inv.insert({ name = item_name, count = count, quality = quality })
              end
            end
          end
        end
        if plan.items.grid_count and plan.items.grid_count > 0 and target.grid then
          for _ = 1, plan.items.grid_count do
            target.grid.put({ name = item_name, quality = quality })
          end
        end
      end
    end
  end

  if proxy.valid then
    proxy.destroy()
  end
end

--- Handle newly placed entities, ghosts, and item request proxies on sandbox surfaces.
--- @param event EventData.on_built_entity|EventData.on_robot_built_entity|EventData.script_raised_built|EventData.script_raised_revive|EventData.on_entity_cloned
function M.on_built_entity(event)
  local entity = event.entity or event.created_entity or event.destination
  if not (entity and entity.valid) then
    return
  end
  local sb = sandbox.get_sandbox_by_surface(entity.surface)
  if not sb then
    return
  end

  if sb.instant_build then
    if entity.type == "entity-ghost" then
      local _, revived, proxy = entity.silent_revive({ raise_revive = true })
      if proxy and proxy.valid then
        M.fulfill_item_request_proxy(proxy)
      end
      if revived and revived.valid then
        configure_built_entity(revived)
      end
      return
    elseif entity.type == "tile-ghost" then
      entity.silent_revive({ raise_revive = true })
      return
    elseif entity.type == "item-request-proxy" then
      M.fulfill_item_request_proxy(entity)
      return
    end
  end

  configure_built_entity(entity)
end

--- Instantly remove entities marked for deconstruction on sandbox surfaces when instant build is active.
--- @param event EventData.on_marked_for_deconstruction
function M.on_marked_for_deconstruction(event)
  local entity = event.entity
  if not (entity and entity.valid) then
    return
  end
  if entity.type == "character" then
    return
  end
  local sb = sandbox.get_sandbox_by_surface(entity.surface)
  if sb and sb.instant_build then
    entity.destroy()
  end
end

--- Instantly apply upgrades on sandbox surfaces when instant build is active.
--- @param event EventData.on_marked_for_upgrade
function M.on_marked_for_upgrade(event)
  local entity = event.entity
  if not (entity and entity.valid) then
    return
  end
  local sb = sandbox.get_sandbox_by_surface(entity.surface)
  if sb and sb.instant_build then
    local _, upgraded = entity.apply_upgrade()
    if upgraded and upgraded.valid then
      configure_built_entity(upgraded)
    end
  end
end

return M
