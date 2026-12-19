-- Carbonite | Modules / Radar / RadarWindow
-- The "Radar" window (#352): a small list with only the names of the enemy
-- players of EnemyRadar.lua, in the colour of their class and grey once out
-- of sight, as the user asked in the test. The rest (level, race, class,
-- guild, PvP and when seen) shows in a tooltip with the mouse over a name.
-- See-through like the quest watch, so it does not hide the game (asked in
-- the test): no game frame, no border, the theme's panel color behind it.
--
-- It opens by itself with the first alert (AutoOpen option) and then closes
-- by itself when the list empties; opened by hand, it stays. /carb radar
-- and the minimap button menu open and close it; the radar button of the
-- map tool bar turns the whole radar on and off (EnemyRadar.lua, #377).

local Carbonite = _G.Carbonite
local L = LibStub("AceLocale-3.0"):GetLocale("Carbonite")

local Radar = Carbonite.Modules.Radar
local Window = {}
Radar.Window = Window

local PVP_ON, PVP_OFF = "|cffff4040", "|cff9d9d9d"
local GREY = "|cff808080"

-- Default size, about five names, and the smallest one.
Window.WIDTH, Window.HEIGHT = 140, 100
Window.MIN_W, Window.MIN_H = 110, 64

-- The pop-up sits beside the pointer, not under it: TIP_GAP between them,
-- and on the left when less than TIP_ROOM is left on the right.
Window.TIP_GAP, Window.TIP_ROOM = 24, 280

-- Columns: label key, width (clipped to the window), justify.
Window.COLUMNS = {
    { "Name", 400 },
}

local function now()
    local fn = _G.GetTime
    return type(fn) == "function" and fn() or 0
end

--- True unless the game says the enemy nameplates are off.
function Window:NameplatesOn()
    return not Radar:PlatesOff()
end

--- The cells of one row: the name in its class colour, grey out of sight.
function Window:Cells(entry, t)
    if Radar:InSight(entry, t) then
        return { Radar:ColoredName(entry) }
    end
    return { GREY .. entry.Name .. "|r" }
end

--- The tooltip of one enemy, like the game's own: the name in its class
--- colour, the guild, "Level 41 Tauren Druid", the PvP flag and when seen.
function Window:TipLines(entry, t)
    local lines = { Radar:ColoredName(entry) }
    if entry.Guild then
        lines[#lines + 1] = "<" .. entry.Guild .. ">"
    end
    local who = {}
    if entry.Race then who[#who + 1] = entry.Race end
    if entry.Class then who[#who + 1] = entry.Class end
    local level = entry.Level and tostring(entry.Level) or "??"
    lines[#lines + 1] = format(L["Level %s %s"], level, table.concat(who, " "))
    lines[#lines + 1] = entry.PvP and (PVP_ON .. L["PvP on"] .. "|r") or (PVP_OFF .. L["PvP off"] .. "|r")
    if Radar:InSight(entry, t) then
        lines[#lines + 1] = L["Seen now"]
    else
        lines[#lines + 1] = format(L["Seen %d s ago"], math.floor(t - (entry.Seen or t) + .5))
    end
    return lines
end

--- The mouse over a line of the list; nil when it leaves the lines.
function Window:OnHover(line)
    self.TipLine = line
    self:ShowTip()
end

--- The tooltip of the line under the mouse, or none. Carbonite's own
--- tooltip, never the game's (taint). Only with the mouse on the list: the
--- scans show it again, and a line left behind must not bring it back.
--- The anchor of the pop-up and its x offset: right of the pointer, so it
--- does not cover the text (near the top of the screen the game pushed the
--- old cursor anchor down over it), or left of it at the right edge.
function Window:TipAnchor()
    local ui = _G.UIParent
    local scale = ui and ui.GetEffectiveScale and ui:GetEffectiveScale() or 1
    if not scale or scale <= 0 then scale = 1 end
    local cursor = _G.GetCursorPosition
    local x = (type(cursor) == "function" and cursor() or 0) / scale
    local width = ui and ui.GetWidth and ui:GetWidth()
    if width and x + self.TIP_GAP + self.TIP_ROOM > width then
        return "ANCHOR_CURSOR_LEFT", -self.TIP_GAP
    end
    return "ANCHOR_CURSOR_RIGHT", self.TIP_GAP
end

function Window:ShowTip()
    local Tooltip = Carbonite.UI and Carbonite.UI.Tooltip
    local owner = self.List and self.List.Frm
    if not (Tooltip and owner) then return end
    local entry = self.TipLine and self.Rows and self.Rows[self.TipLine]
    if entry and owner.IsMouseOver and owner:IsMouseOver() then
        local anchor, x = self:TipAnchor()
        Tooltip:Show(owner, anchor, self:TipLines(entry, now()), x, 0)
        -- Carbonite's watch (NXOnUpdate) hides it if the list goes away.
        local Nx = _G.Nx
        if Nx then Nx.TooltipOwner = owner end
        return
    end
    local tip = Tooltip:Get()
    if tip and tip:IsOwned(owner) then tip:Hide() end
end

--- The quest watch's header: the title in the "title" role and colour and
--- the gold rule under it, which fades with the window (SetBordersFade).
function Window:StyleHeader(win)
    local UI = Carbonite.UI
    for _, fs in ipairs(win.TitleFStr) do
        UI.Font:SetRole(fs, "title")
    end
    win:StyleTitleBar()
    if not win.HeaderRule then
        win.HeaderRule = UI.Skin:AddHeaderRule(win.Frm, -win.TopH)
    end
end

--- The text over the empty list, or nil when there are enemies.
function Window:EmptyText(count)
    if count > 0 then return nil end
    local text = L["No enemies nearby."]
    if not self:NameplatesOn() then
        text = text .. "\n" .. L["Turn on enemy nameplates to see farther."]
    elseif Radar:PlatesLimited() then
        -- Plates only in combat: out of it, only the target and mouseover (#383).
        text = text .. "\n"
            .. L["Enemy nameplates show only in combat: out of it, the radar sees only your target and the mouseover."]
    end
    return text
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------

function Window:Create()
    local Nx = _G.Nx
    if not (Nx and Nx.Window and Nx.List) then return end
    -- Borderless, as the quest watch: the theme's panel color (panelBg) behind
    -- it instead of the game's frame, which is solid and hid the game.
    local win = Nx.Window:Create("NxRadarList", self.MIN_W, self.MIN_H, nil, 1, false)
    self.Win = win
    win.Frm.NxInst = self
    -- A borderless window comes fixed in size: the edges still resize it.
    win.Sizeable = true
    -- Clear to the panel color with the fade (FI, FO), as on the watch.
    win:SetBGAlpha(0, 1)
    win:CreateButtons(true)
    self:StyleHeader(win)
    win:InitLayoutData(nil, -.7, -.3, self.WIDTH, self.HEIGHT)
    win.Frm:SetToplevel(true)
    win:Show(false)

    -- The list font and rows of the other windows (#42); no header, as one
    -- column of names needs no title.
    Nx.List:SetCreateFont("Role.list", 16)
    local list = Nx.List:Create(false, 0, 0, 1, 1, win.Frm, nil, true)
    self.List = list
    -- The first alert often comes in combat, when the window is built:
    -- the list takes its size then too, or it shows no name (#352).
    list.SizeInCombat = true
    list:SetModernRows()
    for n, c in ipairs(self.COLUMNS) do
        list:ColumnAdd(L[c[1]], n, c[2], c[3])
    end
    list:SetHoverFunc(self, self.OnHover)
    win:Attach(list.Frm, 0, 1, 0, 1)

    -- Empty state, over the list, as in the Notes window.
    local hint = list.Frm:CreateFontString(nil, "OVERLAY")
    Carbonite.UI.Font:SetRole(hint, "normal")
    Carbonite.UI.Skin:PaintText(hint, "muted")
    hint:SetPoint("TOPLEFT", list.Frm, "TOPLEFT", 4, -6)
    hint:SetPoint("TOPRIGHT", list.Frm, "TOPRIGHT", -4, -6)
    hint:SetJustifyH("CENTER")
    hint:Hide()
    self.EmptyHint = hint
end

function Window:IsShown()
    return self.Win ~= nil and self.Win:IsShown()
end

--- Opened by hand: it stays open with an empty list.
function Window:Open()
    if not self.Win then self:Create() end
    if not self.Win then return end
    self.Win:Show(true)
    self.AutoOpened = false
    self:Update()
end

--- Opens and closes the window by hand. Opening it with the radar off turns
--- the radar on: the window of a stopped radar would list nothing (#377).
--- Closing it leaves the radar on.
function Window:ToggleShow()
    if self:IsShown() then
        self:Close()
        return
    end
    if not Radar:IsEnabled() then Radar:SetEnabled(true) end
    self:Open()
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
    -- The list forgets the line too, or the same line would not show again.
    local list = self.List
    if list and list.SetHoverLine then list:SetHoverLine(nil) end
    self:OnHover(nil)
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
    self.Rows = rows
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
    -- The mouse may rest on a line whose enemy just changed.
    if self.TipLine then self:ShowTip() end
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
