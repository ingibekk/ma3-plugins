# grandMA3 Color Picker Appearance Plugin

A Lua plugin for the **grandMA3** lighting console that extracts RGB colors from Color Presets (Pool `4`) and generates matching **Active**, **Inactive**, and **All** appearance pool objects for Layout View color pickers.

The plugin was made for the MA3 Startshow showfile to update the appearances used in the color picker.

> **Attention!** - This plugin renames the appearance pool objects for the color selectors to the names of the color preset. If you leave them as is even though you change the color of the presets the showfile will work.\
> \
> If you change the preset names from the default ones it will render the color picker in the showfile useless.
>
> This is due to the fact that macros in the showfile reference sequences and other macros in the file by color names.

## What It Does

For each color preset in the selected range, the plugin generates:

* **Active appearances** (`<Preset Name> Active`): Full-brightness RGB background with the `color_on` symbol overlaid in `Bar` mode (white tint).

* **Inactive appearances** (`<Preset Name>`): Non-dimmed (default `100%`) RGB background with no symbol overlay.

* **All appearances** (`<Preset Name> All`): Full-brightness RGB background with the `arrow_down_png` symbol overlaid in `Crop` mode (black tint).

## Default Popup Inputs

| Input Name | Default Value | Notes | 
| ----- | ----- | ----- | 
| Color Presets (Pool 4) | `1-15` | Supports ranges like `1-15` or `1 thru 15` | 
| Active Start Appearance | `5006` | `5006–5020` for 15 presets in Blocks mode | 
| Inactive Start (Mode 1 only) | `5024` | `5024–5038` for 15 presets in Blocks mode | 
| All Start (Blank=Skip) | `5042` | `5042–5056` for 15 presets; leave blank to skip | 
| Active Symbol Name | `color_on` | Looked up in `MediaPools.Symbols` (`Image 2.x`) | 
| All Symbol Name | `arrow_down_png` | Looked up in `MediaPools.Symbols` (`Image 2.x`) | 
| Layout Mode (1=Blocks, 2=Pairs) | `1` | `1` = separate blocks, `2` = alternating Active/Inactive pairs | 
| Inactive Brightness % (0-100) | `100` | Scales inactive background RGB | 
| Label Appearances? (1=Yes, 0=No) | `1` | Labels appearances from preset names | 

## Installation

1. Create a new **Plugin** in your grandMA3 showfile.

2. Edit its Lua component and paste the plugin code.

3. Ensure the `color_on` and `arrow_down_png` symbols exist in your **Symbols** pool (`Image 2.x`).

4. Run the plugin and verify the ranges in the popup before clicking **Generate**.

## Safety & Workflow Notes

* **Preset Naming:** Keep Color Preset names aligned with what your showfile macros expect.

* **Range Overlap Checks:** The plugin validates against overlapping Active, Inactive, and All blocks before applying changes.

* **Undo / Oops:** Appearance updates are issued via command-line calls so you can use **Oops** if you need to revert a batch.
