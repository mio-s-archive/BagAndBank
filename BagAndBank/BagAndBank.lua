local characterBank = Enum.BankType.Character
local columns, rows, cellSize = 8, 11, 42
local pageSize = columns * rows
local slotSize, firstSlotY = 35, 57
local db, bag, dragHandle, moveAnchor, bankView
local dragging = false
local page = 1
local itemSlots = {}

local function HideItemTooltip(slot)
    if GameTooltip:IsOwned(slot) then
        GameTooltip:Hide()
    end
end

local function ShowSlotTooltip(slot)
    if not slot.item and not slot.tooltip then
        return
    end
    GameTooltip:SetOwner(slot, "ANCHOR_RIGHT")
    if slot.item then
        GameTooltip:SetHyperlink(slot.item.link)
    else
        GameTooltip:SetText(slot.tooltip)
    end
    GameTooltip:Show()
end

local function RefreshBagSlots(frame, savedSlots)
    local slotCount = savedSlots and #savedSlots or 0
    frame.bagLabel:SetShown(slotCount > 0)
    for index = 1, math.max(slotCount, #frame.bagSlots) do
        local slot = frame.bagSlots[index]
        local saved = savedSlots and savedSlots[index]
        if saved then
            if not slot then
                slot = CreateFrame("Frame", nil, frame)
                slot:SetSize(28, 28)
                slot:EnableMouse(true)
                local background = slot:CreateTexture(nil, "BACKGROUND")
                background:SetAllPoints()
                background:SetAtlas("bank-frame-bag-slot-bg", false)
                slot.icon = slot:CreateTexture(nil, "ARTWORK")
                slot.icon:SetPoint("TOPLEFT", 2, -2)
                slot.icon:SetPoint("BOTTOMRIGHT", -2, 2)
                slot.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
                slot.lock = slot:CreateTexture(nil, "ARTWORK")
                slot.lock:SetAllPoints()
                slot.lock:SetAtlas("bankslot-icon-lock", false)
                local border = slot:CreateTexture(nil, "OVERLAY")
                border:SetAllPoints()
                border:SetAtlas("bank-frame-bag-slotframe", false)
                slot:SetScript("OnEnter", ShowSlotTooltip)
                slot:SetScript("OnLeave", HideItemTooltip)
                slot:SetScript("OnHide", HideItemTooltip)
                frame.bagSlots[index] = slot
            end
            HideItemTooltip(slot)
            slot:ClearAllPoints()
            local spacing = math.min(38, 360 / slotCount)
            slot:SetPoint("BOTTOM", frame, "BOTTOM", (index - (slotCount + 1) / 2) * spacing, 39)
            slot.item = saved.item
            slot.tooltip = saved.unlocked and "Unlocked bank bag slot (empty)" or "Locked bank bag slot"
            slot.icon:SetTexture(saved.item and saved.item.icon)
            slot.icon:SetShown(saved.item ~= nil)
            slot.lock:SetShown(not saved.unlocked)
            slot:Show()
        else
            slot:Hide()
        end
    end
end

local function RefreshBankView()
    local snapshot = db.bank
    local items = snapshot and snapshot.items
    -- Older snapshots record occupied slots in order without their empty slots.
    local slotCount = snapshot and (snapshot.slotCount or #items) or 0
    local pageCount = math.max(1, math.ceil(slotCount / pageSize))
    local visibleRows = math.ceil(math.min(slotCount, pageSize) / columns)
    page = math.max(1, math.min(page, pageCount))
    bankView:SetHeight(firstSlotY + math.max(3, visibleRows) * cellSize + 92)

    if snapshot then
        bankView.status:SetText("Last synced " .. date("%Y-%m-%d %H:%M", snapshot.savedAt))
        bankView.message:SetText(slotCount == 0 and "Your bank was empty at the last visit." or "")
        bankView.layoutHint:SetShown(not snapshot.bagSlots)
    else
        bankView.status:SetText("")
        bankView.message:SetText("Open your bank once to save its contents.")
        bankView.layoutHint:Hide()
    end

    local firstSlot = (page - 1) * pageSize
    for index, slot in ipairs(itemSlots) do
        local position = firstSlot + index
        local item = items and items[position]
        HideItemTooltip(slot)
        slot.item = item
        if item then
            slot.icon:SetTexture(item.icon)
        end
        slot.rim:SetAtlas(item and "bank-frame-bag-slotframe" or "bank-frame-item-slotframe", false)
        local color = item and item.quality and ColorManager.GetColorDataForBagItemQuality(item.quality)
        if color then
            slot.outline:SetVertexColor(color.r, color.g, color.b)
        end
        slot.outline:SetShown(color ~= nil)
        slot.icon:SetShown(item ~= nil)
        slot.count:SetText(item and item.count > 1 and tostring(item.count) or "")
        slot:SetShown(position <= slotCount)
    end

    local paged = pageCount > 1
    bankView.previous:SetShown(paged)
    bankView.next:SetShown(paged)
    bankView.pageNumber:SetShown(paged)
    bankView.previous:SetEnabled(page > 1)
    bankView.next:SetEnabled(page < pageCount)
    bankView.pageNumber:SetText(page .. " / " .. pageCount)
    RefreshBagSlots(bankView, snapshot and snapshot.bagSlots)
end

local function CreateBankView()
    local frame = CreateFrame("Frame", "BagAndBankSavedBank", UIParent, "PortraitFrameFlatTemplate")
    frame:SetWidth(420)
    frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 18, -52)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetTitle("Saved Bank")
    frame:SetPortraitToAsset("Interface/Icons/INV_SideTab_Bank_c60")
    frame:EnableMouse(true)
    frame:Hide()
    tinsert(UISpecialFrames, frame:GetName())

    frame.status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.status:SetPoint("BOTTOM", 0, 17)
    frame.layoutHint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.layoutHint:SetPoint("BOTTOM", 0, 59)
    frame.layoutHint:SetText("Visit your bank to save its bag slots.")
    frame.message = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.message:SetPoint("CENTER")
    frame.message:SetWidth(270)

    local background = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    background:SetSize(256, 256)
    background:SetPoint("TOPLEFT", 5, -24)
    background:SetPoint("BOTTOMRIGHT", -5, 33)
    background:SetAtlas("bank-frame-background", false)
    background:SetHorizTile(true)
    background:SetVertTile(true)

    local divider = frame:CreateTexture(nil, "ARTWORK")
    divider:SetPoint("BOTTOMLEFT", 23, 86)
    divider:SetPoint("BOTTOMRIGHT", -23, 86)
    divider:SetHeight(8)
    divider:SetAtlas("bank-divider", false)

    frame.bagSlots = {}
    frame.bagLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.bagLabel:SetPoint("BOTTOM", 0, 69)
    frame.bagLabel:SetText(BAGSLOTTEXT_COLON or "Bag Slots")

    for index = 1, pageSize do
        local column = (index - 1) % columns
        local row = math.floor((index - 1) / columns)
        local slot = CreateFrame("Frame", nil, frame)
        slot:SetSize(slotSize, slotSize)
        slot:SetPoint("TOPLEFT", 45 + column * cellSize, -firstSlotY - row * cellSize)
        slot:EnableMouse(true)
        local background = slot:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints()
        background:SetAtlas("bags-item-bankslot64", false)
        slot.icon = slot:CreateTexture(nil, "ARTWORK")
        slot.icon:SetPoint("TOPLEFT", 2, -2)
        slot.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        slot.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        slot.rim = slot:CreateTexture(nil, "OVERLAY")
        slot.rim:SetAllPoints()
        -- The bank draws a separate quality outline above the neutral slot rim.
        slot.outline = slot:CreateTexture(nil, "OVERLAY", nil, 1)
        slot.outline:SetPoint("CENTER")
        slot.outline:SetSize(37, 37)
        slot.outline:SetTexture("Interface\\Common\\WhiteIconFrame")
        slot.outline:Hide()
        slot.count = slot:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        slot.count:SetPoint("BOTTOMRIGHT", -1, 1)
        slot:SetScript("OnEnter", ShowSlotTooltip)
        slot:SetScript("OnLeave", HideItemTooltip)
        slot:SetScript("OnHide", HideItemTooltip)
        itemSlots[index] = slot
    end

    frame.previous = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.previous:SetSize(70, 22)
    frame.previous:SetPoint("BOTTOMLEFT", 19, 15)
    frame.previous:SetText(PREVIOUS)
    frame.previous:SetScript("OnClick", function()
        page = page - 1
        RefreshBankView()
    end)

    frame.next = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.next:SetSize(70, 22)
    frame.next:SetPoint("BOTTOMRIGHT", -19, 15)
    frame.next:SetText(NEXT)
    frame.next:SetScript("OnClick", function()
        page = page + 1
        RefreshBankView()
    end)

    frame.pageNumber = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.pageNumber:SetPoint("TOP", 10, -32)
    return frame
end

local function ToggleBankView()
    bankView = bankView or CreateBankView()
    if bankView:IsShown() then
        bankView:Hide()
    else
        page = 1
        RefreshBankView()
        bankView:Show()
    end
end

local function CopyItem(info)
    local icon, count, link = info.iconFileID, info.stackCount, info.hyperlink
    if issecretvalue(icon) or issecretvalue(count) or issecretvalue(link) or not icon or not count then
        return
    end
    if not link or link == "" then
        local itemID = info.itemID
        if issecretvalue(itemID) or not itemID then
            return
        end
        link = "item:" .. itemID
    end
    local quality = info.quality
    if issecretvalue(quality) then
        quality = nil
    end
    return { icon = icon, count = count, link = link, quality = quality }
end

local function ReadBagSlots(tabs)
    local maxTabs = C_Bank.FetchMaxNumBankTabs(characterBank)
    if issecretvalue(maxTabs) or not maxTabs or maxTabs < #tabs then
        return
    end
    local slots = {}
    -- Tab one is the base vault. Equipped bags occupy slots in Characterbanktab.
    for tabIndex = 2, maxTabs do
        local saved = { unlocked = tabIndex <= #tabs }
        if saved.unlocked then
            local location = ItemLocation:CreateFromBagAndSlot(Enum.BagIndex.Characterbanktab, tabIndex)
            local hasBag = C_Item.DoesItemExist(location)
            if issecretvalue(hasBag) then
                return
            end
            if hasBag then
                saved.item = CopyItem({
                    iconFileID = C_Item.GetItemIcon(location),
                    stackCount = 1,
                    hyperlink = C_Item.GetItemLink(location),
                    itemID = C_Item.GetItemID(location),
                })
                if not saved.item then
                    return
                end
            end
        end
        slots[tabIndex - 1] = saved
    end
    return slots
end

local function SaveBank()
    if not BankFrame or not BankFrame:IsShown() then
        return
    end
    local canView = C_Bank.CanViewBank(characterBank)
    if issecretvalue(canView) or not canView then
        return
    end

    -- Forever exposes the main vault and purchased bank bags as character-bank tabs.
    local tabs = C_Bank.FetchPurchasedBankTabData(characterBank)
    if issecretvalue(tabs) or not tabs or #tabs == 0 then
        return
    end
    local bagSlots = ReadBagSlots(tabs)
    if not bagSlots then
        return
    end

    local items, slotCount = {}, 0
    for tabIndex, tab in ipairs(tabs) do
        if issecretvalue(tab) then
            return
        end
        local bagID = tab.ID
        if issecretvalue(bagID) or not bagID then
            return
        end
        local numSlots = C_Container.GetContainerNumSlots(bagID)
        if issecretvalue(numSlots) or not numSlots then
            return
        end
        local bagSlot = bagSlots[tabIndex - 1]
        if numSlots == 0 and (not bagSlot or bagSlot.item) then
            return
        end
        for index = 1, numSlots do
            local info = C_Container.GetContainerItemInfo(bagID, index)
            if issecretvalue(info) then
                return
            end
            if info then
                local item = CopyItem(info)
                if not item then
                    return
                end
                items[slotCount + index] = item
            end
        end
        slotCount = slotCount + numSlots
    end

    db.bank = { savedAt = GetServerTime(), items = items, slotCount = slotCount, bagSlots = bagSlots }
    if bankView and bankView:IsShown() then
        RefreshBankView()
    end
end

local function RestoreBagPosition()
    local position = db.bagPosition
    if InCombatLockdown() or not bag:IsShown() or bag:GetParent() ~= UIParent then
        return
    end
    if dragging then
        bag:ClearAllPoints()
        bag:SetPoint("CENTER", moveAnchor, "CENTER")
    elseif position then
        local scale = bag:GetEffectiveScale() / UIParent:GetEffectiveScale()
        bag:ClearAllPoints()
        bag:SetPoint("CENTER", UIParent, "BOTTOMLEFT", position.x / scale, position.y / scale)
    end
end

local function UpdateDragHandle()
    dragHandle:SetShown(dragging or (IsShiftKeyDown() and not InCombatLockdown() and bag:GetParent() == UIParent))
end

local function FinishDrag()
    if not dragging then
        return
    end
    dragging = false
    moveAnchor:StopMovingOrSizing()
    if bag:GetParent() == UIParent then
        local x, y = bag:GetCenter()
        if x and y then
            -- Save the center in UIParent units so bag scale changes preserve it.
            local scale = bag:GetEffectiveScale() / UIParent:GetEffectiveScale()
            db.bagPosition = { x = x * scale, y = y * scale }
        end
    end
    RestoreBagPosition()
    UpdateDragHandle()
end

local function InitializeBag()
    bag = ContainerFrameCombinedBags
    if not bag or not bag.TitleContainer then
        return
    end

    bag:SetClampedToScreen(true)
    hooksecurefunc("UpdateContainerFrameAnchors", RestoreBagPosition)
    bag:HookScript("OnShow", function()
        RestoreBagPosition()
        UpdateDragHandle()
    end)

    local bankButton = CreateFrame("Button", "BagAndBankButton", bag, "UIPanelButtonTemplate")
    bankButton:SetSize(52, 18)
    bankButton:SetPoint("RIGHT", bag.TitleContainer, "RIGHT", -26, 0)
    -- Draw the control above the combined bag's portrait and title layers.
    bankButton:SetFrameStrata("HIGH")
    bankButton:SetFrameLevel(bag:GetFrameLevel() + 5)
    bankButton:SetText(BANK or "Bank")
    bankButton:SetScript("OnClick", ToggleBankView)
    bankButton:Show()

    moveAnchor = CreateFrame("Frame", nil, UIParent)
    moveAnchor:SetSize(1, 1)
    moveAnchor:SetMovable(true)

    -- Leave the native title-bar mouse handler in control when Shift is up.
    dragHandle = CreateFrame("Frame", nil, bag)
    dragHandle:SetPoint("TOPLEFT", bag.TitleContainer, "TOPLEFT")
    dragHandle:SetPoint("BOTTOMRIGHT", bankButton, "BOTTOMLEFT", -2, 0)
    dragHandle:SetFrameLevel(bag:GetFrameLevel() + 5)
    dragHandle:EnableMouse(true)
    dragHandle:RegisterForDrag("LeftButton")
    dragHandle:SetScript("OnDragStart", function()
        if IsShiftKeyDown() and not InCombatLockdown() and bag:GetParent() == UIParent then
            local x, y = bag:GetCenter()
            if x and y then
                local scale = bag:GetEffectiveScale() / UIParent:GetEffectiveScale()
                moveAnchor:ClearAllPoints()
                moveAnchor:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * scale, y * scale)
                moveAnchor:StartMoving()
                dragging = true
                RestoreBagPosition()
            end
        end
    end)
    dragHandle:SetScript("OnDragStop", FinishDrag)
    dragHandle:SetScript("OnHide", FinishDrag)
    RestoreBagPosition()
    UpdateDragHandle()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("MODIFIER_STATE_CHANGED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("BANKFRAME_OPENED")
events:RegisterEvent("BANK_TABS_CHANGED")
events:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:RegisterEvent("BAG_CONTAINER_UPDATE")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        BagAndBankDB = BagAndBankDB or {}
        db = BagAndBankDB
        InitializeBag()
        if BankFrame then
            BankFrame:HookScript("OnShow", function() C_Timer.After(0, SaveBank) end)
        end
    elseif not db then
        return
    elseif event == "MODIFIER_STATE_CHANGED" then
        if dragHandle then UpdateDragHandle() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if dragHandle then
            FinishDrag()
            UpdateDragHandle()
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if dragHandle then
            RestoreBagPosition()
            UpdateDragHandle()
        end
    elseif event == "BANKFRAME_OPENED" then
        C_Timer.After(0, SaveBank)
    elseif event == "BAG_CONTAINER_UPDATE" then
        if BankFrame and BankFrame:IsShown() then
            C_Timer.After(0, SaveBank)
        end
    else
        SaveBank()
    end
end)
