# Phaser Manager (v1.1) — grandMA3 Lua Plugin

**Phaser Manager** gives your dimmer, position and color phasers one on/off switch each. Turning a switch off remembers which phasers were running and stops them. Turning it back on restores them.

If you start one of the phasers yourself while its switch is off, the plugin notices, forgets the saved state and turns the switch back on, so it always matches what is running.

Made for the MA3 Startshow showfile, but it works in any showfile that uses the sequence names below.

> **Tested version:** Written for grandMA3 v2.5. Version 1.1, including Setup, has only been run in a simulation, not in onPC or on a console. Importing the XML (Method 2) is not tested yet. Try the plugin on a copy of your showfile first.

## Required Sequences

### Phaser sequences

The plugin finds your phasers by the end of the sequence name. Capitals and the space before the ending matter.

| Group | Name must end with | Example |
| :--- | :--- | :--- |
| **Dim** | ` Dim Phaser` | `Spot Dim Phaser` |
| **Pos** | ` Pos Phaser` | `Wash Pos Phaser` |
| **Col** | ` Col Phaser` | `Beam Col Phaser` |

### FX Manager sequences

Each group needs one sequence to act as its switch. The plugin can create them for you:

1. Install the plugin (see below) and run `Plugin "Phaser Manager" "setup"`.
2. Enter the number for the first sequence. The suggested number is the first one after your existing sequences.
3. Tap **Create**, then assign the new sequences to executors or a layout with **Toggle**.

Setup only creates the sequences that are missing. It never changes or overwrites an existing sequence, and stops if a number is already in use.

To make them by hand instead, use these exact names and commands:

| Sequence name | Cue 1 command | OffCue command |
| :--- | :--- | :--- |
| `Dim FX Manager` | `Lua "Phaser_Manager('dim recall')"` | `Lua "Phaser_Manager('dim off')"` |
| `Pos FX Manager` | `Lua "Phaser_Manager('pos recall')"` | `Lua "Phaser_Manager('pos off')"` |
| `Col FX Manager` | `Lua "Phaser_Manager('col recall')"` | `Lua "Phaser_Manager('col off')"` |

## Installation

### Method 1: Manual Paste in grandMA3

1. Edit an empty slot in the **Plugins** pool.
2. Insert a new Lua component and open the Lua editor.
3. Paste the complete content of `Phaser_Manager.lua`.
4. Save, close the editor and label the plugin `Phaser Manager`.

### Method 2: Import via USB / Library

1. Copy `Phaser_Manager.lua` and `Phaser_Manager.xml` to the `gma3_library/datapools/plugins` folder (on a USB drive: `grandMA3/gma3_library/datapools/plugins`).
2. Edit an empty slot in the **Plugins** pool and tap **Import**.
3. Select the drive and `Phaser_Manager.xml`, then tap **Import**.

The XML only points to the Lua file, so always copy both.

### Start it with the showfile

Run the plugin once each time the showfile is loaded. This makes the `Phaser_Manager` commands available and resumes watching any saved state. If your showfile has a startup macro, add this line to it:

```text
Plugin "Phaser Manager"
```

## Commands

`Plugin "Phaser Manager" "setup"` creates the missing FX Manager sequences.

Use the commands below in cues or macros as `Lua "Phaser_Manager('<command>')"`:

| Command | What it does |
| :--- | :--- |
| `dim off`, `pos off`, `col off` | Remembers which phasers in the group are running, then turns them off. |
| `dim recall`, `pos recall`, `col recall` | Restores the remembered phasers. If nothing is remembered, it leaves everything as it is. |
| `all off`, `all recall` | Does the same for all three groups. |

`save` works the same as `off`, and `on` the same as `recall`. Without a group name, the command applies to **Dim**.

## Notes & Troubleshooting

- **Nothing happens when a switch is used:** Run the plugin once after loading the showfile.
- **"No sequences matching ... found":** Check that the sequence names end exactly as shown above.
- **The switch turns itself back on:** This is normal if you started a phaser by hand.
- **The switch stays off after starting a phaser by hand:** A phaser that is still fading out when you restart it is not noticed. Wait for its off fade to finish first.
- **"is not complete" during Setup:** MA3 did not accept a name or command. Check that sequence against the table above.
- **Moving sequences:** The saved state uses sequence numbers, so don't renumber phaser sequences while a switch is off.
- **Showfile variables used:** `DimPhaserStateSnapshot`, `PosPhaserStateSnapshot` and `ColPhaserStateSnapshot`.
