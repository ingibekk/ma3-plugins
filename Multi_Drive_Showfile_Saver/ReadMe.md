# Multi Drive Showfile Saver (v1.2) — grandMA3 Lua Plugin

**Multi Drive Showfile Saver (v1.2)** saves the current showfile to the internal drive and to every USB drive you have chosen, in one go. It runs without a popup when everything is saved, and warns you with one if a drive is missing or a save fails. The `Config` call opens a popup where you choose the extra drives.

> **Tested version:** Works in grandMA3 onPC 2.5.1 on Windows, saving to the internal drive and two USB drives, with backups. Not yet tested on a console, and importing the XML (Method 2) and the failure popup are not tested in MA3 yet.

## Usage

| Command | What it does |
| :--- | :--- |
| `Plugin <ID>` | Saves straight away. A popup only appears if something went wrong. Tapping the plugin tile does the same. |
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
2. Edit an empty slot in the **Plugins** pool and tap **Import**.
3. Select the drive and `multi_drive_showfile_saver.xml`, then tap **Import**.

The XML only points to the Lua file, so always copy both. To update an installed plugin, replace the Lua code (Method 1) or import both files again. Your chosen drives are kept.

## Config

1. Connect the USB drives.
2. Run `Plugin <ID> "Config"`.
3. Tick the drives to save to and tap **Save Settings**. The internal drive is always included, so it is not in the list.

Config only lists the drives that are plugged in when you open it. Tapping **Save Settings** replaces the earlier choice, so a chosen drive that is unplugged at that moment is removed. **Cancel** keeps the earlier choice.

The choice is stored in the showfile (`GlobalVars`, starting with `MDSS_`), so each showfile has its own. Save once after changing it.

## How Saving Works

1. MA3 saves the show to the internal drive, under its current name. An existing file with that name is overwritten.
2. The plugin copies that file to `grandMA3/shared/shows` on each chosen drive and reads it back to check that it is identical.
3. Only then does the previous version on that drive move to `grandMA3/shared/backups`, and the copy takes its place.

Backups are named like MA3's own, with the UTC time at which they were replaced, for example `My Show.backup_2026.12.22_15.12.56UTC.show`. The plugin never deletes them, so clear out old ones now and then.

The result for each drive is shown in the **System Monitor** and the **Command Line History**. If a drive is missing or a save fails, the popup **Showfile backup incomplete** also lists what went wrong. It stays open until you tap **OK**, and all other drives have been saved to by then.

## Notes & Troubleshooting

- **Not connected, skipped:** The show is still saved to all other drives. If you no longer use that drive, run Config without it and tap **Save Settings**.
- **Drives with the same name:** Drives are recognized by name and path. A drive that moves to another port or drive letter is still found by its name, unless several connected drives share that name. Give each drive its own name to avoid this.
- **Not saved (...):** The reason is in brackets, for example a full or write-protected drive. The previous file on that drive is kept, also when it could not be moved to `backups`.
- **No new file appeared:** MA3 did not finish saving to the internal drive within 30 seconds, so nothing was copied.
- **The show has no name yet:** Save it once from the Backup menu first.
