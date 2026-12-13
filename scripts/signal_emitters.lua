local M = {}

local INT32_MIN = -2147483648
local INT32_MAX = 2147483647

local function clamp_int32(v)
  v = math.floor(v)
  if v > INT32_MAX then
    return INT32_MAX
  elseif v < INT32_MIN then
    return INT32_MIN
  end
  return v
end

--- Accumulate an integer signal into `acc`.
--- @param acc table
--- @param sig_type string?
--- @param name string?
--- @param quality string?
--- @param count number?
function M.add_signal(acc, sig_type, name, quality, count)
  if not name or not count then
    return
  end
  local c = math.floor(count)
  if c == 0 then
    return
  end
  sig_type = sig_type or "item"
  quality = quality or "normal"
  local key = sig_type .. "\0" .. name .. "\0" .. quality
  local existing = acc[key]
  if existing then
    existing.count = clamp_int32(existing.count + c)
  else
    acc[key] = {
      key = key,
      type = sig_type,
      name = name,
      quality = quality,
      count = clamp_int32(c),
    }
  end
end

--- Accumulate a SignalID value from a control behavior property.
--- @param acc table
--- @param signal_id SignalID?
--- @param count number?
function M.add_signal_id(acc, signal_id, count)
  if not signal_id or not signal_id.name then
    return
  end
  M.add_signal(acc, signal_id.type or "item", signal_id.name, signal_id.quality or "normal", count)
end

--- Accumulate all items from a LuaInventory.
--- @param acc table
--- @param inv LuaInventory?
function M.add_inventory(acc, inv)
  if not (inv and inv.valid) then
    return
  end
  local contents = inv.get_contents()
  for _, item in ipairs(contents) do
    M.add_signal(acc, "item", item.name, item.quality or "normal", item.count)
  end
end

--- Accumulate burner fuel inventory and currently burning fuel.
--- @param acc table
--- @param entity LuaEntity
local function add_burner_fuel(acc, entity)
  local burner = entity.burner
  if not (burner and burner.valid) then
    return
  end
  M.add_inventory(acc, burner.inventory)
  local burning = burner.currently_burning
  if burning and burning.name then
    local quality_name = (burning.quality and burning.quality.name) or "normal"
    M.add_signal(acc, "item", burning.name.name, quality_name, 1)
  end
end

local function add_recipe_ingredients(acc, recipe, quality)
  if not recipe then
    return
  end
  local quality_name = (quality and quality.name) or "normal"
  for _, ing in ipairs(recipe.ingredients) do
    if ing.type == "fluid" then
      M.add_signal(acc, "fluid", ing.name, "normal", ing.amount)
    else
      M.add_signal(acc, "item", ing.name, quality_name, ing.amount)
    end
  end
end

M.emitters = {
  crafter_contents = function(entity, cb, acc)
    M.add_inventory(acc, entity.get_inventory(defines.inventory.crafter_input))
    M.add_inventory(acc, entity.get_inventory(defines.inventory.crafter_output))
    M.add_inventory(acc, entity.get_inventory(defines.inventory.crafter_trash))
    for fluid_name, amount in pairs(entity.get_fluid_contents()) do
      M.add_signal(acc, "fluid", fluid_name, "normal", amount)
    end
    if cb.include_in_crafting and entity.is_crafting() and entity.crafting_progress > 0 then
      local recipe, quality = entity.get_recipe()
      add_recipe_ingredients(acc, recipe, quality)
    end
  end,

  crafter_ingredients = function(entity, _, acc)
    local recipe, quality = entity.get_recipe()
    add_recipe_ingredients(acc, recipe, quality)
  end,

  crafter_working = function(entity, cb, acc)
    if entity.status == defines.entity_status.working then
      M.add_signal_id(acc, cb.circuit_working_signal, 1)
    end
  end,

  burner_fuel = function(entity, _, acc)
    add_burner_fuel(acc, entity)
  end,

  lab_contents = function(entity, _, acc)
    M.add_inventory(acc, entity.get_inventory(defines.inventory.lab_input))
    M.add_inventory(acc, entity.get_inventory(defines.inventory.lab_trash))
  end,

  lab_research_cost = function(entity, _, acc)
    local force = entity.force
    local tech = force and force.current_research
    if not (tech and tech.valid) then
      return
    end
    local remaining_units = math.ceil(tech.research_unit_count * (1 - (force.research_progress or 0)))
    if remaining_units <= 0 then
      return
    end
    for _, ing in ipairs(tech.research_unit_ingredients) do
      if ing.type == "fluid" then
        M.add_signal(acc, "fluid", ing.name, "normal", ing.amount * remaining_units)
      else
        M.add_signal(acc, "item", ing.name, "normal", ing.amount * remaining_units)
      end
    end
  end,

  lab_technology_level = function(entity, cb, acc)
    local force = entity.force
    local tech = force and force.current_research
    if tech and tech.valid then
      M.add_signal_id(acc, cb.technology_level_signal, tech.level)
    end
  end,

  reactor_temperature = function(entity, cb, acc)
    M.add_signal_id(acc, cb.temperature_signal, math.floor(entity.temperature or 0))
  end,

  roboport_robot_stats = function(entity, cb, acc)
    local net = entity.logistic_network
    if not (net and net.valid) then
      return
    end
    M.add_signal_id(acc, cb.available_logistic_output_signal, net.available_logistic_robots)
    M.add_signal_id(acc, cb.total_logistic_output_signal, net.all_logistic_robots)
    M.add_signal_id(acc, cb.available_construction_output_signal, net.available_construction_robots)
    M.add_signal_id(acc, cb.total_construction_output_signal, net.all_construction_robots)
    M.add_signal_id(acc, cb.roboport_count_output_signal, #net.cells)
  end,

  rocket_silo_launched = function(_, cb, acc, entry, color, tick)
    local pulse_tick = (color == "red") and entry.pulse_red_tick or entry.pulse_green_tick
    if pulse_tick and tick <= pulse_tick then
      M.add_signal_id(acc, cb.launched_signal, 1)
    end
  end,

  hub_damage_taken = function(entity, cb, acc)
    local platform = entity.surface and entity.surface.platform
    if platform and platform.valid and platform.damaged_tiles then
      M.add_signal_id(acc, cb.damage_taken_signal, #platform.damaged_tiles)
    end
  end,

  hub_speed = function(entity, cb, acc)
    local platform = entity.surface and entity.surface.platform
    if platform and platform.valid then
      local km_per_sec = math.floor(math.abs(platform.speed or 0) * 60 + 0.5)
      M.add_signal_id(acc, cb.speed_signal, km_per_sec)
    end
  end,

  hub_moving_from = function(entity, _, acc)
    local platform = entity.surface and entity.surface.platform
    if not (platform and platform.valid) then
      return
    end
    local conn = platform.space_connection
    if conn then
      M.add_signal(acc, "space-location", conn.from.name, "normal", 1)
    elseif platform.space_location then
      M.add_signal(acc, "space-location", platform.space_location.name, "normal", 1)
    end
  end,

  hub_moving_to = function(entity, _, acc)
    local platform = entity.surface and entity.surface.platform
    if not (platform and platform.valid) then
      return
    end
    local conn = platform.space_connection
    if conn then
      M.add_signal(acc, "space-location", conn.to.name, "normal", 2)
    elseif platform.space_location then
      M.add_signal(acc, "space-location", platform.space_location.name, "normal", 2)
    end
  end,

  train_stop_contents = function(entity, _, acc)
    local train = entity.get_stopped_train()
    if not (train and train.valid) then
      return
    end
    for _, item in ipairs(train.get_contents()) do
      M.add_signal(acc, "item", item.name, item.quality or "normal", item.count)
    end
    for fluid_name, amount in pairs(train.get_fluid_contents()) do
      M.add_signal(acc, "fluid", fluid_name, "normal", amount)
    end
  end,

  train_stop_stopped_train = function(entity, cb, acc)
    local train = entity.get_stopped_train()
    if train and train.valid then
      M.add_signal_id(acc, cb.stopped_train_signal, train.id)
    end
  end,

  train_stop_trains_count = function(entity, cb, acc)
    M.add_signal_id(acc, cb.trains_count_signal, entity.trains_count)
  end,

  fluid_temperature = function(entity, cb, acc)
    local fluid = entity.get_fluid(1)
    if fluid and fluid.amount > 0 then
      M.add_signal_id(acc, cb.temperature_signal, math.floor(fluid.temperature or 0))
    end
  end,
}

--- Write accumulated signals to a hidden constant combinator if changed.
--- @param combinator LuaEntity
--- @param acc table
--- @param last_signature string?
--- @return string
function M.apply_signals_to_combinator(combinator, acc, last_signature)
  local entries = {}
  for _, entry in pairs(acc) do
    if entry.count ~= 0 then
      entries[#entries + 1] = entry
    end
  end
  table.sort(entries, function(a, b)
    return a.key < b.key
  end)

  local sig_parts = {}
  for i, entry in ipairs(entries) do
    sig_parts[i] = entry.key .. "=" .. tostring(entry.count)
  end
  local sig_str = table.concat(sig_parts, ";")
  if sig_str == last_signature then
    return sig_str
  end

  local cb = combinator.get_or_create_control_behavior()
  cb.enabled = true
  local section = (cb.sections_count > 0) and cb.get_section(1) or cb.add_section()
  if section and section.is_manual then
    local filters = {}
    for i, entry in ipairs(entries) do
      filters[i] = {
        value = {
          type = entry.type,
          name = entry.name,
          quality = entry.quality or "normal",
          comparator = "=",
        },
        min = entry.count,
      }
    end
    section.filters = filters
  end

  return sig_str
end

return M
