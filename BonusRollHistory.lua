-- BonusRollHistory.lua (full core with world-boss fallback)
local addonName, addonTable = ...

-- ============================================================================
-- SavedVariables (safe init)
-- ============================================================================
BonusRollHistoryDB = BonusRollHistoryDB or {}
BonusRollHistoryDB_Settings = BonusRollHistoryDB_Settings or {}

local function BRH_EnsureGlobal()
    BonusRollHistoryDB.global = BonusRollHistoryDB.global or {}
end

-- Per-character settings (used by minimap toggle & window position)
local function GetSettings()
    BonusRollHistoryDB_Settings = BonusRollHistoryDB_Settings or {}
    local key = (UnitName("player") or "Player") .. "-" .. (GetRealmName() or "Realm")
    BonusRollHistoryDB_Settings[key] = BonusRollHistoryDB_Settings[key] or {}
    return BonusRollHistoryDB_Settings[key]
end
addonTable.GetSettings = GetSettings

-- Returns display name according to settings (hide realm)
function addonTable.FormatCharDisplay(char)
    if not char or char == "" then return "" end
    local s = GetSettings() or {}
    if s.hideRealmNames then
        local nameOnly = string.match(char, "([^%%-]+)")
        if nameOnly then return nameOnly end
    end
    return char
end

-- ============================================================================
-- Context: encounter + instance + CLEU fallback
-- ============================================================================
local BRH_State = {
    lastEncounter     = nil,     -- from ENCOUNTER_START
    lastInstance      = nil,     -- from GetInstanceInfo()
    lastKillName      = nil,     -- from CLEU fallback
    lastKillInstance  = nil,     -- zone name at kill time
    lastKillStamp     = 0,       -- GetTime()
}

local function BRH_GetInstanceName()
    local name = GetInstanceInfo()
    return name or "Unknown Instance"
end

local function BRH_GetBossContext()
    -- Prefer the structured boss name from ENCOUNTER_START.
    if BRH_State.lastEncounter and BRH_State.lastEncounter ~= "" then
        return BRH_State.lastEncounter, (BRH_State.lastInstance or BRH_GetInstanceName())
    end
    -- Fallback: recent hostile NPC death (world boss etc.) within 10 minutes
    local now = GetTime and GetTime() or 0
    if BRH_State.lastKillName and (now - (BRH_State.lastKillStamp or 0) <= 600) then
        return BRH_State.lastKillName, (BRH_State.lastKillInstance or BRH_GetInstanceName())
    end
    -- Final fallback
    return "Unknown Boss", BRH_GetInstanceName()
end
addonTable.GetBossContext = BRH_GetBossContext

local function BRH_AddHistoryEntry(isWin, resultTextOrLink)
    BRH_EnsureGlobal()
    local char = (UnitName("player") or "Player") .. "-" .. (GetRealmName() or "Realm")
    local boss, inst = BRH_GetBossContext()
    local entry = {
        time     = time(),
        char     = char,
        instance = inst,
        boss     = boss,
        result   = resultTextOrLink or (isWin and "Item" or "Gold"),
        isWin    = isWin and true or false,
    }
    table.insert(BonusRollHistoryDB.global, 1, entry)
    if addonTable.UpdateUI then addonTable.UpdateUI() end
end

-- ============================================================================
-- Events: encounters, zone changes, bonus results, CLEU fallback
-- ============================================================================
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:RegisterEvent("ENCOUNTER_START")
ev:RegisterEvent("ENCOUNTER_END")
ev:RegisterEvent("BONUS_ROLL_RESULT")
ev:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")

local function safe_band(a,b)
  if bit and bit.band then return bit.band(a or 0, b or 0) end
  if bit32 and bit32.band then return bit32.band(a or 0, b or 0) end
  return 0
end
local bit_band = safe_band

-- Safe flag constants (Classic/MoP compatibility)
local FLAG_PLAYER  = _G.COMBATLOG_OBJECT_TYPE_PLAYER or 0x00000400
local FLAG_HOSTILE = _G.COMBATLOG_OBJECT_REACTION_HOSTILE or 0x00000040
local FLAG_BOSS    = _G.COMBATLOG_OBJECT_BOSS or 0x00004000

ev:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        BRH_State.lastInstance = BRH_GetInstanceName()

    elseif event == "ENCOUNTER_START" then
        local encounterID, encounterName = ...
        if type(encounterName) == "string" and encounterName ~= "" then
            BRH_State.lastEncounter = encounterName
        end
        BRH_State.lastInstance = BRH_GetInstanceName()
        -- Expose for cross-file access (BiS overlay)
        addonTable._lastEncounterName = BRH_State.lastEncounter
        addonTable._lastEncounterID = encounterID

    elseif event == "ENCOUNTER_END" then
        -- Keep lastEncounter: many rolls happen right after kill.
        BRH_State.lastInstance = BRH_GetInstanceName()

    elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
    -- Fallback capture: only record actual boss deaths (avoid trash/adds)
    local ts, sub, _, srcGUID, srcName, srcFlags, _, dstGUID, dstName, dstFlags = CombatLogGetCurrentEventInfo()
    if sub == "UNIT_DIED" or sub == "PARTY_KILL" or sub == "PARTYKILL" then
        local isPlayer  = bit_band(dstFlags or 0, FLAG_PLAYER) ~= 0
        local isHostile = bit_band(dstFlags or 0, FLAG_HOSTILE) ~= 0
        local isBoss    = bit_band(dstFlags or 0, FLAG_BOSS) ~= 0

        -- Known MoP world bosses (Classic) as a safety net
        local WORLD_BOSS_HINTS = {
            ["Galleon"] = true,
            ["Sha of Anger"] = true,
            ["Nalak"] = true,
            ["Oondasta"] = true,
            ["Ordos"] = true,
        }

        if not isPlayer and isHostile and dstName and dstName ~= "" then
            if isBoss or WORLD_BOSS_HINTS[dstName] then
                BRH_State.lastKillName = dstName
                BRH_State.lastKillInstance = BRH_GetInstanceName()
                BRH_State.lastKillStamp = GetTime and GetTime() or 0
            end
        end
    end


    elseif event == "BONUS_ROLL_RESULT" then
        -- Robust parsing across client shapes:
        -- Often: rewardType, payload, quantity, ...
        local rewardType, payload, quantity = ...
        local isWin, text = false, nil

        if type(payload) == "string" and payload:find("|Hitem:") then
            isWin = true
            text = payload
        elseif rewardType == "money" then
            local copper = tonumber(payload) or tonumber(quantity) or 0
            local gold = math.floor(copper / 10000 + 0.5)
            text = (gold > 0) and string.format("Gold (%dg)", gold) or "Gold"
        else
            text = tostring(payload or rewardType or "Bonus Roll")
        end

        BRH_AddHistoryEntry(isWin, text)
    end
end)

-- ============================================================================
-- Test utilities
-- ============================================================================
local TEST_INSTANCES = {
    ["Siege of Orgrimmar"] = {"Immerseus","Sha of Pride","Galakras","General Nazgrim"},
    ["Throne of Thunder"]  = {"Jin'rokh the Breaker","Horridon","Council of Elders","Tortos"},
    ["Mogu'shan Vaults"]   = {"The Stone Guard","Feng the Accursed","Gara'jal the Spiritbinder","Elegon"},
}

function addonTable.AddTest(isWin)
    BRH_EnsureGlobal()
    local char = (UnitName("player") or "Player") .. "-" .. (GetRealmName() or "Realm")

    local instNames = {}
    for k in pairs(TEST_INSTANCES) do table.insert(instNames, k) end
    table.sort(instNames)
    local inst  = instNames[math.random(#instNames)]
    local bosses = TEST_INSTANCES[inst]
    local boss  = bosses[math.random(#bosses)]

    local result
    if isWin then
        result = "|cff0070dd|Hitem:77272:::::::::|h[Mystery Prize]|h|r" -- safe placeholder link
    else
        result = string.format("Gold (%dg)", math.random(10, 100))
    end

    table.insert(BonusRollHistoryDB.global, 1, {
        time = time(),
        char = char,
        instance = inst,
        boss = boss,
        result = result,
        isWin = isWin and true or false,
        test = true,
    })
    print("|cff00ff00[Bonus Roll History]|r Added test entry:", isWin and "WIN" or "GOLD", "-", boss)
    if addonTable.UpdateUI then addonTable.UpdateUI() end
end

function addonTable.ClearTest()
    BRH_EnsureGlobal()
    local old, newt, removed = BonusRollHistoryDB.global, {}, 0
    for _, e in ipairs(old) do
        if e and e.test then removed = removed + 1 else table.insert(newt, e) end
    end
    BonusRollHistoryDB.global = newt
    print(string.format("|cff00ff00[Bonus Roll History]|r Cleared %d test entr%s.", removed, removed==1 and "y" or "ies"))
    if addonTable.UpdateUI then addonTable.UpdateUI() end
end

-- ============================================================================
-- Data wipe helpers
-- ============================================================================
function addonTable.ClearCharacterData()
    BRH_EnsureGlobal()
    local charKey = (UnitName("player") or "Player") .. "-" .. (GetRealmName() or "Realm")
    local old, newt, removed = BonusRollHistoryDB.global, {}, 0
    for _, e in ipairs(old) do
        if e and e.char == charKey then removed = removed + 1 else table.insert(newt, e) end
    end
    BonusRollHistoryDB.global = newt
    print(string.format("|cff00ff00[Bonus Roll History]|r Cleared %d entries for %s.", removed, charKey))
    if addonTable.UpdateUI then addonTable.UpdateUI() end
end

function addonTable.ClearAllData()
    BRH_EnsureGlobal()
    local count = #BonusRollHistoryDB.global
    BonusRollHistoryDB.global = {}
    print(string.format("|cffff0000[Bonus Roll History]|r CLEARED ALL DATA (%d entries).", count))
    if addonTable.UpdateUI then addonTable.UpdateUI() end
end

-- ============================================================================
-- Slash commands (/brh)
-- ============================================================================
SLASH_BonusRollHistory1 = "/brh"

SlashCmdList["BonusRollHistory"] = function(msg)
    msg = string.lower(msg or "")

    if msg == "" then
        if addonTable.ToggleUI then addonTable.ToggleUI() end

    elseif msg == "help" or msg == "?" then
        print("|cff00ff00Bonus Roll History Commands:|r")
        print("/brh            - Toggle the Bonus Roll History window")
        print("/brh test       - Add a test WIN entry")
        print("/brh testgold   - Add a test GOLD entry")
        print("/brh cleartest  - Remove all test entries")
        print("/brh clear      - Clear data for this character (requires confirm)")
        print("/brh clearall   - Clear ALL data (requires confirm)")
        print("/brhfail on|off        - Enable or disable fail streak quotes")
        print("/brhfail channel X     - Set channel (SELF, PARTY, INSTANCE_CHAT, RAID, GUILD)")

    elseif msg == "test" then
        if addonTable.AddTest then addonTable.AddTest(true) end

    elseif msg == "testgold" then
        if addonTable.AddTest then addonTable.AddTest(false) end

    elseif msg == "cleartest" then
        if addonTable.ClearTest then addonTable.ClearTest() end

    elseif msg == "export" then
        if addonTable.ShowExport then addonTable.ShowExport() else
            print("|cffffd000[Bonus Roll History]|r Export window not available.")
        end

    elseif msg == "minimap" then
        local s = GetSettings()
        s.minimapHidden = not s.minimapHidden
        if addonTable.RefreshMinimapButton then addonTable.RefreshMinimapButton() end
        print("|cff00ff00[Bonus Roll History]|r Minimap button " .. (s.minimapHidden and "hidden" or "shown"))

    elseif msg == "resetpos" or msg == "reset position" or msg == "reset-pos" then
        local s = GetSettings()
        s.framePos = nil
        print("|cff00ff00[Bonus Roll History]|r Window position reset. Reopen /brh.")

    elseif msg == "clear" then
        local charKey = (UnitName("player") or "Player") .. "-" .. (GetRealmName() or "Realm")
        print(string.format("|cff00ff00[Bonus Roll History]|r Type |cffffff00/brh clear confirm|r to wipe data for %s.", charKey))

    elseif msg == "clear confirm" then
        addonTable.ClearCharacterData()

    elseif msg == "clearall" then
        print("|cffff0000[Bonus Roll History]|r Type |cffffff00/brh clearall confirm|r to WIPE ALL DATA.")

    elseif msg == "clearall confirm" then
        addonTable.ClearAllData()

    else
        print("|cff00ff00[Bonus Roll History]|r Unknown command. Type /brh help")
    end
end
