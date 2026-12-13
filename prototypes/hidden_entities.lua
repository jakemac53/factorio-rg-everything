local HIDDEN_FLAGS = {
  "not-rotatable",
  "placeable-off-grid",
  "not-repairable",
  "not-on-map",
  "not-deconstructable",
  "not-blueprintable",
  "hide-alt-info",
  "not-flammable",
  "no-automated-item-removal",
  "no-automated-item-insertion",
  "not-upgradable",
  "not-in-kill-statistics",
  "not-in-made-in",
  "not-in-bonus-gui",
  "not-in-mined-by",
}

local function make_hidden_base(proto, new_name)
  local copy = table.deepcopy(proto)
  copy.name = new_name
  copy.hidden = true
  copy.hidden_in_factoriopedia = true
  copy.selectable_in_game = false
  copy.allow_copy_paste = false
  copy.flags = HIDDEN_FLAGS
  copy.collision_mask = { layers = {} }
  copy.collision_box = { { 0, 0 }, { 0, 0 } }
  copy.selection_box = nil
  copy.minable = nil
  copy.next_upgrade = nil
  copy.fast_replaceable_group = nil
  copy.corpse = nil
  copy.dying_explosion = nil
  copy.water_reflection = nil
  copy.damaged_trigger_effect = nil
  copy.draw_circuit_wires = false
  copy.draw_copper_wires = false
  copy.circuit_wire_max_distance = 64
  return copy
end

local hidden_proxy = make_hidden_base(
  data.raw["proxy-container"]["proxy-container"],
  "rge-hidden-proxy-container"
)
hidden_proxy.picture = nil
hidden_proxy.draw_inventory_content = false
hidden_proxy.circuit_connector = {
  {
    points = {
      shadow = { red = { 0, 0 }, green = { 0, 0 } },
      wire = { red = { 0, 0 }, green = { 0, 0 } },
    },
  },
}

local hidden_combinator = make_hidden_base(
  data.raw["constant-combinator"]["constant-combinator"],
  "rge-hidden-combinator"
)
hidden_combinator.sprites = nil
hidden_combinator.activity_led_sprites = nil
hidden_combinator.activity_led_light = nil

data:extend({
  hidden_proxy,
  hidden_combinator,
})
