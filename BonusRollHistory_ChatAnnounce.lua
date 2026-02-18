-- BonusRollHistory_ChatAnnounce.lua





-- === One-time migration for v0.7.1d ===
local BRH_MIGRATION_STAMP = "071_first_run"

local function BRH_RunOneTimeMigration_071()
    -- Per-character settings store (this is what the Peepos panel reads)
    _G.BonusRollHistoryDB_Settings = _G.BonusRollHistoryDB_Settings or {}
    local key = (UnitName("player") or "Player") .. "-" .. (GetRealmName() or "Realm")
    _G.BonusRollHistoryDB_Settings[key] = _G.BonusRollHistoryDB_Settings[key] or {}
    local S = _G.BonusRollHistoryDB_Settings[key]

    -- Announce DB (channel + peepos toggle)
    _G.BonusRollHistoryDB_Announce = _G.BonusRollHistoryDB_Announce or {}
    local A = _G.BonusRollHistoryDB_Announce

    if A._migrationStamp ~= BRH_MIGRATION_STAMP then
        -- Defaults
        A.channel = "RAID"
        A.peeposEnabled = true

        -- Select ALL peepos into the SETTINGS store (per-character)
        local packs = _G.BRH_EmotePacks or {}
        S.peepoSelections = S.peepoSelections or {}
        for packName, list in pairs(packs) do
            if type(list) == "table" then
                for _, name in ipairs(list) do
                    S.peepoSelections[packName .. ":" .. name] = true
                end
                -- Pick the first seen pack as default pack if none saved
                if not S.peepoPack then S.peepoPack = packName end
            end
        end
        -- If no packs table, fallback to legacy BRH_Emotes single pack
        if (not next(packs)) and type(_G.BRH_Emotes) == "table" then
            S.peepoSelections = S.peepoSelections or {}
            local packName = S.peepoPack or "emotes"
            for _, name in ipairs(_G.BRH_Emotes) do
                S.peepoSelections[packName .. ":" .. name] = true
            end
            if not S.peepoPack then S.peepoPack = packName end
        end

        -- Try to refresh panel if exposed (safe)
        if type(BRH_Peepos_RefreshPanel) == "function" then
            pcall(BRH_Peepos_RefreshPanel)
        end

        A._migrationStamp = BRH_MIGRATION_STAMP
    end
end

local brh_mig_f = CreateFrame("Frame")
brh_mig_f:RegisterEvent("PLAYER_LOGIN")
brh_mig_f:SetScript("OnEvent", function(_, ev)
    if ev == "PLAYER_LOGIN" then
        BRH_RunOneTimeMigration_071()
    end
end)
-- === End migration ===

-- Result-only dark humor announcer with test hook.

-- Utility: returns "Name-Realm" key for saved variables
local function PlayerKey()
    return (UnitName("player") or "Player") .. "-" .. (GetRealmName() or "Realm")
end

-- Debug print (opt-in; toggle with /run BRH_DEBUG=true or false)
local function BRH_Debug(...)
    if _G and _G.BRH_DEBUG then
        print("|cff8080ff[BRH]|r", ...)
    end
end

-- Announce DB accessor (not debug): returns a stable table with fields .enabled and .channel
local function ADB()
    _G.BonusRollHistoryDB_Announce = _G.BonusRollHistoryDB_Announce or {}
    local db = _G.BonusRollHistoryDB_Announce
    if db.enabled == nil then db.enabled = false end
    if not db.channel then db.channel = "SELF" end
    return db
end

-- (Peepos helpers removed in favor of shared helpers)

-- Return true if the requested chat channel is currently usable
local function CanUseChannel(ch)
    if not ch or ch == "SELF" then
        return true
    end
    ch = string.upper(ch)

    if ch == "SAY" then
        return true
    elseif ch == "PARTY" then
        return IsInGroup()
    elseif ch == "RAID" then
        return IsInRaid()
    elseif ch == "INSTANCE_CHAT" then
        local inInstance, instType = IsInInstance()
        return (IsInGroup() or IsInRaid()) and inInstance and (
            instType == "party" or instType == "raid" or instType == "pvp" or instType == "arena"
        )
    elseif ch == "GUILD" then
        return IsInGuild()
    end

    return false
end

local function SendLine(line)
    local db = nil
    if type(ADB) == "function" then
        local ok, val = pcall(ADB)
        if ok and type(val) == "table" then db = val end
    end
    if type(db) ~= "table" then db = {} end

    local ch = db.channel
    if type(ch) ~= "string" or ch == "" then ch = "RAID" end
    if not CanUseChannel or not CanUseChannel(ch) then ch = "SELF" end

    -- If peepos enabled, attach locally for SELF or coordinate + send for public channels
    if type(BRH_Peepos_Enabled) == "function" and BRH_Peepos_Enabled()
       and type(BonusRollHistory_Peepos_GetRandom) == "function" then
        local entry = BonusRollHistory_Peepos_GetRandom()
        if ch == "SELF" then
            if entry and type(BonusRollHistory_Peepos_TextureTag) == "function" then
                local tag = BonusRollHistory_Peepos_TextureTag(entry, DECOPX or 16)
                print((tag or "") .. (line or ""))
            else
                print(line or "")
            end
        else
            if entry and type(BRH_Peepos_SendCoord) == "function" then
                BRH_Peepos_SendCoord(line or "", ch, entry.name or entry)
            end
            SendChatMessage(line or "", ch)
        end
        return
    end

    -- No peepos: plain send
    if ch == "SELF" then
        print(line or "")
    else
        SendChatMessage(line or "", ch)
    end
end


local function LatestEntryForPlayer(maxAgeSec)
    if not BonusRollHistoryDB or not BonusRollHistoryDB.global then return nil end
    local now = time()
    local me = PlayerKey()
    for _, e in ipairs(BonusRollHistoryDB.global) do
        if e and e.char == me then
            if not maxAgeSec then return e end
            local t = tonumber(e.time or 0) or 0
            if (now - t) <= maxAgeSec then return e end
            return nil
        end
    end
    return nil
end

-- ============================================================================
-- Dark humor templates (single %s -> result only)
-- ============================================================================
local lastTemplateIdx = -1
local FUNNY_TEMPLATES = {
    "RNG handed me %s, and a side of trauma.",
    "My therapist says I should stop expecting more than %s.",
    "%s — finally, something worse than my dating life.",
    "Blizzard called, they want %s back.",
    "I rolled for glory, got %s instead.",
    "My will to live now looks exactly like %s.",
    "%s — the loot gods’ idea of stand-up comedy.",
    "I sacrificed three hours for %s. Balance patch when?",
    "This week’s highlight: %s, and tears.",
    "I asked for loot, Blizzard gave me %s.",
    "RNGesus blessed me with %s, then ghosted.",
    "Another coin, another %s. Same pain.",
    "%s is proof that the system is rigged.",
    "My reward: %s. My punishment: existence.",
    "If disappointment had an item ID, it’d be %s.",
    "Blizzard’s pity gift: %s.",
    "My drop chance delivered %s and a slap.",
    "I prayed for loot, got %s. Proof god is dead.",
    "Guess who rolled again? Guess who got %s?",
    "RNG: “Surprise!” Me: %s.",
    "I don’t deserve happiness, just %s.",
    "Add %s to my collection of regrets.",
    "%s, sponsored by my bad life choices.",
    "They told me loot was coming. They meant %s.",
    "Another epic fail disguised as %s.",
    "I traded my coin for %s and despair.",
    "RNG jackpot: %s. Payout: suffering.",
    "The loot council voted. My prize: %s.",
    "I wanted BiS, I got %s. Story of my life.",
    "If comedy is tragedy plus time, then %s is hilarious.",
    "Every coin a gamble, every win just %s.",
    "Welcome to Mists of RNG. Today’s feature: %s.",
    "I rolled max hope, got %s anyway.",
    "Patch notes: “Improved loot drops.” Reality: %s.",
    "The universe is laughing. Exhibit A: %s."
}

-- Localization override (added)
local DEFAULT_FUNNY_TEMPLATES = FUNNY_TEMPLATES

local function GetFunnyTemplates()
    local list = (LPK and BRH_Locale and BRH_Locale.GetList and BRH_Locale:GetList("FUNNY_TEMPLATES")) or nil
    if type(list) == "table" and #list > 0 then
        return list
    end
    return DEFAULT_FUNNY_TEMPLATES
end



-- ============================================================================
-- Quote selection (per-locale) — optional filtering
-- ============================================================================
local function BRH_Settings_Safe()
    _G.BonusRollHistoryDB_Settings = _G.BonusRollHistoryDB_Settings or {}
    local key = PlayerKey()
    _G.BonusRollHistoryDB_Settings[key] = _G.BonusRollHistoryDB_Settings[key] or {}
    return _G.BonusRollHistoryDB_Settings[key]
end

local function BRH_FNV1a32(s)
    local bit = bit or bit32
    local h = 2166136261
    s = s or ""
    for i=1,#s do
        if bit and bit.bxor then
            h = bit.bxor(h, string.byte(s, i))
        else
            h = (h + string.byte(s, i)) % 4294967296
        end
        h = (h * 16777619) % 4294967296
    end
    return h
end

local function BRH_QID(s)
    local h = BRH_FNV1a32(s or "")
    return string.format("%08x", h)
end

local function BRH_GetSelectedMapForLocale(code)
    local s = BRH_Settings_Safe()
    s.quoteSelectionsByLocale = s.quoteSelectionsByLocale or {}
    local code = code or (BRH_Locale and BRH_Locale.SelectedCode and BRH_Locale:SelectedCode()) or "enUS"
    local map = s.quoteSelectionsByLocale[code]
    if type(map) ~= "table" then return nil end
    for k,_ in pairs(map) do return map end -- non-empty
    return nil
end

local function BRH_FilterBySelection(list)
    if type(list) ~= "table" then return {} end
    local map = BRH_GetSelectedMapForLocale()
    if not map then return list end
    local out = {}
    for _, v in ipairs(list) do
        if type(v) == "string" and map[BRH_QID(v)] then table.insert(out, v) end
    end
    if #out == 0 then return list end
    return out
end


-- ============================================================================
-- Quote selection (per-locale) — optional filtering
-- ============================================================================
local function BRH_Settings_Safe()
    _G.BonusRollHistoryDB_Settings = _G.BonusRollHistoryDB_Settings or {}
    local key = PlayerKey()
    _G.BonusRollHistoryDB_Settings[key] = _G.BonusRollHistoryDB_Settings[key] or {}
    return _G.BonusRollHistoryDB_Settings[key]
end

local function BRH_FNV1a32(s)
    local bit = bit or bit32
    local h = 2166136261
    s = s or ""
    for i=1,#s do
        if bit and bit.bxor then
            h = bit.bxor(h, string.byte(s, i))
        else
            h = (h + string.byte(s, i)) % 4294967296
        end
        h = (h * 16777619) % 4294967296
    end
    return h
end

local function BRH_QID(s)
    local h = BRH_FNV1a32(s or "")
    return string.format("%08x", h)
end

local function BRH_GetSelectedMapForLocale(code)
    local s = BRH_Settings_Safe()
    s.quoteSelectionsByLocale = s.quoteSelectionsByLocale or {}
    local code = code or (BRH_Locale and BRH_Locale.SelectedCode and BRH_Locale:SelectedCode()) or "enUS"
    local map = s.quoteSelectionsByLocale[code]
    if type(map) ~= "table" then return nil end
    for k,_ in pairs(map) do return map end -- non-empty
    return nil
end

local function BRH_FilterBySelection(list)
    if type(list) ~= "table" then return {} end
    local map = BRH_GetSelectedMapForLocale()
    if not map then return list end
    local out = {}
    for _, v in ipairs(list) do
        if type(v) == "string" and map[BRH_QID(v)] then table.insert(out, v) end
    end
    if #out == 0 then return list end
    return out
end


-- ============================================================================
-- Filtered template cache (per-locale, session only)
-- ============================================================================
local BRH_FilterCache = { lastLocale = nil, list = nil }

local function BRH_GetFilteredList()
    local locale = (BRH_Locale and BRH_Locale.SelectedCode and BRH_Locale:SelectedCode()) or "enUS"
    if BRH_FilterCache.lastLocale ~= locale or type(BRH_FilterCache.list) ~= "table" then
        local base = (BRH_Locale and BRH_Locale.GetList and BRH_Locale:GetList("FUNNY_TEMPLATES")) or FUNNY_TEMPLATES or {}
        if type(base) ~= "table" then base = {} end
        local filtered = BRH_FilterBySelection and BRH_FilterBySelection(base) or base
        -- If everything was deselected, keep original base to avoid empty set
        if #filtered == 0 then filtered = base end
        BRH_FilterCache.lastLocale, BRH_FilterCache.list = locale, filtered
    end
    return BRH_FilterCache.list
end

local function PickTemplate()
    local list = BRH_GetFilteredList()
    if not list or #list == 0 then return "%s. (no template)" end
    local idx = math.random(1, #list)
    if idx == lastTemplateIdx then idx = (idx % #list) + 1 end
    lastTemplateIdx = idx
    return list[idx]
end

local function BuildMessageFromEntry(e)
    local res = e.result or "Result"
    local tpl = PickTemplate()
    return string.format(tpl, res)
end

-- ============================================================================
-- Dedupe
-- ============================================================================
local lastAnnouncedTime = 0
local lastAnnouncedHash = ""

local function HashEntry(e)
    local t = tostring(e.time or 0)
    local c = tostring(e.char or "")
    local i = tostring(e.instance or "")
    local b = tostring(e.boss or "")
    local r = tostring(e.result or "")
    return t .. "|" .. c .. "|" .. i .. "|" .. b .. "|" .. r
end

local function TryAnnounce(maxAgeSec)
    local db = ADB()
    if not db.enabled then return end
    local e = LatestEntryForPlayer(maxAgeSec)
    if not e then return end
    local h = HashEntry(e)
    if e.time and (e.time == lastAnnouncedTime) and (h == lastAnnouncedHash) then
        return -- already announced
    end
    local line = BuildMessageFromEntry(e)
    SendLine(line)
    lastAnnouncedTime = e.time or time()
    lastAnnouncedHash = h
end

-- ============================================================================
-- Event handling
-- ============================================================================
local f = CreateFrame("Frame")
f:RegisterEvent("BONUS_ROLL_RESULT")
f:SetScript("OnEvent", function(self, event, ...)
    -- Wait briefly to let core write the DB, then announce from the actual saved entry.
    C_Timer.After(0.25, function() TryAnnounce(15) end)
    C_Timer.After(0.90, function() TryAnnounce(30) end) -- backup attempt
end)

-- ============================================================================
-- Slash command: /brhfail
-- ============================================================================
SLASH_BRHFAIL1 = "/brhfail"
SlashCmdList.BRHFAIL = function(msg)
    local raw = (msg or "")
    local msg = raw:match("^%s*(.-)%s*$") or ""
    local low = msg:lower()
    local db = (type(ADB)=="function" and ADB()) or {}
    if db.enabled == nil then db.enabled = false end
    if type(db.channel) ~= "string" or db.channel == "" then db.channel = "SELF" end

    if msg == "on" then
        db.enabled = true
        print("|cff00ff00[BRH]|r Chat announce: enabled")

    elseif msg == "off" then
        db.enabled = false
        print("|cff00ff00[BRH]|r Chat announce: disabled")

    elseif msg:find("^channel") then
        local ch = msg:match("^channel%s+(%S+)") or ""
        ch = string.upper(ch)
        local allowed = { SELF=true, PARTY=true, INSTANCE_CHAT=true, RAID=true, GUILD=true, SAY=true }
        if allowed[ch] then
            db.channel = ch
            print("|cff00ff00[BRH]|r Chat announce channel: " .. ch)
        else
            print("|cff00ff00[BRH]|r Usage: /brhfail channel SELF|PARTY|INSTANCE_CHAT|RAID|GUILD|SAY")
        end

    elseif low == "test item" or low:find("^test%s+item") then
        local fake = { result = "|cffa335ee|Hitem:99999::::::::90::::::|h[Debug Epicsword]|h|r" }
        local line = BuildMessageFromEntry(fake)
        SendLine(line)

    elseif low:find("^test%s+") then
        local arg = raw:match("^%s*test%s+(.+)$")
        local function send(link)
            if link then
                local fake = { result = link }
                local line = BuildMessageFromEntry(fake)
                SendLine(line)
            else
                print("|cffff0000[BRH]|r /brhfail test <itemLink|itemID|cursor> — could not resolve an item.")
            end
        end
        if arg and arg:find("|Hitem:") then
            send(arg)
        elseif arg and arg:lower() == "cursor" then
            local kind, itemID, itemLink = GetCursorInfo()
            if kind == "item" and (itemLink or itemID) then
                if itemLink then send(itemLink) else
                    local attempts = 0
                    local function try()
                        attempts = attempts + 1
                        local link = select(2, GetItemInfo(itemID))
                        if link or attempts >= 10 then send(link) else C_Timer.After(0.1, try) end
                    end
                    try()
                end
            else
                send(nil)
            end
        elseif arg and arg:match("^%d+$") then
            local id = tonumber(arg)
            local attempts = 0
            local function try()
                attempts = attempts + 1
                local link = select(2, GetItemInfo(id))
                if link or attempts >= 10 then send(link) else C_Timer.After(0.1, try) end
            end
            try()
        else
            send(nil)
        end

    elseif low == "test" then
        local e = LatestEntryForPlayer()
        if e then
            local line = BuildMessageFromEntry(e)
            SendLine(line)
        else
            SendLine("|cff00ff00[BRH]|r Bonus roll — Result: (no recent entry found)")
        end

    else
        print("|cff00ff00[BRH]|r /brhfail on|off  — enable or disable")
        print("|cff00ff00[BRH]|r /brhfail channel SELF|PARTY|INSTANCE_CHAT|RAID|GUILD|SAY")
        print("|cff00ff00[BRH]|r /brhfail test     — send a test line from your most recent entry")
        print("|cff00ff00[BRH]|r /brhfail test item — send a test line with a fake epic item link")
    end
end