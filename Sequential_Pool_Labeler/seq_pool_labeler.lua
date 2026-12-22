-- Sequential Pool Labeler for grandMA3
-- Replaces {X} or standalone X in the label template with incrementing numbers
-- Includes clickable Pool Type selector buttons (Presets listed first) and syncs Custom field with selected pool

local function SequentialLabeler(overrideSel, overrideCustom, overrideFirst, overrideLast, overrideTemplate, overrideStart)
    -- Numbered prefixes + sequential integer values keep Presets first in the dropdown across grandMA3 versions
    local poolOptions = {
        ["01. Preset 1 (Dimmer)"]  = 1,
        ["02. Preset 2 (Pos)"]     = 2,
        ["03. Preset 3 (Gobo)"]    = 3,
        ["04. Preset 4 (Color)"]   = 4,
        ["05. Preset 5 (Beam)"]    = 5,
        ["06. Group"]              = 6,
        ["07. Sequence"]           = 7,
        ["08. Macro"]              = 8,
        ["09. Appearance"]         = 9,
        ["10. Custom (Use Below)"] = 99
    }

    -- Map selector values back to valid grandMA3 command-line keywords
    local poolKeywords = {
        [1]  = "Preset 1",
        [2]  = "Preset 2",
        [3]  = "Preset 3",
        [4]  = "Preset 4",
        [5]  = "Preset 5",
        [6]  = "Group",
        [7]  = "Sequence",
        [8]  = "Macro",
        [9]  = "Appearance",
        [99] = "CUSTOM"
    }

    local defaultPoolVal = 6 -- Defaults to "06. Group" on first run / reset

    -- Numbered prefixes keep MessageBox inputs in the desired order
    local kFirstId    = "1. First Pool ID"
    local kLastId     = "2. Last Pool ID"
    local kTemplate   = "3. Label Template"
    local kLabelStart = "4. Label Start Number (X)"
    local kCustomPool = "5. Custom Pool (synced or custom override)"
    local kSelector   = "Pool Type"

    -- Unique GlobalVar keys
    local vPoolSel    = "SPL_PoolSelV2"
    local vCustomPool = "SPL_CustomPool"
    local vFirstId    = "SPL_FirstId"
    local vLastId     = "SPL_LastId"
    local vTemplate   = "SPL_Template"
    local vLabelStart = "SPL_LabelStart"

    local gVars = GlobalVars()

    local function loadSetting(varName, defaultVal)
        if gVars then
            local val = GetVar(gVars, varName)
            if val ~= nil and tostring(val) ~= "" then
                return tostring(val)
            end
        end
        return defaultVal
    end

    local function saveSetting(varName, val)
        if gVars then
            SetVar(gVars, varName, tostring(val))
        end
    end

    -- Load saved settings (or use temporary overrides if re-opening from "Copy Pool to Custom")
    local initPoolSel = overrideSel or tonumber(loadSetting(vPoolSel, tostring(defaultPoolVal))) or defaultPoolVal
    if not poolKeywords[initPoolSel] then
        initPoolSel = defaultPoolVal
    end

    -- Default the Custom field to match the active dropdown pool keyword unless Custom (99) is already active
    local activeKeyword = poolKeywords[initPoolSel]
    local defaultCustom = (activeKeyword ~= "CUSTOM") and activeKeyword or "Group"

    local initCustomPool = overrideCustom   or ((activeKeyword ~= "CUSTOM") and activeKeyword or loadSetting(vCustomPool, defaultCustom))
    local initFirstId    = overrideFirst    or loadSetting(vFirstId,    "1")
    local initLastId     = overrideLast     or loadSetting(vLastId,     "15")
    local initTemplate   = overrideTemplate or loadSetting(vTemplate,   "Group X Example")
    local initLabelStart = overrideStart    or loadSetting(vLabelStart, "1")

    -- Build interactive MessageBox with clickable Pool Type selector
    local result = MessageBox({
        title = "Sequential Pool Labeler",
        message = "Select a Pool Type and configure the ID range and naming template.\nClick 'Copy Pool to Custom' to populate Field 5 from the dropdown for immediate editing.",
        commands = {
            { value = 1, name = "Label Objects" },
            { value = 3, name = "Copy Pool to Custom" },
            { value = 2, name = "Reset Defaults" },
            { value = 0, name = "Cancel" }
        },
        selectors = {
            {
                name = kSelector,
                selectedValue = initPoolSel,
                values = poolOptions,
                type = 0
            }
        },
        inputs = {
            { name = kFirstId,    value = initFirstId,    whiteFilter = "0123456789." },
            { name = kLastId,     value = initLastId,     whiteFilter = "0123456789." },
            { name = kTemplate,   value = initTemplate,   blackFilter = "" },
            { name = kLabelStart, value = initLabelStart, whiteFilter = "0123456789" },
            { name = kCustomPool, value = initCustomPool, blackFilter = "" }
        }
    })

    -- Exit cleanly if user pressed Cancel or closed the dialog
    if not result or result.result == 0 then
        Printf("Sequential Pool Labeler: Cancelled.")
        return
    end

    -- Quick reset back to factory defaults
    if result.result == 2 then
        if gVars then
            DelVar(gVars, vPoolSel)
            DelVar(gVars, vCustomPool)
            DelVar(gVars, vFirstId)
            DelVar(gVars, vLastId)
            DelVar(gVars, vTemplate)
            DelVar(gVars, vLabelStart)
        end
        Printf("Sequential Pool Labeler: Defaults restored.")
        return SequentialLabeler()
    end

    local inputs = result.inputs or {}
    local selectors = result.selectors or {}

    local selectedVal   = tonumber(selectors[kSelector]) or initPoolSel
    local customPoolRaw = tostring(inputs[kCustomPool] or "")
    local firstRaw      = tostring(inputs[kFirstId] or "")
    local lastRaw       = tostring(inputs[kLastId] or "")
    local template      = tostring(inputs[kTemplate] or "")
    local labelStartRaw = tostring(inputs[kLabelStart] or "")

    -- Interactive refresh: populate Custom Pool field with selected dropdown keyword and switch dropdown to Custom
    if result.result == 3 then
        local chosenKeyword = poolKeywords[selectedVal]
        local populatedCustom = (chosenKeyword and chosenKeyword ~= "CUSTOM") and chosenKeyword or customPoolRaw
        return SequentialLabeler(99, populatedCustom, firstRaw, lastRaw, template, labelStartRaw)
    end

    local chosenKeyword = poolKeywords[selectedVal]
    local poolType
    if chosenKeyword == "CUSTOM" then
        poolType = customPoolRaw
    else
        poolType = chosenKeyword
        -- Keep Custom Pool field synced with the selected dropdown keyword for the next run
        customPoolRaw = chosenKeyword
    end

    local labelStart = tonumber(labelStartRaw)

    if not poolType or poolType == "" or not labelStart or template == "" then
        ErrPrintf("Sequential Pool Labeler: Invalid input values.")
        return
    end

    -- Check if the chosen pool is already a specific Preset pool (e.g., "Preset 4")
    local presetPoolNum = poolType:match("^[Pp]reset%s+(%d+)$")

    -- Parse First and Last IDs
    local firstPrefix, firstSub = firstRaw:match("^(%d+)%.(%d+)$")
    local lastPrefix, lastSub = lastRaw:match("^(%d+)%.(%d+)$")

    local startIdx, endIdx, prefix, cmdPoolKeyword
    if presetPoolNum then
        -- When "Preset 4" is active, allow entering just "1" and "15" (or "4.1" and "4.15")
        cmdPoolKeyword = "Preset"
        prefix = presetPoolNum .. "."
        startIdx = tonumber(firstSub or firstRaw)
        endIdx = tonumber(lastSub or lastRaw)
    elseif firstPrefix and firstSub then
        cmdPoolKeyword = poolType
        if not lastPrefix then
            lastPrefix = firstPrefix
            lastSub = lastRaw:match("^(%d+)$")
        end
        if firstPrefix ~= lastPrefix or not lastSub then
            ErrPrintf("Sequential Pool Labeler: Mismatched preset pool prefixes between First (%s) and Last (%s) Pool ID.", firstRaw, lastRaw)
            return
        end
        prefix = firstPrefix .. "."
        startIdx = tonumber(firstSub)
        endIdx = tonumber(lastSub)
    else
        cmdPoolKeyword = poolType
        prefix = ""
        startIdx = tonumber(firstRaw)
        endIdx = tonumber(lastRaw)
    end

    -- Validate parsed range
    if not startIdx or not endIdx or math.floor(startIdx) ~= startIdx or math.floor(endIdx) ~= endIdx then
        ErrPrintf("Sequential Pool Labeler: First and Last Pool IDs must be valid whole numbers.")
        return
    end

    if endIdx < startIdx then
        ErrPrintf("Sequential Pool Labeler: Last Pool ID (%s) must be greater than or equal to First Pool ID (%s).", lastRaw, firstRaw)
        return
    end

    -- Save validated inputs to showfile GlobalVars for the next run
    saveSetting(vPoolSel,    selectedVal)
    saveSetting(vCustomPool, customPoolRaw)
    saveSetting(vFirstId,    firstRaw)
    saveSetting(vLastId,     lastRaw)
    saveSetting(vTemplate,   template)
    saveSetting(vLabelStart, labelStartRaw)

    local count = (endIdx - startIdx) + 1
    Printf("Sequential Pool Labeler: Labeling %d %s object(s) from %s%d to %s%d...", count, cmdPoolKeyword, prefix, startIdx, prefix, endIdx)

    for i = 0, count - 1 do
        local currentNum = tostring(labelStart + i)
        local finalName = template

        -- 1. If user explicitly used {X}, replace all occurrences of {X}
        if finalName:find("{X}") then
            finalName = finalName:gsub("{X}", currentNum)
        else
            -- 2. Otherwise replace standalone capital 'X' (keeps words like "FX" or "Matrix" intact)
            local replacedCount
            finalName, replacedCount = finalName:gsub("%f[%a]X%f[%A]", currentNum)
            -- Fallback: if no standalone X was found, append the number at the end
            if replacedCount == 0 then
                finalName = finalName .. " " .. currentNum
            end
        end

        -- Escape any double quotes inside the label name
        local safeName = finalName:gsub('"', '\\"')
        local targetId = prefix .. tostring(startIdx + i)

        -- Execute the grandMA3 command
        local cmdString = string.format('Label %s %s "%s"', cmdPoolKeyword, targetId, safeName)
        Cmd(cmdString)
    end

    Printf("Sequential Pool Labeler: Done!")
end

return SequentialLabeler
