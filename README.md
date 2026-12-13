# Simple Blueprint Editor

A lightweight Factorio 2.1 mod that gives you an isolated blueprint testing surface right from the shortcut bar (`Shift + B`), so you can build, test, and refine blueprints mid-game without leaving your save or contaminating your real factory.

## Highlights

- **Auto-Filled Requester Chests (No Infinity Chest Swaps):** Any **Requester Chest** placed on the editor surface automatically stays stocked with whatever items (and qualities) it requests—including requests updated via copy/paste or circuit networks. Test your blueprints with the exact requester chests you will actually stamp down in your factory.
- **Live Non-Counting Lab Research:** Pick any technology from the editor toolbar and watch real labs consume science packs and run at full speed. All research runs on an isolated companion force and resets before completion, so it **never unlocks technologies or counts toward your real game**.
- **Direct Water, Oil & Resource Painting:** Paint water, deepwater, lava, Space Age ocean liquids, crude oil, and any vanilla or modded ore patch directly onto the lab floor using the **Resources & Water** brush, with configurable ore richness and infinite yield presets. Shift-drag or right-drag to erase back to clean lab tiles.
- **Instant Blueprint Building:** Ghosts, tile ghosts, module/fuel requests (`item-request-proxy`), upgrades, and deconstruction finish instantaneously while **Instant build** is enabled.
- **Zero Modded Entities in Blueprints:** Your blueprints only contain standard entities—no custom editor loaders or special chests left behind.
- **Auto-Pauses When Closed:** As soon as no players are on the editor surface, all machines, belts, inserters, labs, bots, trains, daytime, and mod tick updates automatically pause so your test builds consume virtually zero UPS during normal play, and resume right where they left off when you return.
- **Completely Isolated Surface:** The editor surface is hidden from Remote View on your real force, ignores planetary surface conditions so you can prototype builds from any planet, and inherits your real force's inserter/belt/lab/productivity bonuses while keeping all recipes and qualities unlocked.

## How to Use

1. **Enter / Exit:** Click the **Simple Blueprint Editor** button in the shortcut bar or press `Shift + B` (you can also click **Return to game** in the top toolbar). Your character, controller state, position, and cheat mode setting are saved and restored automatically when you return.
2. **Power & Fluids:** Use the quick-spawn buttons in the top toolbar for an **Electric Energy Interface** (pre-configured for massive power), **Infinity Pipe**, or **Infinity Chest**, or use normal **Requester Chests** which auto-fill their requested items.
3. **Test Labs:** Use the **Research** technology picker in the top toolbar to choose which science packs your labs consume.
4. **Paint Water, Oil & Ores:** Click **Resources & Water** in the top toolbar, pick a liquid tile or resource, choose an ore amount or infinite yield, and left-drag to paint (or Shift/right-drag to erase).

## Local Development Setup

Link or copy this directory into your Factorio `mods` folder:

```powershell
New-Item -ItemType Junction -Path "$env:APPDATA\Factorio\mods\simple-blueprint-editor" -Target "c:\Users\Admin\Desktop\git\factorio-mods\bp-builder"
```

Then restart Factorio, open **Mods → Manage**, enable **Simple Blueprint Editor**, and click **Confirm**.
