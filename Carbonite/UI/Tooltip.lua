-- Carbonite | UI / Tooltip
-- A thin wrapper over the one Nx.TooltipText frame, which UIEngine creates.
-- Code that previously called GameTooltip:SetText / GameTooltip:Show
-- should call Carbonite.UI.Tooltip.* so we never taint the game's
-- own tooltip - see [[feedback_gametooltip_taint]].
--
-- Get() never makes a second "NxTooltipText": two tooltips with one name
-- came up as empty boxes, the map's ones too, after the first caller of
-- Get() in play (the radar pop-up, #352) made the second one.

local Carbonite = _G.Carbonite
local Tooltip = {}
Carbonite.UI.Tooltip = Tooltip

-- The frame there is: Nx.TooltipText, or the global of that name.
local function current()
    local Nx = _G.Nx
    return (Nx and Nx.TooltipText) or _G.NxTooltipText
end

function Tooltip:Get()
    local tt = current()
    if not tt then
        tt = CreateFrame("GameTooltip", "NxTooltipText", UIParent, "GameTooltipTemplate")
        tt:SetOwner(UIParent, "ANCHOR_NONE")
    end
    if _G.Nx then _G.Nx.TooltipText = tt end
    return tt
end

function Tooltip:Show(owner, anchor, lines)
    local tt = self:Get()
    tt:ClearLines()
    tt:SetOwner(owner or UIParent, anchor or "ANCHOR_RIGHT")
    if type(lines) == "string" then
        tt:SetText(lines)
    elseif type(lines) == "table" then
        for i, line in ipairs(lines) do
            if i == 1 then
                tt:SetText(line)
            else
                tt:AddLine(line, 1, 1, 1, true)
            end
        end
    end
    tt:Show()
end

function Tooltip:Hide()
    local tt = current()
    if tt then tt:Hide() end
end
