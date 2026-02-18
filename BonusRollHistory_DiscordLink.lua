-- BonusRollHistory_DiscordLink.lua (final stable width + no overlap + no growth)
local addonName, addonTable = ...

local DEFAULT_DISCORD_URL = "https://discord.gg/goldschweine"

local BRH_COPY_BASE_H -- remember original dialog height once

local function GetDiscordURL()
    if BonusRollHistoryDB_Settings and BonusRollHistoryDB_Settings.discordInviteURL and BonusRollHistoryDB_Settings.discordInviteURL ~= "" then
        return BonusRollHistoryDB_Settings.discordInviteURL
    else
        return DEFAULT_DISCORD_URL
    end
end

StaticPopupDialogs["BRH_DISCORD_COPY"] = {
    text = "Bonus Roll History – Discord Invite",
    button1 = OKAY,
    hasEditBox = true,
    editBoxWidth = 300,
    timeout = 0,
    whileDead = true,
    preferredIndex = 3,

    OnShow = function(self)
        -- Force stable width + height (no growth, no auto-stretch)
        if not BRH_COPY_BASE_H then
            BRH_COPY_BASE_H = self:GetHeight()
        end
        self:SetWidth(400) -- << fixed width to prevent wide stretching
        self:SetHeight(BRH_COPY_BASE_H)

        -- Disable Blizzard SubText resizing shenanigans
        if self.SubText then
            self.SubText:SetText("")
            self.SubText:Hide()
        end

        local url = GetDiscordURL()
        local eb = self.editBox or self.EditBox
        if eb and eb.SetText then
            eb:SetText(url)
            eb:HighlightText()
            eb:SetAutoFocus(false)
            eb:SetCursorPosition(0)

            -- Read-only but allow Ctrl+C
            eb:SetScript("OnChar", function() end)
            eb:SetScript("OnTextChanged", function(box, userInput)
                if userInput and box:GetText() ~= url then
                    box:SetText(url)
                    box:HighlightText()
                end
            end)
            eb:SetScript("OnEditFocusGained", function(box) box:HighlightText() end)
            eb:SetScript("OnMouseDown", function(box) box:HighlightText() end)

            -- Custom hint label (no overlap, 4px above button row)
            if not self.customHint then
                local hint = self:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                hint:SetText("|cffaaaaaaPress Ctrl+C to copy the link.|r")
                hint:ClearAllPoints()
                if self.ButtonContainer then
                    hint:SetPoint("BOTTOM", self.ButtonContainer, "TOP", 0, 4)
                else
                    hint:SetPoint("TOP", eb, "BOTTOM", 0, -8)
                end
                hint:SetJustifyH("CENTER")
                self.customHint = hint
            else
                self.customHint:ClearAllPoints()
                if self.ButtonContainer then
                    self.customHint:SetPoint("BOTTOM", self.ButtonContainer, "TOP", 0, 4)
                else
                    self.customHint:SetPoint("TOP", eb, "BOTTOM", 0, -8)
                end
                self.customHint:SetText("|cffaaaaaaPress Ctrl+C to copy the link.|r")
                self.customHint:Show()
            end
        else
            print("|cff00c8ffBRH:|r Discord link:", url)
        end
    end,

    EditBoxOnEnterPressed = function(self) self:GetParent():Hide() end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
}

function addonTable.BRH_ShowDiscordCopyPopup()
    StaticPopup_Show("BRH_DISCORD_COPY")
end

SLASH_BRHDISCORD1 = "/brhdiscord"
SlashCmdList["BRHDISCORD"] = function()
    addonTable.BRH_ShowDiscordCopyPopup()
    print("|cff00c8ffBRH:|r Discord invite ready – copy from the box.")
end
