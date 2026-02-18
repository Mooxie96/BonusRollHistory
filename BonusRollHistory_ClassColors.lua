-- BonusRollHistory_ClassColors.lua
-- Store class map in its OWN SavedVariables table to avoid being wiped by /brh cleartest etc.
-- New DB name: BonusRollHistoryDB_Classes
-- Also migrates from the old accidental location (BonusRollHistoryDB.global.classes) if present.

local addonName, addonTable = ...

-- ---------------------------------------------------------------------------
-- SavedVariables (separate, durable across data clears)
-- ---------------------------------------------------------------------------
BonusRollHistoryDB_Classes = BonusRollHistoryDB_Classes or { map = {} }

local function ClassesDB()
    BonusRollHistoryDB_Classes.map = BonusRollHistoryDB_Classes.map or {}
    return BonusRollHistoryDB_Classes.map
end

-- One-time migration from the old location if it exists
local function MigrateOldClassesIfAny()
    if type(BonusRollHistoryDB) == "table"
       and type(BonusRollHistoryDB.global) == "table"
       and type(BonusRollHistoryDB.global.classes) == "table" then
        for k, v in pairs(BonusRollHistoryDB.global.classes) do
            if type(k) == "string" and type(v) == "string" then
                ClassesDB()[k] = v
            end
        end
        -- Do NOT nil the old table here; the core may rebuild global and lose it anyway.
        -- We simply copy so users don't lose existing colors.
    end
end

-- ---------------------------------------------------------------------------
-- Capture current player's class on login
-- ---------------------------------------------------------------------------
local function RememberPlayerClass()
    local name = UnitName("player")
    local realm = GetRealmName()
    if not name or not realm then return end
    local _, classFile = UnitClass("player")
    if not classFile then return end
    local full = name .. "-" .. realm
    local db = ClassesDB()
    db[full] = classFile
    db[name] = classFile -- plain name too
end

-- Helper: find class for a given name
local function LookupClass(charName)
    if not charName or charName == "" then return nil end
    local db = ClassesDB()
    -- exact
    if db[charName] then return db[charName] end
    -- if plain name, prefer current realm
    if not string.find(charName, "-", 1, true) then
        local myRealm = GetRealmName()
        if myRealm and db[charName.."-"..myRealm] then return db[charName.."-"..myRealm] end
    end
    -- fallback: any realm with same name (stable but may collide)
    for k, v in pairs(db) do
        if k:sub(1, #charName + 1) == (charName.."-") then
            return v
        end
    end
    return nil
end

-- Public helper: colorize with RAID_CLASS_COLORS
function addonTable.ClassColorize(charName)
    local classFile = LookupClass(charName)
    if not classFile then return charName end
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if not c then return charName end
    if c.colorStr then
        return "|c" .. c.colorStr .. charName .. "|r"
    else
        local r = math.floor((c.r or 1) * 255 + 0.5)
        local g = math.floor((c.g or 1) * 255 + 0.5)
        local b = math.floor((c.b or 1) * 255 + 0.5)
        return ("|cff%02x%02x%02x%s|r"):format(r, g, b, charName)
    end
end

-- ---------------------------------------------------------------------------
-- UI Recolor hook (post-process visible rows)
-- ---------------------------------------------------------------------------
local function RecolorVisibleRows()
    local content = _G["BonusRollHistoryContent"]
    if not content or not content.GetNumChildren then return end
    local num = content:GetNumChildren()
    for i = 1, num do
        local child = select(i, content:GetChildren())
        if child and child.GetRegions then
            local nreg = (child.GetNumRegions and child:GetNumRegions()) or 0
            for j = 1, nreg do
                local reg = select(j, child:GetRegions())
                if reg and reg.GetObjectType and reg:GetObjectType() == "FontString" then
                    local txt = reg:GetText()
                    if txt and txt ~= "" then
                        local colored = addonTable.ClassColorize(txt)
                        if colored ~= txt then reg:SetText(colored) end
                    end
                end
            end
        end
    end
end

local orig_UpdateUI = addonTable.UpdateUI
if orig_UpdateUI then
    addonTable.UpdateUI = function(...)
        local ok, err = pcall(orig_UpdateUI, ...)
        if not ok then
            if not BonusRollHistoryDB_Classes._warnedUpdate then
                print("|cffff5050[Bonus Roll History]|r UpdateUI error:", err)
                BonusRollHistoryDB_Classes._warnedUpdate = true
            end
        end
        RecolorVisibleRows()
    end
else
    C_Timer.After(0.1, function()
        if addonTable.UpdateUI and addonTable.UpdateUI ~= orig_UpdateUI then
            local inner = addonTable.UpdateUI
            addonTable.UpdateUI = function(...)
                local ok, err = pcall(inner, ...)
                if not ok then
                    if not BonusRollHistoryDB_Classes._warnedUpdate then
                        print("|cffff5050[Bonus Roll History]|r UpdateUI error:", err)
                        BonusRollHistoryDB_Classes._warnedUpdate = true
                    end
                end
                RecolorVisibleRows()
            end
        end
    end)
end

-- ---------------------------------------------------------------------------
-- Export post-process (skip CSV)
-- ---------------------------------------------------------------------------
local function ColorizeExportText(rawText)
    if not rawText or rawText == "" then return rawText end
    if string.sub(rawText, 1, 15) == "date,character," then
        return rawText
    end
    -- Replace any known name with colored version
    local out = rawText
    local db = ClassesDB()
    for name, _ in pairs(db) do
        local patt = name:gsub("(%W)", "%%%1")
        out = out:gsub(patt, addonTable.ClassColorize(name))
    end
    return out
end

local function PostProcessExportFrame()
    local ef = _G["BonusRollHistoryExportFrame"]
    if not ef then return end
    local edit = ef.edit
    if not edit or not edit.GetText then return end
    local txt = edit:GetText()
    local new = ColorizeExportText(txt)
    if new ~= txt then
        edit:SetText(new)
        edit:HighlightText()
    end
end

local orig_ShowExport = addonTable.ShowExport
if orig_ShowExport then
    addonTable.ShowExport = function(...)
        local ret = {orig_ShowExport(...)}
        C_Timer.After(0.05, PostProcessExportFrame)
        return unpack(ret)
    end
else
    C_Timer.After(0.1, function()
        if addonTable.ShowExport and addonTable.ShowExport ~= orig_ShowExport then
            local inner = addonTable.ShowExport
            addonTable.ShowExport = function(...)
                local ret = {inner(...)}
                C_Timer.After(0.05, PostProcessExportFrame)
                return unpack(ret)
            end
        end
    end)
end

-- ---------------------------------------------------------------------------
-- Login: migrate, then remember class
-- ---------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    MigrateOldClassesIfAny()
    RememberPlayerClass()
end)
