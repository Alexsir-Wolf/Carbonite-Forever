-- Carbonite | Modules / UI / Dialogs
-- Modal dialog helpers extracted from Carbonite.lua. Carbonite
-- wraps Blizzard's StaticPopupDialogs for two common cases:
--   * a 1/2-button message popup with caller-supplied callbacks
--   * a single-line edit-box popup with accept/cancel
--
-- Methods remain on the Nx namespace (Nx:ShowMessage, Nx:ShowEditBox)
-- so unmigrated callers keep working. The new public-facing aliases
-- live on Carbonite.UI.Dialogs.

local Carbonite = _G.Carbonite

local Dialogs = {}
Carbonite.UI = Carbonite.UI or {}
Carbonite.UI.Dialogs = Dialogs

---
-- Show a one- or two-button message dialog.
-- @param msg       Body text.
-- @param func1Txt  Button 1 label.
-- @param func1     Button 1 callback (Blizzard OnAccept).
-- @param func2Txt  Button 2 label (optional).
-- @param func2     Button 2 callback (optional, Blizzard OnCancel).
--
function Nx:ShowMessage(msg, func1Txt, func1, func2Txt, func2)
    local pop = StaticPopupDialogs["NxMsg"]

    if not pop then
        pop = {
            ["whileDead"]    = 1,
            ["hideOnEscape"] = 1,
            ["timeout"]      = 0,
        }
        StaticPopupDialogs["NxMsg"] = pop
    end

    pop["text"]     = msg
    pop["button1"]  = func1Txt
    pop["OnAccept"] = func1
    pop["button2"]  = func2Txt
    pop["OnCancel"] = func2

    pop["OnShow"] = function(this)
        this:SetFrameStrata("FULLSCREEN_DIALOG")
        this:SetFrameLevel(100)
    end

    StaticPopup_Show("NxMsg")
end

---
-- Show a single-line edit-box dialog with accept/cancel callbacks.
-- The accept callback receives (text, userData).
-- @param msg         Prompt text.
-- @param val         Initial edit-box value.
-- @param userData    Opaque value passed back to funcAccept.
-- @param funcAccept  Accept callback.
-- @param funcCancel  Cancel callback (Blizzard OnCancel).
--
function Nx:ShowEditBox(msg, val, userData, funcAccept, funcCancel)
    local pop = StaticPopupDialogs["NxEdit"]

    if not pop then
        pop = {
            ["whileDead"]    = 1,
            ["hideOnEscape"] = 1,
            ["timeout"]      = 0,
            ["exclusive"]    = 1,
            ["hasEditBox"]   = 1,
        }
        StaticPopupDialogs["NxEdit"] = pop
    end

    pop["maxLetters"] = 110
    pop["text"]       = msg

    Nx.ShowEditBoxVal   = tostring(val)
    Nx.ShowEditBoxUData = userData
    Nx.ShowEditBoxFunc  = funcAccept

    pop["OnAccept"] = function(this)
        if Nx.ShowEditBoxFunc then
            Nx.ShowEditBoxFunc(_G[this:GetName() .. "EditBox"]:GetText(), Nx.ShowEditBoxUData)
        end
    end

    pop["EditBoxOnEnterPressed"] = function(this)
        if Nx.ShowEditBoxFunc then
            Nx.ShowEditBoxFunc(_G[this:GetParent():GetName() .. "EditBox"]:GetText(), Nx.ShowEditBoxUData)
        end
        this:GetParent():Hide()
    end

    pop["EditBoxOnEscapePressed"] = function(this)
        this:GetParent():Hide()
    end

    pop["OnShow"] = function(this)
        this:SetFrameStrata("FULLSCREEN_DIALOG")
        this:SetFrameLevel(100)

        ChatEdit_FocusActiveWindow()
        local eb = _G[this:GetName() .. "EditBox"]
        eb:SetFocus()
        eb:SetText(Nx.ShowEditBoxVal)
        eb:HighlightText()
    end

    pop["OnHide"] = function(this)
        _G[this:GetName() .. "EditBox"]:SetText("")
    end

    pop["button1"]  = ACCEPT
    pop["button2"]  = CANCEL
    pop["OnCancel"] = funcCancel

    StaticPopup_Show("NxEdit")
end

---
-- Stub for trial-version messaging. Carbonite is fully free now;
-- callsites in legacy code still invoke this to gate paid features.
--
function Nx:ShowMessageTrial()
end

---
-- Return the currently focused chat edit box if any -- thin wrapper
-- around Blizzard's ChatEdit_GetActiveWindow so older code can
-- forward through Nx:FindActiveChatFrameEditBox.
--
function Nx:FindActiveChatFrameEditBox()
    return ChatEdit_GetActiveWindow()
end

-- New-style aliases on the public Carbonite.UI.Dialogs surface.
function Dialogs:Message(...)   return Nx:ShowMessage(...) end
function Dialogs:EditBox(...)   return Nx:ShowEditBox(...) end
function Dialogs:ActiveChatEditBox() return Nx:FindActiveChatFrameEditBox() end

-------------------------------------------------------------------------------
-- Confirmation in the active theme (#300)
--
-- Carbonite.UI.Dialogs:Confirm {
--     title = "Abandon Quest", text = "...",
--     accept = "Abandon", cancel = "Cancel",
--     onAccept = function() ... end, onCancel = function() ... end,
-- }
--
-- Wears the theme's frame like Carbonite's windows: the game's metal frame
-- (compact) in a theme that has one, otherwise the theme's backdrop and a
-- title strip in its tab bar color. Escape cancels. One dialog at a time: a
-- new request replaces the open one, which counts as cancelled.
-------------------------------------------------------------------------------

local CONFIRM_W = 360
local CONFIRM_PAD = 16
local CONFIRM_BUT_W, CONFIRM_BUT_H = 120, 24

local function confirmSkin(f)
    local Skin = Carbonite.UI.Skin
    if not Skin then return end
    local layout, spec
    if Skin.GetGameFrame then
        layout, spec = Skin:GetGameFrame("compact")
    end
    if layout and not f.NxGameFrame and not f.NxGameFrameFailed then
        local gf = CreateFrame("Frame", nil, f)
        gf:SetAllPoints(f)
        gf:SetFrameLevel(f:GetFrameLevel())
        gf:EnableMouse(false)
        if pcall(_G.NineSliceUtil.ApplyLayoutByName, gf, layout) then
            f.NxGameFrame = gf
        else
            gf:Hide()
            f.NxGameFrameFailed = true
        end
    end
    local game = layout and f.NxGameFrame and true or false
    if f.NxGameFrame then
        f.NxGameFrame:SetShown(game)
        if game then f.NxGameFrame:SetScale(spec.edgeScale or 1) end
    end
    f.NxBand = game and (spec.band or 24) or 26
    if game then
        if Skin.DressShell then Skin:DressShell(f) end        -- Takes another theme's border off
        f:SetBackdrop(spec.backdrop)
        f.NxStrip:Hide()
        Skin:PaintText(f.NxTitle, "frameTitle")
    else
        Skin:Apply(f)
        f.NxStrip:Show()
        Skin:Paint(f.NxStrip, "tabBarBg")
        Skin:PaintText(f.NxTitle, "title")
    end
    f.NxTitle:ClearAllPoints()
    f.NxTitle:SetPoint("TOP", f, "TOP", 0, -(f.NxBand - 14) / 2 - (game and 1 or 4))
end

local function confirmLayout(f)
    f.NxText:ClearAllPoints()
    f.NxText:SetPoint("TOPLEFT", f, "TOPLEFT", CONFIRM_PAD, -(f.NxBand + CONFIRM_PAD))
    local textH = f.NxText:GetStringHeight() or 14
    f:SetHeight(f.NxBand + CONFIRM_PAD + textH + CONFIRM_PAD + CONFIRM_BUT_H + CONFIRM_PAD)
end

local function confirmFinish(f, accepted)
    if f.NxDone then return end
    f.NxDone = true
    local cb = accepted and f.NxOnAccept or f.NxOnCancel
    f.NxOnAccept, f.NxOnCancel = nil, nil
    f:Hide()
    if cb then cb() end
end

local function confirmFrame()
    local f = Dialogs.ConfirmFrm
    if f then return f end
    local template = _G.BackdropTemplateMixin and "BackdropTemplate" or nil
    f = CreateFrame("Frame", "NxConfirmDialog", UIParent, template)
    Dialogs.ConfirmFrm = f
    f:SetWidth(CONFIRM_W)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:Hide()

    f.NxStrip = f:CreateTexture(nil, "ARTWORK")
    f.NxStrip:SetPoint("TOPLEFT", 6, -6)
    f.NxStrip:SetPoint("TOPRIGHT", -6, -6)
    f.NxStrip:SetHeight(20)

    -- Above the metal frame, as the windows' titles.
    local top = CreateFrame("Frame", nil, f)
    top:SetAllPoints(f)
    top:SetFrameLevel(f:GetFrameLevel() + 2)
    top:EnableMouse(false)
    f.NxTitle = top:CreateFontString(nil, "OVERLAY", "GameFontNormal")

    f.NxText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.NxText:SetWidth(CONFIRM_W - CONFIRM_PAD * 2)
    f.NxText:SetJustifyH("CENTER")
    if f.NxText.SetWordWrap then f.NxText:SetWordWrap(true) end

    local function button(onClick)
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(CONFIRM_BUT_W, CONFIRM_BUT_H)
        b:SetFrameLevel(f:GetFrameLevel() + 3)
        b:SetScript("OnClick", onClick)
        return b
    end
    f.NxAccept = button(function() confirmFinish(f, true) end)
    f.NxCancel = button(function() confirmFinish(f, false) end)
    f.NxAccept:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, CONFIRM_PAD)
    f.NxCancel:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, CONFIRM_PAD)

    -- Escape and any other way of closing it count as cancel.
    f:SetScript("OnHide", function() confirmFinish(f, false) end)
    if type(_G.UISpecialFrames) == "table" then
        tinsert(_G.UISpecialFrames, "NxConfirmDialog")
    end

    local bus = Carbonite.Core and Carbonite.Core.EventBus
    if bus and bus.Subscribe then
        bus:Subscribe("SKIN_UPDATED", function()
            confirmSkin(f)
            confirmLayout(f)
        end)
    end
    return f
end

function Dialogs:Confirm(opts)
    opts = opts or {}
    local f = confirmFrame()
    if f:IsShown() then
        f:Hide()                -- the open request is cancelled
    end
    f.NxDone = nil
    f.NxOnAccept, f.NxOnCancel = opts.onAccept, opts.onCancel
    f.NxTitle:SetText(opts.title or "")
    f.NxText:SetText(opts.text or "")
    f.NxAccept:SetText(opts.accept or _G.YES or "Yes")
    f.NxCancel:SetText(opts.cancel or _G.NO or "No")
    confirmSkin(f)
    confirmLayout(f)
    f:Show()
    f:Raise()
    return f
end
