# R/G Everything

A Factorio 2.1 mod that lets you set independent **Red (`R`)** and **Green (`G`)** circuit wire output filters for every individual output on every circuit-connectable machine.

For example, on a steel chest you can send **Read empty slots** only on the **Red** wire while sending **Read contents** only on the **Green** wire.

## How It Works

Because Factorio's mod API cannot directly edit widgets inside vanilla entity windows (or assign different native `output_networks` per output on a single entity), this mod provides:

1. **Right-side `R/G Outputs` Panel (`LuaGui` Relative GUI):**
   Whenever you open a circuit-wired machine, an **R/G Outputs** panel opens next to the entity window with `R` and `G` checkboxes to the left of each output, along with mode dropdowns, sub-checkboxes, and signal pickers.

2. **Three-Tier Routing Backend:**
   - **Uniform / Single-output machines:** Uses Factorio 2.1's native `LuaControlBehavior.output_networks` directly with **zero** hidden entities and **zero** per-tick script overhead.
   - **Split containers** (`container`, `logistic_container`, `cargo_landing_pad`, `proxy_container`, and chest outputs on `space_platform_hub`): Uses an invisible `rge-hidden-proxy-container` connected via `defines.wire_origin.script` — still **zero** per-tick Lua cost.
   - **Other split multi-output machines:** Keeps the highest-priority / pulse / network-wide output native on the real entity and emits split secondary outputs via an invisible `rge-hidden-combinator`. Blueprints (`on_player_setup_blueprint` tags), copy-paste, cloning, and destruction cleanup are preserved automatically.

## Supported Machines

Covers all 27 circuit-outputting control behaviors in Factorio 2.1:

- **Multi-output:** Containers & Linked Containers, Logistic Chests, Cargo Landing Pads, Proxy Containers, Assembling Machines, Furnaces, Labs, Reactors, Roboports, Rocket Silos, Space Platform Hubs, Train Stops, Storage Tanks / Fluid Boxes.
- **Single-output:** Accumulators, Agricultural Towers, Artillery Turrets, Asteroid Collectors, Boilers, Heat Pipes, Inserters, Loaders, Mining Drills, Rail Signals, Rail Chain Signals, Transport Belts, Turrets, Walls/Gates.

## Local Development Setup

Link or copy this directory into your Factorio `mods` folder:

```powershell
New-Item -ItemType Junction -Path "$env:APPDATA\Factorio\mods\r-g-everything" -Target "c:\Users\Admin\Desktop\git\factorio-mods\r-g-everything"
```

Then restart Factorio, open **Mods → Manage**, enable **R/G Everything**, and click **Confirm**.
