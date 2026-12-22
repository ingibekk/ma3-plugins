-- Multi Drive Showfile Saver for grandMA3
-- Saves the current showfile to the internal drive and to every USB drive chosen in Config.
--
-- Usage:
--   Plugin <ID>            -> Saves straight away, without any popup
--   Plugin <ID> "Config"   -> Opens the popup for choosing the extra drives

local PLUGIN_NAME = "Multi Drive Showfile Saver"

-- GlobalVars keys. Each chosen drive is stored as MDSS_Drive<n>_Name and MDSS_Drive<n>_Path.
local VAR_COUNT  = "MDSS_DriveCount"
local VAR_PREFIX = "MDSS_Drive"

-- How long to wait for a saved file to show up on a drive before reporting it as unconfirmed
local CONFIRM_TIMEOUT = 5 -- seconds

local function info(fmt, ...)
    Printf("%s", PLUGIN_NAME .. ": " .. string.format(fmt, ...))
end

local function fail(fmt, ...)
    ErrPrintf("%s", PLUGIN_NAME .. ": " .. string.format(fmt, ...))
end

--------------------------------------------------------------------------------
-- DRIVES
--------------------------------------------------------------------------------

-- Returns the internal drive and a list of all other usable drives.
-- "index" is the number used by the Drive keyword. It can change when drives are plugged in or removed.
local function readDrives()
    local internal = nil
    local extras = {}

    for index, handle in ipairs(Root().Temp.DriveCollect:Children()) do
        local driveType = tostring(handle.DriveType)
        local drive = {
            index = index,
            name  = tostring(handle.Name):gsub("%s+", " "),
            path  = tostring(handle.Path),
            type  = driveType,
        }

        if driveType == "Internal" then
            internal = internal or drive
        elseif driveType ~= "OldVersion" and driveType ~= "Invalid" then
            -- "OldVersion" entries are folders of older MA3 versions, not physical drives
            table.insert(extras, drive)
        end
    end

    return internal, extras
end

-- Finds the connected drive for each saved one. Result: found[i] is the drive for saved[i], or nil.
-- Name and path must both match, but if a drive came back on another path (e.g. another USB port),
-- the name alone is enough as long as only one connected drive has it.
local function matchDrives(saved, connected)
    local found, used = {}, {}

    for i, wanted in ipairs(saved) do
        for _, drive in ipairs(connected) do
            if not used[drive.index] and drive.name == wanted.name and drive.path == wanted.path then
                found[i] = drive
                used[drive.index] = true
                break
            end
        end
    end

    for i, wanted in ipairs(saved) do
        if not found[i] then
            local candidate, count = nil, 0
            for _, drive in ipairs(connected) do
                if drive.name == wanted.name then
                    count = count + 1
                    candidate = drive
                end
            end
            if count == 1 and not used[candidate.index] then
                found[i] = candidate
                used[candidate.index] = true
            end
        end
    end

    return found
end

--------------------------------------------------------------------------------
-- SETTINGS (stored in the showfile)
--------------------------------------------------------------------------------

-- For a missing variable, GetVar returns no value at all instead of nil, and tonumber(GetVar(...)) then
-- stops with an error. Going through a local variable turns that into a normal nil.
local function readVar(vars, name)
    local value = GetVar(vars, name)
    return value
end

local function loadSelection()
    local vars = GlobalVars()
    local selection = {}

    for i = 1, tonumber(readVar(vars, VAR_COUNT)) or 0 do
        local name = readVar(vars, VAR_PREFIX .. i .. "_Name")
        local path = readVar(vars, VAR_PREFIX .. i .. "_Path")
        if name ~= nil and path ~= nil then
            table.insert(selection, { name = tostring(name), path = tostring(path) })
        end
    end

    return selection
end

local function storeSelection(selection)
    local vars = GlobalVars()
    local oldCount = tonumber(readVar(vars, VAR_COUNT)) or 0

    for i, drive in ipairs(selection) do
        SetVar(vars, VAR_PREFIX .. i .. "_Name", drive.name)
        SetVar(vars, VAR_PREFIX .. i .. "_Path", drive.path)
    end
    for i = #selection + 1, oldCount do
        DelVar(vars, VAR_PREFIX .. i .. "_Name")
        DelVar(vars, VAR_PREFIX .. i .. "_Path")
    end
    SetVar(vars, VAR_COUNT, tostring(#selection))
end

--------------------------------------------------------------------------------
-- CONFIG POPUP
--------------------------------------------------------------------------------

local function config()
    local _, connected = readDrives()
    local saved = loadSelection()
    local found = matchDrives(saved, connected)

    -- One checkbox per connected drive, plus one per chosen drive that is unplugged right now,
    -- so that opening Config without all drives connected does not lose any of them
    local entries = {}
    for _, drive in ipairs(connected) do
        local ticked = false
        for i = 1, #saved do
            ticked = ticked or found[i] == drive
        end
        local suffix = drive.type ~= "Removeable" and " [" .. drive.type .. "]" or ""
        table.insert(entries, { drive = drive, ticked = ticked, suffix = suffix })
    end
    for i, drive in ipairs(saved) do
        if not found[i] then
            table.insert(entries, { drive = drive, ticked = true, suffix = " (not connected)" })
        end
    end

    if #entries == 0 then
        MessageBox({
            title = PLUGIN_NAME,
            message = "No extra drives found.\nConnect a USB drive and open Config again.",
            commands = { { value = 0, name = "OK" } }
        })
        return
    end

    -- Numbered labels keep the checkboxes in order and make every label unique
    local states = {}
    for i, entry in ipairs(entries) do
        entry.label = string.format("%02d. %s%s", i, entry.drive.name, entry.suffix)
        table.insert(states, { name = entry.label, state = entry.ticked })
    end

    local result = MessageBox({
        title = PLUGIN_NAME,
        message = "Select the drives to save to.\nThe internal drive is always included.",
        commands = {
            { value = 1, name = "Save Settings" },
            { value = 0, name = "Cancel" }
        },
        states = states
    })

    if not result or not result.success or result.result ~= 1 then
        info("Config cancelled, nothing changed.")
        return
    end

    local selection = {}
    for _, entry in ipairs(entries) do
        if result.states[entry.label] then
            table.insert(selection, { name = entry.drive.name, path = entry.drive.path })
        end
    end
    storeSelection(selection)
    info("Config stored: internal drive + %d extra drive(s).", #selection)
end

--------------------------------------------------------------------------------
-- SAVING
--------------------------------------------------------------------------------

-- Returns the folder where MA3 keeps the showfiles on a drive
local function showFolder(drive)
    if drive.type == "Internal" then
        return GetPath(Enums.PathType.Showfiles)
    end

    -- Built by hand instead of with GetPathOverrideFor, which returns the "first found" path and so gives
    -- no guarantee that it is on this drive. The folder layout is the same on every external drive.
    local sep = GetPathSeparator()
    local root = drive.path:gsub("[/\\]+$", "")
    if root:lower():match("[^/\\]*$") ~= "grandma3" then
        root = root .. sep .. "grandMA3"
    end
    return root .. sep .. "shared" .. sep .. "shows"
end

-- Returns "size/time" of the showfile in a folder, or nil if it is not there (or can't be read)
local function fileStamp(folder, showName)
    local ok, stamp = pcall(function()
        local wanted = (showName .. ".show"):lower()
        for _, file in ipairs(DirList(folder, "*.show")) do
            if tostring(file.name):lower() == wanted then
                return tostring(file.size) .. "/" .. tostring(file.time)
            end
        end
    end)
    return ok and stamp or nil
end

-- Runs a command. Returns true if MA3 accepted it, plus its answer for error messages.
local function runCommand(command)
    local answer = Cmd(command)
    return tostring(answer):lower() == "ok", tostring(answer)
end

-- Saves to one drive. Returns true only if the file on that drive was seen to change.
local function saveTo(drive, showName)
    local folder = showFolder(drive)
    local before = fileStamp(folder, showName)

    -- Never save after a failed Select, because the show would go to the previously selected drive
    local selected, selectAnswer = runCommand("Select Drive " .. drive.index)
    if not selected then
        fail("%s: could not select the drive (%s).", drive.name, selectAnswer)
        return false
    end

    -- Without a name the show keeps its current name, which overwrites without a confirmation popup
    local saved, saveAnswer = runCommand("SaveShow")
    if not saved then
        fail("%s: SaveShow failed (%s).", drive.name, saveAnswer)
        return false
    end

    local after = nil
    local deadline = os.time() + CONFIRM_TIMEOUT
    repeat
        after = fileStamp(folder, showName)
        if after and after ~= before then
            info("%s: saved.", drive.name)
            return true
        end
        coroutine.yield(0.2)
    until os.time() > deadline

    fail("%s: MA3 accepted the save, but '%s.show' %s in %s. Check it before relying on this backup.",
        drive.name, showName, after and "looks unchanged" or "was not found", folder)
    return false
end

local function saveAll()
    local showName = tostring(Root().MANetSocket.Showfile or ""):gsub("%.show$", "")
    if showName == "" then
        fail("The show has no name yet. Save it once from the Backup menu first.")
        return
    end

    local internal = readDrives()
    if not internal then
        fail("Internal drive not found, nothing was saved.")
        return
    end

    local selection = loadSelection()
    local total, good = #selection + 1, 0

    info("Saving '%s' to %d drive(s)...", showName, total)
    if #selection == 0 then
        info("No extra drives chosen. Run this plugin with the argument \"Config\" to choose them.")
    end

    -- The internal drive goes first, so there is always a fresh local copy even if a USB drive fails
    local ok, err = pcall(function()
        if saveTo(internal, showName) then good = good + 1 end

        for i, wanted in ipairs(selection) do
            -- Look the drives up again each time, because the numbers shift if one is unplugged meanwhile
            local _, connected = readDrives()
            local drive = matchDrives(selection, connected)[i]
            if not drive then
                fail("%s: not connected, skipped.", wanted.name)
            elseif saveTo(drive, showName) then
                good = good + 1
            end
        end
    end)

    -- Always leave the internal drive selected, so that later saves and loads behave as usual
    Cmd("Select Drive " .. internal.index)
    SyncFS() -- flush to disk, so the USB drives can be unplugged

    if not ok then
        fail("Stopped by an error: %s", tostring(err))
    end
    if good == total then
        info("Done, saved to all %d drive(s).", total)
    else
        fail("Only %d of %d drive(s) confirmed. See the messages above.", good, total)
    end
end

--------------------------------------------------------------------------------
-- ENTRY POINT
--------------------------------------------------------------------------------

-- MA3 passes the display handle first and the text after "Plugin <ID>" second
local function main(_, argument)
    local command = tostring(argument or ""):lower():match("^%s*(.-)%s*$")

    if command == "" then
        saveAll()
    elseif command == "config" then
        config()
    else
        fail("Unknown argument '%s'. Use no argument to save, or \"Config\" to choose drives.", tostring(argument))
    end
end

return main
