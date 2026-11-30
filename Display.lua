local _, addon = ...
local SIZE, GAP = 30, 4
local WIDTH = 3 * SIZE + 2 * GAP
local bar, handle, icons = nil, nil, {}
local moving, wakeTimer, wakeAt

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

local function tooltip(icon)
    GameTooltip:SetOwner(icon, "ANCHOR_RIGHT")
    GameTooltip:SetText(icon.label, 1, 0.82, 0)
    for _, name in ipairs(icon.names) do GameTooltip:AddLine(name, 1, 1, 1) end
    if #icon.names == 0 then GameTooltip:AddLine("Position preview", 0.75, 0.75, 0.75) end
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
    bar:SetSize(WIDTH, SIZE + 22)
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    bar:Hide()
    position()

    handle = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    handle:SetSize(WIDTH, 21)
    handle:SetPoint("TOPLEFT")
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
        local info = C_Spell.GetSpellInfo(skill.id)
        icon.label = skill.item and (C_Item.GetItemNameByID(skill.item) or skill.name) or (info and info.name or skill.name)
        icon.count = icon:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        icon.count:SetPoint("BOTTOMRIGHT", -2, 2)
        icon:SetScript("OnEnter", tooltip)
        icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
        icons[index] = icon
    end
end

function addon.Render()
    if not bar then return end
    local now = GetServerTime()
    local nearest, visible = nil, 0
    for index, skill in ipairs(addon.skills) do
        local icon, names = icons[index], {}
        for _, character in pairs(CraftReadyDB.characters) do
            local at = character.eligible[skill.id] and character.readyAt[skill.id]
            if at then
                if at <= now then
                    names[#names + 1] = character.name
                elseif not nearest or at < nearest then
                    nearest = at
                end
            end
        end
        table.sort(names)
        icon.names = names
        if #names > 0 or moving then
            icon:ClearAllPoints()
            icon:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", visible * (SIZE + GAP), 0)
            icon:SetAlpha(#names > 0 and 1 or 0.55)
            icon.count:SetText(#names > 1 and tostring(#names) or "")
            icon:Show()
            if GameTooltip:IsOwned(icon) then tooltip(icon) end
            visible = visible + 1
        else
            if GameTooltip:IsOwned(icon) then GameTooltip:Hide() end
            icon:Hide()
        end
    end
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
    elseif text == "" or text == "move" then
        setMoving(text == "move" or not moving)
    else
        print("Craft Ready  |  /craftready move  |  /craftready lock  |  /craftready reset")
    end
end
