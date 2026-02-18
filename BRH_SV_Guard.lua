-- BRH_SV_Guard.lua
local function deepCopy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, val in pairs(v) do
        t[k] = deepCopy(val)
    end
    return t
end

local function tblCount(t)
    local n = 0
    if type(t) == "table" then
        for _ in pairs(t) do n = n + 1 end
    end
    return n
end

local snap = {}

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGOUT")

f:SetScript("OnEvent", function(_, event, addon)
    if event == "ADDON_LOADED" and addon == "BonusRollHistory" then
        BonusRollHistoryDB            = BonusRollHistoryDB            or {}
        BonusRollHistoryDB_Settings   = BonusRollHistoryDB_Settings   or {}
        BonusRollHistoryDB_Classes    = BonusRollHistoryDB_Classes    or {}
        BonusRollHistoryDB_Announce   = BonusRollHistoryDB_Announce   or {}
        BonusRollHistoryDB_FailBoard  = BonusRollHistoryDB_FailBoard  or {}
        BonusRollHistory_VersionCheck = BonusRollHistory_VersionCheck or {}
        BonusRollHistory_FailCounter  = BonusRollHistory_FailCounter  or {}

        snap.FailBoard = deepCopy(BonusRollHistoryDB_FailBoard)
        snap.Classes   = deepCopy(BonusRollHistoryDB_Classes)

    elseif event == "PLAYER_LOGOUT" then
        if tblCount(BonusRollHistoryDB_FailBoard) < tblCount(snap.FailBoard) then
            BonusRollHistoryDB_FailBoard = snap.FailBoard
        end
        if tblCount(BonusRollHistoryDB_Classes) < tblCount(snap.Classes) then
            BonusRollHistoryDB_Classes = snap.Classes
        end
    end
end)
