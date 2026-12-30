-- Carbonite | Modules / Integrations / DaylightTheme
-- The theme "DaylightUI" (#394): Carbonite's windows in the look DaylightUI
-- has right now, with the player's own picks there (accent, font, border,
-- window color and opacity). Only its published API is used and nothing of it
-- is copied: the border is drawn by API.Skin, and the colors and the font are
-- read again whenever it says its style changed.
--
--   border      a child frame of ours, dressed by API.Skin without its
--               background (Skin:DressShell). Another theme only hides the
--               child: no DaylightUI frame or field is touched.
--   background  Carbonite's own, so each window still fades and the color
--               pickers of the Appearance options still work.
--   the rest    Skin tokens built from its colors.
--
-- The theme is only in the list while DaylightUI is on. With it off, a profile
-- that saved the theme wears "Blizzard" and keeps the choice (Skin:Set).
--
-- Public API:
--   DaylightTheme:Register()  after the login, before the themes are listed
--   DaylightTheme:Build()     the theme table, or nil without a usable API
--   DaylightTheme:Refresh()   DaylightUI's style changed

local Carbonite = _G.Carbonite

local DaylightTheme = {}
Carbonite.Modules.Integrations.DaylightTheme = DaylightTheme

DaylightTheme.NAME = "DaylightUI"
-- Units a border may take: the windows keep this much free (Nx.Window.BORDERW).
DaylightTheme.BORDER_ROOM = 7
DaylightTheme.LINE_ALPHA = 0.7
DaylightTheme.WAIT = 0.2              -- a dragged slider changes the style every step

local WHITE = "Interface\\Buttons\\White8x8"
local NEEDS = { "Skin", "CardColors", "Colors", "Accent", "Font", "On", "PaintAccent" }

local function daylight()
    local dui = Carbonite.Modules.Integrations.DaylightUI
    local api = dui and dui:Api()
    if not api then return nil end
    for _, name in ipairs(NEEDS) do
        if type(api[name]) ~= "function" then return nil end
    end
    return api, dui
end

-- "r|g|b|a", the way the themes write a color. `dim` darkens it, for the
-- tokens that are added on top of what is under them.
local function text(c, alpha, dim)
    dim = dim or 1
    return ("%.3f|%.3f|%.3f|%.3f"):format(c[1] * dim, c[2] * dim, c[3] * dim, alpha or c[4] or 1)
end

local function general(api, key, kind)
    local value = api.GetSetting("general", key)
    if type(value) == kind then return value end
end

-- Screen pixels in one unit of a frame.
local function pixelsPerUnit(frame)
    local height
    if _G.GetPhysicalScreenSize then height = select(2, _G.GetPhysicalScreenSize()) end
    local scale = frame and frame.GetEffectiveScale and frame:GetEffectiveScale()
    if type(height) ~= "number" or type(scale) ~= "number" or height <= 0 or scale <= 0 then return 1 end
    return height / 768 * scale
end

-- The player's border thickness in pixels, no thicker than `room` units.
local function borderPixels(api, frame, room)
    local wanted = general(api, "borderPx", "number") or 1
    return math.max(1, math.min(wanted, math.floor(room * pixelsPerUnit(frame))))
end

-- Dresses a child frame of ours (Skin:DressShell). opts.line adds the accent
-- line DaylightUI's windows have along the top.
local function shell(holder, opts)
    local api = daylight()
    if not api then return false end
    api.Skin(holder, { noBackground = true, borderPx = borderPixels(api, holder, DaylightTheme.BORDER_ROOM) })
    if opts and opts.line then
        local line = holder.NxAccentLine
        if not line then
            line = holder:CreateTexture(nil, "OVERLAY")
            line:SetTexture(WHITE)
            line:SetPoint("TOPLEFT", holder, "TOPLEFT", 6, -2)
            line:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -6, -2)
            holder.NxAccentLine = line
        end
        line:SetHeight(type(api.LINE) == "number" and api.LINE or 2)
        api.PaintAccent(line, DaylightTheme.LINE_ALPHA)
    end
    return true
end

local function build(api)
    local card, ink = api.CardColors(), api.Colors()
    local accent = { api.Accent() }

    local window = card.window
    if general(api, "windowTint", "string") == "custom" then
        window = general(api, "windowTintColor", "table") or window
    end
    local opacity = general(api, "windowAlpha", "number") or 1

    -- Under the border, which covers its edge and its square corners.
    local inset = 0.7 * borderPixels(api, _G.UIParent, DaylightTheme.BORDER_ROOM) / pixelsPerUnit(_G.UIParent)
    local backdrop = { bgFile = WHITE, tile = false,
        insets = { left = inset, right = inset, top = inset, bottom = inset } }

    return {
        backdrop     = backdrop,
        borderColor  = "0|0|0|0",             -- the shell is the border
        bgColor      = text(window, opacity),
        fixedBgColor = text(window, opacity),
        fontFace     = api.Font(),
        shell        = shell,
        -- Menus read over anything, so they stay nearly opaque.
        menu = {
            backdrop    = backdrop,
            bgColor     = text(card.card, math.max(opacity, 0.95)),
            borderColor = "0|0|0|0",
        },
        tokens = {
            frameTitle     = text(ink.TITLE),
            title          = text(ink.TITLE),
            titleBar       = text(card.sidebar, 0.6),
            headerRule     = text(accent, 0.8),
            sectionBg      = text(card.card),
            sectionEdge    = text(card.cardEdge),
            sectionSign    = text(accent),
            searchBg       = text(card.control),
            hover          = text(accent, 1, 0.22),
            pressed        = text(accent, 1, 0.45),
            rowHover       = "1|1|1|0.06",
            rowStripe      = "1|1|1|0.02",
            listBg         = text(card.list, 0.5),
            tabBarBg       = text(card.sidebar, 0.8),
            separator      = text(card.cardEdge),
            scrollTrack    = text(card.track, 0.6),
            scrollThumb    = text(ink.LABEL, 0.7),
            listHeader     = text(card.card),
            listHeaderText = text(ink.LABEL),
            selection      = text(accent, 0.3),
            toolSlot       = text(card.control, 0.9),
            muted          = text(ink.OFF),
            buttonText     = text(ink.TEXT),
            tabTextActive  = text(accent),
            menuText       = text(ink.TEXT),
            menuDisabled   = text(ink.OFF),
            menuHover      = text(card.controlHover),
            panelBg        = text(card.stage, 0.7),
        },
    }
end

function DaylightTheme:Build()
    local api = daylight()
    if not api then return nil end
    local ok, theme = pcall(build, api)
    return ok and theme or nil
end

function DaylightTheme:Register()
    local Skin = Carbonite.UI.Skin
    local theme = self:Build()
    if not theme then return false end
    Skin.themes[self.NAME] = theme
    if not self.listening then
        self.listening = true
        local api, dui = daylight()
        pcall(api.On, "StyleChanged", function() DaylightTheme:Refresh() end, dui.OWNER)
    end
    return true
end

local function repaint()
    local Skin = Carbonite.UI.Skin
    if DaylightTheme:Register() and Skin.activeName == DaylightTheme.NAME then Skin:Update() end
end

--- Once for a burst of changes, and out of combat: windows with secure
--- buttons are laid out again with the new font.
function DaylightTheme:Refresh()
    if self.waiting then return end
    self.waiting = true
    C_Timer.After(self.WAIT, function()
        DaylightTheme.waiting = nil
        Carbonite.Modules.CombatLockdown:RunWhenSafe(repaint)
    end)
end
