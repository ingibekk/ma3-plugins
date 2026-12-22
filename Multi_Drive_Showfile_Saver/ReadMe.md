# Multi Drive Showfile Saver (v1.0) — grandMA3 Lua Plugin

**Multi Drive Showfile Saver (v1.0)** saves the current showfile to the internal drive and to every USB drive you have chosen, in one go. It runs without any popup. Only the `Config` call opens one, where you choose the extra drives.

> **Tested version:** Saving to the internal drive and a USB drive works in grandMA3 onPC 2.5.1 on Windows. Not yet tested on a console. Try it with a spare showfile before you rely on it.

## Usage

| Command | What it does |
| :--- | :--- |
| `Plugin <ID>` | Saves straight away, without a popup. Tapping the plugin tile does the same. |
| `Plugin <ID> "Config"` | Opens the popup for choosing the extra drives. |

Both commands can be used in a macro line.

## Installation

### Method 1: Manual Paste in grandMA3

1. Edit an empty slot in the **Plugins** pool.
2. Insert a new Lua component and open the Lua editor.
3. Paste the complete content of `multi_drive_showfile_saver.lua`.
4. Save, close the editor and label the plugin.

### Method 2: Import via USB / Library

1. Copy `multi_drive_showfile_saver.lua` and `multi_drive_showfile_saver.xml` to the `gma3_library/datapools/plugins` folder (on a USB drive: `grandMA3/gma3_library/datapools/plugins`).
2. Edit an empty slot in the **Plugins** pool, tap **Import** and select the plugin.

## Config

1. Connect the USB drives.
2. Run `Plugin <ID> "Config"`.
3. Tick the drives to save to and tap **Save Settings**. The internal drive is always included, so it is not in the list.

Drives that are chosen but not connected stay in the list, marked `(not connected)`. Untick them to remove them.

The choice is stored in the showfile (`GlobalVars`, starting with `MDSS_`), so each showfile has its own. Save once after changing it.

## How Saving Works

1. The show is saved to the internal drive first, then to each chosen drive, under its current name. An existing file with that name is overwritten.
2. After each save, the plugin checks that the showfile on that drive has a new size or time.
3. At the end, the internal drive is selected again.

The result for each drive is shown in the **System Monitor** and the **Command Line History**.

## Notes & Troubleshooting

- **Not connected, skipped:** The show is still saved to all other drives.
- **Drives with the same name:** Drives are recognized by name and path. A drive that moves to another port or drive letter is still found by its name, unless several connected drives share that name. Give each drive its own name to avoid this.
- **MA3 accepted the save, but the file "was not found" or "looks unchanged":** The plugin could not see an updated file within 5 seconds. The message names the folder it checked, so look there. This can also appear when saving twice within a couple of seconds.
- **The show has no name yet:** Save it once from the Backup menu first.
