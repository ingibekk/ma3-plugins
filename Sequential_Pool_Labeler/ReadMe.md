# Sequential Pool Labeler (v1.0) — grandMA3 Lua Plugin

**Sequential Pool Labeler (v1.0)** is a grandMA3 Lua plugin that batch-renames continuous ranges of pool objects—such as Groups, Sequences, Macros, Appearances, or Presets—using a customizable template where `X` or `{X}` increments across your chosen start and end IDs. It opens an interactive dialog with a preset-first pool selector, a **Copy Pool to Custom** button for custom keywords (like `Preset 21` or `Matricks`), smart placeholder parsing that leaves words like `FX` intact, and showfile `GlobalVars` persistence so your last-used settings carry over between runs.

## Features

- **Interactive Pool Selector:** Quickly select common pools (`Preset 1`–`5`, `Group`, `Sequence`, `Macro`, `Appearance`) from a dropdown menu, or target any valid grandMA3 pool keyword via the **Custom Pool** override.
- **Start-to-End Range Targeting:** Define the exact **First Pool ID** and **Last Pool ID** rather than calculating object counts manually. Supports both standard integer IDs (`5001` to `5015`) and dotted preset notation (`4.1` to `4.15`).
- **Smart Placeholder Parsing:** Replaces standalone `X` tokens without corrupting words that naturally contain the letter `X` (such as `FX` or `Matrix`), while supporting `{X}` for numbers attached directly to text (`Cue_{X}`).
- **Independent Number Offset:** Start your label numbering at any whole number regardless of the actual pool slot ID (e.g., labeling Sequences `5001`–`5015` as `Color 1 Group 1` through `Color 15 Group 1`).
- **Showfile Persistence:** Saves your last validated settings inside grandMA3 `GlobalVars` (`SPL_*`), preserving your workflow across plugin runs and show saves, with a one-click **Reset Defaults** option.

## Installation

### Method 1: Manual Paste in grandMA3

1. Open the **Plugins** pool in your grandMA3 workspace.
2. Right-click (or `Edit`) an empty Plugin pool slot.
3. Insert a new Lua component line (if one is not created automatically) and open the built-in Lua editor.
4. Paste the complete `Sequential Pool Labeler v1.0` Lua script into the editor.
5. Close and save the editor, then label the plugin pool tile (e.g., `Seq Labeler v1.0`).

### Method 2: Exporting & Importing via USB / Library

Once created in one showfile, you can export the plugin for reuse across consoles by running the following in the grandMA3 command line:

```text
Export Plugin <ID> "Sequential_Pool_Labeler_v1_0"
```

To load it into another showfile from your `gma3_library/datapools/plugins` directory:

```text
Import Plugin <ID> "Sequential_Pool_Labeler_v1_0"
```

## User Manual

### 1. Launching the Plugin

Tap the **Sequential Pool Labeler** tile in the Plugins pool (or execute `Plugin <ID>` from the command line). The **Sequential Pool Labeler v1.0** popup dialog opens with your last-used settings (or factory defaults on the first run in a showfile).

### 2. Dialog Controls & Fields

#### Pool Type (Dropdown Selector)

Select the target pool from the dropdown at the top of the popup:

- `01. Preset 1 (Dimmer)`
- `02. Preset 2 (Pos)`
- `03. Preset 3 (Gobo)`
- `04. Preset 4 (Color)`
- `05. Preset 5 (Beam)`
- `06. Group` *(Default)*
- `07. Sequence`
- `08. Macro`
- `09. Appearance`
- `10. Custom (Use Below)`

#### Input Fields

| Field | Default | Description |
| :--- | :--- | :--- |
| **1. First Pool ID** | `1` | The starting pool slot number (accepts whole integers like `5001` or dotted preset IDs like `4.1`). |
| **2. Last Pool ID** | `15` | The ending pool slot number (must be greater than or equal to First Pool ID). |
| **3. Label Template** | `Group X Example` | The naming pattern applied to each object. Use `X` or `{X}` where the incrementing number should appear. |
| **4. Label Start Number (X)** | `1` | The initial value substituted for `X` on the first pool object, incrementing by `+1` per slot. |
| **5. Custom Pool** | `Group` | Syncs with the active dropdown keyword; acts as the target command keyword when `10. Custom (Use Below)` is selected. |

#### Command Buttons

- **Label Objects:** Validates all fields, saves your settings to the showfile, and executes the sequential `Label` commands.
- **Copy Pool to Custom:** Copies the currently selected dropdown pool keyword into Field 5 and switches the dropdown to `10. Custom (Use Below)` so you can quickly edit or extend it (for example, changing `Preset 4` to `Preset 21`).
- **Reset Defaults:** Clears all saved `SPL_*` variables from `GlobalVars` and immediately re-opens the dialog with factory defaults (`Group`, `1`–`15`, `Group X Example`, Start `1`).
- **Cancel:** Closes the dialog without labeling objects or overwriting saved settings.

## Placeholder Formatting Rules

The plugin evaluates your **Label Template** in the following priority order:

1. **Explicit `{X}` Braces (Recommended for Tight Prefixes/Suffixes):** If `{X}` appears anywhere in the template, every instance of `{X}` is replaced with the current number.
   - *Template:* `Spot_{X}_FX` (Start `1`) → `Spot_1_FX`, `Spot_2_FX`, `Spot_3_FX`
2. **Standalone Capital `X`:** If `{X}` is not used, the plugin looks for a standalone uppercase `X` surrounded by spaces or non-letter boundaries. Words containing the letter `X` remain untouched.
   - *Template:* `Matrix FX Group X` (Start `1`) → `Matrix FX Group 1`, `Matrix FX Group 2`
3. **Automatic Suffix Fallback:** If neither `{X}` nor a standalone `X` is found in the template, the plugin appends a space and the current number to the end of the text.
   - *Template:* `Wash Beam` (Start `1`) → `Wash Beam 1`, `Wash Beam 2`

> **Note:** Lowercase `x` is treated as normal text so dimensions or shorthand like `4x4 Blinder X` label cleanly as `4x4 Blinder 1`, `4x4 Blinder 2`, etc.

## Common Workflow Examples

### Example 1: Labeling High-Numbered Sequences from 1

To label Sequences `5001` through `5015` as `"Color 1 Group 1"` through `"Color 15 Group 1"`:

- **Pool Type:** `07. Sequence`
- **1. First Pool ID:** `5001`
- **2. Last Pool ID:** `5015`
- **3. Label Template:** `Color X Group 1`
- **4. Label Start Number (X):** `1`

### Example 2: Labeling Color Presets

To label Color Presets `1` through `12` as `"CTO 1"` through `"CTO 12"`:

- **Pool Type:** `04. Preset 4 (Color)`
- **1. First Pool ID:** `1` *(or `4.1`)*
- **2. Last Pool ID:** `12` *(or `4.12`)*
- **3. Label Template:** `CTO X`
- **4. Label Start Number (X):** `1`

### Example 3: Labeling a Custom Pool (e.g., MAtricks, World, or All Presets)

To label All Presets (`Preset 21`) slots `1` through `8`:

1. Select any preset in **Pool Type** and click **Copy Pool to Custom** (or select `10. Custom (Use Below)` directly).
2. Set **5. Custom Pool** to `Preset 21` (or `Matricks`, `World`, `Page`, `View`, etc.).
3. Set **1. First Pool ID** to `1` and **2. Last Pool ID** to `8`.
4. Enter your template and click **Label Objects**.

## Notes & Troubleshooting

- **Existing Objects Only:** In grandMA3, the `Label` command generally only renames pool slots that already contain stored objects. Empty slots in your target range are typically skipped by the command line unless objects are stored there first.
- **System Monitor Feedback:** Every run logs its status—or specific validation errors (such as `Last Pool ID` being lower than `First Pool ID`, or mismatched dotted preset prefixes like `4.1` to `5.10`)—directly to the grandMA3 **System Monitor** and **Command Line History**.
- **Showfile Variables Used:** The plugin stores six global variables in your showfile (`SPL_PoolSelV2`, `SPL_CustomPool`, `SPL_FirstId`, `SPL_LastId`, `SPL_Template`, and `SPL_LabelStart`). Clicking **Reset Defaults** removes all of them cleanly.
