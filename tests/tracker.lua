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
GameTooltip = {
    IsOwned = function(self, icon) return self.owner == icon end,
    SetOwner = function(self, icon) self.owner = icon end,
    ClearLines = function(self) self.lines, self.notes = {}, {} end,
    SetText = noop, AddLine = function(self, note) table.insert(self.notes, note) end, Show = noop,
    AddDoubleLine = function(self, name, status) self.lines[#self.lines + 1] = { name, status } end,
    Hide = function(self) self.owner = nil end,
}
local checkbox
Settings = {
    VarType = { Boolean = "boolean" },
    RegisterVerticalLayoutCategory = function(name) return name end,
    RegisterAddOnSetting = function(category, _, key, db, _, _, default)
        assert(category == "Craft Ready" and default == true)
        return {
            SetValueChangedCallback = function(self, cb) self.callback = cb end,
            SetValue = function(self, value) db[key] = value; self.callback(self, value) end,
        }
    end,
    CreateCheckbox = function(_, setting) checkbox = setting end,
    RegisterAddOnCategory = noop,
}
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
    GetSpellInfo = function(id) return {name = "Spell " .. id} end, GetSpellTexture = function() end,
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
    IsDataSourceChanging = function() return actor.changing end,
    GetBaseProfessionInfo = function() return { professionID = actor.profession or 197 } end,
    GetRecipeInfo = function(id)
        if id == 18560 then return actor.recipe end
        return actor.recipes and actor.recipes[id]
    end,
    GetRecipeCooldown = function(id)
        if id == 18560 then return actor.recipeCD end
        return actor.recipeTimes and actor.recipeTimes[id]
    end,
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
local function checkIcons(moon, study, salt, waiting)
    for i, count in ipairs({moon, study, salt}) do
        assert(#icons[i].names == count, "Unexpected character count at icon " .. i)
        local visible = count > 0 or (waiting or ""):find(tostring(i), 1, true) ~= nil
        assert(icons[i].shown == visible, "Unexpected visibility at icon " .. i)
    end
end
local MOON, STUDY, SALT = 18560, 1225469, 19566
local a = { guid = "a", known = {[STUDY] = true}, ranks = {[197] = 300, [165] = 250},
    cooldowns = {}, shaker = 1, linked = true, recipe = { learned = true } }
login(a)
assert(CraftReadyDB.showCooldowns == true)
fire("TRADE_SKILL_SHOW")
advance(1)
checkIcons(0, 1, 1) -- A linked recipe must not register a tailor.
a.linked, a.recipeCD = false, 60
fire("TRADE_SKILL_LIST_UPDATE")
advance(1)
checkIcons(0, 1, 1, "1")
assert(icons[1].timer.text == "1m")
a.recipeCD = nil
fire("TRADE_SKILL_CLOSE")
advance(1)
assert(CraftReadyDB.characters.a.readyAt[MOON] > now)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 19567) -- Crafted the device.
checkIcons(0, 1, 1, "1")
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", SALT)
checkIcons(0, 1, 0, "13")
a.itemCD, a.started = 120, uptime
advance(1)
assert(CraftReadyDB.characters.a.readyAt[SALT] == now + 119)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", STUDY)
advance(1)
assert(CraftReadyDB.characters.a.readyAt[STUDY] > now + 82000) -- Delayed API returns zero.
local b = { guid = "b", realm = "Second", known = {}, committed = true, ranks = {}, cooldowns = {[STUDY] = 1.5} }
SlashCmdList.CRAFTREADY("timers off")
login(b)
checkIcons(0, 1, 0)
assert(CraftReadyDB.showCooldowns == false and icons[2].timer.text == "")
checkbox:SetValue(true)
checkIcons(0, 1, 0, "13")
assert(icons[2].count.text == "1" and icons[2].timer.text == "22h")
icons[2].scripts.OnEnter(icons[2])
assert(GameTooltip.lines[1][1] == "Test - Second" and GameTooltip.lines[1][2] == "Ready")
assert(GameTooltip.lines[2][1] == "Test - First" and GameTooltip.lines[2][2] == "22h 59m")
checkbox:SetValue(false)
assert(#GameTooltip.lines == 1 and icons[2].count.text == "")
SlashCmdList.CRAFTREADY("timers on")
icons[2].scripts.OnLeave()
advance(65)
checkIcons(1, 1, 0, "3")
assert(icons[3].timer.text:match("^%d+s$"))
advance(60)
checkIcons(1, 1, 1) -- Two offline timers expired while playing b.
advance(23 * 3600)
checkIcons(1, 2, 1)
assert(icons[2].count.text == "2" and icons[2].names[2] == "Test - Second")
assert(icons[2].timer.text == "" and #icons[2].pending == 0)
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
-- A returning account with a 1.0 database gets visible timers without losing its records.
CraftReadyDB.showCooldowns = nil
CraftReadyDB.characters.a.eligible[STUDY] = true
CraftReadyDB.characters.a.readyAt[STUDY] = now + 3665
b.committed, b.cooldowns[STUDY] = true, 62
login(b)
checkIcons(0, 0, 0, "2")
assert(icons[2].timer.text == "1m" and icons[2].pending[1].name == "Test - Second")
advance(3)
assert(icons[2].timer.text == "57s")
advance(1)
advance(1)
assert(icons[2].timer.text == "55s")
advance(56)
checkIcons(0, 1, 0)
assert(icons[2].timer.text == "1h" and icons[2].count.text == "1")
print("PASS: tracker, default timers, persisted settings, mixed alts, tooltip and countdown transitions")

local ARC, LEGION, AIR, FIRE, GOLD, SILVER = 17187, 1317279, 17559, 25146, 11479, 11480
local alch = { guid = "alch", ranks = {[171]=300,[95]=200}, known = {}, cooldowns = {},
    profession = 171, linked = true, recipes = {}, recipeTimes = {} }
for _, id in ipairs({ARC, LEGION, AIR, 17560, 17561, 17562, 17563, 17564, 17565, 17566, FIRE, GOLD, SILVER}) do
    alch.recipes[id] = {learned = true}
end
login(alch)
fire("TRADE_SKILL_SHOW")
advance(1)
assert(not icons[4].shown and not icons[5].shown and not icons[6].shown)
alch.linked, alch.changing = false, true
fire("TRADE_SKILL_LIST_UPDATE")
advance(1)
assert(not icons[4].shown)
alch.changing, alch.recipeTimes[LEGION] = false, 1800
fire("TRADE_SKILL_LIST_UPDATE")
advance(1)
local data = CraftReadyDB.characters.alch
assert(#icons == 6 and #icons[4].pending == 1 and icons[4].timer.text == "30m")
assert(#icons[5].names == 1 and #icons[6].names == 1)
icons[4].scripts.OnEnter(icons[4])
assert(icons[4].label == "Alchemy Transmute (shared)" and GameTooltip.notes[1]:find(tostring(LEGION), 1, true))
icons[4].scripts.OnLeave()
alch.recipeTimes[LEGION] = nil
for _, cast in ipairs({{ARC,169200},{LEGION,169200},{AIR,82800},{17560,82800},{17561,82800},
    {17562,82800},{17563,82800},{17564,82800},{17565,82800},{17566,82800},{FIRE,600},{22430,7200}}) do
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", cast[1])
    assert(data.readyAt[ARC] == now + cast[2] and not data.transmutes[22430])
    advance(1)
    assert(data.readyAt[ARC] == now + cast[2] - 1 and #icons[5].names == 1 and #icons[6].names == 1)
end
alch.recipeTimes[AIR] = 45 -- A learned recipe reports the true shared cooldown.
fire("TRADE_SKILL_LIST_UPDATE")
advance(1)
assert(data.readyAt[ARC] == now + 45)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", GOLD)
assert(data.readyAt[GOLD] == now + 3600 and #icons[6].names == 1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", SILVER)
assert(data.readyAt[SILVER] == now + 3600 and data.readyAt[ARC] == now + 45)
local other = { guid="other", realm="Other", ranks={[171]=275}, known={[AIR]=true}, cooldowns={} }
login(other)
assert(#icons[4].names == 1 and #icons[4].pending == 1 and icons[4].count.text == "1")
SlashCmdList.CRAFTREADY("timers off")
assert(icons[4].shown and not icons[5].shown and not icons[6].shown)
advance(46)
assert(#icons[4].names == 2 and not icons[5].shown)
advance(3600)
assert(icons[5].shown and icons[6].shown and #icons[5].names == 1)
other.ranks, other.known = {[95]=200}, {}
fire("SKILL_LINES_CHANGED")
advance(1)
assert(not CraftReadyDB.characters.other.eligible[ARC] and #icons[4].names == 1)
alch.recipeTimes, alch.recipes = {}, {}
login(alch)
assert(#icons[4].names == 1 and #icons[5].names == 1 and #icons[6].names == 1)
print("PASS: 13 alchemy transmutes, three cooldowns, learned recipes, foreign books, live corrections and offline alts")
