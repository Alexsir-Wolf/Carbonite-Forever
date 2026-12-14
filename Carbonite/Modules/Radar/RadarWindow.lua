-- Carbonite | Modules / Radar / RadarWindow
-- The "Radar" window (#352): the enemy players of EnemyRadar.lua with
-- level, class, PvP flag and how long ago each one was seen.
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

-- Columns: label key, width, justify.
Window.COLUMNS = {
    { "Name", 130 },
    { "Level", 44, "RIGHT" },
    { "Class", 90 },
    { "PvP", 104 },
    { "Seen", 70, "RIGHT" },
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

function Window:SeenText(entry, t)
    if Radar:InSight(entry, t) then return L["now"] end
    return format(L["%d s ago"], math.floor(t - (entry.Seen or t) + .5))
end

--- The cells of one row, in column order.
function Window:Cells(entry, t)
    local pvp = entry.PvP and (PVP_ON .. L["PvP on"] .. "|r") or (PVP_OFF .. L["PvP off"] .. "|r")
    return {
        Radar:ColoredName(entry),
        entry.Level and tostring(entry.Level) or "??",
        entry.Class or "",
        pvp,
        self:SeenText(entry, t),
    }
end

--- The text over the empty list, or nil when there are enemies.
function Window:EmptyText(count)
    if count > 0 then return nil end
    local text = L["No enemies nearby."]
    if not self:NameplatesOn() then
        text = text .. "\n\n" .. L["Enemy nameplates are off: the radar only sees your target, focus and mouseover. Turn them on to detect players farther away."]
    end
    return text
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------

function Window:Create()
    local Nx = _G.Nx
    if not (Nx and Nx.Window and Nx.List) then return end
    local win = Nx.Window:Create("NxRadar", nil, nil, nil, 1)
    self.Win = win
    win.Frm.NxInst = self
    win:CreateButtons(true)
    win:UseGameFrame()
    win:InitLayoutData(nil, -.7, -.3, -.24, -.22)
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
    hint:SetPoint("TOPLEFT", list.Frm, "TOPLEFT", 16, -40)
    hint:SetPoint("TOPRIGHT", list.Frm, "TOPRIGHT", -16, -40)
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
