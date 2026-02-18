
-- BonusRollHistory_VersionCheck.lua
-- Self-contained Version Check UI + comms + button injector for BRH Fail Leaderboard

local addonName, addonTable = ...

local PREFIX = "BRHFL1"

local function BRHVC_NormalizeFullName(name)
    if not name or name == "" then return "" end
    if string.find(name, "-", 1, true) then return name end
    local realm = GetRealmName and GetRealmName() or ""
    if realm and realm ~= "" then return name .. "-" .. realm end
    return name
end
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
end

addonTable.BRHVC_State = addonTable.BRHVC_State or { results = {}, running = false, started = 0, timeout = 3 }
BonusRollHistoryDB_FailBoard = BonusRollHistoryDB_FailBoard or {}
BonusRollHistoryDB_FailBoard.settings = BonusRollHistoryDB_FailBoard.settings or {}
local function BRHVC_SavePos(frame)
    if not frame then return end
    local a, rel, rp, x, y = frame:GetPoint(1)
    BonusRollHistoryDB_FailBoard.settings.vcPos = { point=a, relPoint=rp, x=x, y=y }
end

local function VC_Reset()
    local st = addonTable.BRHVC_State
    st.results = {}; st.running = false; st.started = 0
end

local function MyVersion()
    local ver = tostring((GetAddOnMetadata and GetAddOnMetadata(addonName, "Version")) or "0")
    return ver
end

-- Roster enumeration (raid/party + guild online)
function addonTable.BRHVC_EnumerateRoster()
    local names = {}
    if IsInRaid() then
        local n = GetNumGroupMembers() or 0
        for i=1,n do
            local name, rank, subgroup, level, class, fileName, zone, online = GetRaidRosterInfo(i)
                if name and (online == true or online == nil) then
                    local full = name
                    -- Try to map raid unit to get realm
                    local u = "raid"..i
                    if UnitFullName then local n, r = UnitFullName(u); if n then full = r and r ~= "" and (n.."-"..r) or BRHVC_NormalizeFullName(n) end end
                    names[full] = { source = "RAID" }
                end
        end
    elseif IsInGroup() then
        local n = GetNumGroupMembers() or 0
        for i=1,n do
            local unit = (i==n and "player") or ("party"..i)
            local name, realm = UnitName(unit)
            if name then
                local full
                if UnitFullName then local n,r=UnitFullName(unit); if n then full = r and r ~= "" and (n.."-"..r) or BRHVC_NormalizeFullName(n) end end
                full = full or (realm and realm ~= "" and (name.."-"..realm) or BRHVC_NormalizeFullName(name))
                names[full] = { source = "PARTY" }
            end
        end
    end
    if IsInGuild() then
        if GuildRoster then GuildRoster() end
        local total = GetNumGuildMembers() or 0
        for i=1,total do
            local full, rank, _, lvl, class, zone, note, officerNote, online = GetGuildRosterInfo(i)
            if full and online then
                names[full] = names[full] or { source = "GUILD" }
            end
        end
    end
    return names
end

-- Comms
if not addonTable.BRHVC_CommsReady then
    addonTable.BRHVC_CommsReady = true
    local f = CreateFrame("Frame")
    f:RegisterEvent("CHAT_MSG_ADDON")
    f:SetScript("OnEvent", function(self, event, prefix, message, channel, sender, ...)
        if prefix ~= PREFIX or type(message) ~= "string" then return end
        if message == "VERREQ" then
            local ver = MyVersion()
            if C_ChatInfo and C_ChatInfo.SendAddonMessage then
                C_ChatInfo.SendAddonMessage(PREFIX, "VER|"..ver, channel)
            else
                SendAddonMessage(PREFIX, "VER|"..ver, channel)
            end
        elseif message:find("^VER|") then
            local ver = message:match("^VER|(.+)") or "0"
            local st = addonTable.BRHVC_State; st.results = st.results or {}
            local key = BRHVC_NormalizeFullName(sender)
                st.results[key] = { version = ver, channel = channel, ts = time() }
            if addonTable.BRHVC_UI_Update then addonTable.BRHVC_UI_Update() end
        end
    end)

    function addonTable.BRHVC_RequestAll()
        VC_Reset()
        local st = addonTable.BRHVC_State
        st.running = true; st.started = time()
        if IsInRaid() then
            C_ChatInfo.SendAddonMessage(PREFIX, "VERREQ", "RAID")
        end
        if IsInGuild() then
            C_ChatInfo.SendAddonMessage(PREFIX, "VERREQ", "GUILD")
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0.5, function()
                if IsInRaid() then C_ChatInfo.SendAddonMessage(PREFIX, "VERREQ", "RAID") end
                if IsInGuild() then C_ChatInfo.SendAddonMessage(PREFIX, "VERREQ", "GUILD") end
            end)
        end
    end
end

-- UI
local vc, vcScroll, rows
local ROWS, ROW_H = 12, 20

local function EnsureVC()
    if vc then return end
    vc = CreateFrame("Frame", "BRH_VersionCheckFrame", UIParent, "BasicFrameTemplateWithInset")
    vc:SetSize(420, 360)
    do
    local pos = BonusRollHistoryDB_FailBoard.settings and BonusRollHistoryDB_FailBoard.settings.vcPos
    if pos and pos.point and pos.relPoint then
        vc:ClearAllPoints()
        vc:SetPoint(pos.point, UIParent, pos.relPoint, pos.x or 0, pos.y or 0)
    else
        vc:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end
    vc:Hide()
    vc:SetFrameStrata("HIGH")
    vc:SetToplevel(true)
    vc:SetMovable(true); vc:SetClampedToScreen(true)
    if vc.CloseButton then vc.CloseButton:Show() end
    if vc.TitleText then vc.TitleText:SetText("Bonus Roll History — Version Check") end
    vc:SetScript("OnMouseDown", function(self) self:StartMoving() end)
    vc:SetScript("OnMouseUp", function(self) self:StopMovingOrSizing(); BRHVC_SavePos(self) end)

    local headers = {
        { label = "Name",    width = 180, x = 12 },
        { label = "Source",  width = 80,  x = 202 },
        { label = "Version", width = 80,  x = 282 },
        { label = "Status",  width = 80,  x = 324 },
    }
    for _,h in ipairs(headers) do
        local fs = vc:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("TOPLEFT", h.x, -36)
        fs:SetWidth(h.width); fs:SetJustifyH("LEFT")
        fs:SetText(h.label)
    end

    vcScroll = CreateFrame("ScrollFrame", "BRH_VC_Scroll", vc, "FauxScrollFrameTemplate")
    vcScroll:SetPoint("TOPLEFT", 12, -56)
    vcScroll:SetPoint("BOTTOMRIGHT", -30, 44)

        -- Always-visible manual scrollbar, wired to FauxScrollFrame offset
        if not vc._manualSB then
            local sb = CreateFrame("Slider", "BRH_VC_ManualScrollbar", vc, "UIPanelScrollBarTemplate")
            sb:SetPoint("TOPRIGHT", vc, "TOPRIGHT", -6, -56)
            sb:SetPoint("BOTTOMRIGHT", vc, "BOTTOMRIGHT", -6, 44)
            sb:SetMinMaxValues(0, 0)
            sb:SetValueStep(1)
            sb:SetObeyStepOnDrag(true)
            sb:SetWidth(16)
            vc._manualSB = sb
            -- Hide the built-in FauxScrollFrame scrollbar if present to avoid duplicate bars
            if vcScroll and vcScroll.ScrollBar then vcScroll.ScrollBar:Hide() end
            sb:SetScript("OnValueChanged", function(self, val)
                val = math.floor(val + 0.5)
                if FauxScrollFrame_SetOffset then FauxScrollFrame_SetOffset(vcScroll, val) end
                addonTable.BRHVC_UI_Update()
            end)
        end
            if FauxScrollFrame_SetOffset then FauxScrollFrame_SetOffset(vcScroll, 0) end
        -- Position the visible scrollbar like the leaderboard
        local sb = _G.BRH_VC_ScrollScrollBar
        if vcScroll and vcScroll.ScrollBar then vcScroll.ScrollBar:Show() end
        local up = _G.BRH_VC_ScrollScrollBarScrollUpButton
        local down = _G.BRH_VC_ScrollScrollBarScrollDownButton
        if sb then
            sb:ClearAllPoints()
            sb:SetPoint("TOPRIGHT", vc, "TOPRIGHT", -6, -56)
            sb:SetPoint("BOTTOMRIGHT", vc, "BOTTOMRIGHT", -6, 44)
        end
        if up then up:Show() end
        if down then down:Show() end


    rows = {}
    for i=1,ROWS do
        local y = -56 - (i-1)*ROW_H
        local nameFS = vc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameFS:SetPoint("TOPLEFT", 12, y)
        local srcFS = vc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        srcFS:SetPoint("TOPLEFT", 202, y)
        local verFS = vc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        verFS:SetPoint("TOPLEFT", 282, y)
        local stFS = vc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        stFS:SetPoint("TOPLEFT", 324, y)
        rows[i] = { name=nameFS, src=srcFS, ver=verFS, st=stFS }
    end

    local footer = vc:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    footer:SetPoint("BOTTOMLEFT", 12, 12)
    footer:SetText("Shows online guild/raid. 'No reply' ≈ no addon/not listening.")

    local refreshBtn = CreateFrame("Button", nil, vc, "UIPanelButtonTemplate")
    refreshBtn:SetSize(80, 20)
    refreshBtn:SetPoint("BOTTOMRIGHT", -12, 12)
    refreshBtn:SetText("Refresh")
    refreshBtn:SetScript("OnClick", function()
        if addonTable and addonTable.BRHVC_RequestAll then addonTable.BRHVC_RequestAll() end
        if addonTable and addonTable.BRHVC_UI_Rebuild then addonTable.BRHVC_UI_Rebuild() end
    end)

    vcScroll:SetScript("OnVerticalScroll", function(self, delta)
        FauxScrollFrame_OnVerticalScroll(self, delta, ROW_H, addonTable.BRHVC_UI_Update)
    end)
vc:EnableMouseWheel(true)
vc:SetScript("OnMouseWheel", function(self, delta)
    if not vcScroll then return end
    FauxScrollFrame_OnVerticalScroll(vcScroll, -delta * ROW_H, ROW_H, addonTable.BRHVC_UI_Update)
end)

    vc:SetScript("OnHide", function(self) BRHVC_SavePos(self) end)
        vc:SetScript("OnShow", function()
        if addonTable and addonTable.BRHVC_RequestAll then addonTable.BRHVC_RequestAll() end
        if addonTable and addonTable.BRHVC_UI_Rebuild then addonTable.BRHVC_UI_Rebuild() end
    end)
end

function addonTable.BRHVC_Show() EnsureVC(); vc:Show() end
function addonTable.BRHVC_Hide() if vc then vc:Hide() end end
function addonTable.BRHVC_Toggle() EnsureVC(); if vc:IsShown() then vc:Hide() else vc:Show() end end

function addonTable.BRHVC_UI_Rebuild()
    EnsureVC()
    local roster = addonTable and addonTable.BRHVC_EnumerateRoster and addonTable.BRHVC_EnumerateRoster() or {}
    vc._roster = roster
    addonTable.BRHVC_UI_Update()
end

function addonTable.BRHVC_UI_Update()
    if not vc or not vc:IsShown() then return end
    local roster = vc._roster or {}
    local results = (addonTable and addonTable.BRHVC_State and addonTable.BRHVC_State.results) or {}
    local list = {}
    for name,meta in pairs(roster) do
        local r = { name = name, source = meta.source or "", version = "", status = "No reply" }
        local got = results[name]
        if got then
            r.version = got.version or ""
            r.status  = "OK"
        end
        table.insert(list, r)
    end
    for name,got in pairs(results) do
        if roster[name] == nil then
            table.insert(list, { name=name, source=got.channel or "", version=got.version or "", status="OK" })
        end
    end
    table.sort(list, function(a,b) return (a.name or "") < (b.name or "") end)

    local total = #list
        FauxScrollFrame_Update(vcScroll, total, ROWS, ROW_H)
        
        if vcScroll and vcScroll.ScrollBar then vcScroll.ScrollBar:Show() end
if vcScroll and vcScroll.ScrollBar then
            if total > ROWS then vcScroll.ScrollBar:Show() else vcScroll.ScrollBar:Hide() end
        end
        FauxScrollFrame_Update(vcScroll, total, ROWS, ROW_H)
        local offset = math.max(0, (FauxScrollFrame_GetOffset(vcScroll) or 0))
        for i=1,ROWS do
            local idx = i + offset
            local row = rows[i]
            if idx >= 1 and idx <= total then
                local e = list[idx]
            row.name:SetText(e.name or "")
            row.src:SetText(e.source or "")
            row.ver:SetText(e.version or "")
            row.st:SetText(e.status or "")
        else
            row.name:SetText("")
            row.src:SetText("")
            row.ver:SetText("")
            row.st:SetText("")
        end
    end
end

-- Button injector: waits for BRHFailBoardFrame, then adds the Version Check button (no edits to main file)
local function InjectButton()
    local parent = _G.BRHFailBoardFrame
    if not parent or not parent.GetName then return false end
    if parent._vcButton then return true end

    -- Find the existing "Sync Hub" button
    local syncBtn
    local n = parent:GetNumChildren() or 0
    for i=1,n do
        local child = select(i, parent:GetChildren())
        if child and child.GetText and child:GetText() == "Sync Hub" then
            syncBtn = child; break
        end
    end

    local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    btn:SetText("Version Check")
    if syncBtn then
        local w = syncBtn:GetWidth() or 100
        local h = syncBtn:GetHeight() or 20
        btn:SetSize(w, h)
        btn:SetPoint("TOPRIGHT", syncBtn, "BOTTOMRIGHT", 0, -6)
    else
        btn:SetSize(100, 20)
        btn:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -16, -72)
    end
    btn:SetScript("OnClick", function() addonTable.BRHVC_Toggle() end)
    parent._vcButton = btn
    return true
end

local injector = CreateFrame("Frame")
injector:RegisterEvent("PLAYER_LOGIN")
injector:RegisterEvent("PLAYER_ENTERING_WORLD")
injector:SetScript("OnEvent", function()
    if InjectButton() then return end
    if C_Timer and C_Timer.After then
        C_Timer.After(1, function() InjectButton() end)
    end
end)
