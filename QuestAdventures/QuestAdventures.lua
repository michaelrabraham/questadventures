local _, addon = ...

local details, button, panel, content, text, driver
local open, basePoint, baseHeight, offset, target = false, nil, nil, 0, 0
local shownQuest

local function restore()
    if basePoint and details and details.ScrollFrame then
        local scroll = details.ScrollFrame
        scroll:ClearAllPoints()
        scroll:SetPoint(unpack(basePoint))
        scroll:SetHeight(baseHeight)
    end
    basePoint, baseHeight, offset, target = nil, nil, 0, 0
    open, shownQuest = false, nil
    if panel then panel:Hide() end
    if driver then driver:SetScript("OnUpdate", nil) end
end

local function layout()
    if not basePoint then return end
    local scroll = details.ScrollFrame
    scroll:ClearAllPoints()
    scroll:SetPoint(basePoint[1], basePoint[2], basePoint[3], basePoint[4], basePoint[5] - offset)
    scroll:SetHeight(baseHeight - offset)
    panel:ClearAllPoints()
    panel:SetPoint("BOTTOMLEFT", scroll, "TOPLEFT", 0, 0)
    panel:SetWidth(scroll:GetWidth() - 8)
    panel:SetHeight(math.max(offset, 1))
end

local function animate()
    driver:SetScript("OnUpdate", function(self, elapsed)
        local step = elapsed * 600
        if offset < target then offset = math.min(target, offset + step)
        else offset = math.max(target, offset - step) end
        layout()
        if offset == target then
            self:SetScript("OnUpdate", nil)
            if target == 0 then restore() end
        end
    end)
end

local function setText(value)
    text:SetWidth(math.max(panel:GetWidth() - 12, 1))
    text:SetText(value)
    content:SetHeight(math.max(text:GetStringHeight() + 12, panel:GetHeight()))
    panel:SetVerticalScroll(0)
end

local function showChain()
    if not open or not details.questID then return end
    local id = details.questID
    shownQuest = id
    setText("|cffffd100Quest chain|r\nLoading quest chains...")
    addon.EnsureChains(function(errorMessage)
        if not open or not details:IsShown() or details.questID ~= id then return end
        if errorMessage then setText("|cffffd100Quest chain|r\n" .. errorMessage); return end
        local chain, truncated = addon.GetChain(id)
        if not chain then
            setText("|cffffd100Quest chain|r\nNo chain data for this quest.")
            return
        end
        local lines = { "|cffffd100Quest chain|r" }
        for _, quest in ipairs(chain) do
            local name = quest.name:gsub("|", "||")
            local done = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
                and C_QuestLog.IsQuestFlaggedCompleted(quest.id)
            if quest.id == id then
                lines[#lines + 1] = "|cffffd100> " .. name .. " (Current)" .. (done and " (Completed)" or "") .. "|r"
            elseif done then
                lines[#lines + 1] = "|cff40c040" .. name .. " (Completed)|r"
            else
                lines[#lines + 1] = name
            end
        end
        if truncated then lines[#lines + 1] = "More quests not shown." end
        setText(table.concat(lines, "\n"))
    end)
end

local function toggle()
    if open then
        open = false
        target = 0
        animate()
        return
    end
    if not details.questID then return end
    if not basePoint then
        local scroll = details.ScrollFrame
        if not scroll or scroll:GetNumPoints() ~= 1 then return end
        local point, relative, relativePoint, x, y = scroll:GetPoint(1)
        basePoint = { point, relative, relativePoint, x or 0, y or 0 }
        baseHeight = scroll:GetHeight()
        if baseHeight <= 100 then basePoint, baseHeight = nil, nil; return end
    end
    open = true
    target = math.min(140, baseHeight - 100)
    panel:Show()
    layout()
    showChain()
    animate()
end

local function install()
    if button or not QuestMapFrame or not QuestMapFrame.DetailsFrame then return end
    details = QuestMapFrame.DetailsFrame
    local header = details.BackFrame
    if not header or not header.BackButton or not details.ScrollFrame then return end

    driver = CreateFrame("Frame", nil, details)
    panel = CreateFrame("ScrollFrame", nil, details)
    panel:SetClipsChildren(true)
    content = CreateFrame("Frame", nil, panel)
    content:SetWidth(math.max(details.ScrollFrame:GetWidth() - 8, 1))
    content:SetHeight(1)
    panel:SetScrollChild(content)
    text = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    text:SetPoint("TOPLEFT", 6, -6)
    text:SetJustifyH("LEFT")
    text:SetJustifyV("TOP")
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel", function(self, delta)
        self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 30)))
    end)
    panel:Hide()

    button = CreateFrame("Button", nil, header)
    button:SetSize(22, 22)
    button:SetPoint("LEFT", header.BackButton, "RIGHT", 6, 0)
    button:SetNormalTexture(666474)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:SetScript("OnClick", toggle)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Toggle quest chain")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    details:HookScript("OnHide", restore)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("QUEST_LOG_UPDATE")
events:RegisterEvent("QUEST_TURNED_IN")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" or event == "ADDON_LOADED" then install()
    elseif open and details and details:IsShown() then showChain() end
end)

if type(QuestMapFrame_ShowQuestDetails) == "function" then
    hooksecurefunc("QuestMapFrame_ShowQuestDetails", function()
        install()
        if open and details.questID ~= shownQuest then showChain() end
    end)
else
    events:HookScript("OnEvent", function(_, event)
        if event == "ADDON_LOADED" and not events.questHooked and type(QuestMapFrame_ShowQuestDetails) == "function" then
            events.questHooked = true
            hooksecurefunc("QuestMapFrame_ShowQuestDetails", function()
                install()
                if open and details.questID ~= shownQuest then showChain() end
            end)
        end
    end)
end
