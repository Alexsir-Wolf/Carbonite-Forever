-- Carbonite | Modules / Radar / RadarWindow
-- The "Radar" window (#352): the enemy players of EnemyRadar.lua in a small
-- window, as the user asked for one with less in it: the name in the colour
-- of its class with the level after it, and the PvP flag. One that left the
-- player's sight turns grey instead of a "seen" column.
--
-- It opens by itself with the first alert (AutoOpen option) and then closes
-- by itself when the list empties; opened by hand, it stays. /carb radar
-- and the minimap button menu open and close it.

local Carbonite = _G.Carbonite
local L = LibStub("AceLocale-3.0"):GetLocale("Carbonite")

local Radar = Carbonite.Modules.Radar
local Window = {}
Radar.Window = Window

local PVP_ON, PVP_OFF = "|cffff4040", "|cff9d9d9d"
local GREY, LEVEL = "|cff808080", "|cffa0a0a0"

-- Columns: label key, width, justify.
Window.COLUMNS = {
    { "Name", 120 },
    { "PvP", 40, "CENTER" },
}

local function now()
    local fn = _G.GetTime
    return type(fn) == "function" and fn() or 0
end

--- True unless the game says the enemy nameplates are off.
function Window:NameplatesOn()
    local cvar = _G.C_CVar
    local get = (cvar and cvar.GetCVarBool) or _G.GetCVarBool
    if type(get) ~= "function" then return true end
    local ok, on = pcall(get, "nameplateShowEnemies")
    return not ok or on ~= false
end

--- The cells of one row, in column order: "Name 41" and "Yes" / "No".
function Window:Cells(entry, t)
    local level = entry.Level and tostring(entry.Level) or "??"
    local name
    if Radar:InSight(entry, t) then
        name = Radar:ColoredName(entry) .. " " .. LEVEL .. level .. "|r"
    else
        name = GREY .. entry.Name .. " " .. level .. "|r"
    end
    local pvp = entry.PvP and (PVP_ON .. L["Yes"] .. "|r") or (PVP_OFF .. L["No"] .. "|r")
    return { name, pvp }
end

--- The text over the empty list, or nil when there are enemies.
function Window:EmptyText(count)
    if count > 0 then return nil end
    local text = L["No enemies nearby."]
    if not self:NameplatesOn() then
        text = text .. "\n" .. L["Turn on enemy nameplates to see farther."]
    end
    return text
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------

function Window:Create()
    local Nx = _G.Nx
    if not (Nx and Nx.Window and Nx.List) then return end
    local win = Nx.Window:Create("NxEnemyRadar", nil, nil, nil, 1)
    self.Win = win
    win.Frm.NxInst = self
    win:CreateButtons(true)
    -- The compact frame of the small windows: a low title band, thin metal.
    win:UseGameFrame({ compact = true })
    win:InitLayoutData(nil, -.7, -.3, 190, 112)
    win.Frm:SetToplevel(true)
    win:Show(false)

    -- The list font and rows of the other windows (#42).
    local game = win.GameFrameOn
    if game then Nx.List:SetCreateFont("Role.list", 16) end
    local list = Nx.List:Create(false, 0, 0, 1, 1, win.Frm)
    self.List = list
    if game then list:SetModernRows() end
    for n, c in ipairs(self.COLUMNS) do
        list:ColumnAdd(L[c[1]], n, c[2], c[3])
    end
    win:Attach(list.Frm, 0, 1, 0, 1)

    -- Empty state, over the list, as in the Notes window.
    local hint = list.Frm:CreateFontString(nil, "OVERLAY")
    Carbonite.UI.Font:SetRole(hint, "normal")
    Carbonite.UI.Skin:PaintText(hint, "muted")
    hint:SetPoint("TOPLEFT", list.Frm, "TOPLEFT", 6, -24)
    hint:SetPoint("TOPRIGHT", list.Frm, "TOPRIGHT", -6, -24)
    hint:SetJustifyH("CENTER")
    hint:Hide()
    self.EmptyHint = hint
end

function Window:IsShown()
    return self.Win ~= nil and self.Win:IsShown()
end

--- Opened by hand: it stays open with an empty list.
function Window:ToggleShow()
    if not self.Win then self:Create() end
    if not self.Win then return end
    local show = not self.Win:IsShown()
    self.Win:Show(show)
    self.AutoOpened = false
    if show then self:Update() end
end

--- Opened by an alert: it closes by itself when the list empties.
function Window:AutoOpen()
    if self:IsShown() then return end
    if not self.Win then self:Create() end
    if not self.Win then return end
    self.Win:Show(true)
    self.AutoOpened = true
    self:Update()
end

function Window:Close()
    if self.Win then self.Win:Show(false) end
    self.AutoOpened = false
end

--- Called by the radar every scan.
function Window:Refresh()
    if not self:IsShown() then return end
    local t = now()
    local rows = Radar:List(t)
    if #rows == 0 and self.AutoOpened then
        self:Close()
        return
    end
    self:Update(rows, t)
end

function Window:Update(rows, t)
    if not self.Win then return end
    t = t or now()
    rows = rows or Radar:List(t)
    self.Win:SetTitle(format(L["Radar (%d)"], #rows))
    local list = self.List
    list:Empty()
    for _, entry in ipairs(rows) do
        list:ItemAdd(entry.Key)
        for n, cell in ipairs(self:Cells(entry, t)) do
            list:ItemSet(n, cell)
        end
    end
    -- No row is chosen here: without this the first row wore the
    -- selection band, as if it were picked (WorldQuestWindow does the same).
    list.Selected = 0
    list:Update()
    local empty = self:EmptyText(#rows)
    if self.EmptyHint then
        if empty then
            self.EmptyHint:SetText(empty)
            self.EmptyHint:Show()
        else
            self.EmptyHint:Hide()
        end
    end
end

local Slash = Carbonite.Core and Carbonite.Core.SlashCommands
if Slash then
    Slash:Register("radar", function() Window:ToggleShow() end, "open the enemy radar")
end
