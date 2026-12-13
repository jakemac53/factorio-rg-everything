local machine_specs = require("scripts.machine_specs")
local backend = require("scripts.backend")

local M = {}

local PANEL_NAME = "rge_output_panel"

local function signal_to_key(sig)
  if not sig or not sig.name then
    return ""
  end
  return (sig.type or "item") .. ":" .. sig.name .. ":" .. (sig.quality or "normal")
end

local function compute_gui_snapshot(entity)
  if not backend.has_player_circuit_connection(entity) then
    return "unwired"
  end

  local spec, cb = machine_specs.get_spec_for_entity(entity)
  if not (spec and cb) then
    return "nospec"
  end

  if not backend.is_enabled(entity) then
    return "wired|off"
  end

  local cfg = backend.read_effective_config(entity)
  if not cfg then
    return "nospec"
  end

  local parts = { "wired|on" }
  local applicable = machine_specs.get_applicable_outputs(spec, entity)
  for _, out in ipairs(applicable) do
    local m = cfg.outputs[out.id]
    parts[#parts + 1] = out.id .. "=" .. (m.red and "1" or "0") .. (m.green and "1" or "0")
    if out.enum then
      parts[#parts + 1] = "e:" .. tostring(cfg.enum_modes[out.id])
    end
    if out.mode_dropdown then
      parts[#parts + 1] = "m:" .. tostring(cb[out.mode_dropdown.field])
    end
    if out.sub_checkbox then
      parts[#parts + 1] = "s:" .. (cb[out.sub_checkbox.field] and "1" or "0")
    end
    if out.signals then
      for _, sig in ipairs(out.signals) do
        parts[#parts + 1] = "g:" .. signal_to_key(cb[sig.field])
      end
    end
  end
  return table.concat(parts, "|")
end

--- Destroy the relative GUI panel for `player` if present.
--- @param player LuaPlayer?
function M.destroy_panel(player)
  if not (player and player.valid) then
    return
  end
  local existing = player.gui.relative[PANEL_NAME]
  if existing and existing.valid then
    existing.destroy()
  end
end

--- Build or rebuild the R/G output panel next to `entity`'s vanilla window.
--- @param player LuaPlayer
--- @param entity LuaEntity
function M.rebuild_for_player(player, entity)
  M.destroy_panel(player)

  if not (player and player.valid and entity and entity.valid) or entity.type == "entity-ghost" then
    return
  end
  if not backend.has_player_circuit_connection(entity) then
    return
  end

  local spec, cb = machine_specs.get_spec_for_entity(entity)
  if not (spec and cb) then
    return
  end

  local config = backend.read_effective_config(entity)
  if not config then
    return
  end

  local enabled = backend.is_enabled(entity)
  local rel_gui_type = machine_specs.get_relative_gui_type(spec, entity)
  local frame = player.gui.relative.add({
    type = "frame",
    name = PANEL_NAME,
    caption = { "rge.panel-title" },
    style = "rge_circuit_frame",
    direction = "vertical",
    anchor = {
      gui = rel_gui_type,
      position = defines.relative_gui_position.right,
    },
  })
  if enabled then
    frame.style.minimal_width = 236
    frame.style.maximal_width = 280
  else
    frame.style.minimal_width = 0
    frame.style.maximal_width = 180
  end

  local inner = frame.add({
    type = "frame",
    style = "inside_shallow_frame",
    direction = "vertical",
  })
  inner.style.horizontally_stretchable = true

  -- Top subheader bar with collapsed-by-default Enable checkbox
  local subheader = inner.add({
    type = "frame",
    style = "subheader_frame",
    direction = "horizontal",
  })
  subheader.style.horizontally_stretchable = true
  subheader.style.left_padding = 12
  subheader.style.right_padding = 12

  subheader.add({
    type = "checkbox",
    name = "rge_cb_enable",
    style = "caption_checkbox",
    caption = { "rge.enable" },
    tooltip = { "rge.enable-tooltip" },
    state = enabled,
    tags = {
      rge_action = "toggle_enabled",
    },
  })

  if not enabled then
    if storage.open_guis[player.index] then
      storage.open_guis[player.index].snapshot = compute_gui_snapshot(entity)
    end
    return
  end

  local header_flow = inner.add({
    type = "flow",
    direction = "horizontal",
  })
  header_flow.style.top_padding = 6
  header_flow.style.bottom_padding = 4
  header_flow.style.left_padding = 12
  header_flow.style.right_padding = 12
  header_flow.style.vertical_align = "center"
  header_flow.style.horizontal_spacing = 0

  local hdr_r = header_flow.add({
    type = "label",
    style = "caption_label",
    caption = { "rge.header-r" },
    tooltip = { "rge.tooltip-r" },
  })
  hdr_r.style.font_color = { r = 1.0, g = 0.45, b = 0.45 }
  hdr_r.style.width = 14
  hdr_r.style.horizontal_align = "center"
  hdr_r.style.right_margin = 6

  local hdr_g = header_flow.add({
    type = "label",
    style = "caption_label",
    caption = { "rge.header-g" },
    tooltip = { "rge.tooltip-g" },
  })
  hdr_g.style.font_color = { r = 0.45, g = 0.95, b = 0.45 }
  hdr_g.style.width = 14
  hdr_g.style.horizontal_align = "center"
  hdr_g.style.right_margin = 10

  header_flow.add({
    type = "label",
    style = "caption_label",
    caption = { "rge.header-output" },
  })

  inner.add({ type = "line", direction = "horizontal" })

  local applicable = machine_specs.get_applicable_outputs(spec, entity)
  for idx, out in ipairs(applicable) do
    if idx > 1 then
      inner.add({ type = "line", direction = "horizontal" })
    end

    local sec = inner.add({
      type = "flow",
      direction = "vertical",
    })
    sec.style.top_padding = 8
    sec.style.bottom_padding = 8
    sec.style.left_padding = 12
    sec.style.right_padding = 12
    sec.style.vertical_spacing = 6
    sec.style.horizontally_stretchable = true

    local mask = config.outputs[out.id] or { red = false, green = false }
    local row = sec.add({
      type = "flow",
      direction = "horizontal",
    })
    row.style.vertical_align = "center"
    row.style.horizontal_spacing = 0

    local cb_r = row.add({
      type = "checkbox",
      name = "rge_cb_r_" .. out.id,
      state = mask.red == true,
      tooltip = { "rge.tooltip-r" },
      tags = {
        rge_action = "toggle",
        output_id = out.id,
        color = "red",
      },
    })
    cb_r.style.right_margin = 6

    local cb_g = row.add({
      type = "checkbox",
      name = "rge_cb_g_" .. out.id,
      state = mask.green == true,
      tooltip = { "rge.tooltip-g" },
      tags = {
        rge_action = "toggle",
        output_id = out.id,
        color = "green",
      },
    })
    cb_g.style.right_margin = 10

    local lbl = row.add({
      type = "label",
      style = "caption_label",
      caption = out.caption,
      tooltip = out.tooltip,
    })
    lbl.style.single_line = false

    local active = mask.red or mask.green
    local has_sub = out.enum or out.mode_dropdown or out.sub_checkbox or out.signals
    if active and has_sub then
      if out.enum then
        local items = {}
        local selected = 1
        local cur_val = config.enum_modes[out.id] or out.enum.default_value
        for i, opt in ipairs(out.enum.options) do
          items[i] = opt.caption
          if opt.value == cur_val then
            selected = i
          end
        end
        local dd = sec.add({
          type = "drop-down",
          items = items,
          selected_index = selected,
          tags = {
            rge_action = "enum",
            output_id = out.id,
          },
        })
        dd.style.horizontally_stretchable = true
      end

      if out.mode_dropdown then
        local items = {}
        local selected = 1
        local cur_val = cb[out.mode_dropdown.field]
        for i, opt in ipairs(out.mode_dropdown.options) do
          items[i] = opt.caption
          if opt.value == cur_val then
            selected = i
          end
        end
        local dd = sec.add({
          type = "drop-down",
          items = items,
          selected_index = selected,
          tags = {
            rge_action = "mode",
            output_id = out.id,
            field = out.mode_dropdown.field,
          },
        })
        dd.style.horizontally_stretchable = true
      end

      if out.sub_checkbox then
        sec.add({
          type = "checkbox",
          caption = out.sub_checkbox.caption,
          tooltip = out.sub_checkbox.tooltip,
          state = cb[out.sub_checkbox.field] == true,
          tags = {
            rge_action = "sub_checkbox",
            field = out.sub_checkbox.field,
          },
        })
      end

      if out.signals then
        for _, sig in ipairs(out.signals) do
          local srow = sec.add({
            type = "flow",
            direction = "horizontal",
          })
          srow.style.vertical_align = "center"
          srow.style.horizontally_stretchable = true

          local slbl = srow.add({
            type = "label",
            caption = sig.caption,
          })
          slbl.style.font_color = { r = 0.75, g = 0.75, b = 0.75 }
          slbl.style.horizontally_stretchable = true

          srow.add({
            type = "choose-elem-button",
            elem_type = "signal",
            signal = cb[sig.field],
            tags = {
              rge_action = "signal",
              field = sig.field,
            },
          })
        end
      end
    end
  end

  if storage.open_guis[player.index] then
    storage.open_guis[player.index].snapshot = compute_gui_snapshot(entity)
  end
end

function M.on_gui_opened(event)
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then
    return
  end

  M.destroy_panel(player)
  storage.open_guis[event.player_index] = nil

  if event.gui_type ~= defines.gui_type.entity then
    return
  end
  local entity = event.entity
  if not (entity and entity.valid) or entity.type == "entity-ghost" then
    return
  end

  local snap = compute_gui_snapshot(entity)
  storage.open_guis[event.player_index] = {
    entity = entity,
    snapshot = snap,
  }

  if snap ~= "unwired" and snap ~= "nospec" then
    M.rebuild_for_player(player, entity)
  end
end

function M.on_gui_closed(event)
  local player = game.get_player(event.player_index)
  M.destroy_panel(player)
  storage.open_guis[event.player_index] = nil
end

local function get_open_entity_for_event(event)
  local elem = event.element
  if not (elem and elem.valid) then
    return nil, nil, nil
  end
  local tags = elem.tags
  if not (tags and tags.rge_action) then
    return nil, nil, nil
  end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then
    return nil, nil, nil
  end
  local open = storage.open_guis[event.player_index]
  local entity = open and open.entity
  if not (entity and entity.valid) then
    return nil, nil, nil
  end
  return player, entity, tags
end

function M.on_gui_checked_state_changed(event)
  local player, entity, tags = get_open_entity_for_event(event)
  if not player then
    return
  end

  if tags.rge_action == "toggle_enabled" then
    backend.set_enabled(entity, event.element.state == true)
    M.rebuild_for_player(player, entity)
  elseif tags.rge_action == "toggle" then
    local cfg = backend.read_effective_config(entity)
    if not cfg or not cfg.outputs[tags.output_id] then
      return
    end
    cfg.outputs[tags.output_id][tags.color] = event.element.state == true
    backend.reconcile(entity, cfg)
    M.rebuild_for_player(player, entity)
  elseif tags.rge_action == "sub_checkbox" then
    local spec, cb = machine_specs.get_spec_for_entity(entity)
    if spec and cb then
      cb[tags.field] = event.element.state == true
      local entry = entity.unit_number and storage.entities[entity.unit_number]
      if entry then
        backend.update_emulated_entity(entry, game.tick)
      end
      if storage.open_guis[player.index] then
        storage.open_guis[player.index].snapshot = compute_gui_snapshot(entity)
      end
    end
  end
end

function M.on_gui_selection_state_changed(event)
  local player, entity, tags = get_open_entity_for_event(event)
  if not player then
    return
  end

  local spec, cb = machine_specs.get_spec_for_entity(entity)
  if not (spec and cb) then
    return
  end

  if tags.rge_action == "enum" then
    local cfg = backend.read_effective_config(entity)
    if not cfg then
      return
    end
    for _, out in ipairs(spec.outputs) do
      if out.id == tags.output_id and out.enum then
        local opt = out.enum.options[event.element.selected_index]
        if opt then
          cfg.enum_modes[out.id] = opt.value
          backend.reconcile(entity, cfg)
          if storage.open_guis[player.index] then
            storage.open_guis[player.index].snapshot = compute_gui_snapshot(entity)
          end
        end
        break
      end
    end
  elseif tags.rge_action == "mode" then
    for _, out in ipairs(spec.outputs) do
      if out.id == tags.output_id and out.mode_dropdown then
        local opt = out.mode_dropdown.options[event.element.selected_index]
        if opt then
          cb[out.mode_dropdown.field] = opt.value
          if storage.open_guis[player.index] then
            storage.open_guis[player.index].snapshot = compute_gui_snapshot(entity)
          end
        end
        break
      end
    end
  end
end

function M.on_gui_elem_changed(event)
  local player, entity, tags = get_open_entity_for_event(event)
  if not player or tags.rge_action ~= "signal" then
    return
  end

  local spec, cb = machine_specs.get_spec_for_entity(entity)
  if not (spec and cb) then
    return
  end

  cb[tags.field] = event.element.elem_value
  backend.sync_proxies_for_entity(entity)
  local entry = entity.unit_number and storage.entities[entity.unit_number]
  if entry then
    backend.update_emulated_entity(entry, game.tick)
  end
  if storage.open_guis[player.index] then
    storage.open_guis[player.index].snapshot = compute_gui_snapshot(entity)
  end
end

--- Keep open panels in sync when wires are attached/detached or vanilla controls are changed.
function M.sync_open_guis()
  if next(storage.open_guis) == nil then
    return
  end

  for player_index, state in pairs(storage.open_guis) do
    local player = game.get_player(player_index)
    local entity = state.entity
    if not (player and player.valid and entity and entity.valid)
      or player.opened_gui_type ~= defines.gui_type.entity
      or player.opened ~= entity
    then
      M.destroy_panel(player)
      storage.open_guis[player_index] = nil
    else
      local snap = compute_gui_snapshot(entity)
      if snap == "nospec" then
        M.destroy_panel(player)
        storage.open_guis[player_index] = nil
      elseif snap ~= state.snapshot then
        backend.sync_proxies_for_entity(entity)
        if snap == "unwired" then
          M.destroy_panel(player)
          state.snapshot = snap
        else
          M.rebuild_for_player(player, entity)
        end
      end
    end
  end
end

return M
