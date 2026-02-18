local addonName, addonTable = ...

-- Filters
local currentFilters = { winsOnly=false, instance="All", boss="All", character="All", search="" }

-- Keep a cache of the last filtered list for export
local lastFiltered = {}
local lastStats = { total=0, wins=0, rate=0 }

-- Main frame
local frame = CreateFrame("Frame", "BonusRollHistoryFrame", UIParent, "BasicFrameTemplateWithInset")
if frame.CloseButton then
    frame.CloseButton:Show()
    frame.CloseButton:ClearAllPoints()
    frame.CloseButton:SetPoint("TOPRIGHT", 2, 2)
    frame.CloseButton:SetSize(28, 28)
end
frame:SetSize(780, 520); frame:SetPoint("CENTER"); frame:SetFrameStrata("HIGH"); frame:Hide()
frame:SetToplevel(true)
frame:HookScript("OnMouseDown", function() frame:Raise() end)
frame:HookScript("OnShow", function() frame:Raise() end)


-- Movable & clamped
frame:SetMovable(true); frame:SetClampedToScreen(true)
-- Drag handle over the title bar
local drag = CreateFrame("Frame", nil, frame)
drag:SetPoint("TOPLEFT", 0, 0); drag:SetPoint("TOPRIGHT", 0, 0); drag:SetHeight(28)
drag:EnableMouse(true)
drag:SetScript("OnMouseDown", function() frame:StartMoving() end)
drag:SetScript("OnMouseUp", function()
    frame:StopMovingOrSizing()
    if addonTable.GetSettings then
        local s = addonTable.GetSettings()
        s.framePos = s.framePos or {}
        s.framePos.left = frame:GetLeft()
        s.framePos.top  = frame:GetTop()
    end
end)

-- TitleText (fits header) + subtitle
if frame.TitleText then
    frame.TitleText:ClearAllPoints()
    frame.TitleText:SetPoint("TOP", 0, -8)
    frame.TitleText:SetFontObject(GameFontHighlight)
    frame.TitleText:SetText("Bonus Roll History")
else
    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.title:SetPoint("TOP", 0, -10)
    frame.title:SetText("BonusRollHistory")
end
local subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
subtitle:SetPoint("TOP", (frame.TitleText or frame.title), "BOTTOM", 0, -2)
subtitle:SetText("Track your fortune… or lack thereof.")

-- Controls grid (labels locked to fields)
local controlsTop = -60
local blockW = 150
local gap = 8
local function MakeLabeledBlock(parent, x, labelText)
    local block = CreateFrame("Frame", nil, parent)
    block:SetPoint("TOPLEFT", x, controlsTop)
    block:SetSize(blockW, 38)
    block.label = block:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    block.label:SetPoint("TOPLEFT", 0, 0)
    block.label:SetText(labelText)
    return block
end
local blockInstance = MakeLabeledBlock(frame, 12, "Instance")
local blockBoss     = MakeLabeledBlock(frame, 12 + (blockW+gap)*1, "Boss")
local blockChar     = MakeLabeledBlock(frame, 12 + (blockW+gap)*2, "Character")
local blockSearch   = MakeLabeledBlock(frame, 12 + (blockW+gap)*3, "Search")

local filterWins = CreateFrame("CheckButton", "BonusRollHistoryFilterWins", frame, "UICheckButtonTemplate")
filterWins:SetPoint("TOPLEFT", 12, controlsTop - 42)
filterWins.text:SetText("Wins only")
filterWins:SetScript("OnClick", function() currentFilters.winsOnly=filterWins:GetChecked(); addonTable.UpdateUI() end)

local instanceDrop = CreateFrame("Frame", "BonusRollHistoryInstanceDrop", frame, "UIDropDownMenuTemplate")
instanceDrop:SetPoint("TOPLEFT", blockInstance, "TOPLEFT", -16, -16)
UIDropDownMenu_SetWidth(instanceDrop, blockW - 30); UIDropDownMenu_SetText(instanceDrop, "All")

local bossDrop = CreateFrame("Frame", "BonusRollHistoryBossDrop", frame, "UIDropDownMenuTemplate")
bossDrop:SetPoint("TOPLEFT", blockBoss, "TOPLEFT", -16, -16)
UIDropDownMenu_SetWidth(bossDrop, blockW - 30); UIDropDownMenu_SetText(bossDrop, "All")

local charDrop = CreateFrame("Frame", "BonusRollHistoryCharDrop", frame, "UIDropDownMenuTemplate")
charDrop:SetPoint("TOPLEFT", blockChar, "TOPLEFT", -16, -16)
UIDropDownMenu_SetWidth(charDrop, blockW - 30); UIDropDownMenu_SetText(charDrop, "All")

local searchBox = CreateFrame("EditBox", "BonusRollHistorySearchBox", frame, "InputBoxTemplate")
searchBox:SetSize(blockW, 20); searchBox:SetPoint("TOPLEFT", blockSearch, "TOPLEFT", 0, -18)
searchBox:SetAutoFocus(false)
searchBox:SetScript("OnTextChanged", function(self) currentFilters.search=string.lower(self:GetText() or ""); addonTable.UpdateUI() end)

local exportBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
exportBtn:SetSize(120, 22); exportBtn:SetPoint("TOPRIGHT", -12, controlsTop - 18); exportBtn:SetText("Export")
exportBtn:SetScript("OnClick", function() addonTable.ShowExport() end)

-- Leaderboard Button (aligned with Export button)
local leaderboardButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
leaderboardButton:SetSize(exportBtn:GetWidth(), exportBtn:GetHeight())
leaderboardButton:SetText("Leaderboard")
leaderboardButton:SetPoint("TOP", exportBtn, "BOTTOM", 0, -5)

leaderboardButton:SetScript("OnClick", function()
    if addonTable and addonTable.ToggleFailLeaderboard then
        addonTable.ToggleFailLeaderboard()
    elseif BonusRollHistory and BonusRollHistory.ToggleFailLeaderboard then
        BonusRollHistory.ToggleFailLeaderboard()
    elseif SlashCmdList and SlashCmdList.BRHLB then
        SlashCmdList.BRHLB("")
    else
        print("|cff33ff99BRH|r: Fail Leaderboard not available.")
    end
end)
-- Headers
local header = CreateFrame("Frame", nil, frame); header:SetPoint("TOPLEFT", 12, controlsTop - 72); header:SetSize(736, 20)
local sortState = { key="time" }
local function SetArrowUp(tex) if tex.SetRotation then tex:SetRotation(math.pi) else tex:SetTexCoord(0,1,1,1, 0,0,1,0) end end
local function SetArrowDown(tex) if tex.SetRotation then tex:SetRotation(0) else tex:SetTexCoord(0,1,0,0, 0,0,1,1) end end
local function MakeHeader(name, x, key, width)
    local btn = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
    btn:SetSize(width, 20); btn:SetPoint("LEFT", x, 0); btn:SetText("")
    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); btn.label:SetPoint("LEFT", 6, 0); btn.label:SetText(name)
    btn.arrow = btn:CreateTexture(nil, "OVERLAY"); btn.arrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
    btn.arrow:SetSize(12,12); btn.arrow:SetPoint("RIGHT", -6, 0); btn.arrow:Hide()
    btn:RegisterForClicks("AnyUp"); btn:SetScript("OnClick", function() sortState.key = key; addonTable.UpdateUI() end)
    return btn
end
local colW = {date=130, character=140, instance=180, boss=150, result=136}
local hdrDate   = MakeHeader("Date", 0, "time", colW.date)
local hdrChar   = MakeHeader("Character", colW.date, "char", colW.character)
local hdrInst   = MakeHeader("Instance", colW.date+colW.character, "instance", colW.instance)
local hdrBoss   = MakeHeader("Boss", colW.date+colW.character+colW.instance, "boss", colW.boss)
local hdrResult = MakeHeader("Result", colW.date+colW.character+colW.instance+colW.boss, "result", colW.result)
local headers = { time=hdrDate, char=hdrChar, instance=hdrInst, boss=hdrBoss, result=hdrResult }

-- ScrollFrame + dynamic content
local scrollFrame = CreateFrame("ScrollFrame", "BonusRollHistoryScroll", frame, "UIPanelScrollFrameTemplate")
scrollFrame:SetPoint("TOPLEFT", 12, controlsTop - 92)
scrollFrame:SetPoint("BOTTOMRIGHT", -32, 70)
local content = CreateFrame("Frame", "BonusRollHistoryContent", scrollFrame)
content:SetSize(736, 1)
scrollFrame:SetScrollChild(content)

local ROW_HEIGHT = 20
local rows = {}
local function CreateRow(parent, index)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(736, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 0, -((index-1)*ROW_HEIGHT))
    local function cell(width, x) local fs= row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); fs:SetPoint("LEFT", x+4, 0); fs:SetWidth(width-8); fs:SetJustifyH("LEFT"); fs:SetWordWrap(false); return fs end
    row.date     = cell(colW.date, 0)
    row.char     = cell(colW.character, colW.date)
    row.instance = cell(colW.instance, colW.date + colW.character)
    row.boss     = cell(colW.boss, colW.date + colW.character + colW.instance)
    row.result   = cell(colW.result, colW.date + colW.character + colW.instance + colW.boss)
    row:SetScript("OnClick", function(self) if self.link then HandleModifiedItemClick(self.link) end end)
    return row
end
local function EnsureRowCount(n)
    for i = #rows + 1, n do
        rows[i] = CreateRow(content, i)
    end
    for i = 1, #rows do
        if i <= n then
            rows[i]:Show()
        else
            rows[i]:Hide()
        end
    end
end


-- Stats
frame.stats = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
frame.stats:SetPoint("BOTTOMLEFT", 12, 40)
frame.stats:SetText("No data yet.")
-- Data helpers
local function getHistory() return (BonusRollHistoryDB.global or {}) end

local function uniqueInstances(history)
    local set, list = {}, {"All"}
    for _, e in ipairs(history) do
        local n = e.instance or "Unknown"
        if not set[n] then set[n] = true; table.insert(list, n) end
    end
    table.sort(list, function(a,b)
        if a == "All" then return true end
        if b == "All" then return false end
        return a < b
    end)
    return list
end

local function uniqueBosses(history, instanceFilter)
    local set, list = {}, {"All"}
    for _, e in ipairs(history) do
        if instanceFilter == "All" or e.instance == instanceFilter then
            local n = e.boss or "Unknown Boss"
            if not set[n] then set[n] = true; table.insert(list, n) end
        end
    end
    table.sort(list, function(a,b)
        if a == "All" then return true end
        if b == "All" then return false end
        return a < b
    end)
    return list
end

local function uniqueChars(history)
    local set, list = {}, {"All"}
    for _, e in ipairs(history) do
        local n = e.char or "Unknown"
        if not set[n] then set[n] = true; table.insert(list, n) end
    end
    table.sort(list, function(a,b)
        if a == "All" then return true end
        if b == "All" then return false end
        return a < b
    end)
    return list
end



local function buildInstanceMenu(btn, level) local info; local hist=getHistory(); for _,name in ipairs(uniqueInstances(hist)) do info=UIDropDownMenu_CreateInfo(); info.text=name; info.func=function() currentFilters.instance=name; currentFilters.boss="All"; UIDropDownMenu_SetText(instanceDrop,name); UIDropDownMenu_SetText(bossDrop,"All"); addonTable.UpdateUI() end; info.checked=(currentFilters.instance==name); UIDropDownMenu_AddButton(info, level) end end
local function buildBossMenu(btn, level) local info; local hist=getHistory(); for _,name in ipairs(uniqueBosses(hist, currentFilters.instance)) do info=UIDropDownMenu_CreateInfo(); info.text=name; info.func=function() currentFilters.boss=name; UIDropDownMenu_SetText(bossDrop,name); addonTable.UpdateUI() end; info.checked=(currentFilters.boss==name); UIDropDownMenu_AddButton(info, level) end end
local function buildCharMenu(btn, level) local info; local hist=getHistory(); for _,name in ipairs(uniqueChars(hist)) do info=UIDropDownMenu_CreateInfo(); info.text=name; info.func=function() currentFilters.character=name; UIDropDownMenu_SetText(charDrop,name); addonTable.UpdateUI() end; info.checked=(currentFilters.character==name); UIDropDownMenu_AddButton(info, level) end end
UIDropDownMenu_Initialize(instanceDrop, buildInstanceMenu); UIDropDownMenu_Initialize(bossDrop, buildBossMenu); UIDropDownMenu_Initialize(charDrop, buildCharMenu)

-- Sort comparator (fixed order)
local function compareEntries(a, b)
    local key = sortState.key
    if key == "time" then
        local va, vb = a.time or 0, b.time or 0
        if va == vb then return (a.char or "") < (b.char or "") end
        return va > vb
    else
        local va, vb = tostring(a[key] or ""), tostring(b[key] or "")
        if va == vb then return (a.time or 0) > (b.time or 0) end
        return va < vb
    end
end

-- Export builders (from filtered list)
local function BuildCSVFromList(list)
    local lines = {"date,character,instance,boss,result,isWin"}
    for _, e in ipairs(list) do
        local dateStr = date("%Y-%m-%d %H:%M", e.time or time())
        local function esc(s) s=tostring(s or "") s=s:gsub('\"','\"\"') if s:find('[,\n"]') then s='"'..s..'"' end return s end
        table.insert(lines, table.concat({esc(dateStr), esc(e.char), esc(e.instance), esc(e.boss), esc(e.result), esc(e.isWin and "1" or "0")}, ","))
    end
    return table.concat(lines, "\n")
end

local function BuildTextFromList(list)
    -- Summary
    local total, wins = #list, 0
    local perBoss = {}
    for _, e in ipairs(list) do if e.isWin then wins=wins+1 end; local b=e.boss or "Unknown Boss"; perBoss[b]=perBoss[b] or {rolls=0, wins=0}; perBoss[b].rolls=perBoss[b].rolls+1; if e.isWin then perBoss[b].wins=perBoss[b].wins+1 end end
    local rate = total > 0 and math.floor((wins/total)*100 + 0.5) or 0

    -- Lines
    local out = {}
    table.insert(out, string.format("Total Rolls: %d | Wins: %d | Win Rate: %d%%", total, wins, rate))
    table.insert(out, "Per-boss:")
    -- Sort bosses by name
    local bossNames = {} for b,_ in pairs(perBoss) do table.insert(bossNames, b) end table.sort(bossNames)
    for _, b in ipairs(bossNames) do local d=perBoss[b]; table.insert(out, string.format(" - %s — %d rolls, %d wins", b, d.rolls, d.wins)) end
    table.insert(out, "")
    table.insert(out, "Entries:")
    for _, e in ipairs(list) do
        local dateStr = date("%Y-%m-%d %H:%M", e.time or time())
        local line = string.format("%s | %s | %s | %s | %s", dateStr, e.char or "", e.instance or "", e.boss or "", e.result or "")
        table.insert(out, line)
    end
    return table.concat(out, "\n")
end

-- Refresh (renders all rows + updates export cache)
local function RefreshUI()
    filterWins:SetChecked(currentFilters.winsOnly)
    UIDropDownMenu_SetText(instanceDrop, currentFilters.instance or "All")
    UIDropDownMenu_SetText(bossDrop, currentFilters.boss or "All")
    UIDropDownMenu_SetText(charDrop, currentFilters.character or "All")

    local history = getHistory()
    local filtered, search = {}, string.lower(currentFilters.search or "")
    for _, entry in ipairs(history) do repeat
        if currentFilters.winsOnly and not entry.isWin then break end
        if currentFilters.instance~="All" and entry.instance~=currentFilters.instance then break end
        if currentFilters.boss~="All" and entry.boss~=currentFilters.boss then break end
        if currentFilters.character~="All" and entry.char~=currentFilters.character then break end
        if search~="" then local inBoss=string.find(string.lower(entry.boss or ""), search, 1, true); local inRes=string.find(string.lower(entry.result or ""), search, 1, true); if not (inBoss or inRes) then break end end
        table.insert(filtered, entry)
    until true end

    table.sort(filtered, compareEntries)

    -- Update header arrows
    for key, btn in pairs(headers) do
        if sortState.key == key then
            btn.arrow:Show()
            if key == "time" then SetArrowDown(btn.arrow) else SetArrowUp(btn.arrow) end
        else
            btn.arrow:Hide()
        end
    end

    -- Dynamic rows
    local count = #filtered
    EnsureRowCount(count)
    content:SetSize(736, math.max(count * ROW_HEIGHT, 1))

    for i = 1, count do
        local entry, row = filtered[i], rows[i]
        row.link = entry.isWin and entry.result or nil
        local dateStr = date("%Y-%m-%d %H:%M", entry.time or time())
        row.date:SetText(dateStr or "")
        row.char:SetText(addonTable.FormatCharDisplay(entry.char))
        row.instance:SetText(entry.instance or "")
        row.boss:SetText(entry.boss or "")
        row.result:SetText(entry.result or "")
    end

    -- Stats
    local totalF, winsF = #filtered, 0; for _,e in ipairs(filtered) do if e.isWin then winsF=winsF+1 end end
    local rateF = totalF>0 and math.floor((winsF/totalF)*100+0.5) or 0
    frame.stats:SetText(string.format("Total Rolls: %d  |  Wins: %d  |  Win Rate: %d%%", totalF, winsF, rateF))

    -- Cache for export
    lastFiltered = filtered
    lastStats.total, lastStats.wins, lastStats.rate = totalF, winsF, rateF
end

-- Export window with CSV/Text toggle (respects current filters)
local exportFrame = CreateFrame("Frame", "BonusRollHistoryExportFrame", UIParent, "BasicFrameTemplateWithInset")
exportFrame:SetSize(640, 440); exportFrame:SetPoint("CENTER"); exportFrame:Hide()
exportFrame:SetFrameStrata("HIGH"); exportFrame:SetMovable(true); exportFrame:SetClampedToScreen(true)
exportFrame:SetFrameLevel( (BonusRollHistoryFrame and BonusRollHistoryFrame:GetFrameLevel() or 1) + 10 )

local exportDrag = CreateFrame("Frame", nil, exportFrame)
exportDrag:SetPoint("TOPLEFT", 0, 0); exportDrag:SetPoint("TOPRIGHT", 0, 0); exportDrag:SetHeight(24)
exportDrag:EnableMouse(true)
exportDrag:SetScript("OnMouseDown", function() exportFrame:StartMoving() end)
exportDrag:SetScript("OnMouseUp", function() exportFrame:StopMovingOrSizing() end)

exportFrame.TitleText = exportFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
exportFrame.TitleText:SetPoint("TOP", exportFrame, "TOP", 0, -6)
exportFrame.TitleText:SetText("Bonus Roll History — Export")
local exportSubtitle = exportFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
exportSubtitle:SetPoint("TOP", exportFrame.TitleText, "BOTTOM", 0, -2)
exportSubtitle:SetText("Copy your data in CSV / Text / Discord format")

local mode = "TEXT" -- default to text for user-friendliness
local tabs = {}

local function SetMode(newMode)
    mode = newMode
    for k, btn in pairs(tabs) do btn:SetEnabled(k ~= mode) end
    -- Fill content
    local text
    if mode == "CSV" then
        text = BuildCSVFromList(lastFiltered or {})
    elseif mode == "DISCORD" then
        local body = BuildTextFromList(lastFiltered or {})
        text = "```BonusRollHistory\n" .. body .. "\n```"
    else
        text = BuildTextFromList(lastFiltered or {})
        text = "Tip: Copy and paste into Discord/Notes.\n\n" .. text
    end
    exportFrame.edit:SetText(text or "")
    exportFrame.edit:SetFocus(); exportFrame.edit:HighlightText()
end

local tabCSV = CreateFrame("Button", nil, exportFrame, "UIPanelButtonTemplate")
tabCSV:SetSize(60, 22); tabCSV:SetPoint("TOPLEFT", 12, -40); tabCSV:SetText("CSV")
tabCSV:SetScript("OnClick", function() SetMode("CSV") end)
tabs["CSV"] = tabCSV

local tabText = CreateFrame("Button", nil, exportFrame, "UIPanelButtonTemplate")
tabText:SetSize(60, 22); tabText:SetPoint("LEFT", tabCSV, "RIGHT", 6, 0); tabText:SetText("Text")
tabText:SetScript("OnClick", function() SetMode("TEXT") end)
tabs["TEXT"] = tabText

local tabDiscord = CreateFrame("Button", nil, exportFrame, "UIPanelButtonTemplate")
tabDiscord:SetSize(70, 22); tabDiscord:SetPoint("LEFT", tabText, "RIGHT", 6, 0); tabDiscord:SetText("Discord")
tabDiscord:SetScript("OnClick", function() SetMode("DISCORD") end)
tabs["DISCORD"] = tabDiscord

local scroll = CreateFrame("ScrollFrame", nil, exportFrame, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 12, -70); scroll:SetPoint("BOTTOMRIGHT", -32, 50)

local edit = CreateFrame("EditBox", nil, scroll)
edit:SetMultiLine(true); edit:SetFontObject(ChatFontNormal); edit:SetWidth(580); edit:SetAutoFocus(false)
scroll:SetScrollChild(edit)
exportFrame.edit = edit

local selectBtn = CreateFrame("Button", nil, exportFrame, "UIPanelButtonTemplate")
selectBtn:SetSize(100, 22); selectBtn:SetPoint("BOTTOMRIGHT", -12, 12); selectBtn:SetText("Select All")
selectBtn:SetScript("OnClick", function() exportFrame.edit:SetFocus(); exportFrame.edit:HighlightText() end)

local hint = exportFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
hint:SetPoint("BOTTOMLEFT", 12, 16)
hint:SetText("Press Ctrl+C to copy.")

function addonTable.ShowExport()
    exportFrame:Show(); exportFrame:Raise()
    -- Default to TEXT; user can toggle
    SetMode(mode or "TEXT")
    PlaySound(SOUNDKIT.IG_MAINMENU_OPEN)
end

-- Expose
addonTable.UpdateUI = RefreshUI
addonTable.ToggleUI = function()
    if frame:IsShown() then frame:Hide() else
        -- Restore position if saved
        if addonTable.GetSettings then
            local s = addonTable.GetSettings()
            if s.framePos and s.framePos.left and s.framePos.top then
                frame:ClearAllPoints()
                frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", s.framePos.left, s.framePos.top)
            else
                frame:ClearAllPoints(); frame:SetPoint("CENTER")
            end
        end
        frame:Show(); RefreshUI()
    end
end