-- Carbonite | Modules / Integrations / DaylightUI
-- Living beside DaylightUI (#394), a UI suite that also wants the game's
-- minimap and draws a quest tracker of its own. Only its published API is
-- used (DaylightUI.API, documented in its API.md), never its internals, code
-- or art; without it, or with another major version, nothing here runs.
--
--   minimap  With the combined minimap (MiniMap.Own) Carbonite holds
--            DaylightUI's "Show the minimap" switch off (me.Override): asked
--            before the login, its panel is built without the map. The hold is
--            never saved as the player's own choice. With the minimap apart,
--            it is DaylightUI's, and so are the addon buttons its drawer
--            gathers (Nx.Map.Dock:OtherCollector).
--   tracker  The player picks who draws the quests, Carbonite's Quest Watch
--            or DaylightUI, in the assistant or the quest options. It is
--            DaylightUI's own setting, saved as the player's click would: a
--            hold does not work there, since DaylightUI reads it while loading.
--
-- DaylightUI loads first (OptionalDeps in the .toc): Override only knows the
-- modules already registered.
--
-- Public API:
--   DaylightUI:Api()               its API when usable, else nil
--   DaylightUI:HoldMinimap()       before login: keep the minimap for Carbonite
--   DaylightUI:CollectsButtons()   its drawer gathers the minimap buttons
--   DaylightUI:TrackerAvailable()  there are two trackers to pick from
--   DaylightUI:Tracker()           "carbonite", "daylightui" or nil (both, none)
--   DaylightUI:SetTracker(choice)  the player's pick
--   DaylightUI:RestoreWatch()      quest module ready: the Quest Watch is back when the
--                                  tracker picked in its place is gone
--   DaylightUI:ShouldAsk()         both are on screen and it was never asked
--   DaylightUI:MarkAsked()
--   DaylightUI:AfterSetup(fn)      its setup guide is open: fn runs when it closes

local Carbonite = _G.Carbonite
local L = LibStub("AceLocale-3.0"):GetLocale("Carbonite")

local DaylightUI = {}
Carbonite.Modules = Carbonite.Modules or {}
Carbonite.Modules.Integrations = Carbonite.Modules.Integrations or {}
Carbonite.Modules.Integrations.DaylightUI = DaylightUI

DaylightUI.OWNER = "Carbonite"
DaylightUI.MAJOR = 1
DaylightUI.MINOR = 26             -- me.SetSetting

local NEEDS = { "For", "GetSetting", "IsModuleEnabled", "GetFrame", "IsSetupShown" }

local function profileSection(name)
    local Nx = _G.Nx
    local profile = Nx and Nx.db and Nx.db.profile
    return profile and profile[name]
end

-------------------------------------------------------------------------------
-- API
-------------------------------------------------------------------------------

function DaylightUI:Api()
    local dui = rawget(_G, "DaylightUI")
    local api = type(dui) == "table" and dui.API or nil
    if type(api) ~= "table" or api.major ~= self.MAJOR then return nil end
    if (tonumber(api.minor) or 0) < self.MINOR then return nil end
    for _, name in ipairs(NEEDS) do
        if type(api[name]) ~= "function" then return nil end
    end
    return api
end

-- The calls tied to Carbonite's name: DaylightUI shows it beside what it holds.
local function mine()
    local api = DaylightUI:Api()
    local ok, me = pcall(function() return api and api.For(DaylightUI.OWNER) end)
    return ok and type(me) == "table" and me or nil
end

-- One of DaylightUI's settings; nil while its module is off.
local function setting(scope, path)
    local api = DaylightUI:Api()
    if not api then return nil end
    local ok, value = pcall(api.GetSetting, scope, path)
    if ok then return value end
end

local function moduleOn(name)
    local api = DaylightUI:Api()
    if not api then return false end
    local ok, on = pcall(api.IsModuleEnabled, name)
    return ok and on == true
end

-------------------------------------------------------------------------------
-- Minimap
-------------------------------------------------------------------------------

function DaylightUI:HoldMinimap()
    if self.minimapHold then return true end
    local mm = profileSection("MiniMap")
    if not mm or not mm.Own or mm.BlizzOnly then return false end
    local me = mine()
    if not me then return false end
    local ok, handle = pcall(me.Override, "InfoPanel", "map.enabled", false)
    self.minimapHold = ok and handle or nil
    return self.minimapHold ~= nil
end

function DaylightUI:CollectsButtons()
    return moduleOn("InfoPanel") and setting("InfoPanel", "map.enabled") == true
        and setting("InfoPanel", "map.drawer") == true
end

-------------------------------------------------------------------------------
-- Quest tracker
-------------------------------------------------------------------------------

-- Carbonite's Quest Watch window; nil without the quest module.
local function watchWindow()
    local Nx = _G.Nx
    local quest = Nx and Nx.Quest
    local watch = quest and quest.Enabled and quest.Watch
    return watch and watch.Win or nil
end

-- DaylightUI's tracker, as it will be on the next load.
local function theirsOn()
    return moduleOn("Quests") and setting("Quests", "tracker") ~= false
end

-- The Quest Watch as saved: a raid may hide it for a while (HideRaid).
local function oursOn()
    local win = watchWindow()
    if not win then return false end
    local _, saved = win:IsShown()
    return saved and true or false
end

function DaylightUI:TrackerAvailable()
    return watchWindow() ~= nil and moduleOn("Quests")
end

function DaylightUI:Tracker()
    if not self:TrackerAvailable() then return nil end
    local theirs, ours = theirsOn(), oursOn()
    if theirs == ours then return nil end
    return theirs and "daylightui" or "carbonite"
end

-- The window may hold secure item buttons: it waits for the end of a fight.
local function whenSafe(fn)
    local lockdown = Carbonite.Modules.CombatLockdown
    if lockdown and lockdown.RunWhenSafe then lockdown:RunWhenSafe(fn) else fn() end
end

local function showWatch(show)
    local win = watchWindow()
    if win then win:Show(show) end
end

--- Saves the pick in DaylightUI, which asks for the reload it takes. False
--- when DaylightUI refuses it (the player is told where to change it).
function DaylightUI:SetTracker(choice)
    if choice ~= "carbonite" and choice ~= "daylightui" then return false end
    if not self:TrackerAvailable() then return false end
    local theirs = choice == "daylightui"
    if theirsOn() ~= theirs then
        local me = mine()
        local ok, saved = pcall(function() return me.SetSetting("Quests", "tracker", theirs) end)
        if not (ok and saved == true) then
            local Nx = _G.Nx
            if Nx.ShowMessage then
                Nx:ShowMessage(L["DaylightUI did not accept the change. Use its own option: /dui, Quests, \"Use Daylight UI's quest tracker\"."], L["Ok"])
            end
            return false
        end
    end
    local track = profileSection("Track")
    if track then track.QuestTracker = theirs and "daylightui" or nil end
    self:MarkAsked()
    whenSafe(function() showWatch(not theirs) end)
    return true
end

--- DaylightUI removed, its quest module or its tracker turned off: without
--- this the player who picked it would have no tracker at all.
function DaylightUI:RestoreWatch()
    local track = profileSection("Track")
    if not track or track.QuestTracker ~= "daylightui" then return false end
    if theirsOn() or not watchWindow() then return false end
    track.QuestTracker = nil
    whenSafe(function() showWatch(true) end)
    return true
end

function DaylightUI:ShouldAsk()
    local version = profileSection("Version")
    if not version or version.DaylightTracker then return false end
    if not self:TrackerAvailable() or not (theirsOn() and oursOn()) then return false end
    -- Its tracker steps aside by itself for some addons: ask only when it is
    -- really there.
    local ok, frame = pcall(self:Api().GetFrame, "questtracker")
    return ok and frame ~= nil
end

function DaylightUI:MarkAsked()
    local version = profileSection("Version")
    if version then version.DaylightTracker = true end
end

--- True when its setup guide is on screen; fn then runs once, after it closes.
function DaylightUI:AfterSetup(fn)
    local api = self:Api()
    if not api then return false end
    local ok, open = pcall(api.IsSetupShown)
    if not (ok and open == true) then return false end
    self.afterSetup = fn
    if not self.setupHeard then
        local me = mine()
        if not (me and type(me.On) == "function") then return false end
        self.setupHeard = true
        me.On("SetupClosed", function()
            local after = DaylightUI.afterSetup
            DaylightUI.afterSetup = nil
            if after then C_Timer.After(1, after) end
        end)
    end
    return true
end
