-- Carbonite.Notes | Plugin entry
-- New, clean front door for the Notes plugin. Hosts the public API
-- that the rest of the Carbonite ecosystem should use, layered on
-- top of the legacy NxFav.lua storage and UI.
--
-- The legacy CarboniteNotes AceAddon and its Nx.Notes namespace
-- still exist for backwards-compat; this file:
--   - Exposes a typed Notes:Add / Notes:Remove / Notes:Each API.
--   - Re-broadcasts note add/remove via the EventBus so the Map
--     module can drop NotePins automatically.
--
-- Load order: this file is listed BEFORE NxFav.lua in the TOC so
-- the namespace is created early; NxFav.lua's OnInitialize then
-- populates the legacy storage Notes:Each reads from.

local Carbonite = _G.Carbonite
if not Carbonite then return end  -- main Carbonite missing; nothing to do

local AceAddon = LibStub("AceAddon-3.0")
local Plugin = Carbonite.Core.Plugin

-- Reuse the existing CarboniteNotes AceAddon object - NxFav.lua may
-- have already created it. NewAddon errors on duplicates, so we
-- check GetAddon first.
local NotesAddon = AceAddon:GetAddon("CarboniteNotes", true)
if not NotesAddon then
    NotesAddon = AceAddon:NewAddon("CarboniteNotes",
        "AceEvent-3.0", "AceTimer-3.0", "AceComm-3.0", "AceHook-3.0")
end

local Notes = {}
NotesAddon.Public = Notes
-- Cross-plugin access slot. We can NOT use `Carbonite.Notes` here:
-- `Carbonite` is the same table as the legacy `Nx`, and NxFav.lua
-- has already populated `Nx.Notes` with its own method table
-- (Init / Update / Folders / etc.). Overwriting that table erases
-- those methods and the AceTimer-deferred OnInitialize crashes at
-- `Nx.Notes:Init()`. Hang our public API off Carbonite.Plugins
-- instead, which is a namespace we own.
Carbonite.Plugins = Carbonite.Plugins or {}
Carbonite.Plugins.Notes = Notes

-- Pull a note iterator from the legacy storage. The legacy storage
-- has changed shape several times; this normalizes them to a flat
-- list of { mapID, x, y, text, icon } regardless of folder layout.
function Notes:Each(fn)
    local Nx = _G.Nx
    if not Nx or not Nx.Notes or not Nx.Notes.Folders then return end

    local function walk(folder)
        if not folder or not folder.Items then return end
        for _, item in ipairs(folder.Items) do
            if item.Items then
                walk(item)
            else
                fn({
                    mapID = item.MapId or item.mapID,
                    x     = item.x or item.X,
                    y     = item.y or item.Y,
                    text  = item.Name or item.text or "",
                    icon  = item.IconIdx and Nx.Notes:GetIconFile(item.IconIdx),
                })
            end
        end
    end

    walk(Nx.Notes.Folders)
end

function Notes:Add(opts)
    local Nx = _G.Nx
    if not Nx or not Nx.Notes or not Nx.Notes.AddNoteAt then return false end
    Nx.Notes:AddNoteAt(opts.mapID, opts.x, opts.y, opts.text or "")
    Carbonite.Core.EventBus:Fire("NOTES_ADDED", opts)
    return true
end

function Notes:ToggleWindow()
    local Nx = _G.Nx
    if Nx and Nx.Notes and Nx.Notes.ToggleShow then Nx.Notes:ToggleShow() end
end

-- Bind to the Carbonite plugin registry so the EventBus knows about us.
Plugin.Bind(NotesAddon, "Notes")
