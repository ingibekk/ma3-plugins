# Startshow Color Updater — grandMA3 Lua Plugin

**Startshow Color Updater** makes the color picker in the MA3 Startshow showfile match your own color presets. It reads the colors from your color presets (`Preset 4`) and updates the appearances that the picker uses.

> **Keep the original color preset names!** You can change the colors of the presets as much as you like, but don't rename the presets. The plugin names the appearances after them, and macros in the Startshow showfile find sequences and other macros by color name. With other names, the color picker stops working.

> **Before you start:** The plugin overwrites the appearances in the ranges you enter. Try it on a copy of your showfile first. Importing the XML (Method 2) is not tested yet.

## What It Does

For each color preset in the range, the plugin updates these appearances, or creates them if they don't exist:

| Appearance | Name | Look |
| :--- | :--- | :--- |
| **Active** | `<Preset Name> Active` | Preset color with the `color_on` symbol in white |
| **Inactive** | `<Preset Name>` | Preset color without a symbol, dimmed if you choose to |
| **All** | `<Preset Name> All` | Preset color with the `arrow_down_png` symbol in black |

Colors are always shown at full brightness, so a dark red preset gives the same appearance as a bright red one. Only **Inactive** can be dimmed.

## Installation

### Method 1: Manual Paste in grandMA3

1. Edit an empty slot in the **Plugins** pool.
2. Insert a new Lua component and open the Lua editor.
3. Paste the complete content of `startshow_color_updater.lua`.
4. Save, close the editor and label the plugin.

### Method 2: Import via USB / Library

1. Copy `startshow_color_updater.lua` and `startshow_color_updater.xml` to the `gma3_library/datapools/plugins` folder (on a USB drive: `grandMA3/gma3_library/datapools/plugins`).
2. Edit an empty slot in the **Plugins** pool and tap **Import**.
3. Select the drive and `startshow_color_updater.xml`, then tap **Import**.

The XML only points to the Lua file, so always copy both.

## Usage

1. Check that the `color_on` and `arrow_down_png` symbols are in your **Symbols** pool (`Image 2`).
2. Run the plugin. A popup opens with the default settings.
3. Check that the appearance numbers match the ones your color picker uses.
4. Tap **Generate**.

Run it again whenever you change the colors of your presets.

## Settings

| Setting | Default | Notes |
| :--- | :--- | :--- |
| **Color Presets (Pool 4)** | `1-15` | A range such as `1-15` or `1 thru 15`, or a single number. |
| **Active Start Appearance** | `5024` | Fills `5024` to `5038` for 15 presets. |
| **Inactive Start (Mode 1 only)** | `5006` | Fills `5006` to `5020` for 15 presets. |
| **All Start (Blank=Skip)** | `5042` | Fills `5042` to `5056` for 15 presets. Leave it blank to skip the All appearances. |
| **Active Symbol Name** | `color_on` | Name of the symbol for Active. |
| **All Symbol Name** | `arrow_down_png` | Name of the symbol for All. |
| **Layout Mode (1=Blocks, 2=Pairs)** | `1` | `1` puts Active and Inactive in separate blocks. `2` alternates them, beginning at Active Start. |
| **Inactive Brightness % (0-100)** | `100` | Lower it to dim the Inactive appearances. |
| **Label Appearances? (1=Yes, 0=No)** | `1` | `0` leaves the appearance names as they are. |

## Notes & Troubleshooting

- **"Overlap Warning":** Two ranges would overwrite each other, so nothing was changed. With the default start numbers, this happens with more than 18 presets, or with 10 or more presets in mode `2`. Choose start numbers that are further apart.
- **"No ColorRGB data found":** The plugin could not read an RGB color from that preset, so it was skipped. This happens with presets that only hold CMY or color wheel values, for example.
- **"Empty slot":** There is no preset with that number, so it was skipped.
- **Undo:** The changes are made with normal MA3 commands, so you can use **Oops** to revert them.

Messages are shown in the **System Monitor** and the **Command Line History**.
