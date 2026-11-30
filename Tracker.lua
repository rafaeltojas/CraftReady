local _, addon = ...

local MOON, STUDY, SALT = 18560, 1225469, 19566
local SHAKER_ITEM = 15846
local ALCHEMY, ARCANITE, ELEMENTAL_FIRE = 171, 17187, 25146
local transmutes = {
    { id = ARCANITE, name = "Alchemy Transmute (shared)", shared = true, icon = "Interface\\Icons\\INV_Misc_StoneTablet_05",
      recipes = { ARCANITE, 1317279, 17559, 17560, 17561, 17562, 17563, 17564, 17565, 17566, 22430 } },
}
addon.skills = {
    { id = MOON, name = "Mooncloth", icon = "Interface\\Icons\\INV_Fabric_MoonRag_01" },
    { id = STUDY, name = "Dedicated Study", icon = "Interface\\Icons\\INV_Misc_Book_08" },
    { id = SALT, name = "Salt Shaker", icon = "Interface\\Icons\\INV_Egg_05", item = SHAKER_ITEM },
}

-- Forever 1.60.1 SpellCategories / SpellCooldowns. Only used between a successful
-- cast and the client's first positive cooldown reading. Category 310 is shared.
local fallbackSeconds = {
    [MOON] = 95 * 3600, [STUDY] = 23 * 3600, [SALT] = 71 * 3600,
    [ARCANITE] = 47 * 3600, [1317279] = 47 * 3600,
    [ELEMENTAL_FIRE] = 600, [22430] = 2 * 3600,
}
local transmuteGroup = {}
for _, group in ipairs(transmutes) do
    table.insert(addon.skills, group)
    for _, id in ipairs(group.recipes) do
        transmuteGroup[id] = group.id
        if not fallbackSeconds[id] then fallbackSeconds[id] = 23 * 3600 end -- Essence conversions.
    end
end

-- ItemEffect in Forever 1.60.1. The six transporters share item category 2467.
local devices = {
    { id = 11209, name = "Signet of Expertise", item = 8703, hours = 3, icon = "Interface\\Icons\\INV_Jewelry_Ring_13",
      variants = { { item = 8703, spell = 11209, profession = 164, rank = 185 } } },
    { id = 21935, name = "Snowmaster 9000", item = 17716, hours = 23, icon = "Interface\\Icons\\INV_Ammo_Snowball",
      variants = { { item = 17716, spell = 21935, profession = 202, rank = 190 } } },
    { id = 23442, name = "Engineering Transporters", shared = true, item = 18984, hours = 4, icon = "Interface\\Icons\\INV_Misc_EngGizmos_07",
      variants = {
        { item = 18984, spell = 23442, profession = 202, rank = 260, specialty = 20222, name = "Dimensional Ripper - Everlook" },
        { item = 18986, spell = 23453, profession = 202, rank = 260, specialty = 20219, name = "Ultrasafe Transporter: Gadgetzan" },
        { item = 260823, spell = 1269339, profession = 202, rank = 300, name = "Dimensional Transporter - Mt. Hyjal" },
        { item = 260819, spell = 23453, name = "EZ-Thro Field Transporter: Gadgetzan" },
        { item = 260820, spell = 23442, name = "SAF-T Emergency Ripper: Everlook" },
        { item = 260821, spell = 1269339, name = "EZ and SAF Field Transporter: Mt. Hyjal" },
      } },
}
local deviceGroup = {}
for _, group in ipairs(devices) do
    table.insert(addon.skills, group)
    for _, variant in ipairs(group.variants) do
        deviceGroup[variant.spell] = group.id
        fallbackSeconds[variant.spell] = group.hours * 3600
    end
end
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

local function tradeSource()
    local trade = C_TradeSkillUI
    if (trade.IsTradeSkillLinked and trade.IsTradeSkillLinked())
        or (trade.IsTradeSkillGuild and trade.IsTradeSkillGuild())
        or (trade.IsTradeSkillGuildMember and trade.IsTradeSkillGuildMember())
        or (trade.IsNPCCrafting and trade.IsNPCCrafting())
        or (trade.IsDataSourceChanging and trade.IsDataSourceChanging())
        or (tradeOpen and trade.IsTradeSkillReady and not trade.IsTradeSkillReady()) then return end
    local profession = tradeOpen and trade.GetBaseProfessionInfo()
    if tradeOpen and not (profession and profession.professionID) then return end
    return true, profession and profession.professionID or nil
end

local function readRecipe(id, professionID, readable, openProfession, alreadyKnown)
    if not readable or (openProfession and openProfession ~= professionID) then return end
    local trade = C_TradeSkillUI
    local ownBook = openProfession == professionID
    local recipe = trade.GetRecipeInfo(id)
    local learned = recipe and recipe.learned
    if learned == false and ownBook then return false end
    if not learned and not alreadyKnown then return end
    local seconds = trade.GetRecipeCooldown and trade.GetRecipeCooldown(id)
    if secret(seconds) then return learned or nil end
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

local function refreshAlchemy(readable, openProfession, now)
    local learned = character.transmutes
    local alchemist = skillRank(ALCHEMY) > 0 or known(2259) or openProfession == ALCHEMY
    if not alchemist and not learned then return false end
    if not alchemist and skillRank(95) > 0 then
        character.transmutes = nil
        for _, group in ipairs(transmutes) do character.eligible[group.id] = nil end
        return true
    end
    learned = learned or {}
    character.transmutes = learned
    local changed = false
    for _, group in ipairs(transmutes) do
        local eligible, longest
        for _, id in ipairs(group.recipes) do
            local inSpellbook = known(id)
            local inRecipeBook, recipeCD = readRecipe(id, ALCHEMY, readable, openProfession, inSpellbook or learned[id])
            if inSpellbook or inRecipeBook ~= nil then
                local knows = inSpellbook or inRecipeBook or nil
                if learned[id] ~= knows then learned[id], changed = knows, true end
            end
            if learned[id] then
                eligible = true
                local spellCD = spellRemaining(id)
                if recipeCD or spellCD then longest = math.max(longest or 0, recipeCD or 0, spellCD or 0) end
            end
        end
        if record(group.id, eligible, longest, now) then changed = true end
    end
    return changed
end

local function migrateShortTransmutes(db)
    if db.longCooldownsOnly then return end
    for _, entry in pairs(db.characters) do
        local learned = entry.transmutes
        if learned then
            learned[11479], learned[11480], learned[ELEMENTAL_FIRE] = nil, nil, nil
            if not next(learned) then entry.eligible[ARCANITE] = nil end
        end
        entry.eligible[11479], entry.eligible[11480] = nil, nil
        entry.readyAt[11479], entry.readyAt[11480] = nil, nil
    end
    db.longCooldownsOnly = true
end

local function refreshDevices(now)
    local owned = character.devices or {}
    character.devices = owned
    local changed = false
    for _, group in ipairs(devices) do
        local eligible, longest
        for _, variant in ipairs(group.variants) do
            local usable = (not variant.profession or skillRank(variant.profession) >= variant.rank)
                and (not variant.specialty or known(variant.specialty))
                and C_Item.GetItemCount(variant.item) > 0 or nil
            if owned[variant.item] ~= usable then owned[variant.item], changed = usable, true end
            if usable then
                eligible = true
                local start, duration, enabled = C_Item.GetItemCooldown(variant.item)
                local seconds = remaining(start, duration, enabled)
                if seconds then
                    -- Equipping a trinket can briefly lock it independently of its profession cooldown.
                    if duration <= 3600 then seconds = 0 end
                    longest = math.max(longest or 0, seconds)
                end
            end
        end
        if record(group.id, eligible, longest, now) then changed = true end
    end
    return changed
end

local function refresh()
    if not character then return end
    local now = GetServerTime()
    local readable, openProfession = tradeSource()
    local learned, recipeSeconds = readRecipe(MOON, 197, readable, openProfession, known(MOON) or character.moonLearned)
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
    local alchemyChanged = refreshAlchemy(readable, openProfession, now)
    local devicesChanged = refreshDevices(now)
    if moonChanged or studyChanged or saltChanged or alchemyChanged or devicesChanged then addon.Render() end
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
    "SKILL_LINES_CHANGED", "TRAIT_CONFIG_UPDATED", "BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN", "PLAYER_EQUIPMENT_CHANGED",
    "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED",
}) do events:RegisterEvent(event) end
events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
events:SetScript("OnEvent", function(_, event, unit, _, spellID)
    if event == "PLAYER_LOGIN" then
        CraftReadyDB = CraftReadyDB or {}
        CraftReadyDB.characters = CraftReadyDB.characters or {}
        migrateShortTransmutes(CraftReadyDB)
        local guid = UnitGUID("player")
        character = CraftReadyDB.characters[guid] or { eligible = {}, readyAt = {} }
        CraftReadyDB.characters[guid] = character
        character.name = UnitName("player") .. " - " .. GetRealmName()
        addon.InitializeDisplay()
        refresh()
        addon.Render() -- Also show other characters when this character tracks nothing.
        C_Timer.After(2, refresh)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if not character or secret(spellID) or not fallbackSeconds[spellID] then return end
        local group = transmuteGroup[spellID]
        if group then
            character.transmutes = character.transmutes or {}
            character.transmutes[spellID] = true
            character.eligible[group] = true
        end
        -- Elemental Fire has no icon but can briefly block a learned long transmute.
        local key = group or deviceGroup[spellID] or (spellID == ELEMENTAL_FIRE and ARCANITE) or spellID
        character.readyAt[key] = GetServerTime() + fallbackSeconds[spellID]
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
