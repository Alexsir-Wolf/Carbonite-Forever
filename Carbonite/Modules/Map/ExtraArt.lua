-- Carbonite | Modules / Map / ExtraArt
-- Art the client's continent maps lack (Nx.MapExtraArt, per flavor), drawn
-- over the continent art like its tiles: one layer per map window, chopped
-- at the window edge, with the addon's mask so only the land shows (#252).
--
--   ExtraArt:Rect(map, art)    Carbonite world x, y, width, height
--   ExtraArt:Move(map, level)  place every available art, at frame level
--   ExtraArt:Hide(map)         hide this map's art
--
-- Placement: Carbonite world units are 5 yards with x west to east and y
-- north to south (NxMapData.lua: X = -Region_4 / 5, Y = -Region_3 / 5).

local Carbonite = _G.Carbonite

local ExtraArt = {}
Carbonite.Modules.Map.ExtraArt = ExtraArt

local WRAP = "CLAMPTOBLACKADDITIVE"

local function addonLoaded(name)
    local api = _G.C_AddOns
    if api and api.IsAddOnLoaded then return api.IsAddOnLoaded(name) and true or false end
    return _G.IsAddOnLoaded and _G.IsAddOnLoaded(name) and true or false
end

local function arts()
    local Nx = _G.Nx
    return Nx and Nx.MapExtraArt or {}
end

function ExtraArt:Rect(map, art)
    local _, cx, cy = map:GetWorldContinentInfo(art.cont)
    if not cx then return end
    local minX, maxX, minY, maxY = art.region[1], art.region[2], art.region[3], art.region[4]
    return cx - maxY / 5, cy - maxX / 5, (maxY - minY) / 5, (maxX - minX) / 5
end

-- The layer of one art on one map, built once: tiles and mask on the same frame.
local function layer(map, index, art)
    map.ExtraArtFrms = map.ExtraArtFrms or {}
    local holder = map.ExtraArtFrms[index]
    if holder ~= nil then return holder or nil end

    local f = CreateFrame("Frame", nil, map.Frm)
    map.ExtraArtFrms[index] = f
    f:SetAllPoints(map.Frm)
    f:EnableMouse(false)
    if not f.CreateMaskTexture then
        -- Without a mask the picture's border would cover the sea around it.
        f:Hide()
        map.ExtraArtFrms[index] = false
        return nil
    end

    local mask = f:CreateMaskTexture()
    mask:SetTexture(art.mask, WRAP, WRAP)
    f.mask = mask
    f.tiles = {}
    for i, file in ipairs(art.files) do
        local t = f:CreateTexture(nil, "ARTWORK")
        t:SetTexture(file)
        t:SetSnapToPixelGrid(false)
        t:SetTexelSnappingBias(0)
        t:AddMaskTexture(mask)
        f.tiles[i] = t
    end
    return f
end

local function place(map, f, art, wx, wy, ww, wh)
    local scale = map.ScaleDraw
    local clipW, clipH, titleH = map.MapW, map.MapH, map.TitleH or 0
    local x = (wx - map.MapPosXDraw) * scale + clipW / 2
    local y = (wy - map.MapPosYDraw) * scale + clipH / 2
    local w, h = ww * scale, wh * scale
    if x >= clipW or y >= clipH or x + w <= 0 or y + h <= 0 then
        return false
    end

    f.mask:ClearAllPoints()
    f.mask:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y - titleH)
    f.mask:SetSize(w, h)

    local tile, lw, lh = art.tile, art.layerWidth, art.layerHeight
    local cols = math.ceil(lw / tile)
    local bw, bh = w * tile / lw, h * tile / lh
    for i, t in ipairs(f.tiles) do
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        local tx1, ty1 = 0, 0
        local tx2 = math.min(tile, lw - col * tile) / tile
        local ty2 = math.min(tile, lh - row * tile) / tile

        local vx0 = x + col * bw
        local vx1, vx2 = vx0, vx0 + bw * tx2
        if vx1 < 0 then vx1 = 0; tx1 = -vx0 / bw end
        if vx2 > clipW then vx2 = clipW; tx2 = (clipW - vx0) / bw end

        local vy0 = y + row * bh
        local vy1, vy2 = vy0, vy0 + bh * ty2
        if vy1 < 0 then vy1 = 0; ty1 = -vy0 / bh end
        if vy2 > clipH then vy2 = clipH; ty2 = (clipH - vy0) / bh end

        if vx2 - vx1 <= 0 or vy2 - vy1 <= 0 then
            t:Hide()
        else
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", f, "TOPLEFT", vx1, -vy1 - titleH)
            t:SetSize(vx2 - vx1, vy2 - vy1)
            t:SetTexCoord(tx1, tx2, ty1, ty2)
            t:Show()
        end
    end
    return true
end

function ExtraArt:Move(map, level)
    for index, art in ipairs(arts()) do
        local f = map.ExtraArtFrms and map.ExtraArtFrms[index]
        local wx, wy, ww, wh
        if addonLoaded(art.addon) then
            wx, wy, ww, wh = self:Rect(map, art)
        end
        if wx then f = layer(map, index, art) end
        if f then
            if wx and place(map, f, art, wx, wy, ww, wh) then
                f:SetFrameLevel(level)
                f:Show()
            else
                f:Hide()
            end
        end
    end
end

function ExtraArt:Hide(map)
    for _, f in pairs(map.ExtraArtFrms or {}) do
        if f then f:Hide() end
    end
end
