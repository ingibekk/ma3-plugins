# grandMA3 Startshow Automation (`Look_Manager` & `Phaser_Manager`)

Lua plugins for **grandMA3 v2.5** designed to automate live busking state management in the **MA3 Startshow** file (or any similarly structured showfile).

- **`Look_Manager.lua`**: Snapshots exact playback/cue states (`Off`, `Cue 1`, `Cue 2`, `Cue 3`, etc.) and Master fader levels into independent look slots (**A / B / C**, or any custom slot name) and recalls them using `Go+` without interrupting **Off When Overridden** fades.
- **`Phaser_Manager.lua`**: Saves and restores active **Dim**, **Pos**, and **Col** phaser states when toggling FX Manager sequences on/off, featuring an automatic `Timer()` watcher that detects manual overrides and keeps manager toggle states in sync.

---

## Requirements

- **grandMA3 v2.5** (or compatible v2.x release with Lua support)
- **MA3 Startshow** file (or custom sequences matching the naming patterns below)

---

## Required Sequences

Both plugins locate sequences dynamically using name wildcards and Lua patterns. Create or verify the following sequences in your **Sequence Pool** before running them:

### 1. For `Look_Manager.lua`

#### Cue & Playback State Sequences (`STATE_SEQS`)
Sequences whose active cue number (e.g., `Cue 1`, `Cue 2`, `Cue 3`) is stored and recalled via `Go+ Sequence X Cue Y`:

| Pattern | Purpose / Examples |
| :--- | :--- |
| `Color Group*` | Color picker/bump sequences across groups |
| `Position Group*` | Position sequences across groups |
| `Zoom Group*` | Multi-cue zoom sequences (e.g., Narrow / Medium / Wide) |
| `Gobo Group*` | Gobo selection sequences across groups |
| `Rotate*` | Gobo/prism rotation sequences |
| `Dim Phaser*` | Dimmer phaser/effect sequences |
| `Pos Phaser*` | Position phaser/effect sequences |
| `Col Phaser*` | Color phaser/effect sequences |

> **Playback Setting:** Keep **Off When Overridden** enabled on mutually exclusive picker sequences (Color, Position, Zoom, Gobo, etc.). `Look_Manager` intentionally skips sending `Off` commands to inactive sequences on recall so native cue fades and crossfades complete smoothly.

#### Master Fader Sequences (`MASTER_SEQS`)
Sequences whose `FaderMaster` level (`0.00` – `100.00%`) is stored and restored:

| Pattern | Purpose / Examples |
| :--- | :--- |
| `StartShow*` | Group/dimmer master fader sequences |

---

### 2. For `Phaser_Manager.lua`

#### Phaser Sequences (Suffix-Matched)
Individual phaser sequences must end with one of the following suffixes:

| Group | Required Suffix | Example Sequence Name |
| :--- | :--- | :--- |
| **Dim** | ` Dim Phaser` | `Spot Dim Phaser` |
| **Pos** | ` Pos Phaser` | `Wash Pos Phaser` |
| **Col** | ` Col Phaser` | `Beam Col Phaser` |

#### FX Manager Toggle Sequences
Create three toggle sequences to act as group masters for your phasers. Configure each sequence's **Cue 1** and **OffCue** commands as follows:

| Sequence Name | Cue 1 `Cmd` | OffCue `Cmd` |
| :--- | :--- | :--- |
| **`Dim FX Manager`** | `Lua "Phaser_Manager('dim recall')"` | `Lua "Phaser_Manager('dim off')"` |
| **`Pos FX Manager`** | `Lua "Phaser_Manager('pos recall')"` | `Lua "Phaser_Manager('pos off')"` |
| **`Col FX Manager`** | `Lua "Phaser_Manager('col recall')"` | `Lua "Phaser_Manager('col off')"` |

*(Tip: When referencing macros or sequences in commands, use handle-locked syntax like `#[Sequence "Dim FX Manager"]` or `Go+ #[Macro "Name"]` so references survive renaming and moving pool items.)*

---

## Installation & Setup

1. Open the **Plugins Pool** in grandMA3.
2. Create two plugins and name them:
   - `Look_Manager`
   - `Phaser_Manager`
3. Paste the respective `.lua` scripts into each plugin's Lua component.
4. **Startup Initialization:** Add these lines to your showfile's **Startup Macro** so the global Lua functions are always registered when the showfile loads:
   ```text
   Go+ #[Plugin "Look_Manager"]
   Go+ #[Plugin "Phaser_Manager"]
