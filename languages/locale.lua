-- BonusRollHistory/languages/locale.lua
local ADDON_NAME, addonTable = ...

BRH_Locale = BRH_Locale or {}
BRH_Locale._packs = BRH_Locale._packs or {}
BRH_Locale._activeCache = nil
BRH_Locale._activeCode = nil

function BRH_Locale:RegisterLocale(code, data)
    self._packs[code] = data or {}
end

local function GetSettingsSafe()
    _G.BonusRollHistoryDB_Settings = _G.BonusRollHistoryDB_Settings or {}
    local key = (UnitName("player") or "Player") .. "-" .. (GetRealmName() or "Realm")
    _G.BonusRollHistoryDB_Settings[key] = _G.BonusRollHistoryDB_Settings[key] or {}
    return _G.BonusRollHistoryDB_Settings[key]
end

local function GetSavedLanguage()
    local s = GetSettingsSafe()
    local v = s.language
    if v == nil or v == "" or v == "AUTO" then return nil end
    return v
end

local function NormalizeLocale(code)
    if not code then return nil end
    local m = tostring(code):gsub("%-", ""):lower()
    if m == "enus" then return "enUS" end
    if m == "dede" then return "deDE" end
    if m == "frfr" then return "frFR" end
    if m == "ruru" then return "ruRU" end
    if m == "zhcn" then return "zhCN" end
    if m == "zhtw" then return "zhTW" end
    if code == "AUTO" then return nil end
    return code
end

local function PickActivePack()
    local saved = NormalizeLocale(GetSavedLanguage())
    local game = NormalizeLocale(GetLocale())
    local try = saved or game or "enUS"
    local packs = BRH_Locale._packs
    local active = packs[try] or packs[game] or packs["enUS"] or {}
    BRH_Locale._activeCode = (packs[try] and try) or (packs[game] and game) or "enUS"

    local en = packs["enUS"] or {}
    local proxy = setmetatable({}, {
        __index = function(_, k)
            local v = active[k]
            if v ~= nil then return v end
            return en[k]
        end
    })
    return proxy
end

function BRH_Locale:Active()
    if not self._activeCache then
        self._activeCache = PickActivePack()
    end
    return self._activeCache
end

function BRH_Locale:Refresh()
    self._activeCache = nil
end

function BRH_Locale:GetList(key)
    local A = self:Active()
    local v = A[key]
    if type(v) == "table" then return v end
    return {}
end

function BRH_Locale:SelectedCode()
    if not self._activeCache then self:Active() end
    return self._activeCode or "enUS"
end
