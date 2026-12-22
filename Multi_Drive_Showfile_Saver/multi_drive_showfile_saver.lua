-- Multi Drive Showfile Saver for grandMA3
-- Saves the current showfile to the internal drive and to every USB drive chosen in Config.
--
-- Usage:
--   Plugin <ID>            -> Saves straight away. A popup only appears if a drive could not be saved to
--   Plugin <ID> "Config"   -> Opens the popup for choosing the extra drives

local PLUGIN_NAME = "Multi Drive Showfile Saver"

-- GlobalVars keys. Each chosen drive is stored as MDSS_Drive<n>_Name and MDSS_Drive<n>_Path.
local VAR_COUNT  = "MDSS_DriveCount"
local VAR_PREFIX = "MDSS_Drive"

-- How long to wait for MA3 to finish saving to the internal drive
local SAVE_TIMEOUT = 30 -- seconds

-- How much is written to a USB drive at a time
local COPY_CHUNK = 1024 * 1024 -- bytes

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
-- "index" is the number used by the Drive keyword.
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
--
-- MA3 only saves to the internal drive. The finished file is then copied to the other drives, because
-- "Select Drive <n>" followed by SaveShow is not reliable: MA3 can answer OK without writing to that drive.
--------------------------------------------------------------------------------

-- Returns the folders where MA3 keeps the showfiles and their backups on an external drive
local function showFolders(drive)
    local sep = GetPathSeparator()
    local root = drive.path:gsub("[/\\]+$", "")
    if root:lower():match("[^/\\]*$") ~= "grandma3" then
        root = root .. sep .. "grandMA3"
    end
    local shared = root .. sep .. "shared" .. sep
    return shared .. "shows", shared .. "backups"
end

-- Returns "size/time" of a file, or nil if it is not there
local function fileStamp(folder, fileName)
    for _, file in ipairs(DirList(folder, "*.show") or {}) do
        if tostring(file.name):lower() == fileName:lower() then
            return tostring(file.size) .. "/" .. tostring(file.time)
        end
    end
    return nil
end

local function readFile(path)
    local file, err = io.open(path, "rb")
    if not file then return nil, err end
    local data = file:read("a")
    file:close()
    return data, "could not read " .. path
end

-- Runs a command. Returns true if MA3 accepted it, plus its answer for error messages.
local function runCommand(command)
    local answer = Cmd(command)
    return tostring(answer):lower() == "ok", tostring(answer)
end

-- Saves to the internal drive and returns the content of the new showfile, or nil plus the reason
local function saveInternal(internal, folder, fileName)
    local before = fileStamp(folder, fileName)

    -- The Backup menu may have left another drive selected
    local selected, selectAnswer = runCommand("Select Drive " .. internal.index)
    if not selected then
        return nil, "could not select the drive (" .. selectAnswer .. ")"
    end

    -- Without a name the show keeps its current name, which overwrites without a confirmation popup
    local saved, saveAnswer = runCommand("SaveShow")
    if not saved then
        return nil, "SaveShow failed (" .. saveAnswer .. ")"
    end

    -- Wait until the file is new and has stopped changing, so that no half-written file gets copied
    local previous = nil
    local deadline = os.time() + SAVE_TIMEOUT
    repeat
        coroutine.yield(0.3)
        local stamp = fileStamp(folder, fileName)
        if stamp and stamp ~= before and stamp == previous then
            local data, err = readFile(folder .. GetPathSeparator() .. fileName)
            if not data then
                return nil, err
            end
            if tonumber(stamp:match("^%d+")) == #data and stamp == fileStamp(folder, fileName) then
                return data
            end
        end
        previous = stamp
    until os.time() > deadline

    return nil, string.format("no new '%s' appeared in %s", fileName, folder)
end

-- Writes the showfile to an external drive. Returns true, or false plus the reason.
-- The new file is written next to the old one and checked before it takes its place, so pulling the drive
-- halfway never destroys the previous save. The old one moves to the backups folder, as MA3 does itself.
local function copyTo(drive, fileName, data)
    local folder, backupFolder = showFolders(drive)
    local target = folder .. GetPathSeparator() .. fileName
    local part = target .. ".part"

    local file, err = io.open(part, "wb")
    if not file then
        CreateDirectoryRecursive(folder) -- a new drive may not have the MA3 folders yet
        file, err = io.open(part, "wb")
    end
    if not file then
        return false, err
    end

    local written = true
    for first = 1, #data, COPY_CHUNK do
        written, err = file:write(data:sub(first, first + COPY_CHUNK - 1))
        if not written then break end
        coroutine.yield() -- keeps MA3 responsive while copying a big show
    end
    local closed, closeErr = file:close()
    if not written or not closed then
        os.remove(part)
        return false, err or closeErr
    end

    if readFile(part) ~= data then
        os.remove(part)
        return false, "the copy is not identical to the internal file"
    end

    local backup = nil
    if fileStamp(folder, fileName) then
        -- Same naming as MA3, e.g. "My Show.backup_2026.12.22_15.12.56UTC.show"
        CreateDirectoryRecursive(backupFolder)
        backup = backupFolder .. GetPathSeparator()
            .. fileName:gsub("%.show$", "") .. os.date("!.backup_%Y.%m.%d_%H.%M.%SUTC.show")
        local backedUp, backupErr = os.rename(target, backup)
        if not backedUp then
            os.remove(part)
            return false, "could not back up the previous version: " .. tostring(backupErr)
        end
    end

    local moved, moveErr = os.rename(part, target)
    if not moved then
        if backup then os.rename(backup, target) end
        os.remove(part)
        return false, moveErr
    end
    return true
end

-- Saves to all drives. Returns a list of what went wrong, which is empty if every drive was saved to.
local function saveAll()
    local problems = {}
    local function problem(fmt, ...)
        local text = string.format(fmt, ...)
        fail("%s", text)
        table.insert(problems, text)
    end

    local showName = tostring(Root().MANetSocket.Showfile or ""):gsub("%.show$", "")
    if showName == "" then
        problem("The show has no name yet. Save it once from the Backup menu first.")
        return problems
    end
    local fileName = showName .. ".show"

    local internal = readDrives()
    if not internal then
        problem("Internal drive not found, nothing was saved.")
        return problems
    end

    local selection = loadSelection()
    local total, good = #selection + 1, 1

    info("Saving '%s' to %d drive(s)...", showName, total)
    if #selection == 0 then
        info("No extra drives chosen. Run this plugin with the argument \"Config\" to choose them.")
    end

    local data, reason = saveInternal(internal, GetPath(Enums.PathType.Showfiles), fileName)
    if not data then
        problem("%s: %s. Nothing was copied to the other drives.", internal.name, reason)
        return problems
    end
    info("%s: saved.", internal.name)

    for i, wanted in ipairs(selection) do
        -- Look the drives up again each time, in case one is unplugged meanwhile
        local _, connected = readDrives()
        local drive = matchDrives(selection, connected)[i]
        if not drive then
            problem("%s: not connected, skipped.", wanted.name)
        else
            local copied, copyReason = copyTo(drive, fileName, data)
            if copied then
                info("%s: saved.", drive.name)
                good = good + 1
            else
                problem("%s: not saved (%s).", drive.name, tostring(copyReason))
            end
        end
    end

    SyncFS() -- flush to disk, so the USB drives can be unplugged

    if good == total then
        info("Done, saved to all %d drive(s).", total)
    else
        fail("Only %d of %d drive(s) saved. See the messages above.", good, total)
    end
    return problems
end

-- Saves without any popup, unless something went wrong
local function save()
    local ok, result = pcall(saveAll)
    if not ok then
        fail("Stopped by an error: %s", tostring(result))
        result = { "Stopped by an error: " .. tostring(result) }
    end

    if #result > 0 then
        MessageBox({
            title = "Showfile backup incomplete",
            message = table.concat(result, "\n"),
            commands = { { value = 1, name = "OK" } }
        })
    end
end

--------------------------------------------------------------------------------
-- ENTRY POINT
--------------------------------------------------------------------------------

-- MA3 passes the display handle first and the text after "Plugin <ID>" second
local function main(_, argument)
    local command = tostring(argument or ""):lower():match("^%s*(.-)%s*$")

    if command == "" then
        save()
    elseif command == "config" then
        config()
    else
        fail("Unknown argument '%s'. Use no argument to save, or \"Config\" to choose drives.", tostring(argument))
    end
end

return main
