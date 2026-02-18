-- BonusRollHistory_Minimap.lua (exact behavior + login hook)
-- Single button; left-click toggles; SHIFT+Left-drag moves; no extras.

local addonName, addonTable = ...

local minimapButton

local function GetSettingsSafe()
    if addonTable.GetSettings then
        return addonTable.GetSettings()
    end
    addonTable._BRH_MINIMAP_FAKESET = addonTable._BRH_MINIMAP_FAKESET or {}
    return addonTable._BRH_MINIMAP_FAKESET
end

local function UpdateMinimapButtonPosition()
    if not minimapButton or not Minimap then return end
    local s = GetSettingsSafe()
    local angleDeg = (s.minimapAngle or 135) % 360
    local radius = 80
    local angle  = math.rad(angleDeg)
    local x = math.cos(angle) * radius
    local y = math.sin(angle) * radius
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function OnDragUpdate(self)
    if not IsShiftKeyDown() or not Minimap then
        self:SetScript("OnUpdate", nil)
        return
    end
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = UIParent:GetScale()
    local dx, dy = cx/scale - mx, cy/scale - my
    local angle = math.deg(math.atan2(dy, dx))
    angle = (angle + 360) % 360
    local s = GetSettingsSafe()
    s.minimapAngle = angle
    UpdateMinimapButtonPosition()
end

local function BuildMinimapButton()
    if minimapButton then return end
    minimapButton = CreateFrame("Button", "RollHistoryMinimapButton", Minimap)
    minimapButton:SetSize(32, 32)
    minimapButton:SetFrameStrata("MEDIUM")
    minimapButton:SetMovable(true)
    minimapButton:RegisterForDrag("LeftButton")

    minimapButton:SetScript("OnDragStart", function(self)
        if IsShiftKeyDown() then
            self:SetScript("OnUpdate", OnDragUpdate)
        end
    end)
    minimapButton:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    minimapButton:SetScript("OnMouseDown", function(self, button)
        if button == 'RightButton' and addonTable.BRH_ShowDiscordCopyPopup then addonTable.BRH_ShowDiscordCopyPopup() return end
    end)

    minimapButton:SetScript("OnClick", function(self, button)
        if addonTable.ToggleUI then addonTable.ToggleUI() end
    end)

    minimapButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("RollHistory", 1, 1, 1)
        GameTooltip:AddLine("Left-click: Toggle RollHistory", .8, .8, .8)
        GameTooltip:AddLine("Right-click: Copy Discord Invite", .8, .8, .8)
        GameTooltip:AddLine("Drag: Move window", .8, .8, .8)
        GameTooltip:AddLine("Shift+Drag: Move minimap button", .8, .8, .8)
        GameTooltip:Show()
    end)
    minimapButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local icon = minimapButton:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture("Interface\\MINIMAP\\TRACKING\\BattleMaster")
    icon:SetAllPoints()

    local overlay = minimapButton:CreateTexture(nil, "OVERLAY")
    overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    overlay:SetAllPoints()
end

function addonTable.BuildMinimapButton() BuildMinimapButton() end

function addonTable.RefreshMinimapButton()
    if not minimapButton then return end
    local s = GetSettingsSafe()
    if s.minimapHidden then
        minimapButton:Hide()
    else
        minimapButton:Show()
        UpdateMinimapButtonPosition()
    end
end

-- Ensure the button exists and visibility/position is applied after login/reload
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    BuildMinimapButton()
    addonTable.RefreshMinimapButton()
end)
