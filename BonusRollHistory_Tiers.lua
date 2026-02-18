-- BonusRollHistory_Tiers.lua

local addonName, addonTable = ...

local TIER_INSTANCES = {
    ["T14"] = {
        -- English
        ["Mogu'shan Vaults"] = true,
        ["Heart of Fear"] = true,
        ["Terrace of Endless Spring"] = true,
        ["Terrace of Endless Springs"] = true,
        -- German (deDE)
        ["Mogu'shangewölbe"] = true,
        ["Herz der Angst"] = true,
        ["Terrasse des Endlosen Frühlings"] = true,
        -- French (frFR)
        ["Caveau de Mogu'shan"] = true,
        ["Cœur de la Peur"] = true,
        ["Terrasse Printanière"] = true,
        -- Spanish (esES)
        ["Cámaras de Mogu'shan"] = true,
        ["Corazón del Miedo"] = true,
        ["Terraza de la Primavera Eterna"] = true,
        -- Russian (ruRU)
        ["Подземелья Mogu'shan"] = true,
        ["Сердце Страха"] = true,
        ["Терраса Вечной Весны"] = true,
    },
    ["T15"] = {
        -- English
        ["Throne of Thunder"] = true,
        -- German (deDE)
        ["Thron des Donners"] = true,
        -- French (frFR)
        ["Trône du tonnerre"] = true,
        -- Spanish (esES)
        ["Trono del Trueno"] = true,
        -- Russian (ruRU)
        ["Престол Гроз"] = true,
    },
    ["T16"] = {
        -- English
        ["Siege of Orgrimmar"] = true,
        -- German (deDE)
        ["Belagerung von Orgrimmar"] = true,
        -- French (frFR)
        ["Siège d'Orgrimmar"] = true,
        -- Spanish (esES)
        ["Asedio de Orgrimmar"] = true,
        -- Russian (ruRU)
        ["Осада Оргриммара"] = true,
    },
}

-- World Bosses pro Tier
local WORLD_BOSSES_T14 = {
    -- English
    ["Galleon"] = true,
    ["Sha of Anger"] = true,
    -- German
    ["Galeone"] = true,
    ["Sha des Zorns"] = true,
    -- French
    ["Galion"] = true,
    ["Sha de la colère"] = true,
}

local WORLD_BOSSES_T15 = {
    -- English
    ["Nalak"] = true,
    ["Oondasta"] = true,
    -- German
    ["Nalak"] = true,  -- Same in German
    ["Oondasta"] = true,  -- Same in German
    -- French
    ["Nalak"] = true,
    ["Oondasta"] = true,
}

local WORLD_BOSSES_T16 = {
    -- English
    ["Ordos"] = true,
    -- German
    ["Ordos"] = true,  -- Same in German
    -- French
    ["Ordos"] = true,
}

-- Gibt das Tier für eine Instanz zurück, oder "Unknown" wenn nicht zugeordnet
function addonTable.GetInstanceTier(instanceName)
    if not instanceName or instanceName == "" then return "Unknown" end
    
    -- Prüfe reguläre Instanzen
    for tier, instances in pairs(TIER_INSTANCES) do
        if instances[instanceName] then
            return tier
        end
    end
    
    -- Prüfe World Bosses
    if WORLD_BOSSES_T14[instanceName] then return "T14" end
    if WORLD_BOSSES_T15[instanceName] then return "T15" end
    if WORLD_BOSSES_T16[instanceName] then return "T16" end
    
    return "Unknown"
end

-- Gibt alle bekannten Tiers zurück (für UI/Debug)
function addonTable.GetAllTiers()
    local tiers = {}
    for tier, _ in pairs(TIER_INSTANCES) do
        table.insert(tiers, tier)
    end
    table.sort(tiers)
    return tiers
end