# grandMA3 Lua Plugins

A curated collection of Lua plugins and utilities for **grandMA3** lighting consoles and onPC stations.

> **Show-File Safety Notice:** Plugins can modify patches, sequences, cues, pools, and show data. Always test scripts on a backup show file or offline onPC station before running them live.

## Repository Layout

Each plugin lives in its own folder under `plugins/`:

```text
plugins/
└── <plugin-name>/
    ├── plugin.lua      # Main Lua script
    ├── plugin.xml      # Optional MA3 export metadata
    └── README.md       # Tested MA3 version, arguments, and usage notes
