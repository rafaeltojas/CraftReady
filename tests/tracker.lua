-- Run with Lua 5.1 from the addon folder.
local now, uptime, actor, eventFrame, timers, icons = 1000000, 3000
local noop = function() end
local function widget()
    return setmetatable({ scripts = {}, shown = true }, { __index = function(_, key)
        if key == "SetScript" then return function(self, k, f) self.scripts[k] = f end end
        if key == "SetShown" then return function(self, v) self.shown = v end end
        if key == "Hide" then return function(self) self.shown = false end end
        if key == "Show" then return function(self) self.shown = true end end
        if key == "SetText" then return function(self, v) self.text = v end end
        if key == "GetCenter" then return function(self) return self.x or 0, self.y or 0 end end
        if key == "CreateTexture" or key == "CreateFontString" then return widget end
        return noop
    end })
end
UIParent = { GetCenter = function() return 0, 0 end }
GameTooltip = { IsOwned = function() return false end }
SlashCmdList = {}
function CreateFrame(kind, name, parent)
    local frame = widget()
    if not parent then eventFrame = frame
    elseif name then _G[name] = frame
    elseif parent == CraftReadyIndicators and kind == "Frame" then icons[#icons + 1] = frame end
    return frame
end
function GetServerTime() return now end
function GetTime() return uptime end
function UnitGUID() return actor.guid end
function UnitName() return "Test" end
function GetRealmName() return actor.realm or "First" end
C_SpellBook = { IsSpellKnown = function(id) return actor.known[id] or false end }
C_Spell = {
    GetSpellCooldown = function(id)
        if actor.unreadable == id then return nil end
        local length = actor.cooldowns[id] or 0
        return { startTime = length > 0 and actor.started or 0, duration = length, isEnabled = true }
    end,
    GetSpellInfo = function() end, GetSpellTexture = function() end,
}
C_Item = {
    GetItemNameByID = noop, GetItemIconByID = noop,
    GetItemCount = function(id) assert(id == 15846) return actor.shaker or 0 end,
    GetItemCooldown = function(id) assert(id == 15846) return actor.started, actor.itemCD or 0, true end,
}
C_SkillInfo = { GetSkillLineInfoByID = function(id) return { rank = actor.ranks[id] or 0 } end }
C_Traits = {
    GetConfigIDByTreeID = function(id) assert(id == 1187) return 9 end,
    GetNodeInfo = function(config, id)
        assert(config == 9 and id == 110284)
        return { currentRank = 1, entryIDsWithCommittedRanks = actor.committed and { 1 } or {} }
    end,
}
C_TradeSkillUI = {
    IsTradeSkillLinked = function() return actor.linked end,
    GetBaseProfessionInfo = function() return { professionID = 197 } end,
    GetRecipeInfo = function() return actor.recipe end,
    GetRecipeCooldown = function() return actor.recipeCD end,
}
local function timer(delay, fn)
    local t = { due = now + delay, fn = fn, Cancel = function(self) self.cancelled = true end }
    timers[#timers + 1] = t
    return t
end
C_Timer = { After = timer, NewTimer = timer }
local function advance(seconds)
    now, uptime = now + seconds, uptime + seconds
    local queued = timers
    timers = {}
    for _, t in ipairs(queued) do
        if not t.cancelled then
            if t.due <= now then t.fn() else timers[#timers + 1] = t end
        end
    end
end
local function fire(event, ...) eventFrame.scripts.OnEvent(eventFrame, event, ...) end
local function login(data)
    actor, timers, icons = data, {}, {}
    actor.started = uptime
    local ns = {}
    assert(loadfile("Tracker.lua"))("CraftReady", ns)
    assert(loadfile("Display.lua"))("CraftReady", ns)
    fire("PLAYER_LOGIN")
    advance(2)
end
local function checkIcons(moon, study, salt)
    for i, count in ipairs({moon, study, salt}) do
        assert(#icons[i].names == count, "Unexpected character count at icon " .. i)
        assert(icons[i].shown == (count > 0), "Unexpected visibility at icon " .. i)
    end
end
local MOON, STUDY, SALT = 18560, 1225469, 19566
local a = { guid = "a", known = {[STUDY] = true}, ranks = {[197] = 300, [165] = 250},
    cooldowns = {}, shaker = 1, linked = true, recipe = { learned = true } }
login(a)
fire("TRADE_SKILL_SHOW")
advance(1)
checkIcons(0, 1, 1) -- A linked recipe must not register a tailor.
a.linked, a.recipeCD = false, 60
fire("TRADE_SKILL_LIST_UPDATE")
advance(1)
checkIcons(0, 1, 1)
a.recipeCD = nil
fire("TRADE_SKILL_CLOSE")
advance(1)
assert(CraftReadyDB.characters.a.readyAt[MOON] > now)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 19567) -- Crafted the device.
checkIcons(0, 1, 1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", SALT)
checkIcons(0, 1, 0)
a.itemCD, a.started = 120, uptime
advance(1)
assert(CraftReadyDB.characters.a.readyAt[SALT] == now + 119)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", STUDY)
advance(1)
assert(CraftReadyDB.characters.a.readyAt[STUDY] > now + 82000) -- Delayed API returns zero.
local b = { guid = "b", realm = "Second", known = {}, committed = true, ranks = {}, cooldowns = {[STUDY] = 1.5} }
login(b)
checkIcons(0, 1, 0)
advance(65)
checkIcons(1, 1, 0)
advance(60)
checkIcons(1, 1, 1) -- Two offline timers expired while playing b.
advance(23 * 3600)
checkIcons(1, 2, 1)
assert(icons[2].count.text == "2" and icons[2].names[2] == "Test - Second")
-- Inventory, learned recipes and perks can change independently.
a.shaker, a.recipe, a.known[STUDY] = 0, { learned = false }, nil
login(a)
fire("TRADE_SKILL_SHOW")
advance(1)
checkIcons(0, 1, 0)
b.committed = false
login(b)
checkIcons(0, 0, 0)
assert(not CraftReadyIndicators.shown)
SlashCmdList.CRAFTREADY("move")
assert(CraftReadyIndicators.shown and icons[3].shown)
CraftReadyIndicators.x, CraftReadyIndicators.y = 100, 80
SlashCmdList.CRAFTREADY("lock")
assert(CraftReadyDB.position.x == 100 and CraftReadyDB.position.y == 80)
assert(not CraftReadyIndicators.shown)
SlashCmdList.CRAFTREADY("reset")
assert(not CraftReadyDB.position)
print("PASS: eligibility, linked recipes, casts, live timers, alts, expiry, grouping, visibility and positioning")
