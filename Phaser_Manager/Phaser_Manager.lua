-- Unified Plugin: Phaser_Manager.lua
-- Uses grandMA3's native Timer() to reliably detect manual playback changes
-- while an FX Manager is off, clear the snapshot, and turn the Manager sequence back ON.

local CONFIG = {
    dim = {
        pattern = " Dim Phaser$",
        varName = "DimPhaserStateSnapshot",
        managerSeq = "Dim FX Manager",
        label = "Dim"
    },
    pos = {
        pattern = " Pos Phaser$",
        varName = "PosPhaserStateSnapshot",
        managerSeq = "Pos FX Manager",
        label = "Pos"
    },
    col = {
        pattern = " Col Phaser$",
        varName = "ColPhaserStateSnapshot",
        managerSeq = "Col FX Manager",
        label = "Col"
    }
}

-- Timestamp (os.clock) until which the watcher pauses so plugin commands settle
local ignoreUntil = 0
local watcherRunning = false

local function hasAnyActiveSnapshot()
    for _, cfg in pairs(CONFIG) do
        local snap = GetVar(GlobalVars(), cfg.varName)
        if snap and snap ~= "" then
            return true
        end
    end
    return false
end

local function checkManualChanges()
    -- Do nothing while plugin commands are settling
    if os.clock() < ignoreUntil then
        return
    end

    -- Stop the timer automatically if no snapshots are currently waiting
    if not hasAnyActiveSnapshot() then
        watcherRunning = false
        return
    end

    for _, cfg in pairs(CONFIG) do
        local snapshot = GetVar(GlobalVars(), cfg.varName)
        if snapshot and snapshot ~= "" then
            for seqNoStr, savedState in string.gmatch(snapshot, "(%d+):([01])") do
                local seq = DataPool().Sequences[tonumber(seqNoStr)]
                if seq then
                    local liveState = seq:HasActivePlayback() and "1" or "0"
                    -- Note: right after saveAndTurnOff(), all tracked sequences are "0".
                    -- If any sequence is now "1" (or differs from expected off state), user toggled it manually.
                    if liveState == "1" then
                        -- 1. Clear snapshot FIRST so Cue 1's recall call leaves manual changes intact
                        SetVar(GlobalVars(), cfg.varName, "")
                        Printf("PhaserManager [" .. cfg.label .. "]: Manual change detected on Seq " .. seqNoStr .. " — cleared snapshot and turning ON '" .. cfg.managerSeq .. "'.")

                        -- 2. Turn the Manager sequence ON
                        if cfg.managerSeq and cfg.managerSeq ~= "" then
                            ignoreUntil = os.clock() + 0.3
                            Cmd('On Sequence "' .. cfg.managerSeq .. '"')
                        end
                        break
                    end
                end
            end
        end
    end
end

local function startWatcher()
    if watcherRunning then return end
    watcherRunning = true

    -- Poll every 0.15 seconds indefinitely (0 = infinite) until snapshots are cleared
    Timer(function()
        if not watcherRunning then
            -- Returning true or simply exiting when watcherRunning is false
            return
        end
        checkManualChanges()
    end, 0.15, 0)
end

local function saveAndTurnOff(cfg)
    -- Pause watcher for 0.35s so the Off Sequence command finishes executing first
    ignoreUntil = os.clock() + 0.35

    local sequences = DataPool().Sequences:Children()
    local stateEntries = {}
    local runningSeqs = {}

    for _, seq in ipairs(sequences) do
        if seq.Name and string.match(seq.Name, cfg.pattern) then
            local seqNo = tostring(seq.No)
            if seq:HasActivePlayback() then
                table.insert(stateEntries, seqNo .. ":1")
                table.insert(runningSeqs, seqNo)
            else
                table.insert(stateEntries, seqNo .. ":0")
            end
        end
    end

    if #stateEntries > 0 then
        local snapshot = table.concat(stateEntries, ",")
        SetVar(GlobalVars(), cfg.varName, snapshot)

        if #runningSeqs > 0 then
            local cmdTarget = table.concat(runningSeqs, " + ")
            Cmd("Off Sequence " .. cmdTarget)
            Printf("PhaserManager [" .. cfg.label .. "]: Saved (" .. snapshot .. ") and turned off: " .. cmdTarget)
        else
            Printf("PhaserManager [" .. cfg.label .. "]: Saved (" .. snapshot .. "). None were running.")
        end

        startWatcher()
    else
        SetVar(GlobalVars(), cfg.varName, "")
        Printf("PhaserManager [" .. cfg.label .. "]: No sequences matching '" .. cfg.pattern .. "' found.")
    end
end

local function recallState(cfg)
    ignoreUntil = os.clock() + 0.35
    local snapshot = GetVar(GlobalVars(), cfg.varName)

    if not snapshot or snapshot == "" then
        Printf("PhaserManager [" .. cfg.label .. "]: Snapshot empty or overridden manually — keeping current live state.")
        return
    end

    -- Clear snapshot upon recall so the watcher stops polling while Manager is ON
    SetVar(GlobalVars(), cfg.varName, "")

    local toTurnOn = {}
    local toTurnOff = {}

    for seqNo, state in string.gmatch(snapshot, "(%d+):([01])") do
        if state == "1" then
            table.insert(toTurnOn, seqNo)
        else
            table.insert(toTurnOff, seqNo)
        end
    end

    if #toTurnOn > 0 then
        Cmd("On Sequence " .. table.concat(toTurnOn, " + "))
    end
    if #toTurnOff > 0 then
        Cmd("Off Sequence " .. table.concat(toTurnOff, " + "))
    end

    Printf("PhaserManager [" .. cfg.label .. "]: Recalled (" .. snapshot .. ").")
end

local function main(displayHandle, argument)
    local rawArg = argument or GetVar(GlobalVars(), "PhaserArg") or ""
    if not argument and rawArg ~= "" then
        SetVar(GlobalVars(), "PhaserArg", "")
    end

    local raw = string.lower(string.match(rawArg, "^%s*(.-)%s*$") or "")
    if raw == "" then
        Printf("PhaserManager: Initialized and ready.")
        if hasAnyActiveSnapshot() then
            startWatcher()
        end
        return
    end

    local group, action = string.match(raw, "^(%a+)%s+(%a+)$")
    if not group then
        group = "dim"
        action = raw
    end

    local targets = {}
    if group == "all" then
        targets = { CONFIG.dim, CONFIG.pos, CONFIG.col }
    elseif CONFIG[group] then
        targets = { CONFIG[group] }
    else
        ErrPrintf("PhaserManager: Unknown group '" .. tostring(group) .. "'.")
        return
    end

    if action == "off" or action == "save" or action == "save_off" then
        for _, cfg in ipairs(targets) do
            saveAndTurnOff(cfg)
        end
    elseif action == "on" or action == "recall" then
        for _, cfg in ipairs(targets) do
            recallState(cfg)
        end
    else
        ErrPrintf("PhaserManager: Unknown action '" .. tostring(action) .. "'.")
    end
end

_G.Phaser_Manager = function(arg) main(nil, arg) end
_G.PhaserManager  = _G.Phaser_Manager

return main
