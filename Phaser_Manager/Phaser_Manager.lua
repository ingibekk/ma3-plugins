-- Unified Plugin: Phaser_Manager.lua
-- Uses grandMA3's native Timer() to reliably detect manual playback changes
-- while an FX Manager is off, clear the snapshot, and turn the Manager sequence back ON.
--
-- Usage:
--   Plugin "Phaser Manager"            -> Registers the Phaser_Manager() command, run once per show load
--   Plugin "Phaser Manager" "setup"    -> Creates the FX Manager sequences that don't exist yet
--   Lua "Phaser_Manager('dim off')"    -> Saves and turns off the running phasers (dim, pos, col or all)
--   Lua "Phaser_Manager('dim recall')" -> Restores them

local GROUP_ORDER = { "dim", "pos", "col" }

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
local timerStarted = false

-- Phasers that were turned off by this plugin and have not been seen off yet, by sequence number.
-- They can still be active because of their off fade, which is not a manual change.
local turningOff = {}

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
    for seqNoStr in pairs(turningOff) do
        local seq = DataPool().Sequences[tonumber(seqNoStr)]
        if not seq or not seq:HasActivePlayback() then
            turningOff[seqNoStr] = nil
        end
    end

    -- Do nothing while plugin commands are settling
    if os.clock() < ignoreUntil then
        return
    end

    -- Pause the watcher if no snapshots are currently waiting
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
                    -- After saveAndTurnOff(), all tracked sequences are "0" or still fading out.
                    -- If any other sequence is now "1", the user turned it on manually.
                    if liveState == "1" and not turningOff[seqNoStr] then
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
    watcherRunning = true

    -- A Timer with count 0 runs forever and can't be stopped, so start only one and let it idle
    -- while there is nothing to watch
    if timerStarted then return end
    timerStarted = true
    Timer(function()
        if watcherRunning then
            checkManualChanges()
        end
    end, 0.15, 0)
end

local function saveAndTurnOff(cfg)
    -- Pause watcher for 0.35s so the Off Sequence command finishes executing first
    ignoreUntil = os.clock() + 0.35

    local sequences = DataPool().Sequences:Children()
    local stateEntries = {}
    local runningSeqs = {}

    -- If the group is already off, keep the phasers that are waiting to be restored
    local waiting = {}
    for seqNo in string.gmatch(GetVar(GlobalVars(), cfg.varName) or "", "(%d+):1") do
        waiting[seqNo] = true
    end

    for _, seq in ipairs(sequences) do
        if seq.Name and string.match(seq.Name, cfg.pattern) then
            local seqNo = tostring(seq.No)
            if seq:HasActivePlayback() then
                table.insert(stateEntries, seqNo .. ":1")
                table.insert(runningSeqs, seqNo)
                turningOff[seqNo] = true
            elseif waiting[seqNo] then
                table.insert(stateEntries, seqNo .. ":1")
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

local function findSequence(name)
    for _, seq in ipairs(DataPool().Sequences:Children()) do
        if seq.Name == name then return seq end
    end
    return nil
end

-- The command of a cue belongs to its first part. A new cue has no part yet.
local function setCueCommand(cue, command)
    local part = cue[1] or cue:Create(1)
    part.Command = command
    if part.Command ~= command then
        error("MA3 did not accept the cue command")
    end
end

-- Built with the Lua objects instead of the Store command, so nothing from the programmer ends up in the cue
local function createManager(key, seqNo)
    local seq = DataPool().Sequences:Create(seqNo)
    seq.Name = CONFIG[key].managerSeq

    local cue = seq:Append()
    cue.No = "1"
    setCueCommand(cue, 'Lua "Phaser_Manager(\'' .. key .. ' recall\')"')

    -- The first child of a sequence is always its OffCue
    setCueCommand(seq[1], 'Lua "Phaser_Manager(\'' .. key .. ' off\')"')
end

-- Asks where to put the FX Manager sequences and creates the missing ones. Never touches existing sequences.
local function setup()
    local missing, names, highest = {}, {}, 0
    for _, key in ipairs(GROUP_ORDER) do
        if findSequence(CONFIG[key].managerSeq) then
            Printf("PhaserManager: '" .. CONFIG[key].managerSeq .. "' already exists, left as it is.")
        else
            table.insert(missing, key)
            table.insert(names, CONFIG[key].managerSeq)
        end
    end
    if #missing == 0 then
        Printf("PhaserManager: All FX Manager sequences already exist, nothing to create.")
        return
    end
    for _, seq in ipairs(DataPool().Sequences:Children()) do
        highest = math.max(highest, tonumber(seq.No) or 0)
    end

    local inputName = "First sequence number"
    local result = MessageBox({
        title = "Phaser Manager Setup",
        message = "Creates these sequences in consecutive slots:\n" .. table.concat(names, "\n"),
        inputs = { { name = inputName, value = tostring(math.floor(highest) + 1), whiteFilter = "0123456789" } },
        commands = {
            { value = 1, name = "Create" },
            { value = 0, name = "Cancel" }
        }
    })
    if not result or not result.success or result.result ~= 1 then
        Printf("PhaserManager: Setup cancelled, nothing created.")
        return
    end

    local first = math.tointeger(tonumber(result.inputs[inputName]))
    if not first or first < 1 then
        ErrPrintf("PhaserManager: Enter a sequence number of 1 or higher. Nothing created.")
        return
    end
    for i = 1, #missing do
        if DataPool().Sequences[first + i - 1] then
            ErrPrintf("PhaserManager: Sequence " .. (first + i - 1) .. " is already in use. Nothing created.")
            return
        end
    end

    for i, key in ipairs(missing) do
        local seqNo = first + i - 1
        local ok, reason = pcall(createManager, key, seqNo)
        if not ok then
            ErrPrintf("PhaserManager: Sequence " .. seqNo .. " '" .. names[i] .. "' is not complete, check it by hand: " .. tostring(reason))
            return
        end
        Printf("PhaserManager: Created Sequence " .. seqNo .. " '" .. names[i] .. "'.")
    end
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

    if raw == "setup" then
        setup()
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
