-- Carbonite | Modules / Map / UnmappedInstance
-- Map window for instances that the client gives no UI map.
--
-- Classic Era based clients (Forever) report no player position inside
-- dungeons: UnitPosition, GetBestMapForUnit and GetPlayerMapPosition all
-- return nil, so only Blizzard's live minimap can show where the player is.
-- Some report the continent map instead (Krol'dok Stronghold, #344).
-- MapEngine then shows that minimap full-size and centered
-- (Nx.Map:IsUnmappedInstance). This module completes the window:
--
-- * A black cover over the rest of the map area. The suppressed outdoor
--   map still sits at the dungeon entrance, and its icons (city NPCs,
--   POIs) would otherwise show around the minimap.
-- * The window title names the instance instead of the fallback world map.
-- * DungeonChart.lua's dungeon map opens by itself when there is one, in
--   the maximized window (M, #103) and in the docked one (#334). Maximized,
--   DungeonGuide.lua's panel with the boss route takes the right side.
--   Closing the dungeon map leaves the live minimap alone.
-- * The dungeon map replaces the black cover: same strata as the map, level
--   above the outdoor icons. The live minimap, one strata above, then goes
--   small to the bottom left corner, still showing the player's position:
--   round, in a ring of the theme's colors (#346). Maximized, it sits square
--   in the boss panel, in the theme's frame (DungeonGuide.lua).
-- * The live minimap sits one strata above the map window, so it is kept
--   out of the toolbar band at the bottom of the map when the tools sit
--   there (maximized without the game's frame); otherwise it covers the
--   buttons. On a strip of the window (#362) they leave the map's area free.
-- * The tracking arrow (HUD) hides: the player has no position here, and the
--   distance to an outdoor destination is measured from the entrance.
-- * Carbonite's minimap button hides: it rides the minimap's rim, which now
--   sits inside the map window. It comes back on leaving, if enabled and
--   no LibDBIcon button stands in for it (it would ride the player arrow).
--
-- Public (on Nx.Map):
--   map:UpdateUnmappedInstanceView()    show/hide; sets map.UInstViewActive,
--                                       map.UInstChartFrm, map.UInstPanelW,
--                                       map.UInstMMPlace ("full", "corner",
--                                       "panel" or nil: where the minimap goes)
--   map:RaiseUnmappedInstanceView(lvl)  put the cover (or dungeon map) and the
--                                       guide panel above this frame's outdoor
--                                       icons; returns the next level
--   map:GetUnmappedInstanceTitle()      window title, or nil
--   map:GetUnmappedInstanceMinimapBox() size, x, y of the live minimap
--   map:IsWindowMaximized()             the map window is maximized

local Nx = _G.Nx
local Map = Nx.Map

-- Live minimap in a corner of the dungeon map: part of the area, clamped,
-- its ring clear of the window's metal and the toolbar (#346).
local CORNER_PART, CORNER_MIN, CORNER_MAX, CORNER_GAP = .3, 110, 200, 22

-- Ring of that round minimap (#346): discs of the theme's colors behind it,
-- largest first, like the boss portraits' rings (DungeonGuide.lua).
-- { extra diameter over the minimap, theme token, shade }
local RING = {
    { 22, "sectionBg", 1 },     -- dark outer rim
    { 18, "sectionEdge", 1 },   -- bronze band
    { 8, "title", .8 },         -- gold line
    { 4, "sectionBg", 1 },      -- dark inner rim
}
local ROUND = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"

-- Show (or hide) the ring around the live minimap. It shares the minimap's
-- strata, one level below, so the minimap's round mask leaves only the ring.
local function LayoutRing(map, show)
    local ring = map.UInstRingFrm
    local mm = map.MMFrm
    if not show or not mm then
        if ring and ring:IsShown() then ring:Hide() end
        return
    end
    if not ring then
        ring = CreateFrame("Frame", nil, map.Frm)
        ring:EnableMouse(false)
        ring.Discs = {}
        for i = 1, #RING do
            local t = ring:CreateTexture(nil, "BACKGROUND", nil, i - 8)
            t:SetTexture(ROUND)
            t:SetPoint("CENTER")
            ring.Discs[i] = t
        end
        map.UInstRingFrm = ring
    end
    local own = tonumber((ring:GetEffectiveScale())) or 1
    local d = (tonumber((mm:GetWidth())) or 0) * (tonumber((mm:GetEffectiveScale())) or 1)
        / (own > 0 and own or 1)
    if d < 20 then
        -- The minimap is parked (scaled down): no ring.
        if ring:IsShown() then ring:Hide() end
        return
    end
    local Skin = _G.Carbonite and _G.Carbonite.UI and _G.Carbonite.UI.Skin
    for i, disc in ipairs(RING) do
        local t = ring.Discs[i]
        t:SetSize(d + disc[1], d + disc[1])
        local r, g, b, a = 1, 1, 1, 1
        if Skin and Skin.GetToken then r, g, b, a = Skin:GetToken(disc[2]) end
        t:SetVertexColor(r * disc[3], g * disc[3], b * disc[3], a)
    end
    ring:ClearAllPoints()
    ring:SetPoint("CENTER", mm, "CENTER")
    ring:SetSize(d + RING[1][1], d + RING[1][1])
    local strata = mm:GetFrameStrata()
    if strata and ring:GetFrameStrata() ~= strata then ring:SetFrameStrata(strata) end
    local level = math.max((tonumber((mm:GetFrameLevel())) or 1) - 1, 0)
    if ring:GetFrameLevel() ~= level then ring:SetFrameLevel(level) end
    if not ring:IsShown() then ring:Show() end
end

local function LayoutCover(map, x, y, w, h)
    local cover = map.UInstCoverFrm
    if not cover then
        cover = CreateFrame("Frame", nil, map.Frm)
        cover:EnableMouse(false)
        local bg = cover:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(cover)
        bg:SetColorTexture(0, 0, 0, 1)
        map.UInstCoverFrm = cover
    end
    cover:ClearAllPoints()
    cover:SetPoint("TOPLEFT", map.Frm, "TOPLEFT", x, -y)
    cover:SetSize(w, h)
    if not cover:IsShown() then cover:Show() end
end

-- Height of the toolbar band at the bottom of the map area. None when the
-- tools sit on a strip of the window, outside the map (#362).
local function Band(map)
    if map.ToolBarInStrip then return 0 end
    local bar = map.ToolBar and map.ToolBar.Frm
    if bar and bar:IsShown() then
        return (tonumber(bar:GetHeight()) or 0) + 2
    end
    return 0
end

-- Left edge of the map's tool buttons (right aligned, in the band at the
-- bottom), in map units from the map's left; huge when the tools sit in the
-- window's tool strip; nil when unknown (not laid out yet).
local function BarLeft(map)
    if map.ToolBarInStrip then return math.huge end
    local bar = map.ToolBar and map.ToolBar.Frm
    local frm = map.Frm
    if not (bar and frm and bar.GetLeft and frm.GetLeft) then return nil end
    local bl, fl = tonumber((bar:GetLeft())), tonumber((frm:GetLeft()))
    local bs, fs = tonumber((bar:GetEffectiveScale())), tonumber((frm:GetEffectiveScale()))
    if not (bl and fl and bs and fs and fs > 0) then return nil end
    return (bl * bs - fl * fs) / fs - (map.PadX or 0)
end

function Map:IsWindowMaximized()
    local win = self.Win
    return win and win.IsSizeMax and win:IsSizeMax() and true or false
end

function Map:UpdateUnmappedInstanceView()
    local w, h = self.MapW or 0, self.MapH or 0
    local active = w > 0 and h > 0 and self:IsUnmappedInstance()

    local DC = Nx.DungeonChart
    local chart = active and DC and DC.IsActive and DC:IsActive() and DC.Frame or nil
    self.UInstChartFrm = chart

    local DG = Nx.DungeonGuide
    local panelW = 0
    if active and DG and self:IsWindowMaximized() then
        panelW = tonumber(DG:PanelWidth(w)) or 0
    end
    self.UInstPanelW = panelW
    if DG then
        DG:UpdatePanel(self, panelW, math.max(h - Band(self), 0))
    end

    -- Where the live minimap goes (#346): square in the boss panel, round
    -- with a ring over the dungeon map of the docked window, else alone.
    local place
    if active then
        if not chart then
            place = "full"
        elseif panelW > 0 and DG and DG.PanelMinimap then
            place = "panel"
        else
            place = "corner"
        end
    end
    self.UInstMMPlace = place

    local cover = self.UInstCoverFrm
    if not active or chart then
        -- The chart already covers the window.
        if cover and cover:IsShown() then cover:Hide() end
    else
        LayoutCover(self, self.PadX or 0, self.TitleH or 0, w - panelW, h)
    end

    -- Blizzard redraws a resized minimap only on a zoom change.
    local size = active and self:GetUnmappedInstanceMinimapBox() or nil
    if size ~= self.UInstBoxSize then
        self.UInstBoxSize = size
        if active then self.MMZoomChanged = true end
    end

    LayoutRing(self, place == "corner")

    active = active and true or false
    local but = _G.NXMiniMapBut
    if but and active ~= (self.UInstViewActive or false) then
        if active then
            but:Hide()
        elseif Nx.db.profile.MiniMap.ButShowCarb and not Nx.NXMiniMapBut.DBIcon then
            but:Show()
        end
    end
    self.UInstViewActive = active
    return self.UInstViewActive
end

-- Called by MapEngine after every icon and label of the frame was drawn,
-- with a level above all of them. Returns the next free level.
function Map:RaiseUnmappedInstanceView(level)
    if not self.UInstViewActive then
        return level
    end
    local top = level
    local chart, cover = self.UInstChartFrm, self.UInstCoverFrm
    if chart and chart:IsShown() then
        if chart:GetFrameLevel() ~= level then
            chart:SetFrameLevel(level)
            if chart.Bar then chart.Bar:SetFrameLevel(level + 50) end
        end
        top = level + 55
    elseif cover and cover:IsShown() then
        cover:SetFrameLevel(level)
        top = level + 1
    end
    local panel = Nx.DungeonGuide and Nx.DungeonGuide.Panel
    if panel and panel:IsShown() then
        if panel:GetFrameLevel() ~= top then panel:SetFrameLevel(top) end
        top = top + 1
    end
    return top
end

-- Square box for the live minimap, offsets from the map area's top left
-- corner. Alone: as large as the area left of the guide panel allows,
-- centered, above the toolbar band. Over a dungeon map: small, bottom left.
function Map:GetUnmappedInstanceMinimapBox()
    local w = math.max((self.MapW or 0) - (self.UInstPanelW or 0), 0)
    local availH = math.max((self.MapH or 0) - Band(self), 0)
    -- Over a chart with the boss panel: in the panel, under the bosses.
    local slot = self.UInstChartFrm and (self.UInstPanelW or 0) > 0
        and Nx.DungeonGuide and Nx.DungeonGuide.PanelMinimap
    if slot then
        return slot.size, slot.x, slot.y
    end
    if self.UInstChartFrm then
        local size = math.floor(math.min(w, availH) * CORNER_PART)
        size = math.max(math.min(size, CORNER_MAX), math.min(CORNER_MIN, w, availH))
        -- Pinned to the bottom left corner (#346): down past the toolbar's
        -- band when its buttons, on the right, leave the room.
        local bottom = availH
        local barLeft = BarLeft(self)
        if barLeft and CORNER_GAP + size + CORNER_GAP <= barLeft then
            bottom = math.max(self.MapH or 0, availH)
        end
        return size, CORNER_GAP, math.max(bottom - size - CORNER_GAP, 0)
    end
    local size = math.max(math.min(w, availH), 0)
    return size, (w - size) / 2, (availH - size) / 2
end

function Map:GetUnmappedInstanceTitle()
    if not self:IsUnmappedInstance() or not GetInstanceInfo then return nil end
    local ok, name = pcall(GetInstanceInfo)
    if ok and type(name) == "string" and name ~= "" then return name end
    return nil
end
