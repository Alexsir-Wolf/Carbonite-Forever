local Nx = _G.Nx
if not Nx then return end

local L = LibStub("AceLocale-3.0"):GetLocale("Carbonite")

local DC = {}
Nx.DungeonChart = DC

local BAR_H = 22
local ART_W, ART_H = 1002, 668
local MAX_ZOOM = 6

local function Fojji()
    local ns = _G.FojjiCoreNS
    local dj = ns and ns.DJ
    if dj and dj.Chart and dj.Chart.New and dj.Dungeons and dj.CurrentDungeon then return dj end
end

local function DJ()
    local ns = _G.ForeverDungeonJournal_NS
    if ns and type(ns.DUNGEON_MAPS) == "table" and ns.CurrentDungeon then return ns end
end

local function loadable(name)
    return C_AddOns and C_AddOns.IsAddOnLoadable and C_AddOns.IsAddOnLoadable(name) or false
end

local function addonLoaded(name)
    if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded(name) and true or false end
    return _G.IsAddOnLoaded and _G.IsAddOnLoaded(name) and true or false
end

local function prefs()
    local map = Nx.db and Nx.db.profile and Nx.db.profile.Map
    if map and map.DungeonChartAuto == nil then map.DungeonChartAuto = true end
    return map or {}
end

-- MapUtils' dungeon art (its media folder) with DungeonPins.lua's floors,
-- entrances, floor links and bosses, in ForeverDungeonJournal's layout so
-- the same drawing code shows it. Art: 1024 wide, `heights` tall, at the
-- top of a 1024x1024 file.
local MU_MEDIA = "Interface\\AddOns\\MapUtils\\media\\"

function DC.PinMap(inst, pins, heights, id)
    local data = { id = id, floors = {}, entrances = {}, transitions = {} }
    local index = {}
    for f, fl in ipairs(inst.floors or {}) do
        index[fl.key] = f
        data.floors[f] = { texture = MU_MEDIA .. fl.key, texBottom = (heights and heights[fl.key] or 683) / 1024,
            uiMapID = fl.map, key = fl.key, named = fl.named, map = fl.map }
    end
    for f, fl in ipairs(inst.floors or {}) do
        for _, row in ipairs(pins and pins[fl.key] or {}) do
            if row[1] == "entrance" then
                data.entrances[#data.entrances + 1] = { floor = f, x = row[2], y = row[3] }
            elseif row[1] == "level" and index[row[4]] then
                data.transitions[#data.transitions + 1] = { floor = f, to = index[row[4]], x = row[2], y = row[3] }
            end
        end
    end
    data.bosses = Nx.DungeonGuide and Nx.DungeonGuide.PinBosses(inst) or {}
    return data
end

local muApi
local function MU()
    local P = Nx.DungeonPins
    if not (P and addonLoaded("MapUtils")) then return end
    if not muApi then
        -- Keyed by instance id; the names shown come from DungeonGuide.
        local maps = {}
        for id, inst in pairs(P.instances) do
            if inst.floors and inst.floors[1] then
                maps[id] = DC.PinMap(inst, P.pins, P.heights, id)
            end
        end
        local function name(id)
            local DG = Nx.DungeonGuide
            return DG and DG.InstanceName(id) or tostring(id)
        end
        muApi = {
            DUNGEON_MAPS = maps,
            CurrentDungeon = function()
                local DG = Nx.DungeonGuide
                local h = DG and DG:Here()
                return h and maps[h.id] and h.id or nil
            end,
            LocalizeDungeonName = name,
            DungeonNavList = function()
                local ids = {}
                for id in pairs(maps) do ids[#ids + 1] = id end
                table.sort(ids, function(a, b) return name(a) < name(b) end)
                return ids
            end,
        }
    end
    return muApi
end

local function djFloorByMapID(dj, mapID)
    for _, data in pairs(dj.DUNGEON_MAPS) do
        for _, fl in ipairs(data.floors or {}) do
            if fl.uiMapID == mapID then return fl end
        end
    end
end

-- Curated routes (#272, Nx.DungeonRoutes): ForeverDungeonRoutes' dungeons
-- in ForeverDungeonJournal's layout. The art of a floor: the journal's for
-- the same game map, else MapUtils', else the client's minimap pictures
-- (always on the picture floors of the new dungeons, whose route points
-- are in the minimap pictures' frame).
function DC.RouteMap(key)
    local R = Nx.DungeonRoutes
    local d = R and R:Dungeon(key)
    if not d then return nil end
    local rd = R:Data()
    local dj = DJ()
    local P = Nx.DungeonPins
    local mu = addonLoaded("MapUtils")
    local data = { id = key, isRoute = true, floors = {}, entrances = {}, transitions = {}, bosses = {} }
    for i, floor in ipairs(d.floors or {}) do
        local fl = { fdr = floor, uiMapID = floor, label = R:FloorName(floor), key = R.PinFloorKey(floor),
            minimap = rd.MinimapArt and rd.MinimapArt[floor] }
        if not R.PictureMap(floor) then
            local djfl = dj and djFloorByMapID(dj, floor)
            if djfl then
                fl.texture, fl.texRight, fl.texBottom = djfl.texture, djfl.texRight, djfl.texBottom
                fl.tiles, fl.patches, fl.djFloor = djfl.tiles, djfl.patches, djfl
            elseif mu and P and P.pins[tostring(floor)] then
                fl.texture = MU_MEDIA .. floor
                fl.texBottom = (P.heights and P.heights[tostring(floor)] or 683) / 1024
            end
        end
        data.floors[i] = fl
    end
    return data
end

-- Index in data.floors of the route floor `floor`.
function DC.FloorIndex(data, floor)
    for i, fl in ipairs(data.floors or {}) do
        if fl.fdr == floor then return i end
    end
end

-- The floor to open on: the room's, else the next boss alive's, else the first.
function DC.RouteStartFloor(key, data)
    local R = Nx.DungeonRoutes
    local room = R and R:Room()
    local floor = room and R.RoomMainFloor(room)
    if not floor then
        for _, b in ipairs(R and R:BossList(key) or {}) do
            if not b.killed then floor = b.floor break end
        end
    end
    return floor and DC.FloorIndex(data, floor) or 1
end

local routesApi
local function Routes()
    local R = Nx.DungeonRoutes
    if not (R and R:IsLoaded()) then return nil end
    if not routesApi or routesApi.version ~= R.Version then
        local maps = setmetatable({}, { __index = function(t, key)
            local data = DC.RouteMap(key)
            if data then rawset(t, key, data) end
            return data
        end })
        routesApi = {
            isRoutes = true,
            version = R.Version,
            DUNGEON_MAPS = maps,
            CurrentDungeon = function() return R:CurrentKey() end,
            LocalizeDungeonName = function(key) return R:KeyName(key) end,
            DungeonNavList = function() return R:Keys() end,
            SavedMapFloor = function(key, data) return DC.RouteStartFloor(key, data) end,
        }
    end
    return routesApi
end
DC.Routes = Routes

local function source()
    local routes = Routes()
    if routes and (DC.Browse and DC.Browse.src == "routes" or not DC.Browse and routes.CurrentDungeon()) then
        return "routes", routes
    end
    local fojji, dj = Fojji(), DJ()
    if dj and (prefs().DungeonChartUseDJ or not fojji) then return "dj", dj end
    if fojji then return "fojji", fojji end
    local mu = MU()
    if mu then return "mu", mu end
end

local function djText(dj, key, ...)
    if dj.L then
        local ok, s = pcall(dj.L, key, ...)
        if ok and type(s) == "string" and s ~= key then return s end
    end
end

local function djName(dj, name)
    if dj.LocalizeDungeonName then
        local ok, s = pcall(dj.LocalizeDungeonName, name)
        if ok and type(s) == "string" and s ~= "" then return s end
    end
    return name
end

local function djBoss(dj, name)
    if dj.LocalizeBossName then
        local ok, s = pcall(dj.LocalizeBossName, name)
        if ok and type(s) == "string" and s ~= "" then return s end
    end
    return name
end

local function djFloorLabel(dj, n)
    return djText(dj, "MAP_FLOOR", n) or format("%s %d", LEVEL, n)
end

local function fojjiTitle(fojji, d)
    if fojji.DungeonTitle then return fojji.DungeonTitle(d) end
    return d.family and (d.family .. ": " .. d.name) or d.name
end

local function fojjiFloor(fojji, d)
    local runs = fojji.Runs
    for _, boss in ipairs(d.bosses or {}) do
        if not boss.rare and not (runs and runs.Killed and runs.Killed(boss)) then return boss.f or 1 end
    end
    return 1
end

local function nativeInstanceMap()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo) then return end
    local ok, id = pcall(C_Map.GetBestMapForUnit, "player")
    if not ok or not id or (_G.issecretvalue and _G.issecretvalue(id)) then return end
    local okInfo, info = pcall(C_Map.GetMapInfo, id)
    local dungeonType = Enum and Enum.UIMapType and Enum.UIMapType.Dungeon or 4
    if not (okInfo and info and info.mapType == dungeonType) then return end
    local okArt, layer = pcall(Nx.Map.GetInstanceMapArt, Nx.Map, id)
    if okArt and layer then return id end
end

function DC:Refresh()
    local here = {}
    local native = nativeInstanceMap()
    self.Native = native
    if native and not (self.NativeSeen and self.NativeSeen[native]) then
        self.NativeSeen = self.NativeSeen or {}
        self.NativeSeen[native] = true
        Nx.prtD(L["The game now provides a map for this dungeon (map %d)"], native)
    end
    local fojji, dj = Fojji(), DJ()
    if fojji then
        local ok, d = pcall(fojji.CurrentDungeon)
        here.fojji = ok and d or nil
    end
    if dj then
        local ok, name = pcall(dj.CurrentDungeon)
        here.dj = ok and name and dj.DUNGEON_MAPS[name] and name or nil
    end
    local mu = MU()
    if mu then here.mu = mu.CurrentDungeon() end
    local routes = Routes()
    if routes then here.routes = routes.CurrentDungeon() end
    local old = self.Here or {}
    if here.fojji ~= old.fojji or here.dj ~= old.dj or here.mu ~= old.mu or here.routes ~= old.routes then
        self.Dismissed = nil
    end
    self.Here = here
    self.Dirty = true
end

-- Closing the chart counts for the window it was closed in, until another
-- dungeon: the docked one can keep the live minimap and M the chart.
local function windowMode()
    local map = Nx.Map.Maps and Nx.Map.Maps[1]
    return map and map.IsWindowMaximized and map:IsWindowMaximized() and "max" or "docked"
end

function DC:Current(src)
    if self.Browse then
        return self.Browse.src == src and self.Browse.value or nil
    end
    if self.Native then return nil end
    -- The chart opens by itself in the docked window too (#334), not only in
    -- the maximized one (#103); the live minimap goes to its corner.
    local here = self.Here and self.Here[src]
    if here and not (self.Dismissed and self.Dismissed[windowMode()])
        and prefs().DungeonChartAuto then
        return here
    end
end

function DC:Open(src, value)
    self.Browse = { src = src, value = value }
    self.Dirty = true
end

function DC:Close()
    if self.Browse then
        self.Browse = nil
    else
        self.Dismissed = self.Dismissed or {}
        self.Dismissed[windowMode()] = true
    end
    self.Dirty = true
end

function DC:OpenPicker()
    local R = Nx.DungeonRoutes
    local src, api
    if R and R:Load() and Routes() then
        src, api = "routes", Routes()
    else
        src, api = source()
    end
    if not src then
        Nx.prt(L["No dungeon map addon is loaded"])
        return
    end
    self.PickMenu = self.PickMenu or Nx.Menu:Create(UIParent, 260)
    local menu = self.PickMenu
    menu.Items = {}
    local current = self:Current(src)
    if src == "fojji" then
        local family
        for _, d in ipairs(api.Dungeons) do
            if d.family and d.family ~= family then
                menu:AddItem(0, "|cffffd100" .. d.family)
            end
            family = d.family
            local range = d.range and ("  |cff9d9d9d" .. d.range[1] .. "-" .. d.range[2]) or ""
            local item = menu:AddItem(0, (d.family and ("  " .. d.name) or d.name) .. range, function() DC:Open("fojji", d) end)
            if d == current then item:SetChecked(true) end
        end
    else
        local names, seen = {}, {}
        local ok, list = false, nil
        if api.DungeonNavList then ok, list = pcall(api.DungeonNavList) end
        for _, name in ipairs(ok and type(list) == "table" and list or {}) do
            if api.DUNGEON_MAPS[name] and not seen[name] then
                seen[name] = true
                names[#names + 1] = name
            end
        end
        local rest = {}
        for name in pairs(api.DUNGEON_MAPS) do
            if not seen[name] then rest[#rest + 1] = name end
        end
        table.sort(rest)
        for _, name in ipairs(rest) do names[#names + 1] = name end
        for _, name in ipairs(names) do
            local item = menu:AddItem(0, djName(api, name), function() DC:Open(src, name) end)
            if name == current then item:SetChecked(true) end
        end
    end
    menu:Open()
end

local function makeButton(parent, text, w, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, BAR_H - 4)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(.2, .2, .2, .9)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, .15)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("CENTER")
    fs:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

local function showTip(owner, lines)
    local tip = Nx.TooltipText
    if not tip or not lines then return end
    tip:SetOwner(owner, "ANCHOR_RIGHT")
    tip:ClearLines()
    for i, line in ipairs(lines) do
        if i == 1 then tip:AddLine(line, 1, .82, 0) else tip:AddLine(line, 1, 1, 1, true) end
    end
    tip:Show()
end

local function hideTip()
    if Nx.TooltipText then Nx.TooltipText:Hide() end
end

function DC:Build(map)
    local f = CreateFrame("Frame", nil, map.Frm)
    f:EnableMouse(true)
    f:SetClipsChildren(true)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 1)
    f.Map = map

    local bar = CreateFrame("Frame", nil, f)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("TOPRIGHT")
    bar:SetHeight(BAR_H)
    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints()
    barBg:SetColorTexture(.08, .08, .1, .95)
    f.Bar = bar

    local pick = makeButton(bar, "v", 20, function() DC:OpenPicker() end)
    pick:SetPoint("LEFT", 2, 0)
    local close = makeButton(bar, "X", 20, function() DC:Close() end)
    close:SetPoint("RIGHT", -2, 0)
    -- Routes menu (#272): shown on the route view only.
    f.RouteBtn = makeButton(bar, L["Routes"], 56, function() DC:OpenRouteMenu() end)
    f.RouteBtn:SetPoint("RIGHT", close, "LEFT", -6, 0)
    f.RouteBtn:Hide()
    f.Next = makeButton(bar, ">", 20, function() DC:SetFloor((DC.Floor or 1) + 1) end)
    f.Next:SetPoint("RIGHT", f.RouteBtn, "LEFT", -6, 0)
    f.Prev = makeButton(bar, "<", 20, function() DC:SetFloor((DC.Floor or 1) - 1) end)
    f.Prev:SetPoint("RIGHT", f.Next, "LEFT", -2, 0)
    local text = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("LEFT", pick, "RIGHT", 6, 0)
    text:SetPoint("RIGHT", f.Prev, "LEFT", -6, 0)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    f.Title = text

    local holder = CreateFrame("Frame", nil, f)
    holder:SetPoint("TOPLEFT", 0, -BAR_H)
    holder:SetPoint("BOTTOMRIGHT")
    f.Holder = holder
    return f
end

local function fixFojjiTiles(chart, fojji)
    local id = chart:ChartID()
    local list, info = fojji.ChartTiles and fojji.ChartTiles(id or 0)
    if not list or not info or info.image then return end
    local first = chart.tiles and chart.tiles[1]
    if not first then return end
    local loaded = first:SetTexture(list[1], nil, nil, "TRILINEAR")
    first:SetTexCoord(0, 1, 0, 1)
    local dj = DJ()
    local fl = dj and djFloorByMapID(dj, id)
    local named = fl and fl.tiles and GetFileIDFromPath and GetFileIDFromPath(fl.tiles .. "1")
    if loaded ~= false and not (fl and fl.tiles and GetFileIDFromPath and not named) then return end
    local copy = fl and dj.MapArtCopy and dj.MapArtCopy(fl)
    for i = 2, #chart.tiles do chart.tiles[i]:Hide() end
    first:ClearAllPoints()
    first:SetPoint("TOPLEFT", chart.art, "TOPLEFT", 0, 0)
    first:SetSize(chart.w * chart.zoom, chart.h * chart.zoom)
    if copy then
        first:SetTexture(copy, nil, nil, "TRILINEAR")
        first:SetTexCoord(0, 1002 / 1024, 0, 668 / 1024)
    else
        first:SetColorTexture(.42, .33, .2, 1)
        first:SetTexCoord(0, 1, 0, 1)
    end
    first:Show()
end

function DC:BuildFojji(f, fojji)
    local holder = CreateFrame("Frame", nil, f.Holder)
    holder:SetAllPoints()
    local chart = fojji.Chart.New(holder, 800)
    local drawTiles = chart.DrawTiles
    chart.DrawTiles = function(self, ...)
        drawTiles(self, ...)
        fixFojjiTiles(self, fojji)
    end
    chart.view:SetPoint("CENTER")
    chart.onRightClick = function()
        if f.Map.OpenMenu then f.Map:OpenMenu() end
    end
    chart.onBossClick = function(boss)
        if fojji.Journal and fojji.Journal.Open then fojji.Journal.Open(boss.dungeon, "overview", boss) end
    end
    f.FojjiHolder = holder
    f.Chart = chart
end

function DC:BuildDJ(f)
    local view = CreateFrame("Frame", nil, f.Holder)
    view:SetAllPoints()
    view:SetClipsChildren(true)
    view:EnableMouse(true)
    view:EnableMouseWheel(true)
    local canvas = CreateFrame("Frame", nil, view)
    view.Canvas = canvas
    view.Tiles = {}
    view.Pins = {}
    view:SetScript("OnMouseWheel", function(_, delta) DC:ZoomAt(delta > 0 and 1.25 or 0.8) end)
    view:SetScript("OnMouseDown", function(_, button)
        DC.DownX, DC.DownY = GetCursorPosition()
        if button ~= "LeftButton" then return end
        DC.DragX, DC.DragY = DC.DownX, DC.DownY
        view:SetScript("OnUpdate", function()
            local cx, cy = GetCursorPosition()
            local s = view:GetEffectiveScale()
            DC.PanX = (DC.PanX or 0) + (cx - DC.DragX) / s
            DC.PanY = (DC.PanY or 0) - (cy - DC.DragY) / s
            DC.DragX, DC.DragY = cx, cy
            DC.Dirty = true
        end)
    end)
    view:SetScript("OnMouseUp", function(_, button)
        view:SetScript("OnUpdate", nil)
        -- Route editor (#272): a click (under 4 px of movement) on the map.
        local E = Nx.DungeonRouteEditor
        if E and E:IsActive() and (button == "LeftButton" or button == "RightButton") then
            local cx, cy = GetCursorPosition()
            local s = view:GetEffectiveScale()
            local c = view.Canvas
            if abs(cx - (DC.DownX or cx)) < 4 and abs(cy - (DC.DownY or cy)) < 4 and c:GetLeft() and c:GetWidth() > 0 then
                local x = (cx / s - c:GetLeft()) / c:GetWidth()
                local y = (c:GetTop() - cy / s) / c:GetHeight()
                local fl = DC.Api and DC.Api.DUNGEON_MAPS and DC.Shown and DC.Api.DUNGEON_MAPS[DC.Shown]
                fl = fl and fl.floors and fl.floors[DC.Floor or 1]
                if fl and fl.fdr and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                    E:OnMapClick(button, fl.fdr, x, y, IsShiftKeyDown and IsShiftKeyDown())
                end
            end
            return
        end
        if button == "RightButton" and f.Map.OpenMenu then
            f.Map:OpenMenu()
        elseif button == "MiddleButton" then
            DC.Zoom, DC.PanX, DC.PanY = 1, 0, 0
            DC.Dirty = true
        end
    end)
    view:SetScript("OnHide", function() view:SetScript("OnUpdate", nil) end)
    f.DJView = view
end

function DC:ZoomAt(factor)
    local z = max(1, min(MAX_ZOOM, (self.Zoom or 1) * factor))
    local k = z / (self.Zoom or 1)
    self.PanX = (self.PanX or 0) * k
    self.PanY = (self.PanY or 0) * k
    self.Zoom = z
    self.Dirty = true
end

function DC:SetFloor(n)
    local src, api = self.Src, self.Api
    local f = self.Frame
    if not f or not src then return end
    if src == "fojji" and f.Chart then
        f.Chart:SetFloor(n)
    else
        local data = api.DUNGEON_MAPS[self:Current(src) or ""]
        if not data then return end
        n = max(1, min(#(data.floors or {}), n))
        if n ~= self.Floor then
            self.Floor = n
            self.Zoom, self.PanX, self.PanY = 1, 0, 0
        end
    end
    self.Dirty = true
end

local function tile(view, i)
    local t = view.Tiles[i]
    if not t then
        t = view.Canvas:CreateTexture(nil, "ARTWORK")
        view.Tiles[i] = t
    end
    t:ClearAllPoints()
    t:SetVertexColor(1, 1, 1)
    t:SetAlpha(1)
    t:SetDrawLayer("ARTWORK", 0)
    t:Show()
    return t
end

-- The client's minimap pictures of a floor (#272): { file, x, y, width,
-- height, 8 texture coordinates, sublevel } in pixels of the 1002x668 map.
local function drawMinimapArt(view, parts, w)
    view.MiniTiles = view.MiniTiles or {}
    local k = w / ART_W
    for i, part in ipairs(parts) do
        local t = view.MiniTiles[i]
        if not t then
            t = view.Canvas:CreateTexture(nil, "BACKGROUND")
            view.MiniTiles[i] = t
        end
        t:SetTexture(part[1], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE", "TRILINEAR")
        t:SetTexCoord(part[6], part[7], part[8], part[9], part[10], part[11], part[12], part[13])
        t:SetDrawLayer("BACKGROUND", max(-8, min(7, part[14] or 0)))
        t:SetSize(part[4] * k, part[5] * k)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", view.Canvas, "TOPLEFT", part[2] * k, -part[3] * k)
        t:Show()
    end
end

local function drawDJArt(view, dj, fl, w, h)
    for _, t in ipairs(view.Tiles) do t:Hide() end
    for _, t in ipairs(view.MiniTiles or {}) do t:Hide() end
    if fl.minimap and (not (fl.texture or fl.tiles) or Nx.DungeonRoutes and Nx.DungeonRoutes.PictureMap(fl.fdr)) then
        local back = tile(view, 1)
        back:SetAllPoints(view.Canvas)
        back:SetColorTexture(0, 0, 0, 1)
        back:SetDrawLayer("BACKGROUND", -8)
        drawMinimapArt(view, fl.minimap, w)
        return
    end
    if fl.texture then
        local t = tile(view, 1)
        t:SetAllPoints(view.Canvas)
        t:SetTexture(fl.texture)
        t:SetTexCoord(0, fl.texRight or 1, 0, fl.texBottom or 1)
        return
    end
    local fid = fl.tiles and GetFileIDFromPath and GetFileIDFromPath(fl.tiles .. "1")
    if fid then
        local size = 256 * w / ART_W
        for i = 1, 12 do
            local t = tile(view, i)
            t:SetSize(size, size)
            t:SetPoint("TOPLEFT", view.Canvas, "TOPLEFT", ((i - 1) % 4) * size, -floor((i - 1) / 4) * size)
            t:SetTexture(fl.tiles .. i)
            t:SetTexCoord(0, 1, 0, 1)
        end
        for p, patch in ipairs(fl.patches or {}) do
            local t = tile(view, 12 + p)
            t:SetDrawLayer("ARTWORK", 1)
            t:SetPoint("TOPLEFT", view.Canvas, "TOPLEFT", patch.x0 * w, -patch.y0 * h)
            t:SetPoint("BOTTOMRIGHT", view.Canvas, "TOPLEFT", patch.x1 * w, -patch.y1 * h)
            t:SetTexture(patch.tex)
            t:SetTexCoord(0, 1, 0, 1)
            t:SetAlpha(patch.alpha or 1)
        end
        return
    end
    local journal = fl.djFloor and DJ() or dj
    local copy = journal.MapArtCopy and journal.MapArtCopy(fl.djFloor or fl)
    local t = tile(view, 1)
    t:SetAllPoints(view.Canvas)
    if copy then
        t:SetTexture(copy)
        t:SetTexCoord(0, 1002 / 1024, 0, 668 / 1024)
    elseif fl.minimap then
        t:SetColorTexture(0, 0, 0, 1)
        t:SetDrawLayer("BACKGROUND", -8)
        drawMinimapArt(view, fl.minimap, w)
    else
        t:SetColorTexture(.42, .33, .2, 1)
    end
end

local PIN_BOSS = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local PIN_ENTRANCE = "Interface\\Buttons\\UI-MicroStream-Green"
local PIN_LINK = "Interface\\Buttons\\UI-MicroStream-Yellow"
local PIN_NOTE = "Interface\\GossipFrame\\AvailableQuestIcon"
local PIN_TURNIN = "Interface\\GossipFrame\\ActiveQuestIcon"
local PIN_RING = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local PIN_DEAD = "Interface\\RaidFrame\\ReadyCheck-NotReady"

local function pin(view, i)
    local p = view.Pins[i]
    if not p then
        p = CreateFrame("Button", nil, view.Canvas)
        -- Boss pins: a round portrait in a colored ring, as in the game's
        -- dungeon journal; the ring and the mark stay hidden on other pins.
        p.Ring = p:CreateTexture(nil, "BORDER")
        p.Ring:SetTexture(PIN_RING)
        p.Ring:SetPoint("TOPLEFT", -3, 3)
        p.Ring:SetPoint("BOTTOMRIGHT", 3, -3)
        p.Icon = p:CreateTexture(nil, "ARTWORK")
        p.Icon:SetAllPoints()
        p.Dead = p:CreateTexture(nil, "OVERLAY")
        p.Dead:SetTexture(PIN_DEAD)
        p.Dead:SetPoint("BOTTOMRIGHT", 4, -4)
        p.Num = p:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        p.Num:SetPoint("BOTTOMRIGHT", 4, -2)
        p.Label = p:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        p.Label:SetPoint("RIGHT", p, "LEFT", -4, 0)
        p:SetScript("OnEnter", function(self) showTip(self, self.Tip) end)
        p:SetScript("OnLeave", hideTip)
        p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        p:SetScript("OnClick", function(self, button)
            local E = Nx.DungeonRouteEditor
            if self.EditRef and E and E:IsActive() then
                E:OnPinClick(self.EditRef, button)
            elseif self.ToFloor and button == "LeftButton" then
                DC:SetFloor(self.ToFloor)
            end
        end)
        view.Pins[i] = p
    end
    p:Show()
    return p
end

local function floorLabel(dj, data, n)
    local fl = data.floors and data.floors[n]
    local DG = Nx.DungeonGuide
    return fl and (fl.label or DG and DG.FloorName(fl)) or djFloorLabel(dj, n)
end

-- The chart's bosses in its order (the run order), with the kills seen.
function DC.BossList(dj, data)
    local DG = Nx.DungeonGuide
    local list = {}
    for i, b in ipairs(data.bosses or {}) do
        local npc = b.npc or DC.NpcByName(dj, b.name)
        local name = b.npc and DG and DG.BossName(b.npc) or djBoss(dj, b.name)
        local killed = DG and DG:IsKilled(name, npc) or false
        for _, alt in ipairs(b.alts or {}) do killed = killed or DG and DG:IsKilled(nil, alt) or false end
        list[i] = { name = name, npc = npc, alts = b.alts, floor = b.floor or 1, x = b.x, y = b.y, killed = killed }
    end
    return list
end

-- ForeverDungeonJournal's chart names its bosses only; its journal data
-- (DB[dungeon].bosses: name, npcID, aliases) gives the npc id, which the
-- portraits and the kill check need. Built once, by lower-case name.
local npcByName
function DC.NpcByName(dj, name)
    if type(name) ~= "string" then return nil end
    if not npcByName then
        local db = dj and type(dj.DB) == "table" and dj.DB
        if not db then return nil end
        npcByName = {}
        for _, dungeon in pairs(db) do
            for _, boss in ipairs(type(dungeon) == "table" and dungeon.bosses or {}) do
                if type(boss.npcID) == "number" then
                    if type(boss.name) == "string" then npcByName[boss.name:lower()] = boss.npcID end
                    for _, alias in ipairs(boss.aliases or {}) do
                        if type(alias) == "string" then npcByName[alias:lower()] = boss.npcID end
                    end
                end
            end
        end
    end
    return npcByName[name:lower()]
end

-- Lines from the entrance through the bosses of this floor, in order. The
-- leg to the next boss alive stands out; legs already walked are dimmed.
-- Straight lines: no position or path data exists inside the dungeon.
function DC.RouteLegs(data, bosses, floorN)
    local nextBoss = Nx.DungeonGuide and Nx.DungeonGuide.NextBoss(bosses)
    local points = {}
    local entrances = data.entrances or (data.entrance and { data.entrance }) or {}
    for _, e in ipairs(entrances) do
        if (e.floor or 1) == floorN and e.x and e.y then
            points[1] = { x = e.x, y = e.y }
            break
        end
    end
    for i, b in ipairs(bosses) do
        if b.floor == floorN and b.x and b.y then points[#points + 1] = { x = b.x, y = b.y, boss = i } end
    end
    local legs = {}
    for i = 2, #points do
        local to = points[i].boss
        local state = "ahead"
        if not nextBoss or to < nextBoss then
            state = "done"
        elseif to == nextBoss then
            state = "next"
        end
        legs[#legs + 1] = { x1 = points[i - 1].x, y1 = points[i - 1].y, x2 = points[i].x, y2 = points[i].y, state = state }
    end
    return legs
end

local LEG_STYLE = {
    done = { .5, .5, .5, .45, 2 },
    next = { .25, 1, .25, .95, 4 },
    ahead = { 1, .82, 0, .6, 2 },
    side = { .4, .8, 1, .55, 1.5 },
}

local function drawRoute(view, legs, w, h)
    view.Lines = view.Lines or {}
    for _, line in ipairs(view.Lines) do line:Hide() end
    if not view.Canvas.CreateLine then return end
    for i, leg in ipairs(legs) do
        local line = view.Lines[i]
        if not line then
            line = view.Canvas:CreateLine(nil, "OVERLAY")
            view.Lines[i] = line
        end
        local s = LEG_STYLE[leg.state]
        line:SetColorTexture(s[1], s[2], s[3], s[4])
        line:SetThickness(s[5])
        line:SetStartPoint("TOPLEFT", view.Canvas, leg.x1 * w, -leg.y1 * h)
        line:SetEndPoint("TOPLEFT", view.Canvas, leg.x2 * w, -leg.y2 * h)
        line:Show()
    end
end

local PIN_QUEST = {
    turnin = PIN_TURNIN,
    start = PIN_NOTE,
    item = "Interface\\Icons\\INV_Misc_Bag_08",
}

local function drawDJPins(view, dj, data, floorN, w, h, scale, bosses, quests, extras)
    for _, p in ipairs(view.Pins) do p:Hide() end
    local n = 0
    local size = max(14, min(26, 18 * scale))
    local function add(tex, x, y, tip, num, toFloor, color, grow)
        n = n + 1
        local p = pin(view, n)
        p.EditRef = nil
        -- tex false keeps the boss portrait already drawn on this pin.
        if tex ~= false then
            p.Icon:SetTexture(tex)
            p.PortraitNpc, p.PortraitOK = nil, nil
        end
        p.Icon:SetDesaturated(color == false)
        if color then p.Icon:SetVertexColor(color[1], color[2], color[3]) else p.Icon:SetVertexColor(1, 1, 1) end
        p:SetAlpha(color == false and .55 or 1)
        p.Num:SetText(num or "")
        p.Tip = tip
        p.ToFloor = toFloor
        p:SetSize(size * (grow or 1), size * (grow or 1))
        p:ClearAllPoints()
        p:SetPoint("CENTER", view.Canvas, "TOPLEFT", x * w, -y * h)
        p.Ring:Hide()
        p.Dead:Hide()
        p.Label:SetText("")
        p.Icon:SetAlpha(1)
        return p
    end
    local DG = Nx.DungeonGuide
    for i, b in ipairs(bosses) do
        if b.floor == floorN and b.x and b.y then
            local state = DG and DG.BossState(bosses, i) or "alive"
            local tip = { b.name, state == "killed" and L["Killed"] or state == "next" and L["Next boss"] or nil }
            local old = view.Pins[n + 1]
            local keep = old and old.PortraitOK and old.PortraitNpc == b.npc
            -- false keeps the portrait already on the pin. The and/or form of
            -- this choice always gave PIN_BOSS: each redraw swapped the
            -- portrait for the skull, so the icons blinked on zoom and clicks.
            local tex = PIN_BOSS
            if keep then tex = false end
            if b.note then tip[#tip + 1] = b.note end
            local p = add(tex, b.x, b.y, tip, nil, nil, nil, state == "next" and 1.9 or 1.6)
            p.EditRef = b.editRef
            if not keep then
                p.PortraitNpc = b.npc
                p.PortraitOK = DG and b.npc and DG.SetBossPortrait(p.Icon, b.npc) or false
            end
            if p.PortraitOK then
                local ring = DG.RING[state]
                p.Ring:SetVertexColor(ring[1], ring[2], ring[3])
                p.Ring:Show()
            else
                p.Num:SetText(i)          -- no portrait: numbered skull as before
            end
            p.Icon:SetDesaturated(state == "killed")
            p.Icon:SetAlpha(state == "killed" and .6 or 1)
            p:SetAlpha(1)
            if state == "killed" then
                p.Dead:SetSize(size * .8, size * .8)
                p.Dead:Show()
            end
        end
    end
    local entrances = data.entrances or (data.entrance and { data.entrance }) or {}
    for _, e in ipairs(entrances) do
        if (e.floor or 1) == floorN and e.x and e.y then
            local label = djText(dj, e.labelKey or "MAP_ENTRANCE") or L["Entrance"]
            local p = add(PIN_ENTRANCE, e.x, e.y, { label }, nil, nil, e.color)
            p.Label:SetText(label)
        end
    end
    for _, t in ipairs(data.transitions or {}) do
        if (t.floor or 1) == floorN and t.x and t.y then
            local label = t.labelKey and djText(dj, t.labelKey, t.to) or (t.to and floorLabel(dj, data, t.to))
            add(t.to and PIN_LINK or PIN_NOTE, t.x, t.y, { label or "" }, nil, t.to)
        end
    end
    for _, t in ipairs(data.turnins or {}) do
        if (t.floor or 1) == floorN and t.x and t.y then
            add(PIN_TURNIN, t.x, t.y, { t.npc or "" })
        end
    end
    for _, q in ipairs(quests or {}) do
        add(PIN_QUEST[q.kind], q.x, q.y, { q.tip })
    end
    -- Route stops other than bosses, notes and floor links (#272).
    for _, e in ipairs(extras or {}) do
        local p = add(e.tex, e.x, e.y, e.tip, e.num, e.toFloor, e.color, e.grow)
        p.EditRef = e.editRef
        if e.label then p.Label:SetText(e.label) end
    end
end

local PIN_OPTIONAL = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
local PIN_RARE = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_3"
DC.PIN_NOTE, DC.PIN_LINK = PIN_NOTE, PIN_LINK

-- The active route of dungeon `key` on chart floor floorN: its bosses (for
-- the boss pins and the guide panel, floor = chart index), the other pins
-- and the lines.
function DC.RouteView(key, data, floorN)
    local R = Nx.DungeonRoutes
    local route = R:ActiveRoute(key)
    local fl = data.floors[floorN]
    if not route or not fl then return nil end
    local killed, bosses, extras = {}, {}, {}
    local labels = R.StopLabels(route)
    local editing = Nx.DungeonRouteEditor and Nx.DungeonRouteEditor:IsEditing(key, route)
    for i, stop in ipairs(route.stops or {}) do
        killed[i] = R:StopKilled(stop)
        local name = R:StopName(stop)
        local note = R.Loc(stop, "note")
        if stop.kind == "boss" then
            bosses[#bosses + 1] = { name = name, npc = DC.NpcByName(DJ(), stop.name), floor = DC.FloorIndex(data, stop.floor) or 0,
                x = stop.x, y = stop.y, killed = killed[i], note = note, editRef = editing and { kind = "stop", index = i } or nil }
        elseif stop.floor == fl.fdr then
            local tip = { name, killed[i] and L["Killed"] or nil, note }
            extras[#extras + 1] = { tex = stop.kind == "rare" and PIN_RARE or PIN_OPTIONAL, x = stop.x, y = stop.y,
                tip = tip, num = labels[i], color = killed[i] and false or nil, grow = 1.1,
                editRef = editing and { kind = "stop", index = i } or nil }
        end
    end
    for i, note in ipairs(route.notes or {}) do
        if note.floor == fl.fdr then
            extras[#extras + 1] = { tex = PIN_NOTE, x = note.x, y = note.y, tip = { R.Loc(note, "text") or "" },
                editRef = editing and { kind = "note", index = i } or nil }
        end
    end
    for _, link in ipairs(route.links or {}) do
        local to = DC.FloorIndex(data, link.to)
        if link.floor == fl.fdr and to then
            local label = (data.floors[to].label or format("%s %d", LEVEL, to))
            extras[#extras + 1] = { tex = PIN_LINK, x = link.x, y = link.y, tip = { label }, toFloor = to }
        end
    end
    return { route = route, bosses = bosses, extras = extras, legs = R.Legs(route, fl.fdr, killed, editing) }
end

-- The room the player is in, glowing on the chart: one thick line along
-- each box of the room on this floor (ForeverDungeonRoutes' Rooms.lua).
local function drawRoom(view, room, floor, w)
    view.RoomLines = view.RoomLines or {}
    for _, line in ipairs(view.RoomLines) do line:Hide() end
    if not room or not view.Canvas.CreateLine then return end
    local k = w / ART_W
    local n = 0
    for _, box in ipairs(room.boxes or {}) do
        if box[1] == floor then
            n = n + 1
            local line = view.RoomLines[n]
            if not line then
                line = view.Canvas:CreateLine(nil, "BORDER")
                line:SetColorTexture(1, .82, 0, .28)
                view.RoomLines[n] = line
            end
            local cx, cy = box[2] * w, box[3] * w * ART_H / ART_W
            local half = box[4] * k / 2
            local dx, dy = math.cos(box[6]) * half, math.sin(box[6]) * half
            line:SetStartPoint("TOPLEFT", view.Canvas, cx - dx, -(cy - dy))
            line:SetEndPoint("TOPLEFT", view.Canvas, cx + dx, -(cy + dy))
            line:SetThickness(max(2, box[5] * k))
            line:Show()
        end
    end
end

-- The MapUtils floor (DungeonPins.lua) drawn by this chart floor: its own
-- for MapUtils' art; for ForeverDungeonJournal's, the one of the same game
-- map, else of the same position when the current dungeon has as many
-- floors in both. Its quest pins are placed on the art as they are: both
-- draw the game's map layout.
function DC.PinKey(data, floorN, here)
    local fl = data.floors and data.floors[floorN]
    if not fl then return nil end
    if fl.key then return fl.key end
    local P = Nx.DungeonPins
    if fl.uiMapID and P and P.pins[tostring(fl.uiMapID)] then return tostring(fl.uiMapID) end
    local floors = here and here.data and here.data.floors
    if floors and #floors == #data.floors and floors[floorN] then return floors[floorN].key end
end

function DC:UpdateDJ(f, dj, name, W, H)
    if not f.DJView then self:BuildDJ(f) end
    local view = f.DJView
    view:Show()
    if f.FojjiHolder then f.FojjiHolder:Hide() end
    local data = dj.DUNGEON_MAPS[name]
    local floors = data.floors or {}
    if self.Shown ~= name then
        self.Shown = name
        self.Floor = dj.SavedMapFloor and dj.SavedMapFloor(name, data) or 1
        self.Zoom, self.PanX, self.PanY = 1, 0, 0
    end
    -- A new room the game names: its floor (#272). A floor chosen by hand
    -- stays until the next room.
    local R = Nx.DungeonRoutes
    if dj.isRoutes and R and self.RoomSeen ~= R.RoomVersion then
        self.RoomSeen = R.RoomVersion
        local room = not self.Browse and R:Room()
        local idx = room and DC.FloorIndex(data, R.RoomMainFloor(room))
        if idx and idx ~= self.Floor then
            self.Floor = idx
            self.Zoom, self.PanX, self.PanY = 1, 0, 0
        end
    end
    local floorN = max(1, min(#floors, self.Floor or 1))
    self.Floor = floorN
    local fl = floors[floorN]
    if not fl then return end

    local fit = min(W / ART_W, H / ART_H)
    local zoom = self.Zoom or 1
    local cw, ch = ART_W * fit * zoom, ART_H * fit * zoom
    local maxX, maxY = max(0, (cw - W) / 2), max(0, (ch - H) / 2)
    self.PanX = max(-maxX, min(maxX, self.PanX or 0))
    self.PanY = max(-maxY, min(maxY, self.PanY or 0))
    view.Canvas:SetSize(cw, ch)
    view.Canvas:ClearAllPoints()
    view.Canvas:SetPoint("CENTER", view, "CENTER", self.PanX, -self.PanY)
    drawDJArt(view, dj, fl, cw, ch)
    local rv = dj.isRoutes and DC.RouteView(name, data, floorN)
    local bosses = rv and rv.bosses or DC.BossList(dj, data)
    drawRoute(view, rv and rv.legs or DC.RouteLegs(data, bosses, floorN), cw, ch)
    drawRoom(view, rv and not self.Browse and R:Room() or nil, fl.fdr, cw)
    local DG = Nx.DungeonGuide
    local here = DG and not self.Browse and DG:Here()
    -- Not browsing: the chart shows the dungeon the player is in.
    local quests = DG and DG:FloorPins(DC.PinKey(data, floorN, here or nil))
    drawDJPins(view, dj, data, floorN, cw, ch, fit * zoom, bosses, quests, rv and rv.extras)
    if not rv then self:ShareBosses(bosses) end

    local title = djName(dj, name)
    if rv and #R:Routes(name) > 1 then title = title .. "  |cffffd100" .. R:RouteName(rv.route) .. "|r" end
    if #floors > 1 then title = title .. "  |cff9d9d9d" .. floorLabel(dj, data, floorN) end
    f.RouteBtn:SetShown(rv and true or false)
    if Nx.DungeonRouteEditor then Nx.DungeonRouteEditor:UpdateBar(f, rv and name) end
    f.Title:SetText(title)
    f.Prev:SetShown(#floors > 1)
    f.Next:SetShown(#floors > 1)
    f.Prev:SetEnabled(floorN > 1)
    f.Next:SetEnabled(floorN < #floors)
end

function DC:UpdateFojji(f, fojji, d, W, H)
    if not f.Chart then self:BuildFojji(f, fojji) end
    f.FojjiHolder:Show()
    if f.DJView then f.DJView:Hide() end
    f.Chart:Resize(W, H)
    if self.Shown ~= d then
        self.Shown = d
        f.Chart:SetDungeon(d, fojjiFloor(fojji, d))
    end
    f.Title:SetText(fojjiTitle(fojji, d))
    f.Prev:Hide()
    f.Next:Hide()
    local runs = fojji.Runs
    local bosses = {}
    for _, boss in ipairs(d.bosses or {}) do
        if not boss.rare and type(boss.name) == "string" then
            bosses[#bosses + 1] = { name = boss.name, floor = boss.f or 1,
                killed = runs and runs.Killed and runs.Killed(boss) and true or false }
        end
    end
    self:ShareBosses(bosses)
end

-- The boss list of the dungeon the player is in goes to the guide panel.
function DC:ShareBosses(bosses)
    local DG = Nx.DungeonGuide
    local here = DG and not self.Browse and DG:Here()
    if here then DG:SetChartBosses(here.id, bosses) end
end

-- The chart for the dungeon the player is in, else the one being browsed:
-- the preferred addon's, else MapUtils' when only it has this dungeon.
function DC:Source()
    local src, api = source()
    local value = src and self:Current(src)
    if not value and src ~= "mu" and not self.Browse then
        local mu = MU()
        local muValue = mu and self:Current("mu")
        if muValue then src, api, value = "mu", mu, muValue end
    end
    return src, api, value
end

-- Inside an instance that no source knew when the zone events fired (the
-- dungeon add-on or the route data answered late), the chart never opened
-- until the next zone change and the dungeon had to be picked by hand.
-- While the map is drawn there, look again every RETRY_SECS (#316).
local RETRY_SECS = 2
function DC:RetryRefresh()
    if self.Browse or not prefs().DungeonChartAuto then return end
    local here = self.Here
    if here and (here.routes or here.dj or here.fojji or here.mu) then return end
    local R = Nx.DungeonRoutes
    if not (R and R.InstanceID and R.InstanceID()) then return end
    local now = GetTime()
    if self.RetryAt and now < self.RetryAt then return end
    self.RetryAt = now + RETRY_SECS
    -- the route data loads on entering; it was skipped if the game did not
    -- report the instance yet at that moment (one more try per entry)
    if not self.LoadRetried and R.IsLoaded and not R:IsLoaded() and R.Load then
        self.LoadRetried = true
        R.LoadTried = nil
        R:Load()
    end
    self:Refresh()
end
-- end RetryRefresh

function DC:Update(map)
    if map ~= Nx.Map:GetMap(1) then return end
    local src, api, value = self:Source()
    self.Src, self.Api = src, api
    local frame = self.Frame
    if not value then
        self:RetryRefresh()
        if frame and frame:IsShown() then
            frame:Hide()
            hideTip()
        end
        return
    end
    if not frame then
        frame = self:Build(map)
        self.Frame = frame
        self.Dirty = true
    end
    -- In an instance without a game map, the guide panel takes the right
    -- side (DungeonGuide.lua) and UnmappedInstance.lua sets the level.
    local unmapped = map.UInstViewActive
    local W, H = (map.MapW or 0) - (unmapped and map.UInstPanelW or 0), map.MapH or 0
    if W <= BAR_H or H <= BAR_H * 2 then
        frame:Hide()
        return
    end
    if not frame:IsShown() then
        frame:Show()
        self.Dirty = true
    end
    local level = unmapped and 0 or (map.Level or map.Frm:GetFrameLevel()) + 60
    local sig = format("%s|%d|%d|%d", src, W, H, level)
    if sig ~= self.Sig then
        self.Sig = sig
        self.Dirty = true
        if not unmapped then
            frame:SetFrameLevel(level)
            frame.Bar:SetFrameLevel(level + 50)
        end
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", map.Frm, "TOPLEFT", map.PadX or 0, -(map.TitleH or 0))
        frame:SetSize(W, H)
    end
    local DG = Nx.DungeonGuide
    if DG and DG.Version ~= self.KillVersion then
        self.KillVersion = DG.Version
        self.Dirty = true
    end
    if value ~= self.Shown then self.Dirty = true end
    if not self.Dirty then return end
    self.Dirty = nil
    if src == "fojji" then
        self:UpdateFojji(frame, api, value, W, H - BAR_H)
    else
        self:UpdateDJ(frame, api, value, W, H - BAR_H)
    end
end

function DC:IsActive()
    return self.Frame and self.Frame:IsShown() or false
end

function DC:AddMenu(menu, parentFrm)
    local hasFojji = loadable("FojjiCore_DungeonJournal") or Fojji() ~= nil
    local hasDJ = loadable("ForeverDungeonJournal") or DJ() ~= nil
    local hasRoutes = loadable(Nx.DungeonRoutes and Nx.DungeonRoutes.ADDON or "Carbonite.Dungeons") or Routes() ~= nil
    if not (hasFojji or hasDJ or hasRoutes or MU()) then return end
    local sub = Nx.Menu:Create(parentFrm, 240)
    menu:AddSubMenu(sub, L["Dungeon Maps..."])
    local item = sub:AddItem(0, L["Show In Dungeons"], function() DC.Dirty = true end)
    item:SetChecked(prefs(), "DungeonChartAuto")
    sub:AddItem(0, L["Choose Dungeon..."], function() DC:OpenPicker() end)
    if hasRoutes then
        sub:AddItem(0, L["Dungeon Routes..."], function() DC:OpenRouteMenu() end)
    end
    if hasFojji and hasDJ then
        local use = sub:AddItem(0, L["Use DungeonJournal Maps"], function()
            DC.Browse, DC.Shown, DC.Floor, DC.Sig = nil, nil, nil, nil
            DC.Dirty = true
        end)
        use:SetChecked(prefs(), "DungeonChartUseDJ")
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:SetScript("OnEvent", function()
    DC.LoadRetried, DC.RetryAt = nil, nil
    C_Timer.After(0, function() DC:Refresh() end)
    C_Timer.After(2, function() DC:Refresh() end)
end)
