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

-- ---------------------------------------------------------------
-- Per-layer frames (#339). The shared static pool re-stamps every
-- icon from scratch on each draw: about fifteen client calls per pin,
-- 15-20 times a second, even when nothing moved (487 gathering pins
-- cost ~7 ms per draw). Here each layer keeps its own frames, in draw
-- order, and every setter the stamping code uses is recorded while
-- the pin is open. Close() then calls the client only for the values
-- that differ from what the frame already shows, so a still map costs
-- almost no client calls and a moving one only the anchor.
--
-- Used for flat world-point pins. The tilted view, instance canvases,
-- frames supplied by the pin and gathering overlays keep the pool.
-- ---------------------------------------------------------------

local Retained = {}
Renderer.Retained = Retained

local SETTERS = { "Show", "Hide", "SetWidth", "SetHeight", "SetPoint", "SetFrameLevel" }
local TEX_SETTERS = { "SetTexture", "SetAtlas", "SetColorTexture", "SetTexCoord", "SetVertexColor" }

-- While a frame is open its setters only record. Outside, they call
-- through and update the applied copy, so other code stays correct.
local function hookFrame(f)
    local raw, t = {}, f.texture
    for _, k in ipairs(SETTERS) do raw[k] = f[k] end
    for _, k in ipairs(TEX_SETTERS) do raw[k] = t[k] end
    f.NxRaw = raw

    f.Show = function(s) if s.NxOpen then s.pVis = true else raw.Show(s) s.aVis = true end end
    f.Hide = function(s) if s.NxOpen then s.pVis = false else raw.Hide(s) s.aVis = false end end
    f.SetWidth = function(s, v) if s.NxOpen then s.pW = v else raw.SetWidth(s, v) s.aW = v end end
    f.SetHeight = function(s, v) if s.NxOpen then s.pH = v else raw.SetHeight(s, v) s.aH = v end end
    f.SetFrameLevel = function(s, v)
        if s.NxOpen then s.pLvl = v else raw.SetFrameLevel(s, v) s.aLvl = v end
    end
    f.SetPoint = function(s, p, x, y, ...)
        if s.NxOpen and select("#", ...) == 0 and type(x) == "number" then
            s.pP, s.pX, s.pY = p, x, y
        else
            raw.SetPoint(s, p, x, y, ...)
            s.aP = nil
        end
    end

    -- Texture source: kind 1 SetTexture(v), 2 SetAtlas(v, size),
    -- 3 SetColorTexture(r, g, b, a). An atlas brings its own texture
    -- coordinates, so it clears a pending SetTexCoord.
    t.SetTexture = function(tx, v, ...)
        if f.NxOpen and select("#", ...) == 0 then
            f.pK, f.p1, f.p2, f.p3, f.p4 = 1, v, nil, nil, nil
            if f.pTC == "atlas" then f.pTC = nil end
        else
            raw.SetTexture(tx, v, ...)
            f.aK, f.aTC = nil, nil
        end
    end
    t.SetAtlas = function(tx, v, size, ...)
        if f.NxOpen and select("#", ...) == 0 then
            f.pK, f.p1, f.p2, f.p3, f.p4 = 2, v, size, nil, nil
            f.pTC = "atlas"
        else
            raw.SetAtlas(tx, v, size, ...)
            f.aK, f.aTC = nil, nil
        end
    end
    t.SetColorTexture = function(tx, r, g, b, a)
        if f.NxOpen then
            f.pK, f.p1, f.p2, f.p3, f.p4 = 3, r, g, b, a
            if f.pTC == "atlas" then f.pTC = nil end
        else
            raw.SetColorTexture(tx, r, g, b, a)
            f.aK = nil
        end
    end
    t.SetTexCoord = function(tx, a, b, c, d, ...)
        if f.NxOpen and select("#", ...) == 0 then
            f.pTC, f.pT1, f.pT2, f.pT3, f.pT4 = true, a, b, c, d
        else
            raw.SetTexCoord(tx, a, b, c, d, ...)
            f.aTC = nil
        end
    end
    t.SetVertexColor = function(tx, r, g, b, a)
        if f.NxOpen then
            f.pV, f.pV1, f.pV2, f.pV3, f.pV4 = true, r, g, b, a
        else
            raw.SetVertexColor(tx, r, g, b, a)
            f.aV1 = nil
        end
    end

    -- Halo and label change only for quest pins; compare on the spot.
    for _, sub in ipairs({ f.NxGlow, f.NxLabel }) do
        local show, hide = sub.Show, sub.Hide
        sub.Show = function(o) if o.NxVis ~= true then o.NxVis = true show(o) end end
        sub.Hide = function(o) if o.NxVis ~= false then o.NxVis = false hide(o) end end
    end
    local lbl, setText = f.NxLabel, f.NxLabel.SetText
    lbl.SetText = function(o, v) if o.NxText ~= v then o.NxText = v setText(o, v) end end
end

local function newFrame(map)
    local f = map:NewIconFrame(nil)
    hookFrame(f)
    f.aVis = true                 -- a new frame starts shown
    local all = map.IconRetainedFrms
    if not all then
        all = {}
        map.IconRetainedFrms = all
    end
    all[#all + 1] = f
    all.Next = #all + 1           -- MiniMap:IconAtCursor scans 1..Next-1
    return f
end

-- Same starting state as Nx.Map:GetIconStatic gives a pooled frame.
function Retained.Open(map, f, frameLvl)
    f.NxOpen = true
    f.pVis, f.pW, f.pH, f.pP, f.pK, f.pTC, f.pV = nil, nil, nil, nil, nil, nil, nil
    f:SetFrameLevel(map.Level + (frameLvl or 0))
    local t = f.texture
    t:SetVertexColor(1, 1, 1, 1)
    t:SetTexCoord(0, 1, 0, 1)
    f.NxGlow:Hide()
    f.NxLabel:SetText("")
    f.NxLabel:Hide()
    if f.NxQuestDisplay then f.NxQuestDisplay:Hide() end
    f.NxTip, f.NXType, f.NXData, f.NXData2, f.NxPin = nil, nil, nil, nil, nil
    f.NxQuestOffer, f.NxPoiInfo, f.NxWidgetSet, f.NxAreaPoiID = nil, nil, nil, nil
end

-- Apply what changed since the frame was last drawn.
function Retained.Close(f)
    f.NxOpen = nil
    local raw, t = f.NxRaw, f.texture
    if f.pVis == false then
        if f.aVis ~= false then raw.Hide(f) f.aVis = false end
        return
    end
    if f.pLvl ~= f.aLvl then raw.SetFrameLevel(f, f.pLvl) f.aLvl = f.pLvl end
    if f.pP and (f.pP ~= f.aP or f.pX ~= f.aX or f.pY ~= f.aY) then
        raw.SetPoint(f, f.pP, f.pX, f.pY)
        f.aP, f.aX, f.aY = f.pP, f.pX, f.pY
    end
    if f.pW and f.pW ~= f.aW then raw.SetWidth(f, f.pW) f.aW = f.pW end
    if f.pH and f.pH ~= f.aH then raw.SetHeight(f, f.pH) f.aH = f.pH end

    local changed = false
    local k = f.pK
    if k and (k ~= f.aK or f.p1 ~= f.a1 or f.p2 ~= f.a2 or f.p3 ~= f.a3 or f.p4 ~= f.a4) then
        if k == 1 then raw.SetTexture(t, f.p1)
        elseif k == 2 then raw.SetAtlas(t, f.p1, f.p2)
        else raw.SetColorTexture(t, f.p1, f.p2, f.p3, f.p4) end
        f.aK, f.a1, f.a2, f.a3, f.a4 = k, f.p1, f.p2, f.p3, f.p4
        changed = true
        f.aTC = (k == 2) and "atlas" or nil
    end
    if f.pTC == "atlas" then
        if f.aTC ~= "atlas" then
            raw.SetAtlas(t, f.a1, f.a2)
            f.aTC = "atlas"
        end
    elseif f.pTC then
        if changed or f.aTC ~= true or f.pT1 ~= f.aT1 or f.pT2 ~= f.aT2
            or f.pT3 ~= f.aT3 or f.pT4 ~= f.aT4 then
            raw.SetTexCoord(t, f.pT1, f.pT2, f.pT3, f.pT4)
            f.aTC, f.aT1, f.aT2, f.aT3, f.aT4 = true, f.pT1, f.pT2, f.pT3, f.pT4
        end
    end
    if f.pV and (f.pV1 ~= f.aV1 or f.pV2 ~= f.aV2 or f.pV3 ~= f.aV3 or f.pV4 ~= f.aV4) then
        raw.SetVertexColor(t, f.pV1, f.pV2, f.pV3, f.pV4)
        f.aV1, f.aV2, f.aV3, f.aV4 = f.pV1, f.pV2, f.pV3, f.pV4
    end
    if f.pVis and f.aVis ~= true then raw.Show(f) f.aVis = true end
end

-- The layer's frames for this pass; .n is how many the last pass kept.
function Retained.Slot(map, name)
    local all = map.NxRetained
    if not all then
        all = {}
        map.NxRetained = all
    end
    local slot = all[name]
    if not slot then
        slot = { n = 0 }
        all[name] = slot
    end
    slot.pass = map.NxRetainPass
    return slot
end

function Retained.Frame(map, slot, i)
    local f = slot[i]
    if not f then
        f = newFrame(map)
        slot[i] = f
    end
    return f
end

-- Hide the slot's frames from `first` on. The frame the mouse is
-- dragging the map by keeps its button release: it shrinks and goes on
-- a later pass (same rule as HideExtraIcons).
function Retained.Trim(map, slot, first)
    local kept = first - 1
    for i = first, slot.n do
        local f = slot[i]
        if map.Scrolling and map.ScrollingFrm == f then
            f.NxRaw.SetWidth(f, .001)
            f.aW = .001
            kept = i
        elseif f.aVis ~= false then
            f.NxRaw.Hide(f)
            f.aVis = false
        end
    end
    slot.n = kept
end

-- Layers that drew nothing this pass (hidden, emptied, removed, or
-- drawn through the pool in the tilted view) give their frames back.
function Retained.Sweep(map)
    for _, slot in pairs(map.NxRetained or {}) do
        if slot.pass ~= map.NxRetainPass and slot.n > 0 then
            Retained.Trim(map, slot, 1)
        end
    end
end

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

-- Decide per-class Enabled state for this frame (legacy parity:
-- guide vs non-guide gate, atScale gate, instance-map override).
local function computeEnabled(cls, layer, drawNonGuide, map)
    if not layer.visible then return false, nil end
    -- "!" prefix OR cls.alwaysShow == user content that ignores the
    -- guide-mode (KillShow) gate. The Notes layer is named "Note"
    -- (no "!" prefix) because clicks route by FavData, not layer name;
    -- alwaysShow restores the legacy "!Fav" always-on behaviour.
    local enabled = drawNonGuide or cls.alwaysShow or strbyte(layer.name, 1) == 33
    if cls.enabled == false then enabled = false end
    if cls.atScale and map.ScaleDraw < cls.atScale then enabled = false end
    local frameLvl = cls.frameLvl
    if (map:IsInstanceMap(map.UpdateMapID) or map:IsBattleGroundMap(map.UpdateMapID))
        and map.CurOpts.NXInstanceMaps then
        enabled = true
        frameLvl = 20
    end
    return enabled, frameLvl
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

    local isInst = map:IsInstanceMap(map.UpdateMapID)
        or map:IsBattleGroundMap(map.UpdateMapID)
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
    local isInstance = map:IsInstanceMap(map.RMapId)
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
    -- The clip functions ask for each pin whether the instance canvas is
    -- in use, through several map API calls (MapIDs:IsInstanceMap). The
    -- answer cannot change during one draw: settle it here and call the
    -- flat clip directly (#339; ~16 us per pin with 490 gathering pins).
    if not (map.CurOpts.NXInstanceMaps
            and (map:IsInstanceMap(Nx.Map and Nx.Map.RMapId)
                or map:IsBattleGroundMap(Nx.Map and Nx.Map.RMapId))) then
        if clip == map.ClipFrameByMapType and map.ClipFrameW then
            clip = map.ClipFrameW
        elseif clip == map.ClipFrameWChop and map.ClipFrameWChopFlat then
            clip = map.ClipFrameWChopFlat
        end
    end
    local slot = not Retained.disabled and not map.View3DActive and not isInst
        and map.NewIconFrame
        and Retained.Slot(map, layer.name)
    local used = 0
    -- A flat top-left rectangle that lies fully off the map draws nothing:
    -- skip it before it takes and resets a pooled frame (#339). The tilted
    -- view has its own projection and keeps the clip function's answer.
    local cullRect = rawSize and cls.clipKind == "tl" and not map.View3DActive
    local viewX1, viewX2 = visMinX + margin, visMaxX - margin
    local viewY1, viewY2 = visMinY + margin, visMaxY - margin
    local checkMap = needsMapCheck(map)
    local isGatherLayer = layer.name == "!Ga" or layer.name == "Gather"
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
                local retained = slot and not pinIsFrame
                    and not isGatherLayer and not pin.NxGatherLocation
                local f
                if pinIsFrame then
                    f = pinTex
                elseif retained then
                    used = used + 1
                    f = Retained.Frame(map, slot, used)
                    Retained.Open(map, f, frameLvl)
                else
                    f = map:GetIconStatic(frameLvl)
                end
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
                    end
                end
                if retained then Retained.Close(f) end
            end
        end
    end
    if slot then Retained.Trim(map, slot, used + 1) end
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
    map.NxRetainPass = (map.NxRetainPass or 0) + 1
    -- Legacy short-circuit: minimap-fullscreen hides every icon.
    if map:GetMap(1).LOpts.NXMMFull then
        Retained.Sweep(map)
        return
    end

    local wpMin = Nx.db.profile.Map.IconScaleMin
    local wpScale = (wpMin >= 0) and (map.ScaleDraw * .08) or 1

    -- Reset the line hit-test cache. renderLINE will repopulate it
    -- for layers that get drawn this pass.
    for i = #lineHits, 1, -1 do lineHits[i] = nil end

    for _, layer in pairs(Layer.All()) do
        local cls = Pin.GetClass(layer.name)
        if cls then
            local enabled, frameLvl = computeEnabled(cls, layer, drawNonGuide, map)
            if enabled and #layer.pins > 0 then
                local mode = cls.drawMode or "WP"
                if mode == "WP" then
                    renderWP(map, layer, cls, frameLvl, wpScale, wpMin)
                elseif mode == "ZP" then
                    renderZP(map, layer, cls, frameLvl)
                elseif mode == "ZR" then
                    renderZR(map, layer, cls, frameLvl)
                elseif mode == "LINE" then
                    renderLINE(map, layer, cls)
                end
            end
        end
    end

    Retained.Sweep(map)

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
