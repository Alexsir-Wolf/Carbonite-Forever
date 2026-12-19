-- Carbonite | Modules / Map / Renderer
-- Per-frame walk that stamps icon-pool frames for every visible Pin
-- across every Layer. Replaces the old Nx.Map:UpdateIcons body which
-- walked Nx.Map.Data[<type>][n] for every iconType.
--
-- Three legacy draw modes preserved:
--   ZP  Zone point     — coords are zone-relative, ClipFrameZ stamps
--   WP  World point    — coords are world-space, ClipFrameByMapType
--                        stamps; this is the path 99% of icons use
--   ZR  Zone rect      — area highlight, ClipFrameTL stamps
--
-- Per-class metadata (drawMode, W, H, Tex, Alpha, etc.) lives on the
-- Pin class (see Pin.lua); per-instance overrides live on each pin.
-- Renderer hoists the class fields once per layer to keep the inner
-- pin loop tight.

local Carbonite = _G.Carbonite
local Pin = Carbonite.Modules.Map.Pin
local Layer = Carbonite.Modules.Map.Layer
local IconStyle = Carbonite.Modules.Map.IconStyle
local L = LibStub("AceLocale-3.0"):GetLocale("Carbonite")

local Renderer = {}
Carbonite.Modules.Map.Renderer = Renderer

local strbyte, abs, max = strbyte, math.abs, math.max
local pairs, type = pairs, type
local GetTime = GetTime

-- Texture/atlas dispatch. Strings may be either `atlas:<name>` or a
-- regular texture path; numbers are FileDataIDs (HandyNotes plugins
-- commonly hand those out). Detection is inline because pin
-- instances are pooled — a cache on the pin would survive Release
-- and mis-route the next user of the same pin.
local function applyTexture(tex, fTex, color, c2rgb)
    local t = type(tex)
    if t == "string" then
        if tex:sub(1, 6) == "atlas:" then
            fTex:SetAtlas(tex:sub(7))
        else
            fTex:SetTexture(tex)
            -- Item icons: Blizzard atlas or round, not the square frame (#247).
            if IconStyle then IconStyle:Apply(tex, fTex) end
        end
        if color then fTex:SetVertexColor(c2rgb(color)) end
        return true
    elseif t == "number" then
        fTex:SetTexture(tex)            -- FileDataID
        if color then fTex:SetVertexColor(c2rgb(color)) end
        return true
    end
    return false
end

local function clipFn(map, kind)
    if kind == "z"    then return map.ClipFrameZ end
    if kind == "w"    then return map.ClipFrameW end
    if kind == "chop" then return map.ClipFrameWChop end
    if kind == "tl"   then return map.ClipFrameTL end
    return map.ClipFrameByMapType  -- "map" / default
end

local function computeDockMinimapRect(map, cls)
    if not cls.noDockMinimap then return nil end
    if not (map.MMOwn and map.MMZoomType == 0) then return nil end
    local mm = Nx.db.profile.MiniMap
    local mmSz = 140 * map.MMFScale
    local clipW, clipH = map.MapW, map.MapH
    local mmX = mm.DockRight and (clipW - mmSz) or 0
    local mmY = mm.DockBottom and (clipH - mmSz) or 0
    local x1 = mmX + (mm.DXO or 0)
    local y1 = mmY + (mm.DYO or 0)
    return x1, y1, x1 + mmSz, y1 + mmSz
end

-- instCanvas: the instance canvas is in use (settled once per layer).
local function isHiddenByDockMM(mmSX1, mmSY1, mmSX2, mmSY2,
                                iconX, iconY, offY, map, clipW, clipH, scaleDraw,
                                instCanvas)
    if not mmSX1 then return false end
    local sx, sy
    if instCanvas then
        local canvas, canvasWidth, canvasHeight = map:GetInstanceMapCanvas()
        if not canvas then return false end
        local zoneX, zoneY = map:GetZonePos(map.MapId, iconX, iconY + offY)
        sx = zoneX * .01 * canvasWidth
        sy = zoneY * .01 * canvasHeight
    else
        sx = (iconX - map.MapPosXDraw) * scaleDraw + clipW * .5
        sy = ((iconY + offY) - map.MapPosYDraw) * scaleDraw + clipH * .5
    end
    return sx >= mmSX1 and sx <= mmSX2 and sy >= mmSY1 and sy <= mmSY2
end

-- Persistent provider pins can outlive a zone transition by one render pass.
-- When the player is in an instance, reject static pins whose recorded source
-- map does not belong to the active dungeon/raid/delve map family. Dynamic
-- pins without source-map metadata retain their existing behavior.
-- Outside an instance every pin is relevant: callers resolve that once per
-- layer with needsMapCheck instead of asking for each pin (#339).
local function needsMapCheck(map)
    if not map.IsMapRelevantToInstance then return false end
    if not map.IsInstanceDisplayContext then return true end
    return map:IsInstanceDisplayContext(map.UpdateMapID or map.MapId)
end

local function isPinMapRelevant(map, pin)
    local sourceMapID = pin.mapID or pin.MapId
    if sourceMapID and map.IsMapRelevantToInstance then
        return map:IsMapRelevantToInstance(
            sourceMapID,
            map.UpdateMapID or map.MapId
        )
    end
    return true
end

-- Instance state of the map being drawn, settled once per Render: each
-- question goes through several map API calls (MapIDs:IsInstanceMap), and
-- it was asked for every registered layer, empty ones included (#339).
local drawInstUpdate, drawInstRMap, drawInstCanvas = false, false, false

-- Decide per-class Enabled state for this frame (legacy parity:
-- guide vs non-guide gate, atScale gate, instance-map override).
local function computeEnabled(cls, layer, drawNonGuide, map)
    if not layer.visible then return false, nil end
    -- "!" prefix OR cls.alwaysShow == user content that ignores the
    -- guide-mode gate. The Notes layer is named "Note"
    -- (no "!" prefix) because clicks route by FavData, not layer name;
    -- alwaysShow restores the legacy "!Fav" always-on behaviour.
    local enabled = drawNonGuide or cls.alwaysShow or strbyte(layer.name, 1) == 33
    if cls.enabled == false then enabled = false end
    if cls.atScale and map.ScaleDraw < cls.atScale then enabled = false end
    local frameLvl = cls.frameLvl
    if drawInstUpdate and map.CurOpts.NXInstanceMaps then
        enabled = true
        frameLvl = 20
    end
    return enabled, frameLvl
end

-- Icons that did not change stay as they are (#246) -------------------------
-- Every map update rewinds the static frame pool (ResetIcons) and each layer
-- stamped its pins again: frame, clip, texture, colour, about ten API calls a
-- pin, 64% of the map's time with the big map open and still. A WP/ZP/ZR
-- layer now keeps its frames when they hold exactly what it would stamp:
--   * Render ran in the previous update (map.IconPass, counted by ResetIcons);
--   * the layer starts at the same pool slot and ended within RETAIN_MAX_SLOT
--     (past 1500 frames the pool reuses its last frame);
--   * the view is the previous update's, not tilted, not on the instance
--     canvas and not being dragged;
--   * the class and every pin field that goes into the stamp are the same,
--     compared field by field, so a pin changed in place is caught;
--   * nothing in the layer depends on time (alphaNear, onStamp, a colour
--     table that can change in place);
--   * it was stamped less than RETAIN_REFRESH seconds ago.
-- Line layers (paths), the route and the producers outside Render are not
-- touched. The snapshot is taken only once the view is still, so dragging
-- and zooming cost what they did.
local RETAIN_REFRESH = 1
local RETAIN_MAX_SLOT = 1500
local PIN_STRIDE = 20
local VIEW_N = 29
local retainOn = true
local retained = setmetatable({}, { __mode = "k" })   -- map -> state
-- Gather frames stamped by the layer being drawn, so a skipped layer can
-- register the same frames over the minimap again.
local collect

-- Fills st.cur with what places the icons; true when it equals the
-- previous update's view.
local function sameView(st, map, drawNonGuide, wpMin)
    local mm = Nx.db.profile.MiniMap
    local opts = map.CurOpts
    local v = st.cur
    v[1], v[2], v[3], v[4], v[5] = map.ScaleDraw, map.MapPosXDraw, map.MapPosYDraw, map.MapW, map.MapH
    v[6], v[7], v[8], v[9], v[10] = map.TitleH, map.IconScale, map.IconNavScale, map.Level, map.MapId
    v[11], v[12], v[13] = map.UpdateMapID, map.RMapId, map.DungeonLevel
    v[14], v[15], v[16] = map:GetCurrentMapDungeonLevel(), map.Win and map.Win:IsSizeMax(),
        map:GetCurrentMapAreaID()
    v[17], v[18], v[19], v[20] = wpMin, Nx.db.profile.Map.InstanceScale, drawInstUpdate, drawInstRMap
    v[21], v[22], v[23], v[24], v[25] = opts and opts.NXInstanceMaps, drawNonGuide,
        map.MMOwn, map.MMZoomType, map.MMFScale
    v[26], v[27], v[28], v[29] = mm and mm.DockRight, mm and mm.DockBottom, mm and mm.DXO, mm and mm.DYO
    local old = st.view
    local same = true
    for i = 1, VIEW_N do
        if old[i] ~= v[i] then
            same = false
            break
        end
    end
    st.view, st.cur = v, old
    return same
end

local function snapClass(c, cls)
    c[1], c[2], c[3], c[4], c[5], c[6] = cls, cls.w, cls.h, cls.scale, cls.scaleMode, cls.tex
    c[7], c[8], c[9], c[10], c[11] = cls.alpha, cls.clipKind, cls.rawSize, cls.noDockMinimap, cls.color
end

local function sameClass(c, cls)
    return c[1] == cls and c[2] == cls.w and c[3] == cls.h and c[4] == cls.scale
        and c[5] == cls.scaleMode and c[6] == cls.tex and c[7] == cls.alpha
        and c[8] == cls.clipKind and c[9] == cls.rawSize and c[10] == cls.noDockMinimap
        and c[11] == cls.color
end

-- Writes the pins into snap, PIN_STRIDE slots each; false when a pin
-- depends on time and must be stamped every update.
local function snapPins(snap, pins, n)
    local k = 0
    for i = 1, n do
        local p = pins[i]
        if p.onStamp or type(p.color) == "table" then return false end
        snap[k + 1], snap[k + 2], snap[k + 3], snap[k + 4], snap[k + 5] = p, p.x, p.y, p.tex, p.color
        snap[k + 6], snap[k + 7], snap[k + 8], snap[k + 9], snap[k + 10] = p.level, p.w, p.h, p.tip, p.NXType
        snap[k + 11], snap[k + 12], snap[k + 13], snap[k + 14], snap[k + 15] = p.NXData, p.tx1, p.ty1, p.tx2, p.ty2
        snap[k + 16], snap[k + 17], snap[k + 18], snap[k + 19], snap[k + 20] = p.x2, p.y2, p.mapID, p.MapId,
            p.NxGatherLocation
        k = k + PIN_STRIDE
    end
    return true
end

local function samePins(snap, pins, n)
    local k = 0
    for i = 1, n do
        local p = pins[i]
        if snap[k + 1] ~= p or snap[k + 2] ~= p.x or snap[k + 3] ~= p.y or snap[k + 4] ~= p.tex
            or snap[k + 5] ~= p.color or snap[k + 6] ~= p.level or snap[k + 7] ~= p.w
            or snap[k + 8] ~= p.h or snap[k + 9] ~= p.tip or snap[k + 10] ~= p.NXType
            or snap[k + 11] ~= p.NXData or snap[k + 12] ~= p.tx1 or snap[k + 13] ~= p.ty1
            or snap[k + 14] ~= p.tx2 or snap[k + 15] ~= p.ty2 or snap[k + 16] ~= p.x2
            or snap[k + 17] ~= p.y2 or snap[k + 18] ~= p.mapID or snap[k + 19] ~= p.MapId
            or snap[k + 20] ~= p.NxGatherLocation or p.onStamp then
            return false
        end
        k = k + PIN_STRIDE
    end
    return true
end

-- ZP — zone-relative point. Coords are already in the map's local
-- space; ClipFrameZ does the screen transform.
local function renderZP(map, layer, cls, frameLvl)
    local c2rgb = Nx.Util_c2rgb
    local scale = map.IconScale
    local w = (cls.w or 16) * scale
    local h = (cls.h or 16) * scale
    local dungeonLevel = map.DungeonLevel
    local clsTex = cls.tex
    local clip = clipFn(map, cls.clipKind)

    for i = 1, #layer.pins do
        local pin = layer.pins[i]
        local pinLevel = pin.level
        if isPinMapRelevant(map, pin)
            and ((not pinLevel and dungeonLevel == 0)
                or pinLevel == dungeonLevel) then
            local f = map:GetIconStatic(frameLvl)
            if clip(map, f, pin.x, pin.y, w, h, 0) then
                f.NxTip = pin.tip
                f.NxPin = pin
                local fTex = f.texture
                if not applyTexture(pin.tex, fTex, pin.color, c2rgb) then
                    if clsTex then fTex:SetTexture(clsTex)
                    else fTex:SetColorTexture(c2rgb(pin.color)) end
                end
                if pin.tx1 then fTex:SetTexCoord(pin.tx1, pin.ty1, pin.tx2, pin.ty2) end
            end
        end
    end
end

-- WP — world point. The dominant path. Adds vis-cull, dock-minimap
-- exclusion, optional AlphaNear pulse, dungeon-level Y offset.
local function renderWP(map, layer, cls, frameLvl, wpScale, wpMin)
    -- c2rgba handles both "AARRGGBB" hex strings (legacy) and
    -- {r,g,b,a} tables (Quest area-span pins). c2rgb only handled
    -- strings — area pins with table colors rendered invisible
    -- because SetColorTexture received nils.
    local c2rgb = Nx.Util_c2rgba
    -- Navigation pins (quest targets, start/end markers, area pointers)
    -- historically used IconNavScale and stayed a readable pixel size on
    -- the minimized map. Running them through the generic world-pin zoom
    -- formula can collapse a 16px target to roughly 1px at normal minimap
    -- scale, leaving only the quest-area blob visible.
    local scale
    if cls.scaleMode == "navigation" then
        scale = (map.IconNavScale or 1) * (cls.scale or 1)
    else
        scale = map.IconScale * (cls.scale or 1) * wpScale
    end
    local w = max((cls.w or 16) * scale, wpMin)
    local h = max((cls.h or 16) * scale, wpMin)

    -- Size override for fullscreen Eastern Kingdoms / Kalimdor.
    if map.Win:IsSizeMax() then
        local zone = map:GetCurrentMapAreaID()
        if zone == 87 or zone == 125 then
            w, h = w * .5, h * .5
        end
    end

    local isInst = drawInstUpdate
    local fixedInstanceCanvas = isInst and map.CurOpts.NXInstanceMaps
    if isInst then
        w = Nx.db.profile.Map.InstanceScale
        h = Nx.db.profile.Map.InstanceScale
    end

    local scaleDraw = map.ScaleDraw
    local clipW, clipH = map.MapW, map.MapH
    local margin = (w > h and w or h) / scaleDraw
    local mapPosX, mapPosY = map.MapPosXDraw, map.MapPosYDraw
    local visMinX = mapPosX - clipW * .5 / scaleDraw - margin
    local visMaxX = mapPosX + clipW * .5 / scaleDraw + margin
    local visMinY = mapPosY - clipH * .5 / scaleDraw - margin
    local visMaxY = mapPosY + clipH * .5 / scaleDraw + margin

    local mmSX1, mmSY1, mmSX2, mmSY2 = computeDockMinimapRect(map, cls)

    -- Dungeon-level Y offset only matters on instance maps when the
    -- per-level overlay is off; otherwise offY stays 0.
    local _h = 3 * (668 / 768)
    local curLvl = map:GetCurrentMapDungeonLevel()
    local zeroBased = curLvl > 0 and curLvl - 1 or 0
    local isInstance = drawInstRMap
    local calcOff = isInstance and not map.CurOpts.NXInstanceMaps
    local offY = calcOff and (_h * zeroBased) or 0

    local dungeonLevel = map.DungeonLevel
    local clsTex = cls.tex
    local clsAlpha = cls.alpha
    local clip = clipFn(map, cls.clipKind)
    local clsAlphaNear = cls.alphaNear
    local aNear = clsAlphaNear and clsAlphaNear * (abs(GetTime() % .7 - .35) / .7 + .5)
    local frameLevelBase = map.Level + (frameLvl or 0)
    local plyrX, plyrY = map.PlyrX, map.PlyrY

    -- Classes that flag rawSize get their per-pin w/h passed
    -- straight to the clip function (no renderer scale applied)
    -- AND skip the center-anchored cull (TL-anchored rects extend
    -- one quadrant from pin.x/y, so the center-based visibility
    -- window doesn't apply). Used by Quest area-span pins where
    -- pin.w/h are world units already.
    local rawSize = cls.rawSize
    -- The clip functions ask for each pin whether the instance canvas is in
    -- use. Off the instance canvas, call the flat clip directly (#339).
    if not drawInstCanvas then
        if clip == map.ClipFrameByMapType and map.ClipFrameW then
            clip = map.ClipFrameW
        elseif clip == map.ClipFrameWChop and map.ClipFrameWChopFlat then
            clip = map.ClipFrameWChopFlat
        end
    end
    -- A flat top-left rectangle that lies fully off the map draws nothing:
    -- skip it before it takes and resets a pooled frame (#339). The tilted
    -- view has its own projection and keeps the clip function's answer.
    local cullRect = rawSize and cls.clipKind == "tl" and not map.View3DActive
    local viewX1, viewX2 = visMinX + margin, visMaxX - margin
    local viewY1, viewY2 = visMinY + margin, visMaxY - margin
    local checkMap = needsMapCheck(map)
    local isGatherLayer = layer.name == "!Ga"
    for i = 1, #layer.pins do
        local pin = layer.pins[i]
        local iconX, iconY = pin.x, pin.y
        local onScreen
        if cullRect then
            local top = iconY + offY
            onScreen = iconX <= viewX2 and iconX + (pin.w or w) >= viewX1
                and top <= viewY2 and top + (pin.h or h) >= viewY1
        else
            onScreen = rawSize or fixedInstanceCanvas
                or (iconX >= visMinX and iconX <= visMaxX
                and iconY >= visMinY and iconY <= visMaxY)
        end
        if onScreen and (not checkMap or isPinMapRelevant(map, pin)) then
            local pinLevel = pin.level
            local levelOK = (not pinLevel and dungeonLevel == 0)
                or pinLevel == dungeonLevel
            local hidden = isHiddenByDockMM(mmSX1, mmSY1, mmSX2, mmSY2,
                                            iconX, iconY, offY,
                                            map, clipW, clipH, scaleDraw,
                                            fixedInstanceCanvas)
            if levelOK and not hidden then
                local pinTex = pin.tex
                local pinIsFrame = type(pinTex) == "table"
                local f = pinIsFrame and pinTex or map:GetIconStatic(frameLvl)
                local pw, ph = w, h
                if rawSize then
                    if pin.w then pw = pin.w end
                    if pin.h then ph = pin.h end
                elseif not isInst then
                    -- POI / regular WP pins: any per-pin w/h still
                    -- gets the renderer's icon-scale applied (the
                    -- legacy semantics that integration pins rely on).
                    --
                    -- Skipped on instance / BG maps: Pin.Acquire runs
                    -- Mixin.Apply, which copies the class's w/h onto
                    -- the pin instance — so pin.w is truthy for every
                    -- pin, not just ones that explicitly opted into a
                    -- per-instance size. On tight-scale instance maps
                    -- (Scale ≈ 0.039 → ScaleDraw 100+ → wpScale 10+)
                    -- this branch would immediately clobber the
                    -- InstanceScale override above with pin.w * scale,
                    -- producing icons the size of the entire map.
                    if pin.w then pw = max(pin.w * scale, wpMin) end
                    if pin.h then ph = max(pin.h * scale, wpMin) end
                end
                if clip(map, f, iconX, iconY + offY, pw, ph, 0) then
                    f.NxTip = pin.tip
                    -- pin.NXType / pin.NXData override the defaults so
                    -- pin-based icons can route through the legacy
                    -- IconOnEnter / IconOnMouseDown dispatcher's category
                    -- bands (e.g. Quest pins set NXType = 9000+i +
                    -- NXData = the cur quest, hitting the `t >= 9000`
                    -- branch that calls Nx.Quest:IconOnEnter).
                    f.NXType = pin.NXType or 3000
                    f.NXData = pin.NXData or pin
                    f.NxPin = pin
                    if pinIsFrame then
                        f:SetFrameLevel(frameLevelBase)
                    else
                        local fTex = f.texture
                        if not applyTexture(pinTex, fTex, pin.color, c2rgb) then
                            if clsTex then fTex:SetTexture(clsTex)
                            else fTex:SetColorTexture(c2rgb(pin.color)) end
                        end
                        if aNear then
                            local dist = (iconX - plyrX)^2 + (iconY - plyrY)^2
                            local a = (dist < 306) and aNear or clsAlpha   -- 80 yd^2 * ratio
                            fTex:SetVertexColor(1, 1, 1, a)
                        elseif clsAlpha then
                            fTex:SetVertexColor(1, 1, 1, clsAlpha)
                        end
                        if pin.tx1 then fTex:SetTexCoord(pin.tx1, pin.ty1, pin.tx2, pin.ty2) end
                    end
                    -- Per-pin custom stamping (vertex color overrides,
                    -- glow visibility, objective labels) without
                    -- bloating the renderer with class-specific code.
                    if pin.onStamp then pin.onStamp(pin, f) end

                    -- MapEngine v14 keeps the docked Blizzard minimap one
                    -- strata above Carbonite's map artwork so native tracking
                    -- nodes cannot be covered on hover. Raise only gathering
                    -- location pins with that surface; pooled frames are
                    -- restored by GetIconStatic before their next use.
                    if (isGatherLayer or pin.NxGatherLocation)
                        and map.RegisterGatherOverlayFrame then
                        map:RegisterGatherOverlayFrame(f)
                        if collect then collect[#collect + 1] = f end
                    end
                end
            end
        end
    end
end

-- Project a world-space point to map-frame pixel coords. Returns
-- (sx, sy, inside) where inside is true when the point lands within
-- the visible map rectangle. Used by renderLINE to decide whether
-- to skip a segment entirely.
local function worldToFramePixel(map, wx, wy)
    local scale = map.ScaleDraw
    local clipW, clipH = map.MapW, map.MapH
    local sx = (wx - map.MapPosXDraw) * scale + clipW * .5
    local sy = (wy - map.MapPosYDraw) * scale + clipH * .5
    local inside = sx >= 0 and sx <= clipW and sy >= 0 and sy <= clipH
    return sx, sy, inside
end

-- Cached pin layer table for tooltip hit-test (filled by renderLINE,
-- read by the hover ticker installed in Renderer:Render).
local lastLineMap

-- Closest-point-on-segment squared distance, in screen pixels.
-- Used by the hover ticker to find which line the cursor is on.
local function pointToSegmentSq(px, py, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    local len2 = dx * dx + dy * dy
    if len2 < 0.0001 then
        local ex, ey = px - ax, py - ay
        return ex * ex + ey * ey
    end
    local t = ((px - ax) * dx + (py - ay) * dy) / len2
    if t < 0 then t = 0 elseif t > 1 then t = 1 end
    local qx, qy = ax + t * dx, ay + t * dy
    local ex, ey = px - qx, py - qy
    return ex * ex + ey * ey
end

-- Render-time cache for path screen-coords. Each entry:
--   { sx1, sy1, sx2, sy2, pin }
-- Re-built every renderLINE pass so hover hit-tests use the same
-- transform as what's drawn.
local lineHits = {}

-- LINE — connect two world-space points with a line on the map
-- frame. Used for patrol paths, navigation polylines, etc. Each pin
-- carries (x, y) and (x2, y2) in world coords, optional color (hex
-- string or {r,g,b,a}), optional thickness.
local function renderLINE(map, layer, cls)
    local c2rgba = Nx.Util_c2rgba
    local hostFrm = map.Frm
    if not (hostFrm and map.GetLineStatic) then return end
    lastLineMap = map

    for i = 1, #layer.pins do
        local pin = layer.pins[i]
        local x1, y1 = pin.x,  pin.y
        local x2, y2 = pin.x2, pin.y2
        if isPinMapRelevant(map, pin) and x1 and y1 and x2 and y2 and map.View3DActive then
            -- Tilted view: split the line so it follows the terrain and
            -- project every joint (points behind the camera are skipped).
            local fx1, fy1 = worldToFramePixel(map, x1, y1)
            local fx2, fy2 = worldToFramePixel(map, x2, y2)
            local len = ((fx2 - fx1) ^ 2 + (fy2 - fy1) ^ 2) ^ .5
            local segs = math.max(1, math.min(24, math.floor(len / 40)))
            local clipW, clipH = map.MapW, map.MapH
            local px, py, pok = map:Screen3D(x1, y1)
            for sgi = 1, segs do
                local t = sgi / segs
                local wx, wy = x1 + (x2 - x1) * t, y1 + (y2 - y1) * t
                local qx, qy, qok = map:Screen3D(wx, wy)
                if pok and qok then
                    local vis = (px >= 0 and px <= clipW and py >= 0 and py <= clipH)
                        or (qx >= 0 and qx <= clipW and qy >= 0 and qy <= clipH)
                    if vis then
                        local line = map:GetLineStatic()
                        line:SetThickness(pin.thickness or cls.thickness or 2)
                        line:SetStartPoint("TOPLEFT", hostFrm, px, -py - map.TitleH)
                        line:SetEndPoint("TOPLEFT", hostFrm, qx, -qy - map.TitleH)
                        local tex = pin.tex or cls.tex
                        if tex then
                            line:SetTexture(tex)
                        elseif pin.color or cls.color then
                            line:SetColorTexture(c2rgba(pin.color or cls.color))
                        else
                            line:SetColorTexture(1, 1, 1, 1)
                        end
                        line:Show()
                        lineHits[#lineHits + 1] = { px, py, qx, qy, pin }
                    end
                end
                px, py, pok = qx, qy, qok
            end
        elseif isPinMapRelevant(map, pin) and x1 and y1 and x2 and y2 then
            local sx1, sy1, in1 = worldToFramePixel(map, x1, y1)
            local sx2, sy2, in2 = worldToFramePixel(map, x2, y2)
            -- Cheap cull: skip when both endpoints sit outside. Lines
            -- with one inside and one outside still draw (Blizzard's
            -- Line region clips at the host frame edge for us).
            if in1 or in2 then
                local line = map:GetLineStatic()
                line:SetThickness(pin.thickness or cls.thickness or 2)
                line:SetStartPoint("TOPLEFT", hostFrm, sx1, -sy1 - map.TitleH)
                line:SetEndPoint("TOPLEFT", hostFrm, sx2, -sy2 - map.TitleH)
                local tex = pin.tex or cls.tex
                if tex then
                    line:SetTexture(tex)
                elseif pin.color or cls.color then
                    line:SetColorTexture(c2rgba(pin.color or cls.color))
                else
                    line:SetColorTexture(1, 1, 1, 1)
                end
                line:Show()
                -- Append to the hit cache so the hover ticker can
                -- find which line is under the cursor.
                lineHits[#lineHits + 1] = {
                    sx1, sy1, sx2, sy2, pin,
                }
            end
        end
    end
end

-- ZR — zone rectangle. Two corners in zone space; both transform to
-- world via GetWorldPos. Used very rarely (area highlights).
local function renderZR(map, layer, cls, frameLvl)
    local c2rgba = Nx.Util_c2rgba
    local clsTex = cls.tex
    local clip = clipFn(map, cls.clipKind)
    local dungeonLevel = map.DungeonLevel

    for i = 1, #layer.pins do
        local pin = layer.pins[i]
        local pinLevel = pin.level
        if isPinMapRelevant(map, pin)
            and ((not pinLevel and dungeonLevel == 0)
                or pinLevel == dungeonLevel) then
            local f = map:GetIconStatic(frameLvl)
            f.NxTip = pin.tip
            f.NxPin = pin
            local x1, y1 = map:GetWorldPos(pin.mapID, pin.x,  pin.y)
            local x2, y2 = map:GetWorldPos(pin.mapID, pin.x2, pin.y2)
            if clip(map, f, x1, y1, x2 - x1, y2 - y1) then
                if clsTex then f.texture:SetTexture(clsTex)
                else f.texture:SetColorTexture(c2rgba(pin.color)) end
            end
        end
    end
end

function Renderer:Render(map, drawNonGuide)
    -- Legacy short-circuit: minimap-fullscreen hides every icon.
    if map:GetMap(1).LOpts.NXMMFull then return end

    drawInstUpdate = map:IsInstanceMap(map.UpdateMapID)
        or map:IsBattleGroundMap(map.UpdateMapID) or false
    drawInstRMap = map:IsInstanceMap(map.RMapId) or false
    if map.UsesInstanceCanvas then
        drawInstCanvas = map:UsesInstanceCanvas()
    else
        drawInstCanvas = map.CurOpts.NXInstanceMaps
            and (drawInstRMap or map:IsBattleGroundMap(map.RMapId)) or false
    end

    local wpMin = Nx.db.profile.Map.IconScaleMin
    local wpScale = (wpMin >= 0) and (map.ScaleDraw * .08) or 1

    -- Reset the line hit-test cache. renderLINE will repopulate it
    -- for layers that get drawn this pass.
    for i = #lineHits, 1, -1 do lineHits[i] = nil end

    -- Whether layers may keep last update's frames (see "Icons that did not
    -- change" above). The view is recorded every update, kept or not.
    local frms = map.IconStaticFrms
    local pass = map.IconPass
    local st = retained[map]
    if not st then
        st = { view = {}, cur = {}, layers = setmetatable({}, { __mode = "k" }) }
        retained[map] = st
    end
    local stable = sameView(st, map, drawNonGuide, wpMin)
    local prevPass = st.pass
    st.pass = pass
    local retain = retainOn and frms and pass and prevPass and pass == prevPass + 1 and stable
        and not drawInstCanvas and not map.View3DActive and not map.Scrolling
    local now = retain and GetTime()

    for _, layer in pairs(Layer.All()) do
        local cls = Pin.GetClass(layer.name)
        if cls then
            local enabled, frameLvl = computeEnabled(cls, layer, drawNonGuide, map)
            local n = #layer.pins
            if enabled and n > 0 then
                local mode = cls.drawMode or "WP"
                if mode == "LINE" then
                    renderLINE(map, layer, cls)
                elseif mode == "WP" or mode == "ZP" or mode == "ZR" then
                    local start = frms and frms.Next
                    local rec = retain and st.layers[layer]
                    if rec and rec.pass == prevPass and rec.start == start
                        and rec.stop <= RETAIN_MAX_SLOT and now - rec.at < RETAIN_REFRESH
                        and rec.frameLvl == frameLvl and rec.n == n
                        and sameClass(rec.cls, cls) and samePins(rec.snap, layer.pins, n) then
                        -- Same frames, same content: leave them shown as they are.
                        frms.Next = rec.stop
                        rec.pass = pass
                        local gather = rec.gather
                        for i = 1, #gather do map:RegisterGatherOverlayFrame(gather[i]) end
                    else
                        if retain then
                            rec = rec or { cls = {}, snap = {}, gather = {} }
                            st.layers[layer] = rec
                            collect = rec.gather
                            for i = #collect, 1, -1 do collect[i] = nil end
                        end
                        if mode == "WP" then
                            renderWP(map, layer, cls, frameLvl, wpScale, wpMin)
                        elseif mode == "ZP" then
                            renderZP(map, layer, cls, frameLvl)
                        else
                            renderZR(map, layer, cls, frameLvl)
                        end
                        collect = nil
                        if retain then
                            if not (cls.alphaNear or cls.onStamp) and snapPins(rec.snap, layer.pins, n) then
                                snapClass(rec.cls, cls)
                                rec.pass, rec.start, rec.stop = pass, start, frms.Next
                                rec.at, rec.frameLvl, rec.n = now, frameLvl, n
                            else
                                rec.pass = nil
                            end
                        end
                    end
                end
            end
        end
    end

    -- Legacy quirk preserved: zone 85 (Orgrimmar pre-Cata) seeded
    -- DungeonLevel=1 from inside the icon walk. Keep it for now.
    if map:GetCurrentMapAreaID() == 85 and map.DungeonLevel == 0 then
        map.DungeonLevel = 1
    end
end

-- ---------------------------------------------------------------
-- Hover ticker: shows GameTooltip with addon-aware text when the
-- cursor passes over a LINE-drawMode pin. Frame:CreateLine doesn't
-- receive mouse events, so we hit-test against the cached endpoint
-- screen-coords in `lineHits` on a 100ms tick.
-- ---------------------------------------------------------------

-- Best-effort resolution of an NPC display name. QuestieDB names
-- come from .name; HandyNotes plugins typically populate pin.tip
-- directly during their OnEnter render.
function Renderer.ResolveNpcName(npcId)
    if not npcId then return nil end
    local QuestieDB = _G.QuestieLoader and _G.QuestieLoader:ImportModule("QuestieDB")
    -- QueryNPC is the multi-key query (keys list in, table out); a
    -- single field comes from QueryNPCSingle.
    if QuestieDB and QuestieDB.QueryNPCSingle then
        local ok, name = pcall(QuestieDB.QueryNPCSingle, npcId, "name")
        if ok and type(name) == "string" then return name end
    end
    return nil
end

local hoverTicker
local function ensureHoverTicker()
    if hoverTicker then return end
    hoverTicker = CreateFrame("Frame")
    -- pathTooltipActive — true only while WE own GameTooltip. Lets
    -- us hide our own tooltip without clobbering an icon's tooltip
    -- that started showing in the same frame.
    local lastPin, lastT, pathTooltipActive = nil, 0, false
    -- Resolve our private tooltip frame (Nx.TooltipText) on demand.
    -- Writing patrol-line text to Blizzard's GameTooltip taints it,
    -- and that taint propagates into Blizzard secure code that reads
    -- the same tooltip later — most visibly the FlightMap money
    -- tooltip ("attempt to perform arithmetic on a secret number
    -- value (execution tainted by 'Carbonite')"). See memory note
    -- feedback_gametooltip_taint.
    local function getTip()
        if _G.Nx and _G.Nx.TooltipText then return _G.Nx.TooltipText end
        local T = Carbonite and Carbonite.UI and Carbonite.UI.Tooltip
        return T and T:Get()
    end
    hoverTicker:SetScript("OnUpdate", function(_, elapsed)
        -- Fast exit when there's no LINE work this pass and we
        -- aren't holding a tooltip open. The host frame ticks every
        -- frame regardless; this skips the throttle counter, the
        -- cursor math, and the host-frame visibility lookup that
        -- otherwise ran 60×/sec on maps with no patrol paths.
        if #lineHits == 0 and not pathTooltipActive and not lastPin then
            return
        end
        lastT = lastT + elapsed
        if lastT < 0.1 then return end
        lastT = 0

        local tt = getTip()
        local map = lastLineMap
        if not (map and map.Frm and map.Frm:IsShown()) then
            if pathTooltipActive and tt then
                tt:Hide()
                pathTooltipActive = false
            end
            lastPin = nil
            return
        end

        -- Cursor → host-frame-local pixel coords.
        local fx, fy = GetCursorPosition()
        local scale = map.Frm:GetEffectiveScale()
        fx, fy = fx / scale, fy / scale
        local frmLeft = map.Frm:GetLeft() or 0
        local frmTop  = map.Frm:GetTop() or 0
        local lx = fx - frmLeft
        local ly = frmTop - fy

        -- Find the closest line within hit threshold (6px²).
        local bestPin, bestD = nil, 36
        for i = 1, #lineHits do
            local h = lineHits[i]
            local d = pointToSegmentSq(lx, ly, h[1], h[2] + map.TitleH, h[3], h[4] + map.TitleH)
            if d < bestD then
                bestD, bestPin = d, h[5]
            end
        end

        -- Yield when another tooltip is already on screen. GameTooltip
        -- (Blizzard or third-party owned) takes precedence; if our own
        -- Nx.TooltipText is up for an icon hover we also yield so the
        -- patrol tip doesn't stack over the icon tip for the same NPC.
        if bestPin then
            if GameTooltip:IsShown() and not pathTooltipActive then
                local owner = GameTooltip:GetOwner()
                if owner and owner ~= map.Frm then
                    lastPin = nil
                    return
                end
            end
            if tt and tt:IsShown() and not pathTooltipActive then
                lastPin = nil
                return
            end
        end

        if bestPin and bestPin ~= lastPin and tt then
            lastPin = bestPin
            tt:ClearLines()
            tt:SetOwner(map.Frm, "ANCHOR_CURSOR")
            local layerName = bestPin.kind
            local isQuestie = layerName == "!QuestiePath"
            local isHandy   = layerName == "!HandyNotesPath"
            local sourceTag = isQuestie and "|cff80ff80Questie|r"
                or isHandy and "|cff60c0ffHandyNotes|r"
                or L["Patrol"]

            -- Both HandyNotes and Questie integrations pre-scrape /
            -- build the source addon's own tooltip into pin.tip:
            -- multi-line, with |cFFRRGGBB color codes, and a trailing
            -- " \t<sourceTag>" line that should render as a
            -- right-aligned AddDoubleLine.
            local tip = bestPin.tip
            if (isHandy or isQuestie) and tip and tip:find("\n") then
                local sawTabbedTag = false
                for line in tip:gmatch("[^\n]+") do
                    local lhs, rhs = line:match("^(.-)\t(.+)$")
                    if lhs and rhs then
                        sawTabbedTag = true
                        tt:AddDoubleLine(lhs, rhs, 1, 1, 1, 0.7, 0.7, 0.7)
                    else
                        tt:AddLine(line, 1, 1, 1, true)
                    end
                end
                if not sawTabbedTag then
                    tt:AddDoubleLine(" ", sourceTag, 1, 1, 1, 0.7, 0.7, 0.7)
                end
            else
                local name = tip
                if isQuestie and bestPin.npcId and (not name or name == "") then
                    local viaDB = Renderer.ResolveNpcName(bestPin.npcId)
                    if viaDB then name = viaDB end
                end
                if name then
                    tt:AddDoubleLine(name, sourceTag, 1, 1, 1, 0.7, 0.7, 0.7)
                else
                    tt:AddLine(L["%s patrol"]:format(sourceTag))
                end
                if bestPin.npcId then
                    tt:AddLine(L["NPC #%s"]:format(tostring(bestPin.npcId)), 0.6, 0.6, 0.6)
                end
            end
            tt:Show()
            pathTooltipActive = true
        elseif not bestPin and lastPin then
            if pathTooltipActive and tt then
                tt:Hide()
                pathTooltipActive = false
            end
            lastPin = nil
        end
    end)
end

-- Hook the ticker once Renderer is ready.
ensureHoverTicker()

-- /carb debug mapretain: turn keeping unchanged icons off and on for this
-- session, to measure the map with and without it in the same place (#246).
local Slash = Carbonite.Core and Carbonite.Core.SlashCommands
if Slash and Slash.RegisterDebug then
    Slash:RegisterDebug("mapretain", function()
        retainOn = not retainOn
        local prt = _G.Nx and _G.Nx.prt
        if prt then
            prt(retainOn and L["Map icons that did not change are kept"]
                or L["Map icons are redrawn on every update"])
        end
    end, "toggle keeping map icons that did not change")
end
