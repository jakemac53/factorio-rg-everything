local util = require("util")
local machine_specs = require("scripts.machine_specs")
local signal_emitters = require("scripts.signal_emitters")

local M = {}

local PROXY_NAME = "rge-hidden-proxy-container"
local COMBINATOR_NAME = "rge-hidden-combinator"

local function make_pos_key(surface_index, position)
  return string.format("%d:%.2f:%.2f", surface_index, position.x, position.y)
end

function M.init_storage()
  storage.entities = storage.entities or {}
  storage.ticked = storage.ticked or {}
  storage.destroyed_map = storage.destroyed_map or {}
  storage.open_guis = storage.open_guis or {}
  storage.by_pos = storage.by_pos or {}
  storage.recent_removed = storage.recent_removed or {}
  storage.recent_removed_tick = storage.recent_removed_tick or 0

  for unit_number, entry in pairs(storage.entities) do
    if entry.entity and entry.entity.valid and not entry.pos_key then
      local pos_key = make_pos_key(entry.entity.surface_index, entry.entity.position)
      entry.pos_key = pos_key
      storage.by_pos[pos_key] = unit_number
    end
  end
end

local function destroy_entity(ent)
  if ent and ent.valid then
    ent.destroy()
  end
end

local function destroy_helpers(entry)
  if not entry then
    return
  end
  destroy_entity(entry.proxy_red)
  destroy_entity(entry.proxy_green)
  destroy_entity(entry.comb_red)
  destroy_entity(entry.comb_green)
  entry.proxy_red = nil
  entry.proxy_green = nil
  entry.comb_red = nil
  entry.comb_green = nil
  entry.sig_red = nil
  entry.sig_green = nil
end

--- Clean up all hidden helpers and tracking state for `unit_number`.
--- @param unit_number uint64?
function M.cleanup_unit_number(unit_number)
  if not unit_number then
    return
  end
  local entry = storage.entities[unit_number]
  if entry then
    destroy_helpers(entry)
    if entry.pos_key and storage.by_pos[entry.pos_key] == unit_number then
      storage.by_pos[entry.pos_key] = nil
    end
    if entry.reg_number then
      storage.destroyed_map[entry.reg_number] = nil
    end
    storage.entities[unit_number] = nil
  end
  storage.ticked[unit_number] = nil
end

--- Check if `entity` has at least one non-script circuit wire (real or ghost).
--- @param entity LuaEntity?
--- @return boolean
function M.has_player_circuit_connection(entity)
  if not (entity and entity.valid) then
    return false
  end
  for _, cid in ipairs({ defines.wire_connector_id.circuit_red, defines.wire_connector_id.circuit_green }) do
    local conn = entity.get_wire_connector(cid, false)
    if conn and conn.valid then
      for _, link in ipairs(conn.connections) do
        if link.origin ~= defines.wire_origin.script then
          return true
        end
      end
    end
  end
  return false
end

local function read_native_enabled(cb, out)
  if out.enum then
    return cb[out.native_field] ~= out.enum.none_value
  end
  return cb[out.native_field] == true
end

local function write_native_enabled(cb, out, enabled, enum_modes)
  if out.enum then
    if enabled then
      local mode = (enum_modes and enum_modes[out.id]) or out.enum.default_value
      cb[out.native_field] = mode
    else
      cb[out.native_field] = out.enum.none_value
    end
  else
    cb[out.native_field] = enabled and true or false
  end
end

--- Read the effective per-output R/G configuration for `entity`.
--- @param entity LuaEntity
--- @return table? config `{ outputs = { [id] = { red = bool, green = bool } }, enum_modes = { [id] = value } }`
function M.read_effective_config(entity)
  local spec, cb = machine_specs.get_spec_for_entity(entity)
  if not (spec and cb) then
    return nil
  end

  local applicable = machine_specs.get_applicable_outputs(spec, entity)
  local stored = entity.unit_number and storage.entities[entity.unit_number]
  if stored then
    local outputs = {}
    local enum_modes = {}
    for _, out in ipairs(applicable) do
      local mask = stored.outputs[out.id]
      outputs[out.id] = {
        red = mask and mask.red == true or false,
        green = mask and mask.green == true or false,
      }
      if out.enum then
        local mode = stored.enum_modes and stored.enum_modes[out.id] or out.enum.default_value
        if read_native_enabled(cb, out) then
          mode = cb[out.native_field]
        end
        enum_modes[out.id] = mode
      end
    end
    return { outputs = outputs, enum_modes = enum_modes }
  end

  local net = cb.output_networks or { red = true, green = true }
  local outputs = {}
  local enum_modes = {}
  for _, out in ipairs(applicable) do
    local enabled = read_native_enabled(cb, out)
    outputs[out.id] = {
      red = enabled and (net.red == true),
      green = enabled and (net.green == true),
    }
    if out.enum then
      if enabled then
        enum_modes[out.id] = cb[out.native_field]
      else
        enum_modes[out.id] = out.enum.default_value
      end
    end
  end
  return { outputs = outputs, enum_modes = enum_modes }
end

local function wire_connector_id_for_color(color)
  if color == "red" then
    return defines.wire_connector_id.circuit_red
  end
  return defines.wire_connector_id.circuit_green
end

local function ensure_hidden_helper(entity, existing, prototype_name, color)
  if existing and existing.valid then
    if existing.surface == entity.surface then
      if existing.position.x ~= entity.position.x or existing.position.y ~= entity.position.y then
        existing.teleport(entity.position)
      end
      return existing
    end
    existing.destroy()
  end

  local helper = entity.surface.create_entity({
    name = prototype_name,
    position = entity.position,
    force = entity.force,
    create_build_effect_smoke = false,
  })
  if not (helper and helper.valid) then
    return nil
  end
  helper.destructible = false
  helper.operable = false

  local cid = wire_connector_id_for_color(color)
  local src_conn = entity.get_wire_connector(cid, true)
  local dst_conn = helper.get_wire_connector(cid, true)
  if src_conn and dst_conn then
    src_conn.connect_to(dst_conn, false, defines.wire_origin.script)
  end

  return helper
end

local function configure_proxy(proxy, source_entity, source_cb, spec, fields, color)
  local target_entity = source_entity
  local target_inventory = machine_specs.get_proxy_inventory(spec, source_entity)
  if source_entity.type == "proxy-container" then
    target_entity = source_entity.proxy_target_entity
    target_inventory = source_entity.proxy_target_inventory
  end
  if not (target_entity and target_entity.valid and target_inventory) then
    return false
  end

  proxy.proxy_target_entity = target_entity
  proxy.proxy_target_inventory = target_inventory

  local pcb = proxy.get_or_create_control_behavior()
  pcb.read_contents = fields.read_contents == true
  pcb.read_empty_slots = fields.read_empty_slots == true
  pcb.empty_slots_signal = source_cb.empty_slots_signal
  pcb.output_networks = {
    red = (color == "red"),
    green = (color == "green"),
  }
  return true
end

local function find_out_spec(applicable, id)
  for _, out in ipairs(applicable) do
    if out.id == id then
      return out
    end
  end
  return nil
end

local function has_continuous_emulated(list, applicable)
  for _, id in ipairs(list) do
    if id ~= "read_launched" then
      local out = find_out_spec(applicable, id)
      if out and out.emitter then
        return true
      end
    end
  end
  return false
end

local function update_combinator_for_color(entity, cb, applicable, entry, color, tick)
  local comb = (color == "red") and entry.comb_red or entry.comb_green
  if not (comb and comb.valid) then
    return
  end
  local list = (color == "red") and entry.emulated_red or entry.emulated_green
  local acc = {}
  for _, id in ipairs(list) do
    local out = find_out_spec(applicable, id)
    if out and out.emitter then
      local fn = signal_emitters.emitters[out.emitter]
      if fn then
        fn(entity, cb, acc, entry, color, tick)
      end
    end
  end

  local sig = signal_emitters.apply_signals_to_combinator(
    comb,
    acc,
    (color == "red") and entry.sig_red or entry.sig_green
  )
  if color == "red" then
    entry.sig_red = sig
  else
    entry.sig_green = sig
  end
end

--- Update emulated combinators for a single tracked entity entry.
--- @param entry table
--- @param tick uint
--- @return boolean still_needs_tick
function M.update_emulated_entity(entry, tick)
  local entity = entry.entity
  if not (entity and entity.valid) then
    return false
  end
  local spec, cb = machine_specs.get_spec_for_entity(entity)
  if not (spec and cb) then
    return false
  end
  local applicable = machine_specs.get_applicable_outputs(spec, entity)

  update_combinator_for_color(entity, cb, applicable, entry, "red", tick)
  update_combinator_for_color(entity, cb, applicable, entry, "green", tick)

  if entry.pulse_red_tick and tick > entry.pulse_red_tick then
    entry.pulse_red_tick = nil
  end
  if entry.pulse_green_tick and tick > entry.pulse_green_tick then
    entry.pulse_green_tick = nil
  end

  local keep_ticked = has_continuous_emulated(entry.emulated_red, applicable)
    or has_continuous_emulated(entry.emulated_green, applicable)
    or entry.pulse_red_tick ~= nil
    or entry.pulse_green_tick ~= nil

  return keep_ticked
end

local function pick_native_mask(enabled_list)
  for _, item in ipairs(enabled_list) do
    if item.out.must_be_native then
      return { red = item.r, green = item.g }
    end
  end

  local candidates = {
    { red = true, green = false },
    { red = false, green = true },
    { red = true, green = true },
  }

  local best_mask = { red = enabled_list[1].r, green = enabled_list[1].g }
  local best_score = -1

  for _, cand in ipairs(candidates) do
    local score = 0
    for _, item in ipairs(enabled_list) do
      local can_native = (not cand.red or item.r) and (not cand.green or item.g)
      if can_native then
        score = score + (item.out.native_priority or 1) * 10
        if cand.red == item.r and cand.green == item.g then
          score = score + 1
        end
      end
    end
    if score > best_score then
      best_score = score
      best_mask = cand
    end
  end

  return best_mask
end

local function ensure_entry(entity, config)
  local unit_number = entity.unit_number
  if not unit_number then
    return nil
  end

  local entry = storage.entities[unit_number]
  if not entry then
    local reg_number = script.register_on_object_destroyed(entity)
    storage.destroyed_map[reg_number] = unit_number
    entry = {
      entity = entity,
      unit_number = unit_number,
      reg_number = reg_number,
    }
    storage.entities[unit_number] = entry
  end

  local pos_key = make_pos_key(entity.surface_index, entity.position)
  if entry.pos_key and entry.pos_key ~= pos_key and storage.by_pos[entry.pos_key] == unit_number then
    storage.by_pos[entry.pos_key] = nil
  end
  entry.pos_key = pos_key
  storage.by_pos[pos_key] = unit_number
  entry.entity = entity
  entry.outputs = util.table.deepcopy(config.outputs)
  entry.enum_modes = util.table.deepcopy(config.enum_modes or {})
  return entry
end

--- Return whether per-output R/G filtering is enabled on `entity`.
--- @param entity LuaEntity?
--- @return boolean
function M.is_enabled(entity)
  return entity ~= nil and entity.valid and entity.unit_number ~= nil and storage.entities[entity.unit_number] ~= nil
end

--- Enable or disable per-output R/G filtering on `entity`.
--- @param entity LuaEntity
--- @param enabled boolean
function M.set_enabled(entity, enabled)
  if not (entity and entity.valid and entity.unit_number) then
    return
  end

  if enabled then
    local config = M.read_effective_config(entity)
    if config then
      M.reconcile(entity, config)
    end
    return
  end

  local entry = storage.entities[entity.unit_number]
  if not entry then
    return
  end

  local outputs = entry.outputs
  local enum_modes = entry.enum_modes
  M.cleanup_unit_number(entity.unit_number)

  local spec, cb = machine_specs.get_spec_for_entity(entity)
  if not (spec and cb) then
    return
  end

  local applicable = machine_specs.get_applicable_outputs(spec, entity)
  local any_red = false
  local any_green = false
  for _, out in ipairs(applicable) do
    local mask = outputs and outputs[out.id]
    if mask then
      if mask.red then
        any_red = true
      end
      if mask.green then
        any_green = true
      end
    end
  end

  if (any_red or any_green) and cb.output_networks ~= nil then
    cb.output_networks = { red = any_red, green = any_green }
  end

  for _, out in ipairs(applicable) do
    local mask = outputs and outputs[out.id]
    local is_on = mask and (mask.red or mask.green) or false
    write_native_enabled(cb, out, is_on, enum_modes)
  end
end

--- Apply `config` to `entity`, splitting across native / proxy / combinator backends as needed.
--- @param entity LuaEntity
--- @param config table
function M.reconcile(entity, config)
  if not (entity and entity.valid) then
    return
  end
  local spec, cb = machine_specs.get_spec_for_entity(entity)
  if not (spec and cb) then
    return
  end

  local applicable = machine_specs.get_applicable_outputs(spec, entity)
  local enabled_list = {}
  for _, out in ipairs(applicable) do
    local mask = config.outputs[out.id]
    local r = mask and mask.red == true or false
    local g = mask and mask.green == true or false
    if r or g then
      enabled_list[#enabled_list + 1] = { out = out, r = r, g = g }
    end
  end

  local entry = ensure_entry(entity, config)
  if not entry then
    return
  end

  -- Case 0: no outputs enabled -> keep tracked so Enable stays checked, with zero helpers
  if #enabled_list == 0 then
    for _, out in ipairs(applicable) do
      write_native_enabled(cb, out, false, config.enum_modes)
    end
    destroy_helpers(entry)
    entry.emulated_red = {}
    entry.emulated_green = {}
    storage.ticked[entity.unit_number] = nil
    return
  end

  -- Check if all enabled outputs share the exact same {red, green} mask
  local first_r, first_g = enabled_list[1].r, enabled_list[1].g
  local all_same = true
  for i = 2, #enabled_list do
    if enabled_list[i].r ~= first_r or enabled_list[i].g ~= first_g then
      all_same = false
      break
    end
  end

  -- Case 1: uniform mask -> 100% native, keep tracked with zero helpers
  if all_same then
    if cb.output_networks ~= nil then
      cb.output_networks = { red = first_r, green = first_g }
    end
    for _, out in ipairs(applicable) do
      local mask = config.outputs[out.id]
      local is_on = mask and (mask.red or mask.green) or false
      write_native_enabled(cb, out, is_on, config.enum_modes)
    end
    destroy_helpers(entry)
    entry.emulated_red = {}
    entry.emulated_green = {}
    storage.ticked[entity.unit_number] = nil
    return
  end

  -- Case 2: split mode
  local native_mask = pick_native_mask(enabled_list)
  if cb.output_networks ~= nil then
    cb.output_networks = { red = native_mask.red, green = native_mask.green }
  end

  local proxy_red_fields = {}
  local proxy_green_fields = {}
  local has_proxy_red = false
  local has_proxy_green = false
  local emulated_red = {}
  local emulated_green = {}

  for _, out in ipairs(applicable) do
    local mask = config.outputs[out.id]
    local r = mask and mask.red == true or false
    local g = mask and mask.green == true or false
    if not (r or g) then
      write_native_enabled(cb, out, false, config.enum_modes)
    else
      local can_native = (not native_mask.red or r) and (not native_mask.green or g)
      write_native_enabled(cb, out, can_native, config.enum_modes)

      local need_red = r and not (can_native and native_mask.red)
      local need_green = g and not (can_native and native_mask.green)

      if need_red then
        if out.proxy_field then
          proxy_red_fields[out.proxy_field] = true
          has_proxy_red = true
        elseif out.emitter then
          emulated_red[#emulated_red + 1] = out.id
        end
      end

      if need_green then
        if out.proxy_field then
          proxy_green_fields[out.proxy_field] = true
          has_proxy_green = true
        elseif out.emitter then
          emulated_green[#emulated_green + 1] = out.id
        end
      end
    end
  end

  local unit_number = entity.unit_number
  entry.emulated_red = emulated_red
  entry.emulated_green = emulated_green

  if has_proxy_red then
    entry.proxy_red = ensure_hidden_helper(entity, entry.proxy_red, PROXY_NAME, "red")
    if entry.proxy_red then
      configure_proxy(entry.proxy_red, entity, cb, spec, proxy_red_fields, "red")
    end
  else
    destroy_entity(entry.proxy_red)
    entry.proxy_red = nil
  end

  if has_proxy_green then
    entry.proxy_green = ensure_hidden_helper(entity, entry.proxy_green, PROXY_NAME, "green")
    if entry.proxy_green then
      configure_proxy(entry.proxy_green, entity, cb, spec, proxy_green_fields, "green")
    end
  else
    destroy_entity(entry.proxy_green)
    entry.proxy_green = nil
  end

  if #emulated_red > 0 then
    entry.comb_red = ensure_hidden_helper(entity, entry.comb_red, COMBINATOR_NAME, "red")
    if entry.comb_red then
      local ccb = entry.comb_red.get_or_create_control_behavior()
      if ccb.output_networks ~= nil then
        ccb.output_networks = { red = true, green = false }
      end
    end
  else
    destroy_entity(entry.comb_red)
    entry.comb_red = nil
    entry.sig_red = nil
  end

  if #emulated_green > 0 then
    entry.comb_green = ensure_hidden_helper(entity, entry.comb_green, COMBINATOR_NAME, "green")
    if entry.comb_green then
      local ccb = entry.comb_green.get_or_create_control_behavior()
      if ccb.output_networks ~= nil then
        ccb.output_networks = { red = false, green = true }
      end
    end
  else
    destroy_entity(entry.comb_green)
    entry.comb_green = nil
    entry.sig_green = nil
  end

  if #emulated_red > 0 or #emulated_green > 0 then
    local keep_ticked = M.update_emulated_entity(entry, game.tick)
    storage.ticked[unit_number] = keep_ticked and true or nil
  else
    storage.ticked[unit_number] = nil
  end
end

--- Sync signal pickers (such as empty_slots_signal) to any active hidden proxies.
--- @param entity LuaEntity
function M.sync_proxies_for_entity(entity)
  if not (entity and entity.valid and entity.unit_number) then
    return
  end
  local entry = storage.entities[entity.unit_number]
  if not entry then
    return
  end
  local cb = entity.get_control_behavior()
  if not cb then
    return
  end
  if entry.proxy_red and entry.proxy_red.valid then
    local pcb = entry.proxy_red.get_or_create_control_behavior()
    pcb.empty_slots_signal = cb.empty_slots_signal
  end
  if entry.proxy_green and entry.proxy_green.valid then
    local pcb = entry.proxy_green.get_or_create_control_behavior()
    pcb.empty_slots_signal = cb.empty_slots_signal
  end
end

function M.on_tick(event)
  local tick = event.tick
  if storage.recent_removed_tick < tick and next(storage.recent_removed) ~= nil then
    storage.recent_removed = {}
  end
  for unit_number in pairs(storage.ticked) do
    local entry = storage.entities[unit_number]
    if not entry or not (entry.entity and entry.entity.valid) then
      M.cleanup_unit_number(unit_number)
    else
      local keep = M.update_emulated_entity(entry, tick)
      if not keep then
        storage.ticked[unit_number] = nil
      end
    end
  end
end

function M.on_object_destroyed(event)
  local unit_number = storage.destroyed_map[event.registration_number]
  if unit_number then
    storage.destroyed_map[event.registration_number] = nil
    M.cleanup_unit_number(unit_number)
  end
end

local function has_rge_tags(tags)
  return type(tags) == "table" and (tags.rge_enabled == true or type(tags.rge_outputs) == "table")
end

local function apply_saved_config(entity, outputs, enum_modes)
  local config = M.read_effective_config(entity)
  if not config then
    return
  end
  if type(outputs) == "table" then
    for id, mask in pairs(outputs) do
      if config.outputs[id] ~= nil and type(mask) == "table" then
        config.outputs[id] = {
          red = mask.red == true,
          green = mask.green == true,
        }
      end
    end
  end
  if type(enum_modes) == "table" then
    for id, mode in pairs(enum_modes) do
      if config.enum_modes[id] ~= nil then
        config.enum_modes[id] = mode
      end
    end
  end
  M.reconcile(entity, config)
end

function M.on_entity_mined(event)
  local entity = event.entity
  if not (entity and entity.valid and entity.unit_number) then
    return
  end
  local entry = storage.entities[entity.unit_number]
  if entry then
    if storage.recent_removed_tick ~= event.tick then
      storage.recent_removed = {}
      storage.recent_removed_tick = event.tick
    end
    local pos_key = entry.pos_key or make_pos_key(entity.surface_index, entity.position)
    storage.recent_removed[pos_key] = {
      tick = event.tick,
      outputs = util.table.deepcopy(entry.outputs),
      enum_modes = util.table.deepcopy(entry.enum_modes or {}),
    }
  end
  M.cleanup_unit_number(entity.unit_number)
end

function M.on_entity_removed(event)
  local entity = event.entity
  if entity and entity.valid and entity.unit_number then
    M.cleanup_unit_number(entity.unit_number)
  end
end

function M.on_entity_built(event)
  local entity = event.entity or event.destination
  if not (entity and entity.valid) or entity.type == "entity-ghost" then
    return
  end

  local pos_key = make_pos_key(entity.surface_index, entity.position)

  if has_rge_tags(event.tags) then
    storage.recent_removed[pos_key] = nil
    local old_unit = storage.by_pos[pos_key]
    if old_unit and old_unit ~= entity.unit_number then
      local old_entry = storage.entities[old_unit]
      if old_entry and not (old_entry.entity and old_entry.entity.valid) then
        M.cleanup_unit_number(old_unit)
      end
    end
    apply_saved_config(entity, event.tags.rge_outputs, event.tags.rge_enum_modes)
    return
  end

  -- Non-R/G blueprint pasted over an existing R/G-enabled entity (upgrade/mark case)
  if entity.unit_number and storage.entities[entity.unit_number] then
    M.cleanup_unit_number(entity.unit_number)
    return
  end

  -- Same-tick upgrade / fast-replace after mined event
  local tomb = storage.recent_removed[pos_key]
  if tomb and tomb.tick == event.tick then
    storage.recent_removed[pos_key] = nil
    apply_saved_config(entity, tomb.outputs, tomb.enum_modes)
    return
  end

  -- Same-tick fast-replace where old entity was destroyed without mined firing first
  local old_unit = storage.by_pos[pos_key]
  if old_unit and old_unit ~= entity.unit_number then
    local old_entry = storage.entities[old_unit]
    if old_entry and not (old_entry.entity and old_entry.entity.valid) then
      local old_outputs = util.table.deepcopy(old_entry.outputs)
      local old_enum_modes = util.table.deepcopy(old_entry.enum_modes or {})
      M.cleanup_unit_number(old_unit)
      apply_saved_config(entity, old_outputs, old_enum_modes)
      return
    end
  end
end

function M.on_blueprint_settings_pasted(event)
  local entity = event.entity
  if not (entity and entity.valid) or entity.type == "entity-ghost" then
    return
  end
  if has_rge_tags(event.tags) then
    apply_saved_config(entity, event.tags.rge_outputs, event.tags.rge_enum_modes)
  elseif M.is_enabled(entity) then
    M.cleanup_unit_number(entity.unit_number)
  end
end

function M.on_entity_cloned(event)
  local src = event.source
  local dst = event.destination
  if not (src and src.valid and dst and dst.valid) then
    return
  end
  local entry = src.unit_number and storage.entities[src.unit_number]
  if entry then
    M.reconcile(dst, {
      outputs = util.table.deepcopy(entry.outputs),
      enum_modes = util.table.deepcopy(entry.enum_modes or {}),
    })
  end
end

function M.on_entity_settings_pasted(event)
  local src = event.source
  local dst = event.destination
  if not (src and src.valid and dst and dst.valid) or dst.type == "entity-ghost" then
    return
  end

  local src_enabled = M.is_enabled(src)
  local dst_enabled = M.is_enabled(dst)

  if not src_enabled then
    if dst_enabled then
      M.cleanup_unit_number(dst.unit_number)
    end
    return
  end

  local src_cfg = M.read_effective_config(src)
  local dst_cfg = M.read_effective_config(dst)
  if not (src_cfg and dst_cfg) then
    return
  end

  for id in pairs(dst_cfg.outputs) do
    if src_cfg.outputs[id] then
      dst_cfg.outputs[id] = {
        red = src_cfg.outputs[id].red == true,
        green = src_cfg.outputs[id].green == true,
      }
    end
  end
  for id in pairs(dst_cfg.enum_modes) do
    if src_cfg.enum_modes[id] ~= nil then
      dst_cfg.enum_modes[id] = src_cfg.enum_modes[id]
    end
  end
  M.reconcile(dst, dst_cfg)
end

local function resolve_setup_blueprint(event)
  local rec = event.record
  if rec and rec.valid and rec.type == "blueprint" and rec.is_blueprint_setup() then
    return rec
  end
  local stack = event.stack
  if stack and stack.valid_for_read and stack.is_blueprint and stack.is_blueprint_setup() then
    return stack
  end
  local player = event.player_index and game.get_player(event.player_index)
  local to_setup = player and player.valid and player.blueprint_to_setup
  if to_setup and to_setup.valid_for_read and to_setup.is_blueprint and to_setup.is_blueprint_setup() then
    return to_setup
  end
  return nil
end

function M.on_player_setup_blueprint(event)
  local bp = resolve_setup_blueprint(event)
  if not bp then
    return
  end

  local mapping = event.mapping and event.mapping.get()
  if not mapping then
    return
  end

  for bp_index, entity in pairs(mapping) do
    if entity and entity.valid and entity.unit_number then
      local entry = storage.entities[entity.unit_number]
      if entry then
        bp.set_blueprint_entity_tag(bp_index, "rge_enabled", true)
        bp.set_blueprint_entity_tag(bp_index, "rge_outputs", util.table.deepcopy(entry.outputs))
        if entry.enum_modes and next(entry.enum_modes) ~= nil then
          bp.set_blueprint_entity_tag(bp_index, "rge_enum_modes", util.table.deepcopy(entry.enum_modes))
        end
      end
    end
  end
end

local function list_contains(list, target)
  for _, v in ipairs(list) do
    if v == target then
      return true
    end
  end
  return false
end

function M.on_rocket_launched(event)
  local silo = event.rocket_silo
  if not (silo and silo.valid and silo.unit_number) then
    return
  end
  local entry = storage.entities[silo.unit_number]
  if not entry then
    return
  end
  local changed = false
  if list_contains(entry.emulated_red, "read_launched") then
    entry.pulse_red_tick = event.tick
    changed = true
  end
  if list_contains(entry.emulated_green, "read_launched") then
    entry.pulse_green_tick = event.tick
    changed = true
  end
  if changed then
    M.update_emulated_entity(entry, event.tick)
    storage.ticked[silo.unit_number] = true
  end
end

return M
