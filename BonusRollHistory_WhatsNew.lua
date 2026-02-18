-- BonusRollHistory_WhatsNew.lua (account-wide flag)
-- Shows a lightweight "What's New" frame once per addon version with a checkbox.
-- The "Don't show again for this version" flag is stored ACCOUNT-WIDE in BonusRollHistoryDB.global.
local addonName, addonTable = ...

local CURRENT_VERSION = GetAddOnMetadata(addonName, "Version") or "0.0.0"

local function EnsureGlobal()
    BonusRollHistoryDB = BonusRollHistoryDB or {}
    BonusRollHistoryDB.global = BonusRollHistoryDB.global or {}
    BonusRollHistoryDB.global.whatsNewSeen = BonusRollHistoryDB.global.whatsNewSeen or {}
end

local function IsSeenGlobally()
    EnsureGlobal()
    return BonusRollHistoryDB.global.whatsNewSeen[CURRENT_VERSION] and true or false
end

local function SetSeenGlobally(seen)
    EnsureGlobal()
    if seen then
        BonusRollHistoryDB.global.whatsNewSeen[CURRENT_VERSION] = true
    else
        BonusRollHistoryDB.global.whatsNewSeen[CURRENT_VERSION] = nil
    end
end

local wnFrame
local function CreateWhatsNew()
    if wnFrame then return end

    local f = CreateFrame("Frame", "BRHWhatsNewFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(480, 340)
    f:SetPoint("CENTER")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f.TitleText:SetText("Bonus Roll History – What's New")

    local body = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    body:SetPoint("TOPLEFT", 16, -36)
    body:SetWidth(448)
    body:SetJustifyH("LEFT")
    body:SetText(
        "Thank you for using BRH!\n\n" ..
        "|cff00ff00Major Update - Tier-Based Leaderboard!|r\n" ..
        "\n" ..
        "NEW FEATURES:\n" ..
        "• Tier-Specific Streaks - Track T14/T15/T16 separately\n" ..
        "• Improved Sync - New 'Request Guild' button\n" ..
        "• Auto-Migration - Data converts automatically\n" ..
        "• Data Protection - Sync can't overwrite local stats\n" ..
        "\n" ..
        "TIPS:\n" ..
        "• /brhlb - Open leaderboard (see new tier columns)\n" ..
        "• /brhsync - Open Sync Hub, click 'Request Guild'\n" ..
        "\n" ..
        "Found a bug? Join our Discord!"
    )

    local btn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btn:SetSize(180, 22)
    btn:SetPoint("BOTTOMLEFT", 16, 16)
    btn:SetText("Open Discord Invite")
    btn:SetScript("OnClick", function()
        if addonTable.BRH_ShowDiscordCopyPopup then
            addonTable.BRH_ShowDiscordCopyPopup()
        end
    end)

    local cb = CreateFrame("CheckButton", nil, f, "ChatConfigCheckButtonTemplate")
    cb:SetPoint("BOTTOMLEFT", btn, "TOPLEFT", 0, 10)
    cb.Text:SetText("Don't show again for this version (account-wide)")
    cb.tooltip = "If checked, this notice won't be shown again for BRH version " .. CURRENT_VERSION .. " on any character."
    cb:SetChecked(IsSeenGlobally())
    cb:SetScript("OnClick", function(self)
        SetSeenGlobally(self:GetChecked())
    end)

    local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    close:SetSize(90, 22)
    close:SetPoint("BOTTOMRIGHT", -16, 16)
    close:SetText(OKAY)
    close:SetScript("OnClick", function() f:Hide() end)

    wnFrame = f
end

local function MaybeShowWhatsNew()
    if not IsSeenGlobally() then
        CreateWhatsNew()
        wnFrame:Show()
    end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(_, _, name)
    if name == addonName then
        EnsureGlobal()
        C_Timer.After(3, MaybeShowWhatsNew)
    end
end)