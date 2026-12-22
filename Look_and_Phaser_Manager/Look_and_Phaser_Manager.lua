-- Plugin: Look_Manager.lua
-- Stores and recalls exact Cue States (Off, Cue 1, Cue 2, Cue 3, etc.) and Master fader levels
-- for predefined Startshow sequences into independent look slots (e.g., "a", "b", "c").
-- Does NOT send Off commands on recall so Off-When-Overridden fades complete cleanly.
--
-- Usage in Cues / Macros:
--   Lua "Look_Manager('store a')"   -> Captures current Cue/Off states & Master levels into Look A
--   Lua "Look_Manager('recall a')"  -> Restores Look A's active Cues via Go+ & Master levels

--------------------------------------------------------------------------------
-- CONFIGURATION: Predefined Startshow Sequences
--------------------------------------------------------------------------------

-- 1. Sequences whose PLAYBACK & CUE STATE (Off, Cue 1, Cue 2, Cue 3...) will be stored & recalled
local STATE_SEQS = {
    "Color Group*",
    "Position Group*",
    "Zoom Group*",
    "Gobo Group*",
    "Rotate*",
    "Dim Phaser*",
    "Pos Phaser*",
    "Col Phaser*",
}

-- 2. Sequences whose MASTER FADER level (0-100%) will be stored & recalled
local MASTER_SEQS = {
    "StartShow*",
}

-- Optional: Fade time (in seconds) when recalling master fader levels (0 = instant snap)
local MASTER_FADE_TIME = 0

--------------------------------------------------------------------------------
-- INTERNAL LOGIC
--------------------------------------------------------------------------------

local VAR_PREFIX = "StartshowLook_"

-- Helper: Converts a shell-style wildcard string ("Zoom Group*") to an anchored Lua pattern
local function wildcardToLuaPattern(wildcardStr)
    local escaped = string.gsub(wildcardStr, "([%^%$%(%)%%%.%[%]%+%-])", "%%%1")
    escaped = string.gsub(escaped, "%*", ".*")
    escaped = string.gsub(escaped, "%?", ".")
    return "^" .. escaped .. "$"
end

-- Helper: Expands a list containing wildcards, ranges, numbers, and exact names
-- into a flat, deduplicated list of Sequence handles.
local function resolveSequences(idList, contextLabel)
    local seqPool = DataPool().Sequences
    local allSequences = nil
    local resolved = {}
    local seen = {}

    local function addSeq(seq, rawRef)
        if seq then
            if not seen[seq.No] then
                seen[seq.No] = true
                table.insert(resolved, seq)
            end
        elseif rawRef ~= nil then
            ErrPrintf("LookManager [" .. contextLabel .. "]: Sequence '" .. tostring(rawRef) .. "' not found.")
        end
    end

    for _, item in ipairs(idList) do
        if type(item) == "number" then
            addSeq(seqPool[item], item)
        elseif type(item) == "string" then
            local trimmed = string.match(item, "^%s*(.-)%s*$")

            -- 1. Wildcards (* or ?)
            if string.find(trimmed, "[%*%?]") then
                local pattern = wildcardToLuaPattern(trimmed)
                allSequences = allSequences or seqPool:Children()
                local matchCount = 0

                for _, seq in ipairs(allSequences) do
                    if seq.Name and string.match(seq.Name, pattern) then
                        addSeq(seq, nil)
                        matchCount = matchCount + 1
                    end
                end

                if matchCount == 0 then
                    ErrPrintf("LookManager [" .. contextLabel .. "]: Wildcard '" .. trimmed .. "' matched 0 sequences.")
                end
            else
                -- 2. Ranges: "101 Thru 108" or "101-108"
                local startStr, endStr = string.match(trimmed, "^(%d+)%s*[Tt][Hh][Rr][Uu]%s*(%d+)$")
                if not startStr then
                    startStr, endStr = string.match(trimmed, "^(%d+)%s*%-%s*(%d+)$")
                end

                if startStr and endStr then
                    local sNum = tonumber(startStr)
                    local eNum = tonumber(endStr)
                    local step = (sNum <= eNum) and 1 or -1
                    for n = sNum, eNum, step do
                        addSeq(seqPool[n], n)
                    end
                else
                    -- 3. Single numeric string or exact Sequence Name
                    local asNum = tonumber(trimmed)
                    if asNum then
                        addSeq(seqPool[asNum], trimmed)
                    else
                        addSeq(seqPool[trimmed], trimmed)
                    end
                end
            end
        end
    end

    return resolved
end

-- Helper: Returns "off" if sequence is not active, or the active Cue number (e.g., "1", "2", "3", "1.5")
local function getSequenceCueState(seq)
    if not seq:HasActivePlayback() then
        return "off"
    end

    local curCue = seq:CurrentCue()
    if curCue and curCue.No then
        local cueNum = tonumber(curCue.No)
        if cueNum then
            if cueNum % 1 == 0 then
                return string.format("%d", cueNum)
            else
                return tostring(cueNum)
            end
        end
        return tostring(curCue.No)
    end

    return "on"
end

local function storeLook(slot)
    local upperSlot = string.upper(slot)
    local varName = VAR_PREFIX .. upperSlot
    local stateEntries = {}
    local masterEntries = {}

    -- 1. Capture Off or Active Cue states
    local stateSeqs = resolveSequences(STATE_SEQS, "Store " .. upperSlot)
    for _, seq in ipairs(stateSeqs) do
        local cueState = getSequenceCueState(seq)
        table.insert(stateEntries, tostring(seq.No) .. ":" .. cueState)
    end

    -- 2. Capture Master fader levels (0.0 to 100.0)
    local masterSeqs = resolveSequences(MASTER_SEQS, "Store " .. upperSlot)
    for _, seq in ipairs(masterSeqs) do
        local level = seq:GetFader({ token = "FaderMaster" }) or 0
        table.insert(masterEntries, string.format("%d:%.2f", seq.No, level))
    end

    -- Serialize as "STATES|MASTERS"
    local serialized = table.concat(stateEntries, ",") .. "|" .. table.concat(masterEntries, ",")
    SetVar(GlobalVars(), varName, serialized)

    Printf("LookManager: Stored Look " .. upperSlot .. " (" .. #stateEntries .. " sequences, " .. #masterEntries .. " masters).")
end

local function recallLook(slot)
    local upperSlot = string.upper(slot)
    local varName = VAR_PREFIX .. upperSlot
    local serialized = GetVar(GlobalVars(), varName)

    if not serialized or serialized == "" then
        ErrPrintf("LookManager: Look " .. upperSlot .. " is empty — nothing stored yet.")
        return
    end

    local statePart, masterPart = string.match(serialized, "^(.-)|(.*)$")
    if not statePart then
        ErrPrintf("LookManager: Corrupted data in Look " .. upperSlot .. ".")
        return
    end

    -- 1. Restore active Cues using Go+ (skips "off" sequences so fades aren't interrupted)
    local toGoPlus = {}

    for seqNoStr, cueState in string.gmatch(statePart, "(%d+):([^,]+)") do
        if cueState == "off" or cueState == "0" then
            -- Intentionally do nothing: let Off-When-Overridden handle outgoing fades
        elseif cueState == "on" then
            table.insert(toGoPlus, seqNoStr)
        else
            Cmd("Go+ Sequence " .. seqNoStr .. " Cue " .. cueState)
        end
    end

    if #toGoPlus > 0 then
        Cmd("Go+ Sequence " .. table.concat(toGoPlus, " + "))
    end

    -- 2. Restore Master fader levels
    local seqPool = DataPool().Sequences
    for seqNoStr, levelStr in string.gmatch(masterPart, "(%d+):([%d%.]+)") do
        local seqNo = tonumber(seqNoStr)
        local level = tonumber(levelStr)
        local seq = seqPool[seqNo]
        if seq and level then
            if MASTER_FADE_TIME > 0 then
                Cmd(string.format("FaderMaster Sequence %d At %.2f Fade %.2f", seqNo, level, MASTER_FADE_TIME))
            else
                seq:SetFader({ value = level, token = "FaderMaster" })
            end
        end
    end

    Printf("LookManager: Recalled Look " .. upperSlot .. ".")
end

local function main(displayHandle, argument)
    local raw = argument and string.lower(string.match(argument, "^%s*(.-)%s*$")) or ""
    if raw == "" then
        Printf("LookManager: Initialized and ready.")
        return
    end

    local action, slot = string.match(raw, "^(%a+)%s+(%w+)$")
    if not action or not slot then
        ErrPrintf("LookManager: Invalid syntax '" .. tostring(argument) .. "'. Use 'store a' or 'recall a'.")
        return
    end

    if action == "store" or action == "save" then
        storeLook(slot)
    elseif action == "recall" or action == "load" or action == "on" then
        recallLook(slot)
    else
        ErrPrintf("LookManager: Unknown action '" .. tostring(action) .. "'. Use 'store' or 'recall'.")
    end
end

-- Register global entry point on load/run
_G.Look_Manager = function(arg) main(nil, arg) end
_G.LookManager  = _G.Look_Manager

return main
