-- BonusRollHistory_BiS.lua
-- Shows BiS item recommendations on the Bonus Roll window.
-- Requires CharTracker addon with BiS data from the Companion App.

local addonName, addonTable = ...

local BiSOverlay = CreateFrame("Frame")
BiSOverlay:RegisterEvent("PLAYER_LOGIN")
BiSOverlay:RegisterEvent("BONUS_ROLL_ACTIVATE")
BiSOverlay:RegisterEvent("BONUS_ROLL_RESULT")

-- ---------- UI ----------
local frame, textLine, bgTex

local function EnsureUI(parent)
    parent = parent or (_G.BonusRollFrame or UIParent)
    if not frame then
        frame = CreateFrame("Frame", "BRH_BiSOverlay", parent, "BackdropTemplate")
        frame:SetFrameStrata("DIALOG")
        frame:SetFrameLevel(51)

        bgTex = frame:CreateTexture(nil, "BACKGROUND")
        bgTex:SetAllPoints(true)
        bgTex:SetColorTexture(0.0, 0.15, 0.0, 0.90)

        local border = frame:CreateTexture(nil, "BORDER")
        border:SetAllPoints(true)
        border:SetTexture("Interface\\FriendsFrame\\UI-Toast-Border")
        border:SetVertexColor(0.2, 1, 0.2, 0.3)

        -- Icon
        local icon = frame:CreateTexture(nil, "ARTWORK")
        icon:SetSize(16, 16)
        icon:SetPoint("LEFT", 6, 0)
        icon:SetTexture("Interface\\ICONS\\INV_Misc_Gem_Emerald_03")
        frame._icon = icon

        textLine = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        textLine:SetPoint("LEFT", icon, "RIGHT", 4, 0)
        textLine:SetPoint("RIGHT", -6, 0)
        textLine:SetJustifyH("LEFT")
        textLine:SetTextColor(0.2, 1, 0.2, 1)
        textLine:SetShadowOffset(1, -1)
        textLine:SetText("")

        frame:SetScript("OnEnter", function(self)
            if not self._bisItems or #self._bisItems == 0 then return end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:ClearLines()
            GameTooltip:AddLine("BiS Items bei diesem Boss:", 0.2, 1, 0.2)
            GameTooltip:AddLine(" ")
            for i, item in ipairs(self._bisItems) do
                local prio = item.priority and ("P" .. item.priority) or ""
                local slot = item.slot_type or ""
                GameTooltip:AddDoubleLine(
                    item.item_name or "Unknown",
                    string.format("%s  %s", slot, prio),
                    1, 1, 1,
                    0.7, 0.7, 0.7
                )
            end
            GameTooltip:Show()
        end)
        frame:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)

        frame:EnableMouse(true)
        frame:Hide()
    else
        if frame:GetParent() ~= parent then frame:SetParent(parent) end
    end
end

local function ShowBiS()
    -- Check if CharTracker BiS data is available
    local getBiS = _G.CharTracker_GetBiSItemsForBoss
    if not getBiS then
        return
    end

    -- Get current boss name
    local bossName
    if addonTable._lastEncounterName then
        bossName = addonTable._lastEncounterName
    elseif addonTable.GetBossContext then
        bossName = addonTable.GetBossContext()
    end

    if not bossName or bossName == "" or bossName == "Unknown Boss" then
        if frame then frame:Hide() end
        return
    end

    local bisItems = getBiS(bossName)
    if not bisItems or #bisItems == 0 then
        if frame then frame:Hide() end
        return
    end

    EnsureUI(_G.BonusRollFrame)

    -- Store for tooltip
    frame._bisItems = bisItems

    -- Show first item (highest priority)
    local item = bisItems[1]
    local prio = item.priority and (" (P" .. item.priority .. ")") or ""
    local extra = #bisItems > 1 and string.format("  +%d more", #bisItems - 1) or ""
    textLine:SetText("BiS: " .. (item.item_name or "?") .. prio .. extra)

    -- Layout: position above the BonusRollFrame
    local p = _G.BonusRollFrame
    if p then
        local pw = p:GetWidth()
        frame:SetSize(math.max(pw, 200), 26)
        frame:ClearAllPoints()
        frame:SetPoint("BOTTOM", p, "TOP", 0, 4)
    else
        frame:SetSize(250, 26)
        frame:ClearAllPoints()
        frame:SetPoint("CENTER")
    end

    frame:Show()
end

local function HideBiS()
    if frame then frame:Hide() end
end

local function CheckBonusRollResult(...)
    -- Check if the player won an item that matches a BiS item
    local rewardType, payload = ...
    if type(payload) ~= "string" or not payload:find("|Hitem:") then
        return -- Only care about item wins
    end

    -- Extract item ID from link: |Hitem:12345:...
    local wonItemID = tonumber(string.match(payload, "|Hitem:(%d+)"))
    if not wonItemID then return end

    -- Check against BiS items from the current boss
    local getBiS = _G.CharTracker_GetBiSItemsForBoss
    local markObtained = _G.CharTracker_MarkBiSObtained
    if not getBiS or not markObtained then return end

    local bossName
    if addonTable._lastEncounterName then
        bossName = addonTable._lastEncounterName
    elseif addonTable.GetBossContext then
        bossName = addonTable.GetBossContext()
    end
    if not bossName then return end

    local bisItems = getBiS(bossName)
    if not bisItems then return end

    for _, item in ipairs(bisItems) do
        if item.item_id == wonItemID and item.bis_list_item_id then
            markObtained(item.bis_list_item_id)
            print("|cff00ff00[BRH BiS]|r " .. (item.item_name or "Item") .. " als erhalten markiert!")
            return
        end
    end
end

-- ---------- events ----------
BiSOverlay:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        if _G.BonusRollFrame then
            _G.BonusRollFrame:HookScript("OnShow", ShowBiS)
            _G.BonusRollFrame:HookScript("OnHide", HideBiS)
        end

    elseif event == "BONUS_ROLL_ACTIVATE" then
        ShowBiS()
        -- Hook if not already done
        if _G.BonusRollFrame and not _G.BonusRollFrame.BRH_BiSHooked then
            _G.BonusRollFrame.BRH_BiSHooked = true
            _G.BonusRollFrame:HookScript("OnShow", ShowBiS)
            _G.BonusRollFrame:HookScript("OnHide", HideBiS)
        end

    elseif event == "BONUS_ROLL_RESULT" then
        C_Timer.After(0.5, function()
            CheckBonusRollResult(...)
        end)
    end
end)
