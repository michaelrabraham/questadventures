local _, addon = ...

local details, button, panel, content, text, driver
local open, basePoint, baseHeight, offset, target = false, nil, nil, 0, 0
local shownQuest
local rows = {}
local tooltipCounters = setmetatable({}, { __mode = "k" })
local tooltipHooked = false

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

local function isSecret(value)
    return issecretvalue and issecretvalue(value)
end

local function addTooltipCounter(tooltip, questID)
    if isSecret(questID) or type(questID) ~= "number" then return end
    local state = tooltipCounters[tooltip]
    if not state then
        state = {}
        tooltipCounters[tooltip] = state
    end
    if state[questID] then return end
    state[questID] = "pending"

    addon.EnsureChains(function(errorMessage)
        if errorMessage or tooltipCounters[tooltip] ~= state or state[questID] ~= "pending" then
            return
        end
        local chain, truncated = addon.GetChain(questID)
        if not chain or truncated or #chain < 2 then state[questID] = nil; return end
        local position
        for index, quest in ipairs(chain) do
            if quest.id == questID then position = index; break end
        end
        if not position then state[questID] = nil; return end

        state[questID] = "added"
        local wasShown = tooltip:IsShown()
        tooltip:AddLine("|T666474:12:12|t " .. position .. "/" .. #chain, 1, 0.82, 0.45)
        if wasShown then tooltip:Show() end
    end)
end

local function getTooltipQuestID(tooltip)
    local data = tooltip.GetTooltipData and tooltip:GetTooltipData()
    if type(data) == "table" and not (issecrettable and issecrettable(data)) then
        local id = data.id
        if not isSecret(id) and type(id) == "number" then return id end
        id = data.questID
        if not isSecret(id) and type(id) == "number" then return id end
        local titleType = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestTitle
        if titleType and type(data.lines) == "table" and not (issecrettable and issecrettable(data.lines)) then
            for _, line in ipairs(data.lines) do
                if type(line) == "table" and not (issecrettable and issecrettable(line)) then
                    local lineType, lineID = line.type, line.id
                    if not isSecret(lineType) and lineType == titleType
                        and not isSecret(lineID) and type(lineID) == "number" then
                        return lineID
                    end
                end
            end
        end
    end

    local owner = tooltip.GetOwner and tooltip:GetOwner()
    if not owner then return end
    local id = owner.questID
    if not isSecret(id) and type(id) == "number" then return id end
    id = owner.questId
    if not isSecret(id) and type(id) == "number" then return id end

    local index = owner.questLogIndex
    if isSecret(index) then return end
    if not index and owner.GetID then index = owner:GetID() end
    if isSecret(index) then return end
    if type(index) ~= "number" then return end
    if C_QuestLog and C_QuestLog.GetInfo then
        local ok, info = pcall(C_QuestLog.GetInfo, index)
        if ok and type(info) == "table" and not (issecrettable and issecrettable(info))
            and not isSecret(info.questID) and type(info.questID) == "number" then
            return info.questID
        end
    end
    if type(GetQuestLogTitle) == "function" then
        local ok, _, _, _, isHeader, _, _, _, questID = pcall(GetQuestLogTitle, index)
        if ok and not isHeader and not isSecret(questID) and type(questID) == "number" then return questID end
    end
end

local function installTooltipCounter()
    if tooltipHooked then return end
    tooltipHooked = true
    local tooltips = { GameTooltip }
    if ItemRefTooltip then tooltips[#tooltips + 1] = ItemRefTooltip end
    for _, tooltip in ipairs(tooltips) do
        local hookedTooltip = tooltip
        if hookedTooltip.HasScript and hookedTooltip:HasScript("OnTooltipCleared") then
            hookedTooltip:HookScript("OnTooltipCleared", function()
                tooltipCounters[hookedTooltip] = nil
            end)
        end
        if hookedTooltip.HasScript and hookedTooltip:HasScript("OnHide") then
            hookedTooltip:HookScript("OnHide", function()
                tooltipCounters[hookedTooltip] = nil
            end)
        end
    end

    local titleType = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestTitle
    if TooltipDataProcessor and type(TooltipDataProcessor.AddLinePostCall) == "function" and titleType then
        TooltipDataProcessor.AddLinePostCall(titleType, function(tooltip, lineData)
            if (tooltip.IsForbidden and tooltip:IsForbidden())
                or type(lineData) ~= "table" or (issecrettable and issecrettable(lineData)) then
                return
            end
            addTooltipCounter(tooltip, lineData.id)
        end)
    else
        for _, tooltip in ipairs(tooltips) do
            if tooltip.HasScript and tooltip:HasScript("OnTooltipSetQuest") then
                tooltip:HookScript("OnTooltipSetQuest", function(frame)
                    addTooltipCounter(frame, getTooltipQuestID(frame))
                end)
            end
        end
    end
end

local function showQuestTooltip(owner, questID)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local shown = false
    if type(GameTooltip.SetHyperlink) == "function" then
        local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "quest:" .. questID)
        shown = ok and (not GameTooltip.NumLines or GameTooltip:NumLines() > 0)
    end
    if not shown then
        GameTooltip:ClearLines()
        GameTooltip:Hide()
        return
    end
    GameTooltip:Show()
    addTooltipCounter(GameTooltip, questID)
end

local function setText(value)
    for _, row in ipairs(rows) do row:Hide() end
    text:SetWidth(math.max(panel:GetWidth() - 12, 1))
    text:SetText(value)
    content:SetHeight(math.max(text:GetStringHeight() + 12, panel:GetHeight()))
    panel:SetVerticalScroll(0)
end

local function renderChain(chain, truncated, currentID)
    setText("|cffffd27fQuest chain|r")
    local rowWidth = math.max(panel:GetWidth() - 12, 1)
    local y = -text:GetStringHeight() - 12

    local function getRow(index)
        local row = rows[index]
        if row then return row end
        row = CreateFrame("Button", nil, content)
        row.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        row.label:SetPoint("TOPLEFT")
        row.label:SetJustifyH("LEFT")
        row.label:SetJustifyV("TOP")
        row:SetScript("OnEnter", function(self)
            if self.questID then showQuestTooltip(self, self.questID) end
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        rows[index] = row
        return row
    end

    local function setRow(index, value, questID, color)
        local row = getRow(index)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", content, "TOPLEFT", 6, y)
        row:SetWidth(rowWidth)
        row.questID = questID
        row.label:SetWidth(rowWidth)
        row.label:SetText((color or "") .. "• " .. value .. (color and "|r" or ""))
        local height = math.max(row.label:GetStringHeight() + 2, 16)
        row:SetHeight(height)
        row:Show()
        y = y - height
    end

    for index, quest in ipairs(chain) do
        local name = quest.name:gsub("|", "||")
        local done = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
            and C_QuestLog.IsQuestFlaggedCompleted(quest.id)
        local value = name
        local color
        if quest.id == currentID then
            value = value .. " (Current)" .. (done and " (Completed)" or "")
            color = "|cffffd27f"
        elseif done then
            value = value .. " (Completed)"
            color = "|cff9dbf9b"
        end
        setRow(index, value, quest.id, color)
    end
    if truncated then setRow(#chain + 1, "More quests not shown.", nil, "|cffc8b899") end
    for index = #chain + (truncated and 1 or 0) + 1, #rows do rows[index]:Hide() end
    content:SetHeight(math.max(-y + 8, panel:GetHeight()))
    panel:SetVerticalScroll(0)
end

local function showChain()
    if not open or not details.questID then return end
    local id = details.questID
    shownQuest = id
    setText("|cffffd27fQuest chain|r\nLoading quest chains...")
    addon.EnsureChains(function(errorMessage)
        if not open or not details:IsShown() or details.questID ~= id then return end
        if errorMessage then setText("|cffffd27fQuest chain|r\n" .. errorMessage); return end
        local chain, truncated = addon.GetChain(id)
        if not chain then
            setText("|cffffd27fQuest chain|r\nNo chain data for this quest.")
            return
        end
        renderChain(chain, truncated, id)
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
    installTooltipCounter()

    driver = CreateFrame("Frame", nil, details)
    panel = CreateFrame("ScrollFrame", nil, details)
    panel:SetClipsChildren(true)
    content = CreateFrame("Frame", nil, panel)
    content:SetWidth(math.max(details.ScrollFrame:GetWidth() - 8, 1))
    content:SetHeight(1)
    panel:SetScrollChild(content)
    text = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("TOPLEFT", 6, -6)
    text:SetJustifyH("LEFT")
    text:SetJustifyV("TOP")
    text:SetSpacing(2)
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel", function(self, delta)
        self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 30)))
    end)
    panel:Hide()

    button = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
    button:SetSize(64, 22)
    button:SetPoint("RIGHT", header, "RIGHT", -6, 0)
    button:SetText("chain")
    local normalTexture = button:GetNormalTexture()
    if normalTexture then normalTexture:SetVertexColor(0.72, 0.2, 0.18) end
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
