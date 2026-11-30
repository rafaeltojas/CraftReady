local _, addon = ...

local MOON, STUDY, SALT = 18560, 1225469, 19566
local SHAKER_ITEM = 15846
addon.skills = {
    { id = MOON, name = "Mooncloth", icon = "Interface\\Icons\\INV_Fabric_MoonRag_01" },
    { id = STUDY, name = "Dedicated Study", icon = "Interface\\Icons\\INV_Misc_Book_08" },
    { id = SALT, name = "Salt Shaker", icon = "Interface\\Icons\\INV_Egg_05", item = SHAKER_ITEM },
}

-- Used only after a successful cast, while the game is publishing its timer.
local fallbackHours = { [MOON] = 95, [STUDY] = 23, [SALT] = 71 }
local character, tradeOpen, refreshQueued
local events = CreateFrame("Frame")
local secret = issecretvalue or function() return false end

local function known(id)
    return C_SpellBook.IsSpellKnown(id) or (IsPlayerSpell and IsPlayerSpell(id)) or false
end

local function remaining(start, duration, enabled, rate)
    if secret(start) or secret(duration) or secret(enabled) or secret(rate) then return end
    if type(start) ~= "number" or type(duration) ~= "number" or enabled == false or enabled == 0 then return end
    if duration <= 2 then return 0 end -- A global cooldown isn't a profession timer.
    local elapsed = GetTime() - start
    if elapsed < -1 then elapsed = elapsed + 4294967.296 end -- WoW's 32-bit millisecond clock.
    return math.max(0, math.ceil(duration / (rate and rate > 0 and rate or 1) - math.max(0, elapsed)))
end

local function spellRemaining(id)
    local cd = C_Spell.GetSpellCooldown(id)
    if cd then return remaining(cd.startTime, cd.duration, cd.isEnabled, cd.modRate) end
end

local function skillRank(id)
    local line = C_SkillInfo.GetSkillLineInfoByID(id)
    return line and line.rank or 0
end

local function knowsStudy()
    if known(STUDY) then return true end
    if not C_Traits then return false end
    local tree = Constants and Constants.LegacyConsts and Constants.LegacyConsts.LEGACY_TREE_PROFESSIONS_ID or 1187
    local config = C_Traits.GetConfigIDByTreeID(tree)
    if not config or config == 0 then return false end
    local node = C_Traits.GetNodeInfo(config, 110284)
    -- Only count a point the player has actually applied to the Legacy tree.
    return node and node.entryIDsWithCommittedRanks and next(node.entryIDsWithCommittedRanks) ~= nil
end

local function moonRecipe()
    local trade = C_TradeSkillUI
    if (trade.IsTradeSkillLinked and trade.IsTradeSkillLinked())
        or (trade.IsTradeSkillGuild and trade.IsTradeSkillGuild())
        or (trade.IsTradeSkillGuildMember and trade.IsTradeSkillGuildMember())
        or (trade.IsNPCCrafting and trade.IsNPCCrafting())
        or (trade.IsDataSourceChanging and trade.IsDataSourceChanging())
        or (tradeOpen and trade.IsTradeSkillReady and not trade.IsTradeSkillReady()) then return end
    local profession = tradeOpen and trade.GetBaseProfessionInfo()
    local ownBook = profession and profession.professionID == 197
    local recipe = trade.GetRecipeInfo(MOON)
    local learned = recipe and recipe.learned
    if not learned and ownBook and recipe then return false end
    if not learned and not known(MOON) and not character.moonLearned then return end
    local seconds = trade.GetRecipeCooldown and trade.GetRecipeCooldown(MOON)
    if secret(seconds) then seconds = nil end
    if seconds == nil and learned and ownBook and trade.GetRecipeCooldown then seconds = 0 end
    return learned or nil, seconds
end

local function record(id, eligible, seconds, now)
    eligible = eligible or nil
    local previous = character.readyAt[id]
    local at = previous
    if eligible and seconds ~= nil then
        if seconds > 0 then
            at = now + seconds
        elseif not previous or previous <= now then
            -- An empty API result on login or just after casting must not erase a running timer.
            at = 0
        end
    end
    local changed = character.eligible[id] ~= eligible or previous ~= at
    character.eligible[id], character.readyAt[id] = eligible, at
    return changed
end

local function refresh()
    if not character then return end
    local now = GetServerTime()
    local learned, recipeSeconds = moonRecipe()
    if learned ~= nil then character.moonLearned = learned end
    local tailor = skillRank(197)
    if character.moonLearned and tailor == 0 and not known(3908) and skillRank(95) > 0 then character.moonLearned = nil end
    local canMoon = known(MOON) or (tailor > 0 and character.moonLearned)
    local moonSeconds = canMoon and spellRemaining(MOON) or nil
    if recipeSeconds then moonSeconds = math.max(moonSeconds or 0, recipeSeconds) end
    local moonChanged = record(MOON, canMoon, moonSeconds, now)

    local canStudy = knowsStudy()
    local studyChanged = record(STUDY, canStudy, canStudy and spellRemaining(STUDY) or nil, now)

    local hasShaker = skillRank(165) >= 250 and C_Item.GetItemCount(SHAKER_ITEM) > 0
    local saltSeconds
    if hasShaker then
        saltSeconds = remaining(C_Item.GetItemCooldown(SHAKER_ITEM))
        local spellSeconds = spellRemaining(SALT)
        if spellSeconds and spellSeconds > 0 then saltSeconds = math.max(saltSeconds or 0, spellSeconds) end
    end
    local saltChanged = record(SALT, hasShaker, saltSeconds, now)
    if moonChanged or studyChanged or saltChanged then addon.Render() end
end

local function queueRefresh()
    if refreshQueued or not character then return end
    refreshQueued = true
    C_Timer.After(0.2, function()
        refreshQueued = false
        refresh()
    end)
end

for _, event in ipairs({
    "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED",
    "SKILL_LINES_CHANGED", "TRAIT_CONFIG_UPDATED", "BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN",
    "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED",
}) do events:RegisterEvent(event) end
events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
events:SetScript("OnEvent", function(_, event, unit, _, spellID)
    if event == "PLAYER_LOGIN" then
        CraftReadyDB = CraftReadyDB or {}
        CraftReadyDB.characters = CraftReadyDB.characters or {}
        local guid = UnitGUID("player")
        character = CraftReadyDB.characters[guid] or { eligible = {}, readyAt = {} }
        CraftReadyDB.characters[guid] = character
        character.name = UnitName("player") .. " - " .. GetRealmName()
        addon.InitializeDisplay()
        refresh()
        addon.Render() -- Also show other characters when this character tracks nothing.
        C_Timer.After(2, refresh)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if not character or secret(spellID) or not fallbackHours[spellID] then return end
        character.readyAt[spellID] = GetServerTime() + fallbackHours[spellID] * 3600
        if spellID == MOON then character.moonLearned = true end
        addon.Render()
        queueRefresh()
        C_Timer.After(1, refresh)
    else
        if event == "TRADE_SKILL_SHOW" then tradeOpen = true end
        if event == "TRADE_SKILL_CLOSE" then tradeOpen = false end
        queueRefresh()
    end
end)
