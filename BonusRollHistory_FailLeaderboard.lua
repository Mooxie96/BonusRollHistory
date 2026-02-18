-- BonusRollHistory_FailLeaderboard.lua — Tier-based streaks + migration
-- Table: Player | T14 | T15 | T16 | Worst | Fails | Wins | Rolls

local addonName, addonTable = ...

BonusRollHistoryDB_FailBoard = BonusRollHistoryDB_FailBoard or {}
BonusRollHistoryDB_FailBoard.chars    = BonusRollHistoryDB_FailBoard.chars    or {}
BonusRollHistoryDB_FailBoard.guild    = BonusRollHistoryDB_FailBoard.guild    or {}
BonusRollHistoryDB_FailBoard.settings = BonusRollHistoryDB_FailBoard.settings or {}

-- Migration stamp to run tier-split only once
-- Changed to v2 to force re-migration for multi-locale support
local MIGRATION_STAMP = "tier_split_v2"

-- Purge: remove entries with level < 90 OR no real rolls
local function BRHFL_Purge(minLevel)
    local threshold = tonumber(minLevel) or 90
    BonusRollHistoryDB_FailBoard = BonusRollHistoryDB_FailBoard or {}
    local chars = BonusRollHistoryDB_FailBoard.chars or {}
    BonusRollHistoryDB_FailBoard.chars = chars

    local removed, removedZero, removedNoLevel = 0, 0, 0
    for key, rec in pairs(chars) do
        local lvl = tonumber(rec and (rec.level or rec.lvl))
        local total = tonumber(rec and rec.total) or 0
        local wins  = tonumber(rec and rec.wins)  or 0
        local zeroRolls = (wins + total) == 0
        if (not lvl) or (lvl < threshold) or zeroRolls then
            if not lvl then removedNoLevel = removedNoLevel + 1 end
            if zeroRolls then removedZero  = removedZero  + 1 end
            chars[key] = nil
            removed = removed + 1
        end
    end
    return removed, removedZero, removedNoLevel
end

-- Ensure current character's class is correct
local function MyInfo()
    local name = UnitName("player")
    local realm = GetRealmName()
    local _, classFile = UnitClass("player")
    return name, realm, classFile
end
local bootFix = CreateFrame("Frame")
bootFix:RegisterEvent("PLAYER_LOGIN")
bootFix:SetScript("OnEvent", function()
    local meName, meRealm, meClass = MyInfo()
    local meKey = meName.."-"..meRealm
    BonusRollHistoryDB_FailBoard.chars = BonusRollHistoryDB_FailBoard.chars or {}
    local c = BonusRollHistoryDB_FailBoard.chars[meKey] or {}
    c.class = meClass
    BonusRollHistoryDB_FailBoard.chars[meKey] = c
end)

-- Utils
local function now() return time() end
local function AgoShort(ts)
    if not ts or ts <= 0 then return "never" end
    local d = now() - ts
    if d < 60   then return d .. "s ago" end
    if d < 3600 then return math.floor(d/60) .. "m ago" end
    if d < 86400 then return math.floor(d/3600) .. "h ago" end
    return math.floor(d/86400) .. "d ago"
end
local function ClassColorHex(classFile)
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if not c then return "ffffffff" end
    return string.format("ff%02x%02x%02x", c.r*255, c.g*255, c.b*255)
end

-- Backfill helpers
local function EntryIsWin(e)
    if not e or type(e) ~= "table" then return false end
    if e.isWin == true or e.win == true or e.success == true or e.won == true then
        return true
    end
    if e.resultNum ~= nil then
        local n = tonumber(e.resultNum)
        if n then return n > 0 end
    end
    local function s(v) if v == nil then return nil end return tostring(v):lower() end
    if type(e.reward) == "table" then
        local rv = s(e.reward.name or e.reward.text or e.reward.type)
        if rv and (rv:find("no loot") or rv:find("gold") or rv:find("coin") or rv:find("currency")) then
            return false
        end
        if e.reward.itemLink or e.reward.itemID or e.reward.link then
            return true
        end
        if rv and rv:find("|hitem:") or (rv and rv:find("item:")) or (rv and rv:find("|h%[")) then
            return true
        end
        if rv and (rv:find("win") or rv:find("won")) then
            return true
        end
    elseif type(e.reward) == "string" then
        local v = s(e.reward)
        if v and (v:find("no loot") or v:find("gold") or v:find("coin") or v:find("currency")) then
            return false
        end
        if v and (v:find("|hitem:") or v:find("item:") or v:find("|h%[")) then
            return true
        end
        if v and (v:find("win") or v:find("won")) then
            return true
        end
    end
    do
        local r = s(e.result) or s(e.outcome) or s(e.status) or s(e.state)
        if r then
            if r:find("fail") or r:find("lose") or r:find("lost") or r == "false" or r == "0" or r:find("no loot") then
                return false
            end
            if r:find("|hitem:") or r:find("item:") or r:find("|h%[") then
                return true
            end
            if r:find("win") or r:find("won") or r == "true" or r == "1" then
                return true
            end
        end
    end
    if e.itemLink or e.itemID or e.item or e.link or e.loot or e.lootLink then
        return true
    end
    if e.currencyID or e.currencyName or e.gold or e.money or e.coins or e.bonusCurrency then
        return false
    end
    return false
end

local function EntryCharKey(e)
    local name, realm = e.name or e.character or e.charName, e.realm or e.charRealm
    if not name and e.char then
        local n, r = string.match(e.char, "([^%-]+)%-(.+)")
        if n then name, realm = n, r end
    end
    if not name then name = UnitName("player") end
    if not realm then realm = GetRealmName() end
    return (name.."-"..realm), name, realm
end

local function EntryTimestamp(e) return e.time or e.timestamp or e.when or e.ts or 0 end

-- SAFE MIGRATION: Only add new fields, never delete old data!
local function MigrateTierStreaks()
    BonusRollHistoryDB_FailBoard.settings = BonusRollHistoryDB_FailBoard.settings or {}
    if BonusRollHistoryDB_FailBoard.settings._migrationStamp == MIGRATION_STAMP then
        return -- Already migrated
    end
    
    print("|cff33ff99[BRH Leaderboard]|r Migrating to tier-based streaks (safe, no data loss)...")
    
    if not BonusRollHistoryDB or type(BonusRollHistoryDB) ~= "table" or not BonusRollHistoryDB.global or type(BonusRollHistoryDB.global) ~= "table" then
        BonusRollHistoryDB_FailBoard.settings._migrationStamp = MIGRATION_STAMP
        return
    end
    
    -- Group entries by character
    local perCharEntries = {}
    for _, e in ipairs(BonusRollHistoryDB.global) do  -- ✅ FIXED: ipairs() statt pairs()
        if type(e) == "table" then
            local key, name, realm = EntryCharKey(e)
            local t = perCharEntries[key]
            if not t then t = { name=name, realm=realm, class=e.class or nil, entries={} }; perCharEntries[key] = t end
            table.insert(t.entries, e)
            if not t.class and e.class then t.class = e.class end
        end
    end
    
    -- Process each character
    for key, obj in pairs(perCharEntries) do
        -- Sort entries: NEWEST first (so we can find CURRENT streaks)
        table.sort(obj.entries, function(a,b) return EntryTimestamp(a) > EntryTimestamp(b) end)
        
        local tierStreaks = {}     -- tierStreaks[tier] = current streak (counting back from newest)
        local tierBest = {}        -- tierBest[tier] = highest ever seen
        local tierEnded = {}       -- tierEnded[tier] = true when we hit a win (stop counting for this tier)
        local totalFails, totalWins = 0, 0
        
        -- Walk through history BACKWARD (newest to oldest) to find CURRENT streaks
        for _, e in ipairs(obj.entries) do
            local tier = addonTable.GetInstanceTier and addonTable.GetInstanceTier(e.instance or "") or "Unknown"
            local win = EntryIsWin(e)
            
            if tier ~= "Unknown" then
                -- Initialize counters for this tier if not yet seen
                tierStreaks[tier] = tierStreaks[tier] or 0
                tierBest[tier] = tierBest[tier] or 0
                
                -- Only count if we haven't hit a win yet for this tier
                if not tierEnded[tier] then
                    if win then
                        -- Win ends the current streak for THIS tier
                        tierEnded[tier] = true
                        totalWins = totalWins + 1
                    else
                        -- Fail increments the current streak for THIS tier
                        tierStreaks[tier] = tierStreaks[tier] + 1
                        -- Cap at 8!
                        if tierStreaks[tier] > 8 then
                            tierStreaks[tier] = 8
                        end
                        totalFails = totalFails + 1
                    end
                else
                    -- After the first win, just count totals but don't track streak
                    if win then totalWins = totalWins + 1 else totalFails = totalFails + 1 end
                end
            else
                -- Unknown tier, just count totals
                if win then totalWins = totalWins + 1 else totalFails = totalFails + 1 end
            end
        end
        
        -- Now walk FORWARD through history to calculate "best ever" streaks
        -- Reset and count properly
        local tempStreaks = {}
        local sortedEntries = {}
        for i = #obj.entries, 1, -1 do
            table.insert(sortedEntries, obj.entries[i])
        end
        
        for _, e in ipairs(sortedEntries) do
            local tier = addonTable.GetInstanceTier and addonTable.GetInstanceTier(e.instance or "") or "Unknown"
            local win = EntryIsWin(e)
            
            if tier ~= "Unknown" then
                tempStreaks[tier] = tempStreaks[tier] or 0
                tierBest[tier] = tierBest[tier] or 0
                
                if win then
                    -- Win resets the temp streak, but save it if it was the best
                    if tempStreaks[tier] > tierBest[tier] then
                        tierBest[tier] = tempStreaks[tier]
                        -- Cap at 8
                        if tierBest[tier] > 8 then
                            tierBest[tier] = 8
                        end
                    end
                    tempStreaks[tier] = 0
                else
                    -- Fail increments temp streak
                    tempStreaks[tier] = tempStreaks[tier] + 1
                    if tempStreaks[tier] > tierBest[tier] then
                        tierBest[tier] = tempStreaks[tier]
                        -- Cap at 8
                        if tierBest[tier] > 8 then
                            tierBest[tier] = 8
                        end
                    end
                end
            end
        end
        
        -- Final check: current temp streaks might be the best (if no win at the end)
        for tier, streak in pairs(tempStreaks) do
            if streak > (tierBest[tier] or 0) then
                tierBest[tier] = streak
                -- Cap at 8
                if tierBest[tier] > 8 then
                    tierBest[tier] = 8
                end
            end
        end
        
        BonusRollHistoryDB_FailBoard.chars = BonusRollHistoryDB_FailBoard.chars or {}
        local c = BonusRollHistoryDB_FailBoard.chars[key] or {}
        
        -- SAFE: Add new fields, keep old ones!
        if obj.class then c.class = obj.class end
        
        -- New tier-based fields (CURRENT streaks from walking through history)
        c.streak_T14 = tierStreaks["T14"] or 0
        c.streak_T15 = tierStreaks["T15"] or 0
        c.streak_T16 = tierStreaks["T16"] or 0
        
        -- "worst" = highest streak ever seen across all tiers
        local worst = math.max(
            tierBest["T14"] or 0,
            tierBest["T15"] or 0,
            tierBest["T16"] or 0
        )
        -- Cap worst at 8 (ignore old c.best if it was higher than 8)
        if worst > 8 then worst = 8 end
        c.best = worst
        
        c.total = totalFails or 0
        c.wins = totalWins or 0
        
        -- Keep old "streak" field for safety (don't delete!)
        -- c.streak stays if it exists
        
        BonusRollHistoryDB_FailBoard.chars[key] = c
    end
    
    BonusRollHistoryDB_FailBoard.settings._migrationStamp = MIGRATION_STAMP
    print("|cff33ff99[BRH Leaderboard]|r Migration complete. All data preserved!")
end

function addonTable.BRHFL_BackfillFromHistory()
    MigrateTierStreaks()
    
    -- Ensure current character entry exists
    local meName, meRealm = UnitName("player"), GetRealmName()
    local meKey = meName.."-"..meRealm
    BonusRollHistoryDB_FailBoard.chars = BonusRollHistoryDB_FailBoard.chars or {}
    BonusRollHistoryDB_FailBoard.chars[meKey] = BonusRollHistoryDB_FailBoard.chars[meKey] or {
        streak_T14=0, streak_T15=0, streak_T16=0, best=0, total=0, wins=0
    }
end

-- Run migration on login
local mig = CreateFrame("Frame")
mig:RegisterEvent("PLAYER_LOGIN")
mig:SetScript("OnEvent", function()
    MigrateTierStreaks()
end)

-- Frame & position
local frame = CreateFrame("Frame", "BRHFailBoardFrame", UIParent, "BasicFrameTemplateWithInset")
frame:SetSize(600, 440)
frame:SetPoint("CENTER")
frame:SetFrameStrata("HIGH")
frame:SetToplevel(true)
frame:SetScript("OnMouseDown", function(self) if self.Raise then self:Raise() end end)
frame:Hide()

local function SavePos()
    local point, relativeTo, relativePoint, xOfs, yOfs = frame:GetPoint(1)
    if not point then return end
    BonusRollHistoryDB_FailBoard.settings = BonusRollHistoryDB_FailBoard.settings or {}
    BonusRollHistoryDB_FailBoard.settings.pos = { point = point, relPoint = relativePoint or point, x = xOfs or 0, y = yOfs or 0 }
    if frame.SetUserPlaced then frame:SetUserPlaced(true) end
end

local function RestorePos()
    local s = BonusRollHistoryDB_FailBoard and BonusRollHistoryDB_FailBoard.settings
    if s and s.pos and s.pos.point and s.pos.relPoint and s.pos.x and s.pos.y then
        frame:ClearAllPoints()
        frame:SetPoint(s.pos.relPoint, UIParent, s.pos.relPoint, s.pos.x, s.pos.y)
        if frame.SetUserPlaced then frame:SetUserPlaced(true) end
        return true
    end
    return false
end

frame:SetMovable(true)
frame:SetClampedToScreen(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", function() frame:StartMoving() end)
frame:SetScript("OnDragStop", function() frame:StopMovingOrSizing(); SavePos() end)
frame:SetScript("OnHide", SavePos)

local posLoader = CreateFrame("Frame")
posLoader:RegisterEvent("ADDON_LOADED")
posLoader:SetScript("OnEvent", function(_, evt, name) if name == addonName then RestorePos() end end)

-- Title/subtitle
if frame.TitleText then frame.TitleText:SetText("Bonus Roll History — Failure Leaderboard") end
local subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
subtitle:SetPoint("TOP", frame.TitleText or frame, "BOTTOM", 0, -2)
subtitle:SetText("Fail streaks & totals per tier")

local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", 2, 2)
close:SetSize(24, 24)

-- Controls
local searchLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
searchLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -44)
searchLabel:SetText("Search:")

local searchBox = CreateFrame("EditBox", "BRHFailBoardSearch", frame, "InputBoxTemplate")
searchBox:SetSize(160, 18)
searchBox:SetPoint("TOPLEFT", frame, "TOPLEFT", 70, -42)
searchBox:SetAutoFocus(false)

local btnSync = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
btnSync:SetSize(120, 20)
btnSync:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -32, -42)
btnSync:SetText("Sync Hub")

-- UI state
local function LoadUI()
    local st = BonusRollHistoryDB_FailBoard.settings or {}
    searchBox:SetText(st.searchText or "")
    _G.BRHFL_SortKey = st.sortKey or "worst"
    _G.BRHFL_SortAsc = st.sortAsc or false
end

local function SaveUI()
    BonusRollHistoryDB_FailBoard.settings = BonusRollHistoryDB_FailBoard.settings or {}
    local st = BonusRollHistoryDB_FailBoard.settings
    st.searchText= searchBox:GetText() or ""
    st.sortKey   = _G.BRHFL_SortKey or "worst"
    st.sortAsc   = _G.BRHFL_SortAsc and true or false
end

-- Table columns (NEW: separate T14/T15/T16, "worst" instead of "best")
_G.BRHFL_SortKey, _G.BRHFL_SortAsc = "worst", false
local headers = {
    { key="name",       text="Player",      width=140, anchor="LEFT",  sortable=true  },
    { key="streak_T14", text="T14",         width=50,  anchor="RIGHT", sortable=true  },
    { key="streak_T15", text="T15",         width=50,  anchor="RIGHT", sortable=true  },
    { key="streak_T16", text="T16",         width=50,  anchor="RIGHT", sortable=true  },
    { key="worst",      text="Worst",       width=60,  anchor="RIGHT", sortable=true  },
    { key="fails",      text="Fails",       width=60,  anchor="RIGHT", sortable=true  },
    { key="wins",       text="Wins",        width=60,  anchor="RIGHT", sortable=true  },
    { key="rolls",      text="Rolls",       width=60,  anchor="RIGHT", sortable=true  },
}

local headerY = -96
local left = 12
local headerBtn = {}

local function HeaderLabel(h)
    local label = h.text
    if h.key == _G.BRHFL_SortKey then label = label .. (_G.BRHFL_SortAsc and " ^" or " v") end
    return label
end

local function StyleRedButton(b)
    if b.GetNormalTexture then
        local nt = b:GetNormalTexture(); if nt then nt:SetVertexColor(0.85,0.15,0.15) end
        local pt = b:GetPushedTexture(); if pt then pt:SetVertexColor(0.75,0.10,0.10) end
        local ht = b:GetHighlightTexture(); if ht then ht:SetVertexColor(1.0,0.25,0.25,0.25) end
        local dt = b:GetDisabledTexture(); if dt then dt:SetVertexColor(0.4,0.1,0.1) end
    end
    b:SetNormalFontObject(GameFontHighlightSmall)
    b:SetHighlightFontObject(GameFontNormalSmall)
end

for i,h in ipairs(headers) do
    local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT", left, headerY - 2)
    b:SetSize(h.width, 18)
    b:SetText(HeaderLabel(h))
    StyleRedButton(b)
    b:SetScript("OnClick", function()
        if not h.sortable then return end
        if _G.BRHFL_SortKey == h.key then
            _G.BRHFL_SortAsc = not _G.BRHFL_SortAsc
        else
            _G.BRHFL_SortKey = h.key
            _G.BRHFL_SortAsc = true
            if h.key ~= "name" then _G.BRHFL_SortAsc = false end
        end
        SaveUI()
        ApplyFilters(); SortView(); UpdateRows()
        for j,hh in ipairs(headers) do headerBtn[j]:SetText(HeaderLabel(hh)) end
    end)
    headerBtn[i] = b
    left = left + h.width
end

local ROWS, ROW_H = 12, 24
local scroll = CreateFrame("ScrollFrame", "BRHFailBoardScroll", frame, "FauxScrollFrameTemplate")
scroll:SetScript("OnVerticalScroll", function(self, offset)
    FauxScrollFrame_OnVerticalScroll(self, offset, ROW_H, UpdateRows)
end)
scroll:EnableMouseWheel(true)
scroll:SetScript("OnMouseWheel", function(self, delta)
    local offset = FauxScrollFrame_GetOffset(self) - delta
    if offset < 0 then offset = 0 end
    FauxScrollFrame_SetOffset(self, offset)
    UpdateRows()
end)
scroll:SetScript("OnShow", function() UpdateRows() end)
scroll:ClearAllPoints()
scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, headerY - 32)
scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -28, 40)

local rowFrames = {}
local function CreateRow(index)
    local row = CreateFrame("Button", nil, frame)
    row:SetSize(1, ROW_H)
    if index == 1 then
        row:SetPoint("TOPLEFT", 10, headerY - 32)
    else
        row:SetPoint("TOPLEFT", rowFrames[index-1], "BOTTOMLEFT", 0, 0)
    end
    row:SetPoint("RIGHT", -12, 0)

    if index % 2 == 0 then
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bg:SetColorTexture(1,1,1,0.03)
    end

    row.hl = row:CreateTexture(nil, "HIGHLIGHT")
    row.hl:SetAllPoints()
    row.hl:SetColorTexture(1,1,1,0.08)

    local cols, x = {}, 6
    for i,h in ipairs(headers) do
        local fs = row:CreateFontString(nil, "OVERLAY", (h.key=="name") and "GameFontHighlightSmall" or "GameFontNormalSmall")
        fs:SetPoint("LEFT", x, 0)
        fs:SetWidth(h.width - 8)
        fs:SetJustifyH(h.key == "name" and "LEFT" or "RIGHT")
        cols[h.key] = fs
        x = x + h.width
    end
    row.cols = cols
    rowFrames[index] = row
end

for i=1,ROWS do CreateRow(i) end

-- Data build / filter / sort
local allData, viewData = {}, {}

function BuildAllData()
    wipe(allData)
    BonusRollHistoryDB_FailBoard.chars = BonusRollHistoryDB_FailBoard.chars or {}
    BonusRollHistoryDB_FailBoard.guild = BonusRollHistoryDB_FailBoard.guild or {}

    local seen = {}
    local function PushRecord(key, v, isGuild)
        if seen[key] then return end; seen[key] = true
        local n, r = string.match(key, "([^%-]+)%-(.+)")
        local fails = tonumber(v.total or v.totalFails or 0) or 0
        local wins  = tonumber(v.wins or 0) or 0
        local rolls = fails + wins
        
        table.insert(allData, {
            name = n or key,
            realm = r,
            class = v.class,
            streak_T14 = (v.streak_T14 ~= nil) and (tonumber(v.streak_T14) or 0) or -1,
            streak_T15 = (v.streak_T15 ~= nil) and (tonumber(v.streak_T15) or 0) or -1,
            streak_T16 = (v.streak_T16 ~= nil) and (tonumber(v.streak_T16) or 0) or -1,
            worst = tonumber(v.best or 0) or 0,  -- "best" field = worst streak
            fails = fails,
            wins = wins,
            rolls = rolls,
            isLocal = not isGuild,
            isGuild = isGuild and true or false,
        })
    end

    for key, v in pairs(BonusRollHistoryDB_FailBoard.chars) do
        local lvl = tonumber(v.level or v.lvl or 0) or 0
        local fails = tonumber(v.total or v.totalFails or 0) or 0
        local wins  = tonumber(v.wins or 0) or 0
        if lvl >= 90 and (fails + wins) > 0 then
            PushRecord(key, v, false)
        end
    end

    for key, v in pairs(BonusRollHistoryDB_FailBoard.guild) do
        local lvl = tonumber(v.level or v.lvl or 0) or 0
        local fails = tonumber(v.total or v.totalFails or 0) or 0
        local wins  = tonumber(v.wins or 0) or 0
        if lvl >= 90 and (fails + wins) > 0 then
            PushRecord(key, v, true)
        end
    end
end

function ApplyFilters()
    wipe(viewData)
    local q = string.lower(strtrim(searchBox:GetText() or ""))
    for _,r in ipairs(allData) do
        local display = r.name .. (r.realm and ("-"..r.realm) or "")
        if q == "" or string.find(string.lower(display), q, 1, true) then
            table.insert(viewData, r)
        end
    end
end

function SortView()
    -- Guard against invalid data
    do
        local cleaned = {}
        for i = 1, #viewData do
            local v = viewData[i]
            if type(v) == "table" and next(v) ~= nil then
                cleaned[#cleaned+1] = v
            end
        end
        viewData = cleaned
        if #viewData < 2 then return end
    end

    BonusRollHistoryDB_FailBoard.settings = BonusRollHistoryDB_FailBoard.settings or {}
    local st = BonusRollHistoryDB_FailBoard.settings
    st.sortKey = _G.BRHFL_SortKey; st.sortAsc = _G.BRHFL_SortAsc and true or false

    local function BRHFL_Cmp(a, b)
        local ta, tb = type(a), type(b)
        if ta ~= "table" and tb ~= "table" then return false end
        if ta ~= "table" then return false end
        if tb ~= "table" then return true end

        local key = _G.BRHFL_SortKey
        local asc = not not _G.BRHFL_SortAsc
        local function N(v) local n = tonumber(v or 0); return n and n or 0 end
        local function S(v) return (v == nil) and "" or tostring(v) end

        if key == "name" then
            local an = S(a.name).."-"..S(a.realm)
            local bn = S(b.name).."-"..S(b.realm)
            if an ~= bn then return asc and (an < bn) or (an > bn) end
        elseif key == "streak_T14" or key == "streak_T15" or key == "streak_T16" or key == "worst" or key == "fails" or key == "wins" or key == "rolls" then
            local av, bv = N(a[key]), N(b[key])
            if av ~= bv then return asc and (av < bv) or (av > bv) end
        end

        -- Tiebreaker by Name-Realm
        local an = S(a.name).."-"..S(a.realm)
        local bn = S(b.name).."-"..S(b.realm)
        return an < bn
    end

    local ok = pcall(function() table.sort(viewData, BRHFL_Cmp) end)
    if not ok then return end
end

-- Footer
local statusFS = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
statusFS:SetPoint("BOTTOMLEFT", 12, 10)
statusFS:SetText("")

local syncInfo = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
syncInfo:SetPoint("LEFT", statusFS, "RIGHT", 12, 0)
syncInfo:SetText("Guild sync: idle")

local versionFS = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
versionFS:SetPoint("BOTTOM", 0, 10)
local function UpdateVersionLabel()
    local ver = tostring((GetAddOnMetadata and addonName and GetAddOnMetadata(addonName, "Version")) or "0")
    if ver == "0" and addonTable and addonTable.Version then ver = tostring(addonTable.Version) end
    versionFS:SetText("v" .. ver)
end
UpdateVersionLabel()

function addonTable.BRHFL_UpdateProgress()
    local st = addonTable and addonTable.BRHFL_SyncState
    local msg = "Guild sync: idle"
    if st then
        local rec = st.received or 0
        local exp = st.expected_total or 0
        local members = 0
        for _ in pairs(st.members or {}) do members = members + 1 end
        if exp > 0 then
            msg = string.format("Guild sync: %d/%d chars from %d members", rec, exp, members)
        elseif rec > 0 then
            msg = string.format("Guild sync: %d chars", rec)
        end
    end
    if syncInfo and syncInfo.SetText then syncInfo:SetText(msg) end
end

local lastSyncFS = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
lastSyncFS:SetPoint("BOTTOMRIGHT", -12, 10)
lastSyncFS:SetText("Last sync: never")

local function UpdateLastSyncLabel()
    local ts = (BonusRollHistoryDB_FailBoard.settings or {}).lastSync or 0
    lastSyncFS:SetText("Last sync: " .. AgoShort(ts))
end

function UpdateRows()
    local offset = FauxScrollFrame_GetOffset(scroll)
    local total = #viewData
    FauxScrollFrame_Update(scroll, total, ROWS, ROW_H)
    for i=1,ROWS do
        local idx = i + offset
        local row = rowFrames[i]
        if idx <= total then
            local r = viewData[idx]
            row:Show()
            local displayName = addonTable.FormatCharDisplay((r.name or "") .. (r.realm and ("-"..r.realm) or ""))
            row.cols.name:SetText("|c"..ClassColorHex(r.class)..displayName.."|r")
            
            -- Format T14/T15/T16 as "X/8" or "?" if no data available
            local function FormatStreak(val)
                if val == -1 then return "?" end
                return string.format("%d/8", val or 0)
            end
            
            row.cols.streak_T14:SetText(FormatStreak(r.streak_T14))
            row.cols.streak_T15:SetText(FormatStreak(r.streak_T15))
            row.cols.streak_T16:SetText(FormatStreak(r.streak_T16))
            
            row.cols.worst:SetText(r.worst or 0)
            row.cols.fails:SetText(r.fails or 0)
            row.cols.wins:SetText(r.wins or 0)
            row.cols.rolls:SetText(r.rolls or 0)
        else
            row:Hide()
        end
    end
    statusFS:SetText(#viewData .. " rows")
    UpdateLastSyncLabel()
end

-- Live search
local function TriggerSearch()
    SaveUI()
    ApplyFilters(); SortView(); UpdateRows()
end
searchBox:SetScript("OnTextChanged", function(self, user)
    if user then TriggerSearch() end
end)

-- Sync button
btnSync:SetScript("OnClick", function()
    if BRHSyncHub_Toggle then BRHSyncHub_Toggle() else print("|cff33ff99BRH|r: Sync Hub not loaded") end
end)

function addonTable.BRHFL_MarkSynced()
    BonusRollHistoryDB_FailBoard.settings = BonusRollHistoryDB_FailBoard.settings or {}
    BonusRollHistoryDB_FailBoard.settings.lastSync = now()
    if BRHFailBoardFrame and BRHFailBoardFrame:IsShown() then
        BuildAllData(); ApplyFilters(); SortView(); UpdateRows()
    end
end

-- Toggle & slash
local function ToggleUI()
    if frame:IsShown() then
        SavePos()
        frame:Hide()
    else
        RestorePos()
        LoadUI()
        
        -- Run migration if needed
        local needs = BonusRollHistoryDB_FailBoard.settings and 
                     BonusRollHistoryDB_FailBoard.settings._migrationStamp ~= MIGRATION_STAMP
        if needs or (not BonusRollHistoryDB_FailBoard.chars or next(BonusRollHistoryDB_FailBoard.chars) == nil) then
            addonTable.BRHFL_BackfillFromHistory()
        end
        
        for j,h in ipairs(headers) do headerBtn[j]:SetText(HeaderLabel(h)) end
        BuildAllData(); ApplyFilters(); SortView(); UpdateRows()
        frame:Show()
    end
end
addonTable.ToggleFailLeaderboard = ToggleUI

SLASH_BRHLB1 = "/brhlb"
SlashCmdList.BRHLB = function(msg)
    msg = (msg or ""):lower()
    if msg == "sync" or msg == "guild" then
        print("|cff33ff99BRH|r: Use /brhsync or the Sync Hub button in the Leaderboard window")
    elseif msg == "force" or msg == "remigrate" then
        -- Force re-run migration
        print("|cff33ff99[BRH Leaderboard]|r Forcing migration re-run...")
        BonusRollHistoryDB_FailBoard.settings._migrationStamp = nil
        addonTable.BRHFL_BackfillFromHistory()
        
        -- Auto-open leaderboard to show results
        if not frame:IsShown() then
            ToggleUI()
        else
            BuildAllData(); ApplyFilters(); SortView(); UpdateRows()
        end
        
        -- Show current character's data
        local myKey = UnitName("player").."-"..GetRealmName()
        local saved = BonusRollHistoryDB_FailBoard.chars[myKey]
        if saved then
            print("|cff33ff99[BRH Leaderboard]|r Your current streaks:")
            print(string.format("  T14: |cffff8800%d/8|r, T15: |cffff8800%d/8|r, T16: |cffff8800%d/8|r", 
                saved.streak_T14 or 0, saved.streak_T15 or 0, saved.streak_T16 or 0))
        end
    elseif msg == "debug" then
        -- Enhanced debug with tier detection
        print("|cff33ff99BRH Debug|r Checking migration...")
        local myKey = UnitName("player").."-"..GetRealmName()
        
        -- Check global history
        local perCharEntries = {}
        local totalEntries = 0
        if BonusRollHistoryDB and BonusRollHistoryDB.global then
            for idx, e in ipairs(BonusRollHistoryDB.global) do
                if type(e) == "table" then
                    totalEntries = totalEntries + 1
                    local key, name, realm = EntryCharKey(e)
                    if key == myKey then
                        perCharEntries[#perCharEntries+1] = {
                            idx = idx,
                            inst = e.instance or "?",
                            tier = addonTable.GetInstanceTier and addonTable.GetInstanceTier(e.instance or "") or "?",
                            win = EntryIsWin(e),
                            time = e.time or 0
                        }
                    end
                end
            end
        end
        
        print(string.format("Total history entries: %d", totalEntries))
        print(string.format("Your entries: %d", #perCharEntries))
        
        -- Show newest 10 entries
        print("|cff33ff99Your newest 10 rolls:|r")
        for i = 1, math.min(10, #perCharEntries) do
            local e = perCharEntries[i]
            print(string.format("  [%d] %s (%s) - %s - %s ago", 
                e.idx, e.inst, e.tier, e.win and "|cff00ff00WIN|r" or "|cffff0000FAIL|r",
                AgoShort(e.time)))
        end
        
        -- Check saved data
        local saved = BonusRollHistoryDB_FailBoard.chars[myKey]
        if saved then
            print("|cff33ff99Saved leaderboard data:|r")
            print(string.format("  T14: %d/8, T15: %d/8, T16: %d/8", 
                saved.streak_T14 or 0, saved.streak_T15 or 0, saved.streak_T16 or 0))
            print(string.format("  Worst: %d, Fails: %d, Wins: %d", 
                saved.best or 0, saved.total or 0, saved.wins or 0))
            print(string.format("  Old streak: %d (legacy)", saved.streak or 0))
        else
            print("|cffff0000No saved data found!|r")
        end
        
        -- Check migration status
        local migrated = BonusRollHistoryDB_FailBoard.settings and 
                        BonusRollHistoryDB_FailBoard.settings._migrationStamp == MIGRATION_STAMP
        print(string.format("Migration status: %s", migrated and "|cff00ff00DONE|r" or "|cffff0000NOT RUN|r"))
        
    elseif msg == "rebuild" then
        addonTable.BRHFL_BackfillFromHistory()
        BuildAllData(); ApplyFilters(); SortView(); UpdateRows()
        print("|cff33ff99BRH|r: Rebuilt tier-based streaks from history.")
    elseif msg:match("^purge") then
        local lvl = tonumber(msg:match("^purge%s+(%d+)$"))
        local removed, removedZero, removedNoLevel = BRHFL_Purge(lvl)
        BuildAllData(); ApplyFilters(); SortView(); UpdateRows()
        if lvl then
            print(string.format("|cff33ff99BRH|r: Purged %d entries below level %d (incl. %d zero-roll, %d no-level).", removed or 0, lvl, removedZero or 0, removedNoLevel or 0))
        else
            print(string.format("|cff33ff99BRH|r: Purged %d entries below level 90 (incl. %d zero-roll, %d no-level).", removed or 0, removedZero or 0, removedNoLevel or 0))
        end
    else
        ToggleUI()
    end
end

if scroll.ScrollBar then
    scroll.ScrollBar:ClearAllPoints()
    scroll.ScrollBar:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 0, -16)
    scroll.ScrollBar:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 0, 16)
end

frame:HookScript("OnMouseDown", function(self) if self.Raise then self:Raise() end end)