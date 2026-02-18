-- BonusRollHistory_FailCounter.lua (v0.6 - Tier-basiert)
-- Zeigt nur den Fail-Streak für das aktuelle Raid-Tier

local addonName, addonTable = ...

local MAX_FAILS = 8
local FailCounter = CreateFrame("Frame")
FailCounter:RegisterEvent("PLAYER_LOGIN")
FailCounter:RegisterEvent("BONUS_ROLL_ACTIVATE")
FailCounter:RegisterEvent("BONUS_ROLL_RESULT")

-- ---------- utils / settings ----------
local function PlayerKey()
    local name = UnitName("player") or "Player"
    local realm = GetRealmName() or "Realm"
    return name .. "-" .. realm
end

local function Settings()
    BonusRollHistoryDB_Settings = BonusRollHistoryDB_Settings or {}
    BonusRollHistoryDB_Settings.failStreak = BonusRollHistoryDB_Settings.failStreak or {}
    BonusRollHistoryDB_Settings.failCounter = BonusRollHistoryDB_Settings.failCounter or {}
    local s = BonusRollHistoryDB_Settings.failCounter
    s.anchor = s.anchor or "RIGHT"
    s.gap    = s.gap or 6
    return BonusRollHistoryDB_Settings
end

-- NEU: Pro Tier speichern
-- Struktur: failStreak[playerKey][tier] = number
local function MigrateOldData()
    local s = Settings().failStreak
    
    for key, value in pairs(s) do
        -- Wenn der Wert eine Zahl ist (alte Struktur), lösche ihn
        -- und lass ComputeStreaksFromGlobal() die korrekten Werte neu berechnen
        if type(value) == "number" then
            s[key] = nil -- Alte Daten entfernen
        end
    end
end

local function GetStreakForTier(tier)
    local key = PlayerKey()
    local s = Settings().failStreak
    
    -- Sicherstellen dass s[key] eine Tabelle ist
    if type(s[key]) ~= "table" then
        s[key] = {}
    end
    
    return s[key][tier] or 0
end

local function SetStreakForTier(tier, value)
    local key = PlayerKey()
    local s = Settings().failStreak
    
    -- Sicherstellen dass s[key] eine Tabelle ist
    if type(s[key]) ~= "table" then
        s[key] = {}
    end
    
    s[key][tier] = math.max(0, math.floor(value or 0))
end

-- ---------- streak from BRH global (pro Tier) ----------
local function ComputeStreaksFromGlobal()
    local db = _G.BonusRollHistoryDB
    if not db or type(db.global) ~= "table" then return {} end
    
    local who = PlayerKey()
    local streaks = {} -- streaks[tier] = count
    local tierEnded = {} -- tierEnded[tier] = true wenn Win gefunden
    
    -- History ist sortiert: NEUESTE zuerst
    -- Für jedes Tier separat zählen bis zum ersten Win in diesem Tier
    for _, e in ipairs(db.global) do
        if type(e) == "table" and e.char == who then
            local tier = addonTable.GetInstanceTier and addonTable.GetInstanceTier(e.instance or "") or "Unknown"
            
            if tier ~= "Unknown" then
                -- Wenn wir für dieses Tier schon einen Win gefunden haben, ignoriere ältere Einträge
                if not tierEnded[tier] then
                    streaks[tier] = streaks[tier] or 0
                    
                    if e.isWin == true then
                        -- Win beendet den Streak für DIESES Tier, aber nicht für andere
                        tierEnded[tier] = true
                    else
                        -- Fail erhöht den Streak für DIESES Tier
                        streaks[tier] = streaks[tier] + 1
                        if streaks[tier] >= MAX_FAILS then
                            streaks[tier] = MAX_FAILS
                        end
                    end
                end
            end
        end
    end
    
    return streaks
end

-- ---------- UI ----------
local frame, text, bgTex, borderTex

local function EnsureUI(parent)
    parent = parent or (_G.BonusRollFrame or UIParent)
    if not frame then
        frame = CreateFrame("Frame", "BRH_BonusRollFailCounter", parent, "BackdropTemplate")
        frame:SetFrameStrata("DIALOG")
        frame:SetFrameLevel(50)

        bgTex = frame:CreateTexture(nil, "BACKGROUND")
        bgTex:SetAllPoints(true)
        bgTex:SetColorTexture(0.063, 0.063, 0.063, 0.90)

        borderTex = frame:CreateTexture(nil, "BORDER")
        borderTex:SetAllPoints(true)
        borderTex:SetTexture("Interface\\FriendsFrame\\UI-Toast-Border")
        borderTex:SetVertexColor(1, 1, 1, 0.25)

        text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        text:SetPoint("CENTER")
        text:SetTextColor(1, 1, 1, 1)
        text:SetShadowOffset(1, -1)
        text:SetText("0/8 Fails")

        frame:EnableMouse(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetMovable(true)
        frame:SetScript("OnDragStart", function(self, button)
            if button == "LeftButton" and IsShiftKeyDown() then self:StartMoving() end
        end)
        frame:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            local p = _G.BonusRollFrame
            if p and p:IsShown() then
                local px, py = p:GetCenter()
                local fx, fy = self:GetCenter()
                if not (px and py and fx and fy) then return end
                local dx, dy = fx - px, fy - py
                local side = (math.abs(dx) > math.abs(dy)) and ((dx >= 0) and "RIGHT" or "LEFT") or ((dy >= 0) and "TOP" or "BOTTOM")
                Settings().failCounter.anchor = side
                FailCounter._ApplyLayout()
            end
        end)

        frame:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:ClearLines()
            GameTooltip:AddLine("Shift + Linksklick: Fenster verschieben", 1, 0.96, 0)
            GameTooltip:Show()
        end)
        frame:SetScript("OnLeave", function(self)
            GameTooltip:Hide()
        end)

        frame:Hide()
    else
        if frame:GetParent() ~= parent then frame:SetParent(parent) end
    end
end

function FailCounter._ApplyLayout()
    EnsureUI(_G.BonusRollFrame)
    local p = _G.BonusRollFrame or UIParent
    if not p then return end
    local s = Settings().failCounter
    local gap = s.gap or 6
    local pw, ph = p:GetSize()

    frame:ClearAllPoints()
    if s.anchor == "LEFT" then
        frame:SetPoint("RIGHT", p, "LEFT", -gap, 0)
        frame:SetSize(120, ph)
    elseif s.anchor == "RIGHT" then
        frame:SetPoint("LEFT", p, "RIGHT", gap, 0)
        frame:SetSize(120, ph)
    elseif s.anchor == "TOP" then
        frame:SetPoint("BOTTOM", p, "TOP", 0, gap)
        frame:SetSize(pw, 28)
    else -- BOTTOM
        frame:SetPoint("TOP", p, "BOTTOM", 0, -gap)
        frame:SetSize(pw, 28)
    end

    text:ClearAllPoints()
    text:SetPoint("CENTER")
end

local function UpdateUI()
    EnsureUI(_G.BonusRollFrame)
    
    -- Aktuelles Tier ermitteln
    local currentInstance = (BRH_State and BRH_State.lastInstance) or GetInstanceInfo() or "Unknown Instance"
    local currentTier = addonTable.GetInstanceTier and addonTable.GetInstanceTier(currentInstance) or "Unknown"
    
    local streak = GetStreakForTier(currentTier)
    
    -- Text: "T15: 3/8 Fails" oder nur "3/8 Fails" wenn Unknown
    if currentTier ~= "Unknown" then
        text:SetText(string.format("%s: %d/%d", currentTier, streak, MAX_FAILS))
    else
        text:SetText(string.format("%d/%d Fails", streak, MAX_FAILS))
    end
end

local function ShowUI()
    EnsureUI(_G.BonusRollFrame)
    FailCounter._ApplyLayout()
    UpdateUI()
    frame:Show()
end

local function HideUI() if frame then frame:Hide() end end

-- ---------- events ----------
FailCounter:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        -- WICHTIG: Erst alte Daten migrieren
        MigrateOldData()
        
        -- Alle Tier-Streaks aus History neu berechnen
        local streaks = ComputeStreaksFromGlobal()
        for tier, count in pairs(streaks) do
            SetStreakForTier(tier, count)
        end
        
        HideUI()
        if _G.BonusRollFrame then
            _G.BonusRollFrame:HookScript("OnShow", ShowUI)
            _G.BonusRollFrame:HookScript("OnHide", HideUI)
        end

    elseif event == "BONUS_ROLL_ACTIVATE" then
        -- Neu berechnen beim Öffnen des Bonus Roll Fensters
        local streaks = ComputeStreaksFromGlobal()
        for tier, count in pairs(streaks) do
            SetStreakForTier(tier, count)
        end
        ShowUI()
        if _G.BonusRollFrame and not _G.BonusRollFrame.BRH_FailCounterHooked then
            _G.BonusRollFrame.BRH_FailCounterHooked = true
            _G.BonusRollFrame:HookScript("OnShow", ShowUI)
            _G.BonusRollFrame:HookScript("OnHide", HideUI)
        end

    elseif event == "BONUS_ROLL_RESULT" then
        -- Nach Ergebnis neu berechnen
        C_Timer.After(0.3, function()
            local streaks = ComputeStreaksFromGlobal()
            for tier, count in pairs(streaks) do
                SetStreakForTier(tier, count)
            end
            UpdateUI()
        end)
    end
end)

-- ---------- slash command for testing ----------
SLASH_BRHSTREAK1 = "/brhstreak"
SlashCmdList["BRHSTREAK"] = function(msg)
    local streaks = ComputeStreaksFromGlobal()
    print("|cff00ff00[BRH Fail Counter]|r Current streaks:")
    local hasAny = false
    for _, tier in ipairs({"T14", "T15", "T16"}) do
        local count = streaks[tier] or 0
        if count > 0 then
            print(string.format("  %s: %d/%d", tier, count, MAX_FAILS))
            hasAny = true
        end
    end
    if not hasAny then
        print("  No active fail streaks")
    end
end