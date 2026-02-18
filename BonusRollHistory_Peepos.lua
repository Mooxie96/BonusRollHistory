-- Utility: returns "Name-Realm" key for saved variables
local function PlayerKey()
    return (UnitName("player") or "Player") .. "-" .. (GetRealmName() or "Realm")
end

-- BonusRollHistory_Peepos.lua
-- Unified-pool peepos across ALL packs + Option B (sender-aware local display with ChatFrame echo).
-- Fix: avoid ambiguous syntax by assigning chat frame to a local before AddMessage calls.


-- Local debug (opt-in via /run BRH_DEBUG=true)
local function BRH_Debug(...)
    if _G and _G.BRH_DEBUG then
        print("|cff8080ff[BRH]|r", ...)
    end
end

local ADDON_NAME = ...
local PREFIX = "BRH"
local DECOPX = 16      -- display size for emote textures
local EVTTL  = 60      -- seconds to keep hash->emote coordination entries

-- Helper to access per-character settings
local function GetSettingsSafe()
    _G.BonusRollHistoryDB_Settings = _G.BonusRollHistoryDB_Settings or {}
    local key = PlayerKey()
    _G.BonusRollHistoryDB_Settings[key] = _G.BonusRollHistoryDB_Settings[key] or {}
    return _G.BonusRollHistoryDB_Settings[key]
end

-- SavedVar guard
local function EnsureAnnounceDefaults()
    BonusRollHistoryDB_Announce = BonusRollHistoryDB_Announce or {}
    local A = BonusRollHistoryDB_Announce
    if A.enabled == nil then A.enabled = true end
    if type(A.channel) ~= "string" then A.channel = "SELF" end
    if A.peeposEnabled == nil then A.peeposEnabled = false end
end

-- FNV-1a 32-bit hash
local function FNV1a32(s)
    local h = 2166136261
    s = s or ""
    for i = 1, #s do
        if bit and bit.bxor then
            h = bit.bxor(h, string.byte(s, i))
        else
            h = (h + string.byte(s, i)) % 4294967296
        end
        h = (h * 16777619) % 4294967296
    end
    return string.format("%08x", h)
end

-- Build unified pool of selected emotes across ALL packs
-- Returns an array of entries: { {pack=packName, name=emoteName}, ... }
local function GetAllSelectedEmotes()
    local packs = _G.BRH_EmotePacks or {}
    local s = GetSettingsSafe()
    local sel = s.peepoSelections or {}
    local pool = {}

    -- First pass: only selected (sel[packName .. ":" .. name] == true)
    for packName, list in pairs(packs) do
        if type(list) == "table" then
            for i = 1, #list do
                local name = list[i]
                if sel[packName .. ":" .. name] == true then
                    pool[#pool+1] = { pack = packName, name = name }
                end
            end
        end
    end

    -- Fallback: if nothing explicitly selected, include everything
    if #pool == 0 then
        for packName, list in pairs(packs) do
            if type(list) == "table" then
                for i = 1, #list do
                    local name = list[i]
                    pool[#pool+1] = { pack = packName, name = name }
                end
            end
        end
    end

    return pool
end

-- Emote picker from unified pool
local function PickRandomEmote()
    local pool = GetAllSelectedEmotes()
    if #pool == 0 then return nil end
    return pool[math.random(1, #pool)]
end

-- Build a texture tag from an entry {pack=..., name=...}
local function TextureTag(entry, px)
    if not entry then return "" end
    px = px or DECOPX
    local pack = entry.pack or "emotes"
    local name = entry.name or "unknown"
    -- Use backslashes which are safest in WoW chat texture tags
    local path = string.format("Interface\\AddOns\\BonusRollHistory\\media\\%s\\%s.tga", pack, name)
    return string.format("|T%s:%d|t ", path, px)
end

-- Coordination state: hash -> { pack=..., name=..., t=... }
local coord = {}

local function CoordPrune(now)
    for k, v in pairs(coord) do
        if (now - (v.t or 0)) > EVTTL then coord[k] = nil end
    end
end

local function CoordPut(hash, entry)
    coord[hash] = { pack = entry.pack, name = entry.name, t = GetTime() }
end

-- Chat filter: decorate matching incoming public text locally
local function BRH_PeeposChatFilter(self, event, msg, author, ...)
    if not (BonusRollHistoryDB_Announce and BonusRollHistoryDB_Announce.peeposEnabled) then
        return false
    end
    local h = FNV1a32(msg or "")
    local e = coord[h]
    if e and e.pack and e.name then
        CoordPrune(GetTime())
        local newMsg = TextureTag(e, DECOPX) .. (msg or "")
        return false, newMsg, author, ...
    end
    return false
end

local FILTER_EVENTS = {
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
}

local function InstallFilters()
    for _, ev in ipairs(FILTER_EVENTS) do
        ChatFrame_AddMessageEventFilter(ev, BRH_PeeposChatFilter)
    end
end

local function UninstallFilters()
    for _, ev in ipairs(FILTER_EVENTS) do
        ChatFrame_RemoveMessageEventFilter(ev, BRH_PeeposChatFilter)
    end
end

-- Receive coordination messages (protocol: E|<hash>|<pack>|<name>)
local function OnAddonMsg(prefix, msg, channel, sender)
    if prefix ~= PREFIX then return end
    local hash, pack, name = string.match(msg or "", "^E|([0-9a-fA-F]+)|([%w_]+)|([%w_]+)$")
    if hash and pack and name then
        CoordPut(hash, { pack = pack, name = name })
    end
end

-- Wrap BRH.SendAnnouncement so we can decorate locally for SELF and coordinate for public
local function WrapSendAnnouncement()
    local BRH = _G.BonusRollHistory
    if not BRH or type(BRH.SendAnnouncement) ~= "function" then return end
    if BRH._PeeposWrapped then return end

    local orig = BRH.SendAnnouncement
    BRH.SendAnnouncement = function(line, explicitChannel)
        EnsureAnnounceDefaults()
        local A = BonusRollHistoryDB_Announce
        local ch = (explicitChannel or (A and A.channel) or "SELF")

        local cf = DEFAULT_CHAT_FRAME or ChatFrame1 -- chat frame for local echoes

        -- SELF: echo locally and skip orig
        if A and A.peeposEnabled and ch == "SELF" then
            local em = PickRandomEmote()
            if em and cf and cf.AddMessage then
                cf:AddMessage(TextureTag(em, DECOPX) .. (line or ""), 1, 1, 1)
            elseif cf and cf.AddMessage then
                cf:AddMessage(line or "", 1, 1, 1)
            end
            return
        end

        -- Call original for non-SELF
        local ok, err = pcall(orig, line, explicitChannel)
        if not ok then print("|cffff4040BRH Peepos wrapper error:|r", err) end

        -- Coordinate emote with others (public channels only) + local mirror
        if A and A.peeposEnabled and type(line) == "string" and #line > 0 then
            local em = PickRandomEmote()
            if em then
                local h = FNV1a32(line)
                CoordPut(h, em)
                local scope = (ch == "INSTANCE_CHAT") and "INSTANCE_CHAT"
                    or ((ch == "SAY") and "SAY" or "RAID")
                C_ChatInfo.SendAddonMessage(PREFIX, ("E|%s|%s|%s"):format(h, em.pack, em.name), scope)

                if cf and cf.AddMessage then
                    cf:AddMessage(TextureTag(em, DECOPX) .. (line or ""), 1, 1, 1)
                end
            end
        end
    end

    BRH._PeeposWrapped = true
end

-- Slash commands
SLASH_BRHPEEPOS1 = "/brhpeepos"
SlashCmdList.BRHPEEPOS = function(msg)
    EnsureAnnounceDefaults()
    local A = BonusRollHistoryDB_Announce
    local arg = msg and msg:lower() or ""
    if arg == "on" then
        A.peeposEnabled = true
    elseif arg == "off" then
        A.peeposEnabled = false
    else
        A.peeposEnabled = not A.peeposEnabled
    end
    print("BRH Peepos:", A.peeposEnabled and "ON" or "OFF")
end

SLASH_BRHPEEPOSTEST1 = "/brhpeepostest"
SlashCmdList.BRHPEEPOSTEST = function()
    EnsureAnnounceDefaults()
    if not BRH_Peepos_Enabled() then
        print("BRH Peepos: disabled")
        return
    end
    local em = BonusRollHistory_Peepos_GetRandom()
    local line = "Peepos test — if you see an icon before this, textures are set."
    local cf = DEFAULT_CHAT_FRAME or ChatFrame1
    if cf and cf.AddMessage then
        local msg = (em and (BonusRollHistory_Peepos_TextureTag(em, DECOPX) .. line)) or line .. " (no icons selected)"
        cf:AddMessage(msg, 1, 1, 1)
    end
end
-- Bootstrap
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("CHAT_MSG_ADDON")
f:SetScript("OnEvent", function(_, ev, name, ...)
    if ev == "ADDON_LOADED" and name == "BonusRollHistory" then
        EnsureAnnounceDefaults()
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
        WrapSendAnnouncement()
        if BonusRollHistoryDB_Announce and BonusRollHistoryDB_Announce.peeposEnabled then
            InstallFilters()
        end
    elseif ev == "PLAYER_LOGIN" then
        if BonusRollHistoryDB_Announce and BonusRollHistoryDB_Announce.peeposEnabled then
            InstallFilters()
        end
    elseif ev == "CHAT_MSG_ADDON" then
        local prefix, msg, channel, sender = name, ...
        OnAddonMsg(prefix, msg, channel, sender)
    end
end)

-- === BRH Peepos (shared helpers) ===
-- Returns one random selected entry {pack=..., name=...} or nil if none selected

function BonusRollHistory_Peepos_GetRandom()
    local packs = _G.BRH_EmotePacks or {}
    local s = GetSettingsSafe()
    local sel = s.peepoSelections or {}

    local function is_selected(pack, name)
        return sel[pack .. ":" .. name] == true
    end

    local pool = {}
    for packName, list in pairs(packs) do
        if type(list) == "table" then
            for _, name in ipairs(list) do
                if is_selected(packName, name) then
                    table.insert(pool, { pack = packName, name = name })
                end
            end
        end
    end

    if #pool == 0 then
        BRH_Debug("No selected emotes found (pool empty).")
        return nil
    end

    local pick = pool[math.random(1, #pool)]
    BRH_Debug("Picked:", pick.pack, pick.name)
    return pick
end

function BonusRollHistory_Peepos_TextureTag(entry, px)
    if not entry then return "" end
    px = px or 16
    local pack = entry.pack or "Peepos"
    local name = entry.name or "unknown"
    local path = string.format("Interface\\AddOns\\BonusRollHistory\\media\\%s\\%s.tga", pack, name)
    return string.format("|T%s:%d|t ", path, px)
end


-- Expose helpers for ChatAnnounce integration
function BRH_Peepos_Enabled()
    EnsureAnnounceDefaults()
    return BonusRollHistoryDB_Announce and BonusRollHistoryDB_Announce.peeposEnabled == true
end

function BRH_Peepos_SendCoord(line, ch, name)
    if not line or not ch or not name then return end
    local packs = _G.BRH_EmotePacks or {}
    local s = GetSettingsSafe()
    local sel = s.peepoSelections or {}
    local entry = nil
    for packName, list in pairs(packs) do
        if type(list) == "table" then
            for _, n in ipairs(list) do
                if n == name and sel[packName .. ":" .. n] == true then
                    entry = { pack = packName, name = n }
                    break
                end
            end
        end
        if entry then break end
    end
    if not entry then return end

    local h = FNV1a32(line)
    local scope = nil
    if ch == "PARTY" then scope = "PARTY"
    elseif ch == "INSTANCE_CHAT" or ch == "RAID" then scope = "RAID"
    elseif ch == "GUILD" then scope = "GUILD"
    end
    if not scope then return end -- skip SELF/SAY/unknown

    C_ChatInfo.SendAddonMessage(PREFIX, ("E|%s|%s|%s"):format(h, entry.pack, entry.name), scope)
end
-- === /BRH Peepos (shared helpers) ===
