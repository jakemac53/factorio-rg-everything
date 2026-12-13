local cb_type = defines.control_behavior.type

local function has_burner(entity)
  return entity.burner ~= nil
end

local function make_crafter_spec(gui_type)
  return {
    relative_gui = gui_type,
    outputs = {
      {
        id = "circuit_read_contents",
        caption = { "gui-control-behavior-modes.read-contents" },
        tooltip = { "gui-control-behavior-modes.assembler-read-contents-description" },
        native_field = "circuit_read_contents",
        sub_checkbox = {
          field = "include_in_crafting",
          caption = { "gui-control-behavior-modes.assembler-read-contents-include-in-crafting" },
          tooltip = { "gui-control-behavior-modes.assembler-read-contents-include-in-crafting-description" },
        },
        emitter = "crafter_contents",
        native_priority = 50,
      },
      {
        id = "circuit_read_ingredients",
        caption = { "gui-control-behavior-modes.read-ingredients" },
        tooltip = { "gui-control-behavior-modes.read-ingredients-description" },
        native_field = "circuit_read_ingredients",
        emitter = "crafter_ingredients",
        native_priority = 20,
      },
      {
        id = "circuit_read_working",
        caption = { "gui-control-behavior-modes.read-working" },
        tooltip = { "gui-control-behavior-modes.read-working-description" },
        native_field = "circuit_read_working",
        signals = {
          { field = "circuit_working_signal", caption = { "rge.working-signal" } },
        },
        emitter = "crafter_working",
        native_priority = 10,
      },
      {
        id = "circuit_read_recipe_finished",
        caption = { "gui-control-behavior-modes.read-recipe-finished" },
        tooltip = { "gui-control-behavior-modes.read-recipe-finished-description" },
        native_field = "circuit_read_recipe_finished",
        signals = {
          { field = "circuit_recipe_finished_signal", caption = { "rge.recipe-finished-signal" } },
        },
        must_be_native = true,
        native_priority = 100,
      },
      {
        id = "read_fuel",
        caption = { "gui-control-behavior-modes.read-fuel" },
        tooltip = { "gui-control-behavior-modes.read-fuel-description" },
        native_field = "read_fuel",
        is_applicable = has_burner,
        emitter = "burner_fuel",
        native_priority = 20,
      },
    },
  }
end

local function make_container_spec(relative_gui, proxy_inventory)
  return {
    relative_gui = relative_gui,
    proxy_inventory = proxy_inventory,
    outputs = {
      {
        id = "read_contents",
        caption = { "gui-control-behavior-modes.read-contents" },
        tooltip = { "gui-control-behavior-modes.read-contents-description" },
        native_field = "read_contents",
        proxy_field = "read_contents",
        native_priority = 50,
      },
      {
        id = "read_empty_slots",
        caption = { "gui-control-behavior-modes.container-read-empty-slots" },
        tooltip = { "gui-control-behavior-modes.container-read-empty-slots-description" },
        native_field = "read_empty_slots",
        proxy_field = "read_empty_slots",
        signals = {
          { field = "empty_slots_signal", caption = { "gui-control-behavior-modes-guis.output-signal" } },
        },
        native_priority = 40,
      },
    },
  }
end

local M = {}

M.specs = {
  -- 1-4: Containers (zero-UPS proxy-container split)
  [cb_type.container] = make_container_spec(
    function(entity)
      if entity.type == "linked-container" then
        return defines.relative_gui_type.linked_container_gui
      end
      return defines.relative_gui_type.container_gui
    end,
    function(entity)
      if entity.type == "linked-container" then
        return defines.inventory.linked_container_main
      end
      return defines.inventory.chest
    end
  ),
  [cb_type.logistic_container] = make_container_spec(
    defines.relative_gui_type.container_gui,
    defines.inventory.chest
  ),
  [cb_type.cargo_landing_pad] = make_container_spec(
    defines.relative_gui_type.cargo_landing_pad_gui,
    defines.inventory.cargo_landing_pad_main
  ),
  [cb_type.proxy_container] = make_container_spec(
    defines.relative_gui_type.proxy_container_gui,
    defines.inventory.proxy_main
  ),

  -- 5-6: Assembling machines and furnaces
  [cb_type.assembling_machine] = make_crafter_spec(defines.relative_gui_type.assembling_machine_gui),
  [cb_type.furnace] = make_crafter_spec(defines.relative_gui_type.furnace_gui),

  -- 7: Lab
  [cb_type.lab] = {
    relative_gui = defines.relative_gui_type.lab_gui,
    outputs = {
      {
        id = "read_contents",
        caption = { "gui-control-behavior-modes.lab-read-contents" },
        tooltip = { "gui-control-behavior-modes.lab-read-contents-description" },
        native_field = "read_contents",
        emitter = "lab_contents",
        native_priority = 50,
      },
      {
        id = "read_fuel",
        caption = { "gui-control-behavior-modes.read-fuel" },
        tooltip = { "gui-control-behavior-modes.read-fuel-description" },
        native_field = "read_fuel",
        is_applicable = has_burner,
        emitter = "burner_fuel",
        native_priority = 20,
      },
      {
        id = "read_research_cost",
        caption = { "gui-control-behavior-modes.lab-read-research-cost" },
        tooltip = { "gui-control-behavior-modes.lab-read-research-cost-description" },
        native_field = "read_research_cost",
        emitter = "lab_research_cost",
        native_priority = 60,
      },
      {
        id = "read_technology_level",
        caption = { "gui-control-behavior-modes.lab-read-technology-level" },
        tooltip = { "gui-control-behavior-modes.lab-read-technology-level-description" },
        native_field = "read_technology_level",
        signals = {
          { field = "technology_level_signal", caption = { "rge.technology-level-signal" } },
        },
        emitter = "lab_technology_level",
        native_priority = 10,
      },
    },
  },

  -- 8: Reactor
  [cb_type.reactor] = {
    relative_gui = defines.relative_gui_type.reactor_gui,
    outputs = {
      {
        id = "read_fuel",
        caption = { "gui-control-behavior-modes.read-fuel" },
        tooltip = { "gui-control-behavior-modes.read-fuel-description" },
        native_field = "read_fuel",
        is_applicable = has_burner,
        emitter = "burner_fuel",
        native_priority = 50,
      },
      {
        id = "read_temperature",
        caption = { "gui-control-behavior-modes.read-temperature" },
        tooltip = { "gui-control-behavior-modes.read-temperature-description" },
        native_field = "read_temperature",
        signals = {
          { field = "temperature_signal", caption = { "rge.temperature-signal" } },
        },
        emitter = "reactor_temperature",
        native_priority = 10,
      },
    },
  },

  -- 9: Roboport
  [cb_type.roboport] = {
    relative_gui = defines.relative_gui_type.roboport_gui,
    outputs = {
      {
        id = "read_items_mode",
        caption = { "gui-control-behavior-modes.read-logistic-network-contents" },
        tooltip = { "gui-control-behavior-modes.read-logistic-network-contents-description" },
        native_field = "read_items_mode",
        enum = {
          none_value = defines.control_behavior.roboport.read_items_mode.none,
          default_value = defines.control_behavior.roboport.read_items_mode.logistics,
          options = {
            {
              value = defines.control_behavior.roboport.read_items_mode.logistics,
              caption = { "rge.roboport-logistics" },
            },
            {
              value = defines.control_behavior.roboport.read_items_mode.missing_requests,
              caption = { "rge.roboport-missing-requests" },
            },
          },
        },
        must_be_native = true,
        native_priority = 100,
      },
      {
        id = "read_robot_stats",
        caption = { "gui-control-behavior-modes.read-robot-stats" },
        tooltip = { "gui-control-behavior-modes.read-robot-stats-description" },
        native_field = "read_robot_stats",
        signals = {
          {
            field = "available_logistic_output_signal",
            caption = { "gui-control-behavior-modes-guis.available-logistic-bots" },
          },
          {
            field = "total_logistic_output_signal",
            caption = { "gui-control-behavior-modes-guis.total-logistic-bots" },
          },
          {
            field = "available_construction_output_signal",
            caption = { "gui-control-behavior-modes-guis.available-construction-bots" },
          },
          {
            field = "total_construction_output_signal",
            caption = { "gui-control-behavior-modes-guis.total-construction-bots" },
          },
          {
            field = "roboport_count_output_signal",
            caption = { "gui-control-behavior-modes-guis.roboport-count" },
          },
        },
        emitter = "roboport_robot_stats",
        native_priority = 10,
      },
    },
  },

  -- 10: Rocket silo
  [cb_type.rocket_silo] = {
    relative_gui = defines.relative_gui_type.rocket_silo_gui,
    outputs = {
      {
        id = "read_mode",
        caption = { "gui-control-behavior-modes.read-contents" },
        tooltip = { "gui-control-behavior-modes.read-orbital-requests-description" },
        native_field = "read_mode",
        enum = {
          none_value = defines.control_behavior.rocket_silo.read_mode.none,
          default_value = defines.control_behavior.rocket_silo.read_mode.logistic_inventory,
          options = {
            {
              value = defines.control_behavior.rocket_silo.read_mode.logistic_inventory,
              caption = { "rge.silo-logistic-inventory" },
            },
            {
              value = defines.control_behavior.rocket_silo.read_mode.orbital_requests,
              caption = { "rge.silo-orbital-requests" },
            },
          },
        },
        must_be_native = true,
        native_priority = 100,
      },
      {
        id = "read_launched",
        caption = { "gui-control-behavior-modes.rocket-silo-read-launched" },
        tooltip = { "gui-control-behavior-modes.rocket-silo-read-launched-description" },
        native_field = "read_launched",
        signals = {
          { field = "launched_signal", caption = { "rge.launched-signal" } },
        },
        emitter = "rocket_silo_launched",
        native_priority = 80,
      },
    },
  },

  -- 11: Space platform hub
  [cb_type.space_platform_hub] = {
    relative_gui = defines.relative_gui_type.space_platform_hub_gui,
    proxy_inventory = defines.inventory.hub_main,
    outputs = {
      {
        id = "read_contents",
        caption = { "gui-control-behavior-modes.read-contents" },
        tooltip = { "gui-control-behavior-modes.platform-read-contents-description" },
        native_field = "read_contents",
        proxy_field = "read_contents",
        native_priority = 50,
      },
      {
        id = "read_empty_slots",
        caption = { "gui-control-behavior-modes.container-read-empty-slots" },
        tooltip = { "gui-control-behavior-modes.container-read-empty-slots-description" },
        native_field = "read_empty_slots",
        proxy_field = "read_empty_slots",
        signals = {
          { field = "empty_slots_signal", caption = { "gui-control-behavior-modes-guis.output-signal" } },
        },
        native_priority = 40,
      },
      {
        id = "read_damage_taken",
        caption = { "gui-control-behavior-modes.hub-read-damage-taken" },
        tooltip = { "gui-control-behavior-modes.hub-read-damage-taken-description" },
        native_field = "read_damage_taken",
        signals = {
          { field = "damage_taken_signal", caption = { "rge.damage-taken-signal" } },
        },
        emitter = "hub_damage_taken",
        native_priority = 30,
      },
      {
        id = "read_speed",
        caption = { "gui-control-behavior-modes.hub-read-speed" },
        tooltip = { "gui-control-behavior-modes.hub-read-speed-description" },
        native_field = "read_speed",
        signals = {
          { field = "speed_signal", caption = { "rge.speed-signal" } },
        },
        emitter = "hub_speed",
        native_priority = 10,
      },
      {
        id = "read_moving_from",
        caption = { "gui-control-behavior-modes.hub-read-moving-from" },
        tooltip = { "gui-control-behavior-modes.hub-read-moving-from-description" },
        native_field = "read_moving_from",
        emitter = "hub_moving_from",
        native_priority = 10,
      },
      {
        id = "read_moving_to",
        caption = { "gui-control-behavior-modes.hub-read-moving-to" },
        tooltip = { "gui-control-behavior-modes.hub-read-moving-to-description" },
        native_field = "read_moving_to",
        emitter = "hub_moving_to",
        native_priority = 10,
      },
    },
  },

  -- 12: Train stop
  [cb_type.train_stop] = {
    relative_gui = defines.relative_gui_type.train_stop_gui,
    outputs = {
      {
        id = "read_from_train",
        caption = { "gui-control-behavior-modes.read-train-contents" },
        tooltip = { "gui-control-behavior-modes.read-train-contents-description" },
        native_field = "read_from_train",
        emitter = "train_stop_contents",
        native_priority = 50,
      },
      {
        id = "read_stopped_train",
        caption = { "gui-control-behavior-modes.read-stopped-train" },
        tooltip = { "gui-control-behavior-modes.read-stopped-train-description" },
        native_field = "read_stopped_train",
        signals = {
          { field = "stopped_train_signal", caption = { "rge.stopped-train-signal" } },
        },
        emitter = "train_stop_stopped_train",
        native_priority = 10,
      },
      {
        id = "read_trains_count",
        caption = { "gui-control-behavior-modes.read-trains-count" },
        tooltip = { "gui-control-behavior-modes.read-trains-count-description" },
        native_field = "read_trains_count",
        signals = {
          { field = "trains_count_signal", caption = { "rge.trains-count-signal" } },
        },
        emitter = "train_stop_trains_count",
        native_priority = 10,
      },
    },
  },

  -- 13: Single fluid box (storage tank, pump/pipe/infinity-pipe)
  [cb_type.single_fluid_box] = {
    relative_gui = function(entity)
      if entity.type == "infinity-pipe" then
        return defines.relative_gui_type.infinity_pipe_gui
      end
      return defines.relative_gui_type.pipe_gui
    end,
    outputs = {
      {
        id = "circuit_exclusive_mode_of_operation",
        caption = { "gui-control-behavior-modes.read-contents" },
        tooltip = { "gui-control-behavior-modes.read-pipeline-contents-description" },
        native_field = "circuit_exclusive_mode_of_operation",
        enum = {
          none_value = defines.control_behavior.single_fluid_box.exclusive_mode.none,
          default_value = defines.control_behavior.single_fluid_box.exclusive_mode.send_contents,
          options = {
            {
              value = defines.control_behavior.single_fluid_box.exclusive_mode.send_contents,
              caption = { "rge.fluid-send-contents" },
            },
            {
              value = defines.control_behavior.single_fluid_box.exclusive_mode.send_segment_contents,
              caption = { "rge.fluid-send-segment-contents" },
            },
          },
        },
        must_be_native = true,
        native_priority = 100,
      },
      {
        id = "read_temperature",
        caption = { "gui-control-behavior-modes.read-fluid-temperature" },
        native_field = "read_temperature",
        signals = {
          { field = "temperature_signal", caption = { "rge.temperature-signal" } },
        },
        emitter = "fluid_temperature",
        native_priority = 10,
      },
    },
  },

  -- 14-27: Single-output machines (100% native output_networks)
  [cb_type.accumulator] = {
    relative_gui = defines.relative_gui_type.accumulator_gui,
    outputs = {
      {
        id = "read_charge",
        caption = { "gui-control-behavior-modes.read-charge-level" },
        tooltip = { "gui-control-behavior-modes.read-charge-level-description" },
        native_field = "read_charge",
        signals = {
          { field = "output_signal", caption = { "gui-control-behavior-modes-guis.output-signal" } },
        },
        must_be_native = true,
        native_priority = 100,
      },
    },
  },

  [cb_type.agricultural_tower] = {
    relative_gui = defines.relative_gui_type.agriculture_tower_gui,
    outputs = {
      {
        id = "read_contents",
        caption = { "gui-control-behavior-modes.read-contents" },
        tooltip = { "gui-control-behavior-modes.agricultural-tower-read-contents-description" },
        native_field = "read_contents",
        must_be_native = true,
        native_priority = 100,
      },
    },
  },

  [cb_type.artillery_turret] = {
    relative_gui = defines.relative_gui_type.turret_gui,
    outputs = {
      {
        id = "read_ammo",
        caption = { "gui-control-behavior-modes.read-ammo" },
        tooltip = { "gui-control-behavior-modes.read-ammo-description" },
        native_field = "read_ammo",
        must_be_native = true,
        native_priority = 100,
      },
    },
  },

  [cb_type.asteroid_collector] = {
    relative_gui = defines.relative_gui_type.asteroid_collector_gui,
    outputs = {
      {
        id = "read_content",
        caption = { "gui-control-behavior-modes.read-contents" },
        tooltip = { "gui-control-behavior-modes.read-contents-description" },
        native_field = "read_content",
        sub_checkbox = {
          field = "include_hands",
          caption = { "gui-control-behavior-modes.asteroid-collector-read-contents-include-hands" },
          tooltip = { "gui-control-behavior-modes.asteroid-collector-read-contents-include-hands-description" },
        },
        must_be_native = true,
        native_priority = 100,
      },
    },
  },

  [cb_type.boiler] = {
    relative_gui = defines.relative_gui_type.boiler_gui,
    outputs = {
      {
        id = "read_fuel",
        caption = { "gui-control-behavior-modes.read-fuel" },
        tooltip = { "gui-control-behavior-modes.read-fuel-description" },
        native_field = "read_fuel",
        is_applicable = has_burner,
        must_be_native = true,
        native_priority = 100,
      },
    },
  },

  [cb_type.heat_pipe] = {
    relative_gui = defines.relative_gui_type.heat_pipe_gui,
    outputs = {
      {
        id = "read_temperature",
        caption = { "gui-control-behavior-modes.read-temperature" },
        tooltip = { "gui-control-behavior-modes.read-temperature-description" },
        native_field = "read_temperature",
        signals = {
          { field = "temperature_signal", caption = { "rge.temperature-signal" } },
        },
        must_be_native = true,
        native_priority = 100,
      },
    },
  },

  [cb_type.inserter] = {
    relative_gui = defines.relative_gui_type.inserter_gui,
    outputs = {
      {
        id = "circuit_read_hand_contents",
        caption = { "gui-control-behavior-modes.read-hand-contents" },
        tooltip = { "gui-control-behavior-modes.read-hand-contents-description" },
        native_field = "circuit_read_hand_contents",
        mode_dropdown = {
          field = "circuit_hand_read_mode",
          caption = { "gui-control-behavior-modes-guis.hand-read-mode" },
          options = {
            {
              value = defines.control_behavior.inserter.hand_read_mode.hold,
              caption = { "gui-control-behavior-modes-guis.hold-mode" },
            },
            {
              value = defines.control_behavior.inserter.hand_read_mode.pulse,
              caption = { "gui-control-behavior-modes-guis.pulse-mode" },
            },
          },
        },
        must_be_native = true,
        native_priority = 100,
      },
    },
  },

  [cb_type.loader] = {
    relative_gui = defines.relative_gui_type.loader_gui,
    outputs = {
      {
        id = "circuit_read_transfers",
        caption = { "gui-control-behavior-modes.read-transfers" },
        tooltip = { "gui-control-behavior-modes.read-transfers-description" },
        native_field = "circuit_read_transfers",
        must_be_native = true,
        native_priority = 100,
      },
    },
  },

  [cb_type.mining_drill] = {
    relative_gui = defines.relative_gui_type.mining_drill_gui,
    outputs = {
      {
        id = "circuit_read_resources",
        caption = { "gui-control-behavior-modes.read-resources" },
        tooltip = { "gui-control-behavior-modes.read-resources-description" },
        native_field = "circuit_read_resources",
        mode_dropdown = {
          field = "resource_read_mode",
          caption = { "gui-control-behavior-modes-guis.resource-read-mode" },
          options = {
            {
              value = defines.control_behavior.mining_drill.resource_read_mode.this_miner,
              caption = { "gui-control-behavior-modes-guis.this-miner" },
            },
            {
              value = defines.control_behavior.mining_drill.resource_read_mode.entire_patch,
              caption = { "gui-control-behavior-modes-guis.entire-patch" },
            },
          },
        },
        must_be_native = true,
        native_priority = 100,
      },
    },
  },

  [cb_type.rail_signal] = {
    relative_gui = defines.relative_gui_type.rail_signal_base_gui,
    outputs = {
      {
        id = "read_signal",
        caption = { "gui-control-behavior-modes.read-signal" },
        tooltip = { "gui-control-behavior-modes.read-signal-description" },
        native_field = "read_signal",
        signals = {
          { field = "red_signal", caption = { "gui-control-behavior-modes-guis.red" } },
          { field = "orange_signal", caption = { "gui-control-behavior-modes-guis.yellow" } },
          { field = "green_signal", caption = { "gui-control-behavior-modes-guis.green" } },
        },
        must_be_native = true,
        native_priority = 100,
      },
    },
  },

  [cb_type.rail_chain_signal] = {
    relative_gui = defines.relative_gui_type.rail_signal_base_gui,
    outputs = {
      {
        id = "read_signal",
        caption = { "gui-control-behavior-modes.read-chain-signal" },
        tooltip = { "gui-control-behavior-modes.read-chain-signal-description" },
        native_field = "read_signal",
        signals = {
          { field = "red_signal", caption = { "gui-control-behavior-modes-guis.red" } },
          { field = "orange_signal", caption = { "gui-control-behavior-modes-guis.yellow" } },
          { field = "green_signal", caption = { "gui-control-behavior-modes-guis.green" } },
          { field = "blue_signal", caption = { "gui-control-behavior-modes-guis.blue" } },
        },
        must_be_native = true,
        native_priority = 100,
      },
    },
  },

  [cb_type.transport_belt] = {
    relative_gui = defines.relative_gui_type.transport_belt_gui,
    outputs = {
      {
        id = "read_contents",
        caption = { "gui-control-behavior-modes.read-belt-contents" },
        tooltip = { "gui-control-behavior-modes.read-belt-contents-description" },
        native_field = "read_contents",
        mode_dropdown = {
          field = "read_contents_mode",
          caption = { "gui-control-behavior-modes-guis.belt-read-mode" },
          options = {
            {
              value = defines.control_behavior.transport_belt.content_read_mode.pulse,
              caption = { "gui-control-behavior-modes-guis.pulse-mode" },
            },
            {
              value = defines.control_behavior.transport_belt.content_read_mode.hold,
              caption = { "gui-control-behavior-modes-guis.hold-mode" },
            },
            {
              value = defines.control_behavior.transport_belt.content_read_mode.entire_belt_hold,
              caption = { "gui-control-behavior-modes-guis.entire-belt-hold-mode" },
            },
          },
        },
        must_be_native = true,
        native_priority = 100,
      },
    },
  },

  [cb_type.turret] = {
    relative_gui = defines.relative_gui_type.turret_gui,
    outputs = {
      {
        id = "read_ammo",
        caption = { "gui-control-behavior-modes.read-ammo" },
        tooltip = { "gui-control-behavior-modes.read-ammo-description" },
        native_field = "read_ammo",
        must_be_native = true,
        native_priority = 100,
      },
    },
  },

  [cb_type.wall] = {
    relative_gui = defines.relative_gui_type.wall_gui,
    outputs = {
      {
        id = "read_sensor",
        caption = { "gui-control-behavior-modes.read-sensor" },
        tooltip = { "gui-control-behavior-modes.read-sensor-description" },
        native_field = "read_sensor",
        signals = {
          { field = "output_signal", caption = { "gui-control-behavior-modes-guis.output-signal" } },
        },
        must_be_native = true,
        native_priority = 100,
      },
    },
  },
}

--- Resolve the relative GUI type for a given entity and its spec.
--- @param spec table
--- @param entity LuaEntity
--- @return defines.relative_gui_type
function M.get_relative_gui_type(spec, entity)
  if type(spec.relative_gui) == "function" then
    return spec.relative_gui(entity)
  end
  return spec.relative_gui
end

--- Resolve the proxy inventory define for a container-like entity and its spec.
--- @param spec table
--- @param entity LuaEntity
--- @return defines.inventory?
function M.get_proxy_inventory(spec, entity)
  if type(spec.proxy_inventory) == "function" then
    return spec.proxy_inventory(entity)
  end
  return spec.proxy_inventory
end

--- Return the subset of outputs in `spec` that apply to `entity`.
--- @param spec table
--- @param entity LuaEntity
--- @return table[]
function M.get_applicable_outputs(spec, entity)
  local list = {}
  for _, out in ipairs(spec.outputs) do
    if not out.is_applicable or out.is_applicable(entity) then
      list[#list + 1] = out
    end
  end
  return list
end

--- Look up the machine spec for a live entity via its existing or creatable control behavior.
--- @param entity LuaEntity
--- @return table?, LuaControlBehavior?
function M.get_spec_for_entity(entity)
  if not (entity and entity.valid) then
    return nil, nil
  end
  local cb = entity.get_control_behavior()
  if not cb then
    -- Creating a control behavior on entities that don't support one returns nil safely.
    cb = entity.get_or_create_control_behavior()
  end
  if not cb then
    return nil, nil
  end
  local spec = M.specs[cb.type]
  if not spec then
    return nil, cb
  end
  return spec, cb
end

return M
