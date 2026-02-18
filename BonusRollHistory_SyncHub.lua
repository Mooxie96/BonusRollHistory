-- BonusRollHistory_SyncHub.lua
-- Sync Hub: level-90-only sending rules + matching UI style (UIPanelDialogTemplate) to other BRH windows.

local BRHFL_PREFIX = "BRHFL1"

local function SendAddonMsg(prefix, msg, channel, target)
    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
        C_ChatInfo.SendAddonMessage(prefix, msg, channel, target)
    else
        SendAddonMessage(prefix, msg, channel, target)
    end
end

local function now() return time() end

-- Compute per-entry delay based on user setting (entries per second)
local function BRH_GetSyncDelay()
    local s = addonTable and addonTable.GetSettings and addonTable.GetSettings() or {}
    local eps = tonumber(s.syncThrottle or 4) or 4
    if eps < 1 then eps = 1 end
    return 1.0 / eps
end

local function BuildStatPayloadFor(key, rec)
    local class  = rec.class or "PRIEST"
    local streak = tonumber(rec.streak or rec.current or 0) or 0
    local best   = tonumber(rec.best or 0) or 0
    local total  = tonumber(rec.total or rec.totalFails or 0) or 0
    local wins   = tonumber(rec.wins or 0) or 0
    local lvl    = tonumber(rec.level or rec.lvl or 0) or 0
    
    -- OLD format (for compatibility)
    local oldFormat = string.format("STAT|%s|%s|%d|%d|%d|%d|%d|%s", key, class, streak, best, total, wins, lvl, "1.3")
    
    -- NEW format (tier-based)
    local t14 = tonumber(rec.streak_T14 or 0) or 0
    local t15 = tonumber(rec.streak_T15 or 0) or 0
    local t16 = tonumber(rec.streak_T16 or 0) or 0
    local newFormat = string.format("STAT2|%s|%s|%d|%d|%d|%d|%d|%d|%d|%s", key, class, t14, t15, t16, best, total, wins, lvl, "1.3")
    
    return oldFormat, newFormat
end

local function NormalizeTarget(name)
    name = (name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return nil end
    if not name:find("-") then
        local realm = GetRealmName() or "Realm"
        name = name .. "-" .. realm
    end
    return name
end

-- Sync Guild: ALL local chars (level >= 90, rolls > 0)
-- This BROADCASTS your data to guild (one-way send)
local function DoSyncGuild()
    if not IsInGuild() then
        print("|cff33ff99BRH|r: Not in a guild — cannot sync to GUILD.")
        return
    end
    BonusRollHistoryDB_FailBoard = BonusRollHistoryDB_FailBoard or {}
    local chars = (BonusRollHistoryDB_FailBoard.chars or {})
    local queueOld, queueNew, skippedZero, skippedLow = {}, {}, 0, 0
    for key, rec in pairs(chars) do
        local total = tonumber(rec.total or rec.totalFails or 0) or 0
        local wins  = tonumber(rec.wins or 0) or 0
        local lvl   = tonumber(rec.level or rec.lvl or 0) or 0
        if lvl >= 90 and (total + wins) > 0 then
            local oldFmt, newFmt = BuildStatPayloadFor(key, rec)
            table.insert(queueOld, oldFmt)
            table.insert(queueNew, newFmt)
        else
            if (total + wins) <= 0 then skippedZero = skippedZero + 1 end
            if lvl > 0 and lvl < 90 then skippedLow = skippedLow + 1 end
        end
    end
    if #queueNew == 0 then
        print("|cff33ff99BRH|r: No eligible level 90+ account stats to sync to guild.")
        return
    end
    print(string.format("|cff33ff99BRH|r: Broadcasting %d char(s) to guild (skipped %d zero-roll, %d below 90).", #queueNew, skippedZero, skippedLow))
    local i = 1
    local function sendNext()
        if i > #queueNew then
            BonusRollHistoryDB_FailBoard.settings = BonusRollHistoryDB_FailBoard.settings or {}
            BonusRollHistoryDB_FailBoard.settings.lastSync = now()
            print("|cff33ff99BRH|r: Broadcast complete.")
            return
        end
        -- Send both formats
        SendAddonMsg(BRHFL_PREFIX, queueOld[i], "GUILD")
        SendAddonMsg(BRHFL_PREFIX, queueNew[i], "GUILD")
        i = i + 1
        if C_Timer and C_Timer.After then
            C_Timer.After(BRH_GetSyncDelay(), sendNext)
        else
            sendNext()
        end
    end
    sendNext()
end

-- NEW: Request Guild Stats - asks everyone to respond
local function DoRequestGuild()
    if not IsInGuild() then
        print("|cff33ff99BRH|r: Not in a guild — cannot request guild stats.")
        return
    end
    
    -- Send REQ to guild channel
    SendAddonMsg(BRHFL_PREFIX, "REQ", "GUILD")
    print("|cff33ff99BRH|r: Requested stats from guild members with BRH addon.")
    print("|cff33ff99BRH|r: Responses will appear in the leaderboard automatically.")
    
    -- Also send our own data if eligible
    BonusRollHistoryDB_FailBoard = BonusRollHistoryDB_FailBoard or {}
    local chars = (BonusRollHistoryDB_FailBoard.chars or {})
    local name, realm = UnitFullName and UnitFullName("player")
    if not name or name == "" then name = UnitName("player") end
    if not realm or realm == "" then realm = GetRealmName() end
    local key = (name or "Unknown") .. "-" .. (realm or "Realm")
    local rec = chars[key]
    
    if rec then
        -- Ensure level is set
        if not rec.level and UnitLevel then
            rec.level = UnitLevel("player")
            chars[key] = rec
        end
        
        local total = tonumber(rec.total or rec.totalFails or 0) or 0
        local wins  = tonumber(rec.wins or 0) or 0
        local lvl   = tonumber(rec.level or rec.lvl or 0) or 0
        
        if lvl >= 90 and (total + wins) > 0 then
            local oldFmt, newFmt = BuildStatPayloadFor(key, rec)
            SendAddonMsg(BRHFL_PREFIX, oldFmt, "GUILD")
            SendAddonMsg(BRHFL_PREFIX, newFmt, "GUILD")
        end
    end
end

-- Sync Raid: always request raid stats; send own STAT only if eligible
local function DoSyncRaid()
    if not IsInRaid() then
        print("|cff33ff99BRH|r: Not in a raid — cannot sync to RAID.")
        return
    end

    -- Always request raid members to broadcast their stats
    SendAddonMsg(BRHFL_PREFIX, "REQ", "RAID")
    print("|cff33ff99BRH|r: Requested raid stats.")

    -- Try to send our own STAT if eligible
    BonusRollHistoryDB_FailBoard = BonusRollHistoryDB_FailBoard or {}
    local chars = (BonusRollHistoryDB_FailBoard.chars or {})
    local name, realm = UnitFullName and UnitFullName("player")
    if not name or name == "" then name = UnitName("player") end
    if not realm or realm == "" then realm = GetRealmName() end
    local key = (name or "Unknown") .. "-" .. (realm or "Realm")
    local rec = chars[key]
    if not rec then return end

    -- Ensure level is set so eligibility isn't blocked by nil
    if (not rec.level) and UnitLevel then
        rec.level = UnitLevel("player")
        chars[key] = rec
    end

    local total = tonumber(rec.total or rec.totalFails or 0) or 0
    local wins  = tonumber(rec.wins or 0) or 0
    local lvl   = tonumber(rec.level or rec.lvl or 0) or 0

    if lvl >= 90 and (total + wins) > 0 then
        local oldFmt, newFmt = BuildStatPayloadFor(key, rec)
        SendAddonMsg(BRHFL_PREFIX, oldFmt, "RAID")
        SendAddonMsg(BRHFL_PREFIX, newFmt, "RAID")
        print("|cff33ff99BRH|r: Sent current character to raid.")
    end
end

-- Share All: ALL stored entries (local + received), level >= 90 and rolls > 0
local function DoShareAllTo(target)
    local t = NormalizeTarget(target)
    if not t then
        print("|cff33ff99BRH|r: Enter a player name to share to (Name-Realm).")
        return
    end
    BonusRollHistoryDB_FailBoard = BonusRollHistoryDB_FailBoard or {}
    BonusRollHistoryDB_FailBoard.settings = BonusRollHistoryDB_FailBoard.settings or {}
    BonusRollHistoryDB_FailBoard.chars = BonusRollHistoryDB_FailBoard.chars or {}
local sources = {
        BonusRollHistoryDB_FailBoard.chars or {},
        BonusRollHistoryDB_FailBoard.guild or {},
        BonusRollHistoryDB_FailBoard.raid or {},
        BonusRollHistoryDB_FailBoard.other or {},
    }
    local merged = {}
    for _, tbl in ipairs(sources) do
        for key, rec in pairs(tbl) do
            if merged[key] == nil then merged[key] = rec end
        end
    end

    local queueOld, queueNew, skippedZero, skippedLow = {}, {}, 0, 0
    for key, rec in pairs(merged) do
        local total = tonumber(rec.total or rec.totalFails or 0) or 0
        local wins  = tonumber(rec.wins or 0) or 0
        local lvl   = tonumber(rec.level or rec.lvl or 0) or 0
        if lvl >= 90 and (total + wins) > 0 then
            local oldFmt, newFmt = BuildStatPayloadFor(key, rec)
            table.insert(queueOld, oldFmt)
            table.insert(queueNew, newFmt)
        else
            if (total + wins) <= 0 then skippedZero = skippedZero + 1 end
            if lvl > 0 and lvl < 90 then skippedLow = skippedLow + 1 end
        end
    end
    if #queueNew == 0 then
        print("|cff33ff99BRH|r: No eligible level 90+ records to share.")
        return
    end
    print(string.format("|cff33ff99BRH|r: Sharing %d record(s) to %s (skipped %d zero-roll, %d below 90).", #queueNew, t, skippedZero, skippedLow))

    local i = 1
    local function sendNext()
        if i > #queueNew then
            BonusRollHistoryDB_FailBoard.settings.lastSync = now()
            print("|cff33ff99BRH|r: Share complete.")
            return
        end
        SendAddonMsg(BRHFL_PREFIX, queueOld[i], "WHISPER", t)
        SendAddonMsg(BRHFL_PREFIX, queueNew[i], "WHISPER", t)
        i = i + 1
        if C_Timer and C_Timer.After then
            C_Timer.After(0.5, sendNext)
        else
            sendNext()
        end
    end
    sendNext()
end

-- Tooltip helper
local function AddTooltip(widget, title, text)
    if not widget then return end
    widget:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title or "", 1, 1, 1)
        if text and text ~= "" then GameTooltip:AddLine(text, nil, nil, nil, true) end
        GameTooltip:Show()
    end)
    widget:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- ==============================
-- UI (style mirrored) + raise-on-focus
-- ==============================
local syncFrame = CreateFrame("Frame", "BRHSyncHubFrame", UIParent, "BasicFrameTemplateWithInset")

-- Auto-broadcast checkbox (controls Leaderboard auto STAT sends; no effect on main window)
do
    BonusRollHistoryDB_FailBoard = BonusRollHistoryDB_FailBoard or {}
    BonusRollHistoryDB_FailBoard.settings = BonusRollHistoryDB_FailBoard.settings or {}
    if BonusRollHistoryDB_FailBoard.settings.autoBroadcast == nil then BonusRollHistoryDB_FailBoard.settings.autoBroadcast = true end

    local cb = CreateFrame("CheckButton", "syncFrame_AutoBroadcastCB", syncFrame, "ChatConfigCheckButtonTemplate")
    cb:SetPoint("BOTTOMLEFT", syncFrame, "BOTTOMLEFT", 16, 20)
    cb.tooltip = "When enabled, sends a tiny STAT for your current character on login and after a bonus roll (throttled)."
    cb:SetScript("OnClick", function(self)
        local v = not not self:GetChecked()
        BonusRollHistoryDB_FailBoard.settings.autoBroadcast = v

    if v then
        print("|cff33ff99BRH|r: Auto-broadcast |cff00ff00enabled|r")
    else
        print("|cff33ff99BRH|r: Auto-broadcast |cffff3333disabled|r")
    end
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    end)

    local label = _G[cb:GetName() .. "Text"]
    if label then label:SetText("Auto-broadcast my stats") end

    cb:SetChecked(BonusRollHistoryDB_FailBoard.settings.autoBroadcast and true or false)
end
syncFrame:SetSize(300, 180)
syncFrame:SetPoint("CENTER")
syncFrame:SetMovable(true); syncFrame:EnableMouse(true)
syncFrame:RegisterForDrag("LeftButton")
syncFrame:SetScript("OnDragStart", syncFrame.StartMoving)
syncFrame:SetScript("OnDragStop", syncFrame.StopMovingOrSizing)
syncFrame:SetFrameStrata("HIGH")
syncFrame:SetToplevel(true)
syncFrame:HookScript("OnShow", function() syncFrame:Raise() end)
syncFrame:HookScript("OnMouseDown", function(self) if self.Raise then self:Raise() end end)


-- Use the template close button and anchor it like the main UI
if syncFrame.CloseButton then
    syncFrame.CloseButton:Show()
    syncFrame.CloseButton:ClearAllPoints()
    syncFrame.CloseButton:SetPoint("TOPRIGHT", 2, 2)
    syncFrame.CloseButton:SetSize(28, 28)
end
syncFrame:Hide()

-- Title
if syncFrame.TitleText then
    syncFrame.TitleText:SetText("Bonus Roll History — Sync Hub")
end

-- Buttons: Broadcast / Request Guild / Sync Raid
local btnBroadcast = CreateFrame("Button", nil, syncFrame, "UIPanelButtonTemplate")
btnBroadcast:SetSize(90, 22)
btnBroadcast:SetPoint("TOPLEFT", syncFrame, "TOPLEFT", 16, -40)
btnBroadcast:SetText("Broadcast")
btnBroadcast:SetScript("OnClick", DoSyncGuild)
AddTooltip(btnBroadcast, "Broadcast Guild", "Sends all of your account's characters to the guild channel (one-way send).")

local btnRequestGuild = CreateFrame("Button", nil, syncFrame, "UIPanelButtonTemplate")
btnRequestGuild:SetSize(90, 22)
btnRequestGuild:SetPoint("LEFT", btnBroadcast, "RIGHT", 4, 0)
btnRequestGuild:SetText("Request Guild")
btnRequestGuild:SetScript("OnClick", DoRequestGuild)
AddTooltip(btnRequestGuild, "Request Guild", "Asks all guild members with BRH to send their stats. Use this to collect everyone's data!")

local btnRaid = CreateFrame("Button", nil, syncFrame, "UIPanelButtonTemplate")
btnRaid:SetSize(90, 22)
btnRaid:SetPoint("LEFT", btnRequestGuild, "RIGHT", 4, 0)
btnRaid:SetText("Sync Raid")
btnRaid:SetScript("OnClick", DoSyncRaid)
AddTooltip(btnRaid, "Sync Raid", "Requests stats from raid members (like Request Guild but for raids).")

-- Share controls
local shareLabel = syncFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
shareLabel:SetPoint("TOPLEFT", syncFrame, "TOPLEFT", 18, -86)
shareLabel:SetText("Share to (Name-Realm):")

local shareBox = CreateFrame("EditBox", nil, syncFrame, "InputBoxTemplate")
shareBox:SetSize(120, 20)
shareBox:SetAutoFocus(false)
shareBox:SetPoint("LEFT", shareLabel, "RIGHT", 8, 0)
shareBox:SetText("")
shareBox:SetCursorPosition(0)
AddTooltip(shareBox, "Target", "Enter a player in the form Name-Realm.\nExample: Thrall-AzjolNerub")

local btnShare = CreateFrame("Button", nil, syncFrame, "UIPanelButtonTemplate")
btnShare:SetSize(120, 22)
btnShare:SetPoint("TOPLEFT", shareLabel, "BOTTOMLEFT", -2, -6)
btnShare:SetText("Share All")
btnShare:SetScript("OnClick", function() DoShareAllTo(shareBox:GetText()) end)
AddTooltip(btnShare, "Share All", "Sends all your stored leaderboard entries to player X.")

-- Public toggle
function BRHSyncHub_Toggle()
    if syncFrame:IsShown() then
        syncFrame:Hide()
    else
        syncFrame:Show()
    end
end

SLASH_BRHSYNC1 = "/brhsync"
SlashCmdList.BRHSYNC = function(msg) BRHSyncHub_Toggle() end

-- Clear any legacy saved shareTarget at login/reload so the field starts empty
local BRHSyncHub_ClearOnLogin = CreateFrame("Frame")
BRHSyncHub_ClearOnLogin:RegisterEvent("PLAYER_LOGIN")
BRHSyncHub_ClearOnLogin:SetScript("OnEvent", function()
    if BonusRollHistoryDB_FailBoard and BonusRollHistoryDB_FailBoard.settings then
        BonusRollHistoryDB_FailBoard.settings.shareTarget = nil
    end
end)

-- Auto-request guild stats on login (requests FROM others, not broadcasts TO them)
local BRHSyncHub_AutoLogin = CreateFrame("Frame")
BRHSyncHub_AutoLogin:RegisterEvent("PLAYER_LOGIN")
BRHSyncHub_AutoLogin:SetScript("OnEvent", function()
    local s = addonTable and addonTable.GetSettings and addonTable.GetSettings() or {}
    if not s.autoSyncLogin then return end
    local function go()
        if DoRequestGuild then 
            DoRequestGuild()
            print("|cff33ff99BRH|r: Auto-requested guild stats on login.")
        end
    end
    if C_Timer and C_Timer.After then C_Timer.After(6, go) else go() end
end)