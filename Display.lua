local _, addon = ...
local SIZE, GAP = 30, 4
local MIN_WIDTH = 3 * SIZE + 2 * GAP
local bar, handle, icons = nil, nil, {}
local moving, wakeTimer, wakeAt, timerSetting

local function position()
    local pos = CraftReadyDB.position
    bar:ClearAllPoints()
    bar:SetPoint("CENTER", UIParent, "CENTER", pos and pos.x or 135, pos and pos.y or 72)
end

local function endDrag()
    bar:StopMovingOrSizing()
    local x, y = bar:GetCenter()
    local cx, cy = UIParent:GetCenter()
    CraftReadyDB.position = { x = x - cx, y = y - cy }
    bar:SetUserPlaced(false)
    position()
end

-- Return the label and how many seconds it will stay accurate.
local function countdown(seconds, detailed)
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor(seconds / 60)
    if hours > 0 and not detailed then return hours .. "h", seconds % 3600 + 1 end
    if hours > 0 then return ("%dh %02dm"):format(hours, minutes % 60), seconds % 60 + 1 end
    if minutes > 0 then return minutes .. "m", seconds % 60 + 1 end
    return math.ceil(seconds) .. "s", 1
end

local function groupDetails(skill, character)
    local names = {}
    if skill.variants then
        for _, variant in ipairs(skill.variants) do
            if character.devices and character.devices[variant.item] then
                names[#names + 1] = C_Item.GetItemNameByID(variant.item) or variant.name
            end
        end
    else
        for _, id in ipairs(skill.recipes) do
            if character.transmutes and character.transmutes[id] then
                local info = C_Spell.GetSpellInfo(id)
                if info and info.name then names[#names + 1] = info.name end
            end
        end
    end
    return table.concat(names, ", ")
end

local function tooltip(icon, now, recipes)
    GameTooltip:ClearLines()
    GameTooltip:SetText(icon.label, 1, 0.82, 0)
    local function listRecipes(name)
        if recipes and recipes[name] ~= "" then GameTooltip:AddLine(recipes[name], 0.75, 0.75, 0.75, true) end
    end
    for _, name in ipairs(icon.names) do
        GameTooltip:AddDoubleLine(name, "Ready", 1, 1, 1, 0.45, 1, 0.45)
        listRecipes(name)
    end
    for _, entry in ipairs(icon.pending) do
        local label = countdown(entry.at - now, true)
        GameTooltip:AddDoubleLine(entry.name, label, 1, 1, 1, 1, 0.82, 0.4)
        listRecipes(entry.name)
    end
    if #icon.names == 0 and #icon.pending == 0 then GameTooltip:AddLine("Position preview", 0.75, 0.75, 0.75) end
    GameTooltip:Show()
end

local function setMoving(value)
    if not bar then return end
    if moving then endDrag() end
    moving = value
    handle:SetShown(moving)
    addon.Render()
end

function addon.InitializeDisplay()
    bar = CreateFrame("Frame", "CraftReadyIndicators", UIParent)
    bar:SetSize(MIN_WIDTH, SIZE + 22)
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    bar:Hide()
    position()

    handle = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    handle:SetHeight(21)
    handle:SetPoint("TOPLEFT")
    handle:SetPoint("TOPRIGHT")
    handle:SetText("Drag  /  Done")
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function() bar:StartMoving() end)
    handle:SetScript("OnDragStop", endDrag)
    handle:SetScript("OnClick", function() setMoving(false) end)
    handle:Hide()

    for index, skill in ipairs(addon.skills) do
        local icon = CreateFrame("Frame", nil, bar)
        icon:SetSize(SIZE, SIZE)
        icon:EnableMouse(true)
        local edge = icon:CreateTexture(nil, "BACKGROUND")
        edge:SetAllPoints()
        edge:SetColorTexture(0.68, 0.52, 0.24, 1)
        local texture = icon:CreateTexture(nil, "ARTWORK")
        texture:SetPoint("TOPLEFT", 1, -1)
        texture:SetPoint("BOTTOMRIGHT", -1, 1)
        texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        local asset = skill.item and C_Item.GetItemIconByID(skill.item) or C_Spell.GetSpellTexture(skill.id)
        texture:SetTexture(asset or skill.icon)
        icon.texture = texture
        local info = C_Spell.GetSpellInfo(skill.id)
        if skill.shared then
            icon.label = skill.name
        elseif skill.item then
            icon.label = C_Item.GetItemNameByID(skill.item) or skill.name
        else
            icon.label = info and info.name or skill.name
        end
        icon.count = icon:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        icon.count:SetPoint("TOPRIGHT", -1, -1)
        icon.timer = icon:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        icon.timer:SetPoint("BOTTOM", 0, 1)
        icon:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            addon.Render()
        end)
        icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
        icons[index] = icon
    end

    if CraftReadyDB.showCooldowns == nil then CraftReadyDB.showCooldowns = true end
    local category = Settings.RegisterVerticalLayoutCategory("Craft Ready")
    timerSetting = Settings.RegisterAddOnSetting(category, "CRAFT_READY_SHOW_COOLDOWNS", "showCooldowns",
        CraftReadyDB, Settings.VarType.Boolean, "Show remaining cooldowns", true)
    timerSetting:SetValueChangedCallback(function() addon.Render() end)
    Settings.CreateCheckbox(category, timerSetting,
        "Show the next cooldown on each icon and the time left for each character in the tooltip.")
    Settings.RegisterAddOnCategory(category)
end

local function soonest(a, b)
    if not a or b < a then return b end
    return a
end

local function pendingOrder(a, b)
    if a.at == b.at then return a.name < b.name end
    return a.at < b.at
end

function addon.Render()
    if not bar then return end
    local now = GetServerTime()
    local nearest, visible = nil, 0
    for index, skill in ipairs(addon.skills) do
        local icon, names, pending = icons[index], {}, {}
        local hovered = GameTooltip:IsOwned(icon)
        local recipes = hovered and skill.shared and {}
        for _, character in pairs(CraftReadyDB.characters) do
            local at = character.eligible[skill.id] and character.readyAt[skill.id]
            if at then
                if recipes and (at <= now or CraftReadyDB.showCooldowns) then
                    recipes[character.name] = groupDetails(skill, character)
                end
                if at <= now then
                    names[#names + 1] = character.name
                else
                    nearest = soonest(nearest, at)
                    if CraftReadyDB.showCooldowns then
                        pending[#pending + 1] = { name = character.name, at = at }
                        if hovered then
                            local _, delay = countdown(at - now, true)
                            nearest = soonest(nearest, now + delay)
                        end
                    end
                end
            end
        end
        table.sort(names)
        table.sort(pending, pendingOrder)
        icon.names, icon.pending = names, pending
        if #names > 0 or #pending > 0 or moving then
            icon:ClearAllPoints()
            icon:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", visible * (SIZE + GAP), 0)
            icon:SetAlpha((#names > 0 or #pending > 0) and 1 or 0.55)
            icon.texture:SetDesaturated(#names == 0 and #pending > 0)
            local showCount = #names > 1 or (#names > 0 and #pending > 0)
            icon.count:SetText(showCount and tostring(#names) or "")
            local label = ""
            if pending[1] then
                local delay
                label, delay = countdown(pending[1].at - now, false)
                nearest = soonest(nearest, now + delay)
            end
            icon.timer:SetText(label)
            icon:Show()
            if hovered then tooltip(icon, now, recipes) end
            visible = visible + 1
        else
            if GameTooltip:IsOwned(icon) then GameTooltip:Hide() end
            icon:Hide()
        end
    end
    bar:SetWidth(math.max(MIN_WIDTH, visible * (SIZE + GAP) - GAP))
    bar:SetShown(visible > 0)
    if nearest ~= wakeAt then
        if wakeTimer then wakeTimer:Cancel() end
        wakeAt, wakeTimer = nearest, nil
        if nearest then
            wakeTimer = C_Timer.NewTimer(nearest - now + 0.1, function()
                wakeAt, wakeTimer = nil, nil
                addon.Render()
            end)
        end
    end
end

SLASH_CRAFTREADY1 = "/craftready"
SlashCmdList.CRAFTREADY = function(text)
    text = (text or ""):lower():match("^%s*(.-)%s*$")
    if text == "reset" then
        if not bar then return end
        setMoving(false)
        CraftReadyDB.position = nil
        position()
    elseif text == "lock" then
        setMoving(false)
    elseif text == "timers on" or text == "timers off" then
        if timerSetting then timerSetting:SetValue(text == "timers on") end
    elseif text == "" or text == "move" then
        setMoving(text == "move" or not moving)
    else
        print("Craft Ready  |  /craftready move  |  /craftready lock  |  /craftready reset  |  /craftready timers on/off")
    end
end
