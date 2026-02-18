-- BonusRollHistory_FailLeaderboard_Comms.lua — surgical patch
-- * Keeps level fix & migration
-- * Replies to REQ on the SAME channel (RAID/GUILD/WHISPER). No INSTANCE_CHAT.

local addonName, addonTable = ...
local BRHFL_PREFIX = "BRHFL1"

-- ---------- Utilities ----------
local function SendAddonMsg(prefix, msg, channel, target)
    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
        C_ChatInfo.SendAddonMessage(prefix, msg, channel, target)
    else
        SendAddonMessage(prefix, msg, channel, target)
    end
end

local function MyKey()
    local name = UnitName("player")
    local realm = GetRealmName()
    return name.."-"..realm
end

-- ---------- Prefix registration ----------
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(BRHFL_PREFIX)
elseif RegisterAddonMessagePrefix then
    RegisterAddonMessagePrefix(BRHFL_PREFIX)
end

-- ---------- Migration: repair bogus levels in SavedVariables ----------
local function BRHFL_RepairLevels()
    if not BonusRollHistoryDB_FailBoard then return end
    -- Repair "my chars" cache
    if BonusRollHistoryDB_FailBoard.chars then
        for key, data in pairs(BonusRollHistoryDB_FailBoard.chars) do
            local lvl = tonumber(data and data.level or 0) or 0
            if lvl < 1 or lvl > 90 then
                data.level = 90
            else
                -- force integer
                data.level = math.floor(lvl + 0.5)
            end
        end
    end
    -- Also normalize guild cache if present
    if BonusRollHistoryDB_FailBoard.guild then
        for key, data in pairs(BonusRollHistoryDB_FailBoard.guild) do
            local lvl = tonumber(data and data.level or 0) or 0
            if lvl < 1 or lvl > 90 then
                data.level = 90
            else
                data.level = math.floor(lvl + 0.5)
            end
        end
    end
end

-- Run once on load
local _brhfl_loaded = CreateFrame("Frame")
_brhfl_loaded:RegisterEvent("ADDON_LOADED")
_brhfl_loaded:SetScript("OnEvent", function(_, _, addon)
    if addon == addonName then
        BRHFL_RepairLevels()
    end
end)

-- ---------- Incoming STAT handling ----------
-- OLD FORMAT: STAT|Name-Realm|Class|Current|Best|TotalFails|Wins|Level|Ver
-- NEW FORMAT: STAT2|Name-Realm|Class|T14|T15|T16|Worst|TotalFails|Wins|Level|Ver
local function HandleSTAT(parts)
    BonusRollHistoryDB_FailBoard = BonusRollHistoryDB_FailBoard or {}
    BonusRollHistoryDB_FailBoard.chars    = BonusRollHistoryDB_FailBoard.chars    or {}
    BonusRollHistoryDB_FailBoard.guild    = BonusRollHistoryDB_FailBoard.guild    or {}
    BonusRollHistoryDB_FailBoard.settings = BonusRollHistoryDB_FailBoard.settings or {}

    local full   = parts[2] ; if not full or full == "" then return end
    local class  = parts[3] or "PRIEST"
    local streak = tonumber(parts[4] or "0") or 0
    local best   = tonumber(parts[5] or "0") or 0
    local total  = tonumber(parts[6] or "0") or 0
    local wins   = tonumber(parts[7] or "0") or 0
    local level  = tonumber(parts[8] or "0") or 0

    -- Normalize level on receive (defensive)
    if level < 1 or level > 90 then level = 90 else level = math.floor(level + 0.5) end

    -- CRITICAL FIX: Never overwrite our own .chars data!
    -- ALL received data goes to .guild (even if it's about us)
    local g = BonusRollHistoryDB_FailBoard.guild[full] or {}
    g.class, g.streak, g.best, g.total, g.wins, g.level = class, streak, best, total, wins, level
    BonusRollHistoryDB_FailBoard.guild[full] = g

    if addonTable and addonTable.BRHFL_MarkSynced then addonTable.BRHFL_MarkSynced() end
end

-- NEW: Handle STAT2 (tier-based format)
-- Format: STAT2|Name-Realm|Class|T14|T15|T16|Worst|TotalFails|Wins|Level|Ver
local function HandleSTAT2(parts)
    BonusRollHistoryDB_FailBoard = BonusRollHistoryDB_FailBoard or {}
    BonusRollHistoryDB_FailBoard.chars    = BonusRollHistoryDB_FailBoard.chars    or {}
    BonusRollHistoryDB_FailBoard.guild    = BonusRollHistoryDB_FailBoard.guild    or {}
    BonusRollHistoryDB_FailBoard.settings = BonusRollHistoryDB_FailBoard.settings or {}

    local full      = parts[2] ; if not full or full == "" then return end
    local class     = parts[3] or "PRIEST"
    local streak_T14 = tonumber(parts[4] or "0") or 0
    local streak_T15 = tonumber(parts[5] or "0") or 0
    local streak_T16 = tonumber(parts[6] or "0") or 0
    local worst     = tonumber(parts[7] or "0") or 0
    local total     = tonumber(parts[8] or "0") or 0
    local wins      = tonumber(parts[9] or "0") or 0
    local level     = tonumber(parts[10] or "0") or 0

    -- Normalize level on receive (defensive)
    if level < 1 or level > 90 then level = 90 else level = math.floor(level + 0.5) end

    -- CRITICAL FIX: Never overwrite our own .chars data!
    -- Received data from others ALWAYS goes to .guild, even if it's about us
    local isMe = (full == MyKey())
    
    if isMe then
        -- It's data about ME from someone else
        -- Only update .guild (never touch .chars!)
        local g = BonusRollHistoryDB_FailBoard.guild[full] or {}
        g.class = class
        g.streak_T14 = streak_T14
        g.streak_T15 = streak_T15
        g.streak_T16 = streak_T16
        g.best = worst
        g.total = total
        g.wins = wins
        g.level = level
        BonusRollHistoryDB_FailBoard.guild[full] = g
    else
        -- It's data about someone else
        local g = BonusRollHistoryDB_FailBoard.guild[full] or {}
        g.class = class
        g.streak_T14 = streak_T14
        g.streak_T15 = streak_T15
        g.streak_T16 = streak_T16
        g.best = worst
        g.total = total
        g.wins = wins
        g.level = level
        BonusRollHistoryDB_FailBoard.guild[full] = g
    end

    if addonTable and addonTable.BRHFL_MarkSynced then addonTable.BRHFL_MarkSynced() end
end

-- ---------- Event wiring ----------
local lastRespond = 0
local f = CreateFrame("Frame")
f:RegisterEvent("CHAT_MSG_ADDON")
f:SetScript("OnEvent", function(_, event, prefix, message, channel, sender, ...)
    if event ~= "CHAT_MSG_ADDON" or prefix ~= BRHFL_PREFIX or type(message) ~= "string" then return end

    if message == "REQ" then
        local t = time()
        if t - lastRespond >= 3 then
            local meName, meRealm, meClass = UnitName("player"), GetRealmName(), select(2, UnitClass("player"))
            local myKey = meName.."-"..meRealm
            BonusRollHistoryDB_FailBoard = BonusRollHistoryDB_FailBoard or {}
            BonusRollHistoryDB_FailBoard.chars = BonusRollHistoryDB_FailBoard.chars or {}
            local my = BonusRollHistoryDB_FailBoard.chars[myKey] or {
                class = meClass or "PRIEST",
                streak = 0, best = 0, total = 0, wins = 0, level = UnitLevel("player") or 90,
                streak_T14 = 0, streak_T15 = 0, streak_T16 = 0
            }

            -- Ensure integer/sane level
            local levelOut = tonumber(my.level) or UnitLevel("player") or 90
            if levelOut < 1 or levelOut > 90 then levelOut = 90 else levelOut = math.floor(levelOut + 0.5) end

            -- OLD FORMAT (for compatibility with old addon versions)
            local payloadOld = string.format(
                "STAT|%s|%s|%d|%d|%d|%d|%d|%s",
                myKey,
                my.class or (meClass or "PRIEST"),
                my.streak or 0,
                my.best   or 0,
                my.total  or 0,
                my.wins   or 0,
                levelOut,
                "1.3"
            )

            -- NEW FORMAT (tier-based)
            -- STAT2|Name-Realm|Class|T14|T15|T16|Worst|TotalFails|Wins|Level|Ver
            local payloadNew = string.format(
                "STAT2|%s|%s|%d|%d|%d|%d|%d|%d|%d|%s",
                myKey,
                my.class or (meClass or "PRIEST"),
                my.streak_T14 or 0,
                my.streak_T15 or 0,
                my.streak_T16 or 0,
                my.best or 0,
                my.total or 0,
                my.wins or 0,
                levelOut,
                "1.3"
            )

            -- Determine channel (reply on same channel as REQ)
            local reply = channel
            local target = nil
            if reply ~= "RAID" and reply ~= "GUILD" and reply ~= "WHISPER" and reply ~= "PARTY" then
                reply = (IsInRaid() and "RAID") or (IsInGuild() and "GUILD") or "PARTY"
            end
            if reply == "WHISPER" then target = sender end

            -- Send BOTH formats for maximum compatibility
            SendAddonMsg(BRHFL_PREFIX, payloadOld, reply, target)
            SendAddonMsg(BRHFL_PREFIX, payloadNew, reply, target)
            
            lastRespond = t
            if addonTable and addonTable.BRHFL_MarkSynced then addonTable.BRHFL_MarkSynced() end
        end
        return
    end

    if message:find("^STAT2|") then
        local parts = {}
        for s in string.gmatch(message, "([^|]+)") do table.insert(parts, s) end
        HandleSTAT2(parts)
    elseif message:find("^STAT|") then
        local parts = {}
        for s in string.gmatch(message, "([^|]+)") do table.insert(parts, s) end
        HandleSTAT(parts)
    end
end)


-- === Version Check (Leaderboard-only) ===
addonTable.BRHVC_State = addonTable.BRHVC_State or { results = {}, running = false, started = 0, timeout = 3 }
local function VC_Reset()
    local st = addonTable.BRHVC_State
    st.results = {}; st.running = false; st.started = 0
end

function addonTable.BRHVC_OnVersion(sender, ver, chan)
    local st = addonTable.BRHVC_State; st.results = st.results or {}
    st.results[sender] = { version = ver, channel = chan, ts = time() }
    if addonTable.BRHVC_UI_Update then addonTable.BRHVC_UI_Update() end
end

local function BRHVC_GetMyVersion()
    local ver = tostring((GetAddOnMetadata and GetAddOnMetadata(addonName, "Version")) or "0")
    return ver
end

-- Respond to VERREQ with our version on the same channel (no whispers)
local VC_PREFIX = BRHFL_PREFIX -- reuse same prefix
local VC_REQ = "VERREQ"
local VC_RES = "VER"

local function HandleVersionMsg(prefix, message, channel, sender)
    if not message then return end
    if message:find("^"..VC_REQ) then
        local ver = BRHVC_GetMyVersion()
        SendAddonMsg(VC_PREFIX, VC_RES.."|"..ver, channel)
        return true
    elseif message:find("^"..VC_RES.."|") then
        local ver = message:match("^"..VC_RES.."|(.+)") or "0"
        addonTable.BRHVC_OnVersion(sender, ver, channel)
        return true
    end
end

-- Hook into CHAT_MSG_ADDON dispatch
local orig_ChatMsgAddon = addonTable._BRHFL_ChatMsgHandler
addonTable._BRHFL_ChatMsgHandler = function(prefix, message, channel, sender, ...)
    if prefix == VC_PREFIX and HandleVersionMsg(prefix, message, channel, sender) then return end
    if orig_ChatMsgAddon then return orig_ChatMsgAddon(prefix, message, channel, sender, ...) end
end

-- Start a version check across GUILD/RAID (as available)
function addonTable.BRHVC_RequestAll()
    VC_Reset()
    local st = addonTable.BRHVC_State
    st.running = true; st.started = time()
    -- Send to channels we are in
    if IsInRaid() then SendAddonMsg(VC_PREFIX, VC_REQ, "RAID") end
    if IsInGuild() then SendAddonMsg(VC_PREFIX, VC_REQ, "GUILD") end
    -- Optional: small second ping after 0.5s to catch late listeners
    if C_Timer and C_Timer.After then
        C_Timer.After(0.5, function()
            if IsInRaid() then SendAddonMsg(VC_PREFIX, VC_REQ, "RAID") end
            if IsInGuild() then SendAddonMsg(VC_PREFIX, VC_REQ, "GUILD") end
        end)
    end
end

-- Helper: gather expected rosters for UI to show "No Addon / No Reply"
function addonTable.BRHVC_EnumerateRoster()
    local names = {}
    -- Raid members (if in raid)
    if IsInRaid() then
        local n = GetNumGroupMembers() or 0
        for i=1,n do
            local name, _, _, _, _, _, _, online = GetRaidRosterInfo(i)
            if name and name ~= "" and (online == true or online == nil) then
                names[name] = { source = "RAID" }
            end
        end
    elseif IsInGroup() then
        local n = GetNumGroupMembers() or 0
        for i=1,n do
            local unit = (i==n and "player") or ("party"..i)
            local name, realm = UnitName(unit)
            if name then names[(realm and realm~="" and (name.."-"..realm)) or name] = { source = "PARTY" } end
        end
    end
    -- Guild (online only)
    if IsInGuild() then
        if GuildRoster then GuildRoster() end
        local total = GetNumGuildMembers() or 0
        for i=1,total do
            local full, rank, _, lvl, class, zone, note, officerNote, online, status, classFile, achPoints, achRank, isMobile, canSO, rep, guid = GetGuildRosterInfo(i)
            if full and online then
                names[full] = names[full] or { source = "GUILD" }
            end
        end
    end
    return names
end
-- === end Version Check ===