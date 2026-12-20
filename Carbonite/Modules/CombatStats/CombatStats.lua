-- Carbonite | Modules / CombatStats
-- Battleground combat tracking (kills / deaths / honor / damage /
-- healing). Replaces the inline Nx.Combat table and OnUpdate_battlefield_score
-- with a proper Module subclass.
--
-- Public API:
--   CombatStats:GetStats()  -> snapshot table { KBs, Deaths, HKs, Honor, DamDone, HealDone }
--   CombatStats:Reset()     -> zero out (called automatically on BG entry)
--   CombatStats:GetKBRank() -> our killing-blow rank among current BG
--
-- EventBus signals:
--   COMBAT_STATS_UPDATED   - any field changed (payload: snapshot)
--   COMBAT_STATS_RESET     - on BG entry

local Carbonite = _G.Carbonite
local Module = Carbonite.Core.Module

-- The only reader of UPDATE_BATTLEFIELD_SCORE (#385); the chat summary is
-- EventHandlers.lua's, on COMBAT_STATS_UPDATED (Battleground.ShowStats option).
local CombatStats = Module:New("CombatStats")

local stats = {
    KBs      = 0,
    Deaths   = 0,
    HKs      = 0,
    Honor    = 0,
    DamDone  = 0,
    HealDone = 0,
}

-- The legacy code wrote to Nx.Combat directly; mirror to that table
-- so any reader that still looks there gets fresh values.
local function mirrorToLegacy()
    local Nx = _G.Nx
    if not Nx then return end
    Nx.Combat = Nx.Combat or {}
    for k, v in pairs(stats) do Nx.Combat[k] = v end
end

function CombatStats:GetStats()
    local snap = {}
    for k, v in pairs(stats) do snap[k] = v end
    return snap
end

function CombatStats:Reset()
    for k in pairs(stats) do stats[k] = 0 end
    mirrorToLegacy()
    Carbonite.Core.EventBus:Fire("COMBAT_STATS_RESET")
end

-- The scoreboard is secret while a match runs (SecretInActivePvPMatch):
-- any sum or comparison with it throws, and UPDATE_BATTLEFIELD_SCORE comes
-- again and again in a battleground (#385). Only plain numbers get through;
-- a secret, missing or failing read is nil.
local function plain(v)
    local secret = _G.issecretvalue
    if secret and secret(v) then return nil end
    return type(v) == "number" and v or nil
end

local function plainText(v)
    local secret = _G.issecretvalue
    if secret and secret(v) then return nil end
    return type(v) == "string" and v or nil
end

-- One line of the scoreboard as a table: name and killingBlows ... healingDone,
-- as C_PvP.GetScoreInfo gives it, or from the old global on older clients.
local function scoreLine(n)
    local pvp = _G.C_PvP
    if pvp and pvp.GetScoreInfo then
        local info = pvp.GetScoreInfo(n)
        return type(info) == "table" and info or nil
    end
    local get = _G.GetBattlefieldScore
    if type(get) ~= "function" then return nil end
    local name, kbs, hks, deaths, honor, _, _, _, _, damDone, healDone = get(n)
    return {
        name = name, killingBlows = kbs, honorableKills = hks, deaths = deaths,
        honorGained = honor, damageDone = damDone, healingDone = healDone,
    }
end

local function readOwnLine()
    local pvp = _G.C_PvP
    if pvp and pvp.GetScoreInfoByPlayerGuid then
        local info = pvp.GetScoreInfoByPlayerGuid(_G.UnitGUID("player"))
        return type(info) == "table" and info or nil
    end
    local count = _G.GetNumBattlefieldScores
    if type(count) ~= "function" then return nil end
    local plName = _G.UnitName("player")
    for n = 1, plain(count()) or 0 do
        local line = scoreLine(n)
        if line and plainText(line.name) == plName then return line end
    end
    return nil
end

--- The player's own line of the scoreboard, with plain numbers only: KBs,
--- HKs, Deaths, Honor, DamDone, HealDone, each nil when unreadable. Nil when
--- the game gives no line. Never throws.
function CombatStats:ReadOwnScore()
    local ok, line = pcall(readOwnLine)
    if not ok or not line then return nil end
    local honor = plain(line.honorGained)
    return {
        KBs      = plain(line.killingBlows),
        HKs      = plain(line.honorableKills),
        Deaths   = plain(line.deaths),
        Honor    = honor and math.floor(honor) or nil,    -- the game gives odd fractions
        DamDone  = plain(line.damageDone),
        HealDone = plain(line.healingDone),
    }
end

local function kbRank()
    local count = _G.GetNumBattlefieldScores
    if type(count) ~= "function" then return 1 end
    local plName = _G.UnitName("player")
    local rank = 1
    for n = 1, plain(count()) or 0 do
        local line = scoreLine(n)
        if line then
            local name, kbs = plainText(line.name), plain(line.killingBlows)
            if not name or not kbs then return nil end
            if name ~= plName and kbs > stats.KBs then rank = rank + 1 end
        end
    end
    return rank
end

-- Returns the player's killing-blow rank in the current battlefield
-- (1 = best), or nil while the others' numbers are secret.
function CombatStats:GetKBRank()
    local ok, rank = pcall(kbRank)
    return ok and rank or nil
end

-- Pull the latest scores. Returns true if anything changed. With the
-- scoreboard secret the numbers stay as they were.
function CombatStats:Refresh()
    local s = self:ReadOwnScore()
    if not s then return false end
    local changed = false

    if s.KBs and s.HKs and s.Deaths and s.Honor then
        local any = s.KBs + s.Deaths + s.HKs + s.Honor
        if any > 0 and
           (stats.KBs ~= s.KBs or stats.Deaths ~= s.Deaths or stats.HKs ~= s.HKs or stats.Honor ~= s.Honor) then
            stats.KBs    = s.KBs
            stats.Deaths = s.Deaths
            stats.HKs    = s.HKs
            stats.Honor  = s.Honor
            changed = true
        end
    end
    if s.DamDone then stats.DamDone = s.DamDone end
    if s.HealDone then stats.HealDone = s.HealDone end

    if changed then
        mirrorToLegacy()
        Carbonite.Core.EventBus:Fire("COMBAT_STATS_UPDATED", self:GetStats())
    end
    return changed
end

function CombatStats:OnEnable()
    self:RegisterEvent("UPDATE_BATTLEFIELD_SCORE", "OnBattlefieldScore")

    -- Reset on BG entry/exit so cumulative counters don't carry over.
    Carbonite.Core.EventBus:Subscribe("BG_STATE_CHANGED", function() CombatStats:Reset() end)
end

function CombatStats:OnBattlefieldScore()
    self:Refresh()
end
