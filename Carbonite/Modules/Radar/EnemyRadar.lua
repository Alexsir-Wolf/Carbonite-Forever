-- Carbonite | Modules / Radar / EnemyRadar
-- Enemy player radar (#352): keeps the enemy players the game shows around
-- the player, with level, class and PvP flag, and warns on screen and with
-- a sound when a new one shows up. It brings back the radar of the old
-- Carbonite.Punks module, deleted upstream in favour of the Spy addon.
--
-- WoW Forever runs on the Midnight engine and refuses the combat log to
-- addons (see Carbonite.Info/NxInfo.lua), so the radar only sees players
-- the game hands out as units: nameplates, target, focus, mouseover, the
-- soft enemy target and the targets of the group. Its reach is the enemy
-- nameplate range, and the PvP flag is known for everyone on the list.
--
-- Settings live in Nx.db.profile.Radar (Defaults.lua, options page in
-- OptionsEngine.lua); the window is RadarWindow.lua.

local Carbonite = _G.Carbonite
local L = LibStub("AceLocale-3.0"):GetLocale("Carbonite")

local Radar = {}
Carbonite.Modules.Radar = Radar

Radar.TICK = 1              -- seconds between scans of the units in sight
Radar.GROUP_DELAY = .3      -- enemies arriving this close share one alert
Radar.SOUND_GAP = 3         -- least seconds between two alert sounds
Radar.NOW = 2               -- seen this recently counts as in sight
Radar.MAX_NAMES = 4         -- names written in a grouped alert
Radar.ALERT_TIME = 5        -- seconds the alert stays on screen

Radar.DEFAULTS = {
    Enable = true,
    ScreenAlert = true,
    SoundAlert = true,
    ShowNoPvP = true,
    AlertNoPvP = true,
    InBG = false,
    AutoOpen = true,
    ForgetSecs = 60,
    ShowPlates = true,
}

-- Nameplates are the radar's eyes (#383): out of combat the game only shows
-- the enemies' plates with "always show nameplates" on, so the radar saw an
-- enemy only once targeted. While it runs with ShowPlates on, it sets these
-- game variables, keeping the player's values in Radar.PlateCVars to put
-- them back. `raise` ones only go up; the game keeps what it accepts.
--
-- An enemy with PvP off cannot be attacked, so the game gives it the
-- friendly player plate, off by default (#392): the radar saw it only once
-- clicked. `noPvP` ones are set only with ShowNoPvP on too. A `follows` one
-- changes only while the radar keeps the original of the one it names: the
-- friendly plates the radar turns on show the name only, and a player who
-- already uses them keeps their own style.
Radar.PLATE_RANGE = 60
Radar.PLATE_CVARS = {
    { name = "nameplateShowEnemies", value = "1" },
    { name = "nameplateShowAll", value = "1" },
    { name = "nameplateMaxDistance", value = Radar.PLATE_RANGE, raise = true },
    { name = "nameplatePlayerMaxDistance", value = Radar.PLATE_RANGE, raise = true },
    { name = "nameplateShowFriendlyPlayers", value = "1", noPvP = true },
    { name = "nameplateShowOnlyNameForFriendlyPlayerUnits", value = "1", noPvP = true,
      follows = "nameplateShowFriendlyPlayers" },
}

Radar.Active = {}           -- "Name-Realm" -> entry
Radar.Plates = {}           -- nameplate unit token -> true
Radar.Pending = {}          -- entries waiting for the grouped alert

-- Units read on every scan, besides the nameplates and the group targets.
local UNITS = { "target", "focus", "mouseover", "softenemy" }

local EVENTS = {
    "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED",
    "UPDATE_MOUSEOVER_UNIT", "PLAYER_FOCUS_CHANGED", "PLAYER_SOFT_ENEMY_CHANGED",
    "PLAYER_ENTERING_WORLD",
}

-------------------------------------------------------------------------------
-- Settings and safe reads
-------------------------------------------------------------------------------

function Radar:Settings()
    local Nx = _G.Nx
    local profile = Nx and Nx.db and Nx.db.profile
    local s = profile and profile.Radar
    return type(s) == "table" and s or self.DEFAULTS
end

local function setting(key)
    local value = Radar:Settings()[key]
    if value == nil then value = Radar.DEFAULTS[key] end
    return value
end
Radar.Setting = function(_, key) return setting(key) end

-- Midnight can hand out secret values; those are of no use here.
local function plain(value)
    local secret = _G.issecretvalue
    if secret and secret(value) then return nil end
    local access = _G.canaccessvalue
    if access and not access(value) then return nil end
    return value
end

-- Calls a game API and returns its first two values, or nil when it is
-- missing, fails or answers with a secret.
local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if not ok then return nil end
    return plain(a), plain(b)
end

local function now()
    local fn = _G.GetTime
    return type(fn) == "function" and fn() or 0
end

-------------------------------------------------------------------------------
-- Who is an enemy
-------------------------------------------------------------------------------

--- True when `unit` is an enemy player: the other faction, flagged or not,
--- or the own faction in free-for-all PvP when it can be attacked. NPCs,
--- the player and the own faction (a duel included) are not.
function Radar:IsEnemy(unit)
    if not call(_G.UnitExists, unit) or not call(_G.UnitIsPlayer, unit) then return false end
    if call(_G.UnitIsUnit, unit, "player") then return false end
    local mine = call(_G.UnitFactionGroup, "player")
    local theirs = call(_G.UnitFactionGroup, unit)
    if type(mine) == "string" and type(theirs) == "string" and theirs ~= "Neutral" then
        if theirs ~= mine then return true end
        return (call(_G.UnitIsPVPFreeForAll, unit) and call(_G.UnitCanAttack, "player", unit)) and true or false
    end
    return call(_G.UnitIsEnemy, "player", unit) and true or false
end

--- The record of the enemy player at `unit`, or nil when it is none.
--- Key is the name with the realm; Name has no realm; Level is nil when
--- the game hides it (skull). Race and Guild feed the window's tooltip.
function Radar:Read(unit)
    if not self:IsEnemy(unit) then return nil end
    local name, realm = call(_G.UnitName, unit)
    if type(name) ~= "string" or name == "" or name == _G.UNKNOWNOBJECT then return nil end
    local key = (type(realm) == "string" and realm ~= "") and (name .. "-" .. realm) or name
    local level = call(_G.UnitLevel, unit)
    local className, classFile = call(_G.UnitClass, unit)
    local race = call(_G.UnitRace, unit)
    local guild = call(_G.GetGuildInfo, unit)
    local pvp = call(_G.UnitIsPVP, unit) or call(_G.UnitIsPVPFreeForAll, unit)
    local function text(v) return (type(v) == "string" and v ~= "") and v or nil end
    return {
        Key = key,
        Name = name,
        Level = (type(level) == "number" and level > 0) and level or nil,
        Class = text(className),
        ClassFile = text(classFile),
        Race = text(race),
        Guild = text(guild),
        PvP = pvp and true or false,
    }
end

-------------------------------------------------------------------------------
-- Where the radar stays quiet
-------------------------------------------------------------------------------

--- In battlegrounds and arenas everyone is an enemy: the radar rests there
--- unless the InBG option is on.
function Radar:Paused()
    local inside, kind = call(_G.IsInInstance)
    if not inside then return false end
    return (kind == "pvp" or kind == "arena") and not setting("InBG")
end

function Radar:InSanctuary()
    local pvp = _G.C_PvP
    local fn = (pvp and pvp.GetZonePVPInfo) or _G.GetZonePVPInfo
    return call(fn) == "sanctuary"
end

function Radar:ShouldAlert(entry)
    if not (setting("ScreenAlert") or setting("SoundAlert")) then return false end
    if not entry.PvP and not setting("AlertNoPvP") then return false end
    return not self:InSanctuary()
end

-------------------------------------------------------------------------------
-- The list
-------------------------------------------------------------------------------

--- Takes the enemy at `unit` into the list, or refreshes it. Returns the
--- entry and whether it is new. A new enemy, or one that turned its PvP on
--- after a quiet sighting, is queued for the alert.
function Radar:Seen(unit)
    if not self.Running or type(unit) ~= "string" or self:Paused() then return nil end
    local ok, info = pcall(self.Read, self, unit)
    if not ok or not info then return nil end
    if not info.PvP and not setting("ShowNoPvP") then
        -- Hidden without PvP: one that just turned it off leaves the list.
        if self.Active[info.Key] then
            self.Active[info.Key] = nil
            self.Changed = true
        end
        return nil
    end

    local t = now()
    local entry = self.Active[info.Key]
    local new = entry == nil
    if new then
        entry = { First = t }
        self.Active[info.Key] = entry
    end
    entry.Key, entry.Name, entry.PvP, entry.Seen = info.Key, info.Name, info.PvP, t
    entry.Level = info.Level or entry.Level
    entry.Class = info.Class or entry.Class
    entry.ClassFile = info.ClassFile or entry.ClassFile
    entry.Race = info.Race or entry.Race
    entry.Guild = info.Guild or entry.Guild
    self.Changed = true

    if not entry.Alerted and self:ShouldAlert(entry) then
        self:Queue(entry)
    end
    return entry, new
end

--- Drops the enemies not seen for ForgetSecs. True when one left.
function Radar:Forget(t)
    t = t or now()
    local limit = tonumber(setting("ForgetSecs")) or self.DEFAULTS.ForgetSecs
    local gone = false
    for key, entry in pairs(self.Active) do
        if t - (entry.Seen or 0) > limit then
            self.Active[key] = nil
            gone = true
        end
    end
    if gone then self.Changed = true end
    return gone
end

function Radar:InSight(entry, t)
    return (t or now()) - (entry.Seen or 0) <= self.NOW
end

--- The enemies to show: in sight first, then PvP on, then the most recent.
function Radar:List(t)
    t = t or now()
    local rows, showNoPvP = {}, setting("ShowNoPvP")
    for _, entry in pairs(self.Active) do
        if entry.PvP or showNoPvP then rows[#rows + 1] = entry end
    end
    table.sort(rows, function(a, b)
        local va, vb = self:InSight(a, t), self:InSight(b, t)
        if va ~= vb then return va end
        if a.PvP ~= b.PvP then return a.PvP end
        if a.Seen ~= b.Seen then return a.Seen > b.Seen end
        return a.Key < b.Key
    end)
    return rows
end

function Radar:Clear()
    for key in pairs(self.Active) do self.Active[key] = nil end
    self.Pending = {}
    self.Changed = true
end

-------------------------------------------------------------------------------
-- Alerts
-------------------------------------------------------------------------------

local function classColor(classFile)
    local colors = _G.RAID_CLASS_COLORS
    local c = classFile and colors and colors[classFile]
    if type(c) ~= "table" then return nil end
    if type(c.colorStr) == "string" then return c.colorStr end
    if c.r and c.g and c.b then
        return format("ff%02x%02x%02x", math.floor(c.r * 255), math.floor(c.g * 255), math.floor(c.b * 255))
    end
    return nil
end

--- The name in the colour of its class.
function Radar:ColoredName(entry)
    local color = classColor(entry.ClassFile)
    if color then return "|c" .. color .. entry.Name .. "|r" end
    return entry.Name
end

function Radar:PvPText(entry)
    return entry.PvP and L["PvP on"] or L["PvP off"]
end

--- "Name (60 Warrior, PvP on)".
function Radar:Describe(entry)
    local who = {}
    if entry.Level then who[#who + 1] = tostring(entry.Level) end
    if entry.Class then who[#who + 1] = entry.Class end
    local pvp = self:PvPText(entry)
    if #who > 0 then
        return format("%s (%s, %s)", self:ColoredName(entry), table.concat(who, " "), pvp)
    end
    return format("%s (%s)", self:ColoredName(entry), pvp)
end

--- One line for the enemies that arrived together.
function Radar:AlertText(entries)
    if #entries == 1 then
        return format(L["Enemy nearby: %s"], self:Describe(entries[1]))
    end
    local names, flagged = {}, 0
    for i, entry in ipairs(entries) do
        if entry.PvP then flagged = flagged + 1 end
        if i <= self.MAX_NAMES then names[#names + 1] = self:ColoredName(entry) end
    end
    local list = table.concat(names, ", ")
    if #entries > self.MAX_NAMES then list = list .. ", ..." end
    if flagged > 0 then
        return format(L["%d enemies nearby (%d with PvP on): %s"], #entries, flagged, list)
    end
    return format(L["%d enemies nearby: %s"], #entries, list)
end

function Radar:ShowAlert(text)
    local frame, add = _G.RaidWarningFrame, _G.RaidNotice_AddMessage
    local info = _G.ChatTypeInfo and _G.ChatTypeInfo["RAID_WARNING"]
    if frame and type(add) == "function" and info and pcall(add, frame, text, info, self.ALERT_TIME) then
        return
    end
    local errors = _G.UIErrorsFrame
    if errors and errors.AddMessage then errors:AddMessage(text, 1, .25, .25) end
end

function Radar:PlayAlert()
    local t = now()
    if self.LastSound and t - self.LastSound < self.SOUND_GAP then return end
    local kit = _G.SOUNDKIT and _G.SOUNDKIT.RAID_WARNING
    if kit and type(_G.PlaySound) == "function" then
        self.LastSound = t
        pcall(_G.PlaySound, kit, "Master")
    end
end

function Radar:Queue(entry)
    entry.Alerted = true
    local pending = self.Pending
    pending[#pending + 1] = entry
    if #pending > 1 then return end
    local timer = _G.C_Timer
    if timer and timer.After then
        timer.After(self.GROUP_DELAY, function() Radar:Flush() end)
    else
        self:Flush()
    end
end

--- Shows and sounds the queued alert, and opens the window if asked to.
function Radar:Flush()
    local pending = self.Pending
    self.Pending = {}
    if #pending == 0 or not self.Running then return end
    if setting("ScreenAlert") then self:ShowAlert(self:AlertText(pending)) end
    if setting("SoundAlert") then self:PlayAlert() end
    local window = self.Window
    if window and setting("AutoOpen") then window:AutoOpen() end
end

-------------------------------------------------------------------------------
-- Scan and events
-------------------------------------------------------------------------------

--- The nameplates already on screen (turning on, loading screens).
function Radar:ScanPlates()
    for key in pairs(self.Plates) do self.Plates[key] = nil end
    for i = 1, 40 do
        local unit = "nameplate" .. i
        if call(_G.UnitExists, unit) then
            self.Plates[unit] = true
            self:Seen(unit)
        end
    end
end

function Radar:Scan()
    for unit in pairs(self.Plates) do self:Seen(unit) end
    for _, unit in ipairs(UNITS) do self:Seen(unit) end
    if call(_G.IsInRaid) then
        local count = tonumber((call(_G.GetNumGroupMembers))) or 0
        for i = 1, count do self:Seen("raid" .. i .. "target") end
    elseif call(_G.IsInGroup) then
        for i = 1, 4 do self:Seen("party" .. i .. "target") end
    end
end

--- Every TICK seconds: reread the units in sight, forget the old ones and
--- refresh the window.
function Radar:Tick()
    if not self.Running then return end
    local t = now()
    if self:Paused() then
        if next(self.Active) then self:Clear() end
    else
        self:Scan()
        self:Forget(t)
    end
    local window = self.Window
    if window then window:Refresh() end
    self.Changed = false
end

function Radar:OnEvent(event, unit)
    unit = plain(unit)
    if event == "NAME_PLATE_UNIT_ADDED" then
        if type(unit) == "string" then
            self.Plates[unit] = true
            self:Seen(unit)
        end
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        if type(unit) == "string" then self.Plates[unit] = nil end
    elseif event == "PLAYER_TARGET_CHANGED" then
        self:Seen("target")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        self:Seen("mouseover")
    elseif event == "PLAYER_FOCUS_CHANGED" then
        self:Seen("focus")
    elseif event == "PLAYER_SOFT_ENEMY_CHANGED" then
        self:Seen("softenemy")
    elseif event == "PLAYER_ENTERING_WORLD" then
        self:ScanPlates()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if self.PlatesWaiting then
            self.PlatesWaiting = false
            if self.Frame then pcall(self.Frame.UnregisterEvent, self.Frame, "PLAYER_REGEN_ENABLED") end
            self:ApplyPlates()
        end
    end
end

-------------------------------------------------------------------------------
-- Nameplates (#383)
-------------------------------------------------------------------------------

--- A game variable as text, or nil when the client has none by that name.
local function cvarGet(name)
    local api = _G.C_CVar
    local value = call((api and api.GetCVar) or _G.GetCVar, name)
    if value == nil then return nil end
    return tostring(value)
end

local function cvarSet(name, value)
    local api = _G.C_CVar
    local fn = (api and api.SetCVar) or _G.SetCVar
    if type(fn) ~= "function" then return false end
    return (pcall(fn, name, tostring(value)))
end

local function inCombat()
    return call(_G.InCombatLockdown) and true or false
end

--- The frame the radar listens with, made once.
function Radar:EventFrame()
    local frame = self.Frame
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", function(_, event, ...) Radar:OnEvent(event, ...) end)
        self.Frame = frame
    end
    return frame
end

--- True when the game shows the enemies' nameplates only in combat, or not
--- at all: then the radar sees an enemy only as target or under the mouse.
function Radar:PlatesLimited()
    local enemies, all = cvarGet("nameplateShowEnemies"), cvarGet("nameplateShowAll")
    if enemies == nil and all == nil then
        local api = _G.C_CVar
        local on = call((api and api.GetCVarBool) or _G.GetCVarBool, "nameplateShowEnemies")
        return on == false
    end
    return (enemies ~= nil and enemies ~= "1") or (all ~= nil and all ~= "1")
end

--- True when the enemies' nameplates are off altogether.
function Radar:PlatesOff()
    local enemies = cvarGet("nameplateShowEnemies")
    if enemies ~= nil then return enemies ~= "1" end
    local api = _G.C_CVar
    return call((api and api.GetCVarBool) or _G.GetCVarBool, "nameplateShowEnemies") == false
end

--- True when the radar wants the game variable `cv` of PLATE_CVARS now.
function Radar:WantsPlate(cv)
    if not (self.Running and setting("ShowPlates")) then return false end
    if cv.noPvP and not setting("ShowNoPvP") then return false end
    return true
end

--- Sets the nameplates the radar wants while it runs with ShowPlates on,
--- and puts the player's value back for each one it no longer wants. In
--- combat it waits for the end of it: the game may refuse nameplate
--- variables then.
function Radar:ApplyPlates()
    local Nx = _G.Nx
    local profile = Nx and Nx.db and Nx.db.profile
    if type(profile) ~= "table" or type(profile.Radar) ~= "table" then return end
    local s = profile.Radar
    local want = self.Running and setting("ShowPlates") and true or false
    if not want and type(s.PlateCVars) ~= "table" then return end
    if inCombat() then
        if not self.PlatesWaiting then
            self.PlatesWaiting = true
            pcall(self:EventFrame().RegisterEvent, self:EventFrame(), "PLAYER_REGEN_ENABLED")
        end
        return
    end

    local saved = type(s.PlateCVars) == "table" and s.PlateCVars or {}
    for _, cv in ipairs(self.PLATE_CVARS) do
        if self:WantsPlate(cv) then
            local current = cvarGet(cv.name)
            local change
            if current == nil or (cv.follows and saved[cv.follows] == nil) then
                change = false
            elseif cv.raise then
                change = (tonumber(current) or 0) < cv.value
            else
                change = current ~= cv.value
            end
            if change then
                -- Only the first value is the player's: later ones are ours.
                if saved[cv.name] == nil then saved[cv.name] = current end
                cvarSet(cv.name, cv.value)
            end
        elseif saved[cv.name] ~= nil then
            cvarSet(cv.name, saved[cv.name])
            saved[cv.name] = nil
        end
    end
    if not want then
        -- Anything else kept goes back too.
        for name, value in pairs(saved) do cvarSet(name, value) end
        saved = {}
    end
    s.PlateCVars = next(saved) and saved or nil
end

-------------------------------------------------------------------------------
-- Turning on and off
-------------------------------------------------------------------------------

--- True when the radar is on: the Enable option.
function Radar:IsEnabled()
    return setting("Enable") and true or false
end

--- Turns the radar on or off, saved in the Enable option: the radar button
--- of the map tool bar and the options page are one switch (#377). Returns
--- whether it runs; without the saved settings yet, nothing changes.
function Radar:SetEnabled(on)
    local Nx = _G.Nx
    local profile = Nx and Nx.db and Nx.db.profile
    if type(profile) ~= "table" then return self.Running == true end
    if type(profile.Radar) ~= "table" then profile.Radar = {} end
    profile.Radar.Enable = on and true or false
    return self:Apply()
end

--- The radar button of the map tool bar (#377): turns the whole radar on
--- and off. Off, nothing sounds, warns or opens; on, the window opens too,
--- as the button did before.
function Radar:ToggleByButton()
    local on = self:SetEnabled(not self:IsEnabled())
    if on and self.Window then self.Window:Open() end
    return on
end

--- The look of a radar button: lit (the tool bar's toggle glow) while the
--- radar is on, and a tooltip with its state and what a click does.
function Radar:StyleButton(but)
    if type(but) ~= "table" then return end
    local on = self:IsEnabled()
    local tip = L["Enemy Radar"] .. "\n" .. (on and L["On: click to turn it off."] or L["Off: click to turn it on."])
    but.Tip = tip
    if type(but.Frm) == "table" then but.Frm.NxTip = tip end
    if but.SetPressed then but:SetPressed(on) end
end

--- Brings the radar button of every map up to date.
function Radar:SyncButtons()
    local Nx = _G.Nx
    local maps = Nx and Nx.Map and Nx.Map.Maps
    if type(maps) ~= "table" then return end
    for _, map in pairs(maps) do
        if type(map) == "table" and map.ButRadar then self:StyleButton(map.ButRadar) end
    end
end

--- Follows the Enable option: on, it listens to the unit events and scans
--- every TICK seconds; off, it lets go of all of it, empties the list and
--- closes the window.
function Radar:Apply()
    local on = setting("Enable") and true or false
    if on and not self.Running then
        local frame = self:EventFrame()
        -- An event this client does not know only costs that event.
        for _, event in ipairs(EVENTS) do pcall(frame.RegisterEvent, frame, event) end
        self.Running = true
        self:ScanPlates()
        local timer = _G.C_Timer
        if timer and timer.NewTicker then
            self.Ticker = timer.NewTicker(self.TICK, function() Radar:Tick() end)
        end
    elseif not on and self.Running then
        self.Running = false
        local frame = self.Frame
        if frame then
            for _, event in ipairs(EVENTS) do pcall(frame.UnregisterEvent, frame, event) end
        end
        if self.Ticker then
            self.Ticker:Cancel()
            self.Ticker = nil
        end
        self:Clear()
        for key in pairs(self.Plates) do self.Plates[key] = nil end
        if self.Window then self.Window:Close() end
    end
    self:ApplyPlates()
    self:SyncButtons()
    return self.Running == true
end

-- Starts when the saved settings exist (they come after PLAYER_LOGIN).
local tries = 0
local function start()
    local Nx = _G.Nx
    if not (Nx and Nx.db and Nx.db.profile) then
        tries = tries + 1
        local timer = _G.C_Timer
        if tries <= 30 and timer and timer.After then timer.After(1, start) end
        return
    end
    Radar:Apply()
end
Radar.Start = start

Carbonite.Core.EventBus:Subscribe("CARBONITE_ENABLE", start)
