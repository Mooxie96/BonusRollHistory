-- BonusRollHistory_Options.lua
-- Settings API ONLY (MoP Classic DF-style).
-- Parent: General. Submenus: Announcements, Sync.

local ADDON_NAME, addonTable = ...
local PANEL_TITLE = "Bonus Roll History"

-- ===== Helpers =====
local function GetSettingsSafe()
    _G.BonusRollHistoryDB_Settings = _G.BonusRollHistoryDB_Settings or {}
    local key = (UnitName("player") or "Player") .. "-" .. (GetRealmName() or "Realm")
    _G.BonusRollHistoryDB_Settings[key] = _G.BonusRollHistoryDB_Settings[key] or {}
    return _G.BonusRollHistoryDB_Settings[key]
end
-- ==== BRH Language Helpers (hardened) ====
local BRH_LANG_ALLOWED = {
    AUTO=true, enUS=true, deDE=true, frFR=true, ruRU=true, zhCN=true, zhTW=true
}

local function BRH_NormalizeLang(code)
    if not code or code == "" then return "AUTO" end
    code = tostring(code)
    -- trim
    code = code:match("^%s*(.-)%s*$")
    -- case/format normalize
    local m = code:gsub("-", "")
    if m == "enus" then return "enUS" end
    if m == "dede" then return "deDE" end
    if m == "frfr" then return "frFR" end
    if m == "ruru" then return "ruRU" end
    if m == "zhcn" then return "zhCN" end
    if m == "zhtw" then return "zhTW" end
    if code == "AUTO" then return "AUTO" end
    -- already normalized?
    if BRH_LANG_ALLOWED[code] then return code end
    return "AUTO"
end

local function BRH_GetLanguage()
    local s = GetSettingsSafe()
    local v = BRH_NormalizeLang(s.language)
    if not BRH_LANG_ALLOWED[v] then v = "AUTO" end
    return v
end

local function BRH_SetLanguage(code)
    local s = GetSettingsSafe()
    local v = BRH_NormalizeLang(code)
    if not BRH_LANG_ALLOWED[v] then v = "AUTO" end
    s.language = v
    if BRH_Locale and BRH_Locale.Refresh then BRH_Locale:Refresh() end
end


local function AttachTooltip(widget, text)
    if not widget then return end
    widget:HookScript("OnEnter", function(self)
        if not text or text == "" then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(text, 1, 0.82, 0)
        GameTooltip:Show()
    end)
    widget:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function InstantRefresh()
    if type(_G.RefreshUI) == "function" then _G.RefreshUI() end
    if type(_G.UpdateRows) == "function" then _G.UpdateRows() end
    if type(_G.UpdateUI) == "function" then _G.UpdateUI() end
    if addonTable then
        if type(addonTable.RefreshUI) == "function" then addonTable.RefreshUI() end
        if type(addonTable.UpdateUI) == "function" then addonTable.UpdateUI() end
        if type(addonTable.RefreshMinimapButton) == "function" then addonTable.RefreshMinimapButton() end
    end
end

-- ===== Parent Panel (General only) =====
local function CreateParentPanel()
    local panel = CreateFrame("Frame")
    panel:Hide()

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(PANEL_TITLE)

    local desc = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    desc:SetWidth(520)
    desc:SetJustifyH("LEFT")
    desc:SetText("General settings for Bonus Roll History.")

    -- Minimap toggle
    local cbMM = CreateFrame("CheckButton", nil, panel, "InterfaceOptionsCheckButtonTemplate")
    cbMM.Text:SetText("Show Minimap Button")
    cbMM:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -12)
    AttachTooltip(cbMM, "Show or hide the BRH minimap button (Shift-drag to move).")
    cbMM:SetScript("OnClick", function(self)
        local s = GetSettingsSafe()
        s.minimapHidden = not self:GetChecked()
        if addonTable and type(addonTable.RefreshMinimapButton) == "function" then
            addonTable.RefreshMinimapButton()
        else
            local btn = _G.BRH_MinimapButton or _G.BonusRollHistory_MinimapButton
            if btn then if s.minimapHidden then btn:Hide() else btn:Show() end end
        end
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    end)

    -- Hide realm names
    local cbHideRealm = CreateFrame("CheckButton", nil, panel, "InterfaceOptionsCheckButtonTemplate")
    cbHideRealm.Text:SetText("Hide realm names")
    cbHideRealm:SetPoint("TOPLEFT", cbMM, "BOTTOMLEFT", 0, -12)
    AttachTooltip(cbHideRealm, "Display names without the -Realm suffix in BRH tables.")
    cbHideRealm:SetScript("OnClick", function(self)
        local s = GetSettingsSafe()
        s.hideRealmNames = self:GetChecked()
        InstantRefresh()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    end)

    -- Version label
    local ver = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or ""
    if ver and ver ~= "" then
        local vlabel = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        vlabel:SetPoint("BOTTOMRIGHT", -16, 16)
        vlabel:SetText("v" .. ver)
    end
    return panel
end


-- ===== Language Subpanel =====
local function CreateLanguagePanel()
    local panel = CreateFrame("Frame")
    panel:Hide()

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(PANEL_TITLE .. " - Language")

    local drop = CreateFrame("Frame", "BRH_LanguageDrop_Settings", panel, "UIDropDownMenuTemplate")
    drop:SetPoint("TOPLEFT", title, "BOTTOMLEFT", -16, -8)

    local labels = {
        { text = "Auto (use game locale)", value = "AUTO" },
        { text = "English (enUS)", value = "enUS" },
        { text = "Deutsch (deDE)", value = "deDE" },
        { text = "Français (frFR)", value = "frFR" },
        { text = "Русский (ruRU)", value = "ruRU" },
        { text = "简体中文 (zhCN)", value = "zhCN" },
        { text = "繁體中文 (zhTW)", value = "zhTW" },
    }

    local function Populate()
        UIDropDownMenu_Initialize(drop, function(self, level)
            for _, opt in ipairs(labels) do
                local info = UIDropDownMenu_CreateInfo()
                info.text = opt.text
                info.value = opt.value
                info.func = function()
                    UIDropDownMenu_SetSelectedValue(drop, opt.value)
                    BRH_SetLanguage(opt.value)
                end
                UIDropDownMenu_AddButton(info, level)
            end
        end)
        UIDropDownMenu_SetWidth(drop, 240)
    end

    -- Keep selection in sync with saved value
    local function RefreshSelection()
        local v = BRH_GetLanguage()
        Populate()
        UIDropDownMenu_SetSelectedValue(drop, v)
    end

    drop:SetScript("OnShow", RefreshSelection)
    panel:SetScript("OnShow", RefreshSelection)

    return panel
end


-- ===== Customization Subpanel =====
local BRH_Customize = BRH_Customize or {}
local function CreateCustomizationPanel()
    local panel = CreateFrame("Frame")
    panel:Hide()

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(PANEL_TITLE .. " - Customization")

    local desc = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    desc:SetWidth(520)
    desc:SetJustifyH("LEFT")
    desc:SetText("Choose which quotes BRH can use for its single result message. Selections are saved per language.")

    local drop = CreateFrame("Frame", "BRH_Custom_LocaleDrop", panel, "UIDropDownMenuTemplate")
    drop:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", -16, -12)
    AttachTooltip(drop, "Pick a language to edit its quote list. Does not change the game's language.")

    local currentCode = nil

    local function AvailableLangs()
        local out = {}
        local packs = _G.BRH_Locale and BRH_Locale._packs or {}
        for code, _ in pairs(packs) do
            if BRH_LANG_ALLOWED[code] then table.insert(out, code) end
        end
        table.sort(out)
        return out
    end

    local function FNV1a32(s)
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
    local function QID(s)
        local h = FNV1a32(s or "")
        return string.format("%08x", h)
    end

    local scroll = CreateFrame("ScrollFrame", "BRH_Custom_Scroll", panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", drop, "BOTTOMLEFT", 16, -8)
    scroll:SetSize(520, 320)

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(520, 320)
    scroll:SetScrollChild(content)

    local checkboxes = {}
    -- Recalculate vertical layout after the UI has actually rendered text.
    local function Relayout()
        local y = -2
        for _, cb in ipairs(checkboxes) do
            if cb:IsShown() then
                cb:ClearAllPoints()
                cb:SetPoint("TOPLEFT", 0, y)
                local h = cb.Text:GetStringHeight() or 14
                if h <= 0 then
                    cb.Text:SetText(cb.Text:GetText())
                    h = cb.Text:GetStringHeight() or 14
                end
                local step = math.max(22, math.floor(h + 6))
                y = y - step
            end
        end
        content:SetHeight(-y + 8)
    end

    local counter = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    counter:SetPoint("TOPLEFT", scroll, "BOTTOMLEFT", 0, -6)
    counter:SetText("")

    local btnAll = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btnAll:SetSize(100, 22)
    btnAll:SetText("Select all")
    btnAll:SetPoint("TOPLEFT", counter, "BOTTOMLEFT", 0, -6)

    local btnNone = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btnNone:SetSize(100, 22)
    btnNone:SetText("Select none")
    btnNone:SetPoint("LEFT", btnAll, "RIGHT", 8, 0)

    btnAll:SetScript("OnClick", function()
        local s = GetSettingsSafe()
        s.quoteSelectionsByLocale = s.quoteSelectionsByLocale or {}
        s.quoteSelectionsByLocale[currentCode] = s.quoteSelectionsByLocale[currentCode] or {}
        local sel = s.quoteSelectionsByLocale[currentCode]
        sel.__explicit = true
        local count = 0
        for _, cb in ipairs(checkboxes) do
            cb:SetChecked(true)
            local t = cb.Text:GetText() or ""
            sel[QID(t)] = true
            count = count + 1
        end
        counter:SetText(("Selected: %d"):format(count))
    end)

    btnNone:SetScript("OnClick", function()
        local s = GetSettingsSafe()
        s.quoteSelectionsByLocale = s.quoteSelectionsByLocale or {}
        s.quoteSelectionsByLocale[currentCode] = s.quoteSelectionsByLocale[currentCode] or {}
        local sel = s.quoteSelectionsByLocale[currentCode]
        sel.__explicit = true
        for k in pairs(sel) do if k ~= "__explicit" then sel[k] = nil end end
        for _, cb in ipairs(checkboxes) do cb:SetChecked(false) end
        counter:SetText(("Selected: %d / %d"):format(0, #checkboxes))
    end)

    local function LoadTemplatesFor(code)
        for _, cb in ipairs(checkboxes) do cb:Hide() end
        if wipe then wipe(checkboxes) else checkboxes = {} end

        local packs = _G.BRH_Locale and BRH_Locale._packs or {}
        local list = {}
        if packs[code] and type(packs[code].FUNNY_TEMPLATES) == "table" then
            list = packs[code].FUNNY_TEMPLATES
        elseif packs["enUS"] and type(packs["enUS"].FUNNY_TEMPLATES) == "table" then
            list = packs["enUS"].FUNNY_TEMPLATES
        end

        local s = GetSettingsSafe()
        s.quoteSelectionsByLocale = s.quoteSelectionsByLocale or {}
        s.quoteSelectionsByLocale[code] = s.quoteSelectionsByLocale[code] or {}
        local sel = s.quoteSelectionsByLocale[code]

        -- Determine defaulting behavior
        local explicit = sel.__explicit and true or false
        local hasQuoteKeys = false
        for k,v in pairs(sel) do
            if k ~= "__explicit" then hasQuoteKeys = true; break end
        end
        local defaultAll = not explicit and not hasQuoteKeys

        local totalCount = #list
        local y = -2
        local selectedCount = 0
        
        for i, text in ipairs(list) do
            local id = QID(text)
            local cb = CreateFrame("CheckButton", nil, content, "InterfaceOptionsCheckButtonTemplate")
            cb:SetPoint("TOPLEFT", 0, y)
            cb.Text:SetText(text)
            cb.Text:SetWidth(500)
            cb.Text:SetJustifyH("LEFT")
            cb:SetHitRectInsets(0, -420, 0, 0)

            -- Per-locale font adjustments for long CJK strings
            local isCJK = (code == "zhCN" or code == "zhTW")
            if isCJK then
                if SystemFont_Shadow_Small then
                    cb.Text:SetFontObject(SystemFont_Shadow_Small)
                elseif GameFontHighlightSmall then
                    cb.Text:SetFontObject(GameFontHighlightSmall)
                end
                cb.Text:SetTextColor(1, 0.82, 0)
            end
            cb.Text:SetWordWrap(true)
            cb.Text:SetNonSpaceWrap(true)
            cb.Text:SetWidth(500)

            local checked
            if defaultAll then
                checked = true
            else
                checked = sel[id] and true or false
            end

            cb:SetChecked(checked)
            if checked then selectedCount = selectedCount + 1 end

            -- FIXED: Capture ID in closure properly
            local templateID = id
            cb:SetScript("OnClick", function(self)
                local v = self:GetChecked()
                local s = GetSettingsSafe()
                s.quoteSelectionsByLocale = s.quoteSelectionsByLocale or {}
                s.quoteSelectionsByLocale[currentCode] = s.quoteSelectionsByLocale[currentCode] or {}
                local sel = s.quoteSelectionsByLocale[currentCode]
                
                -- Mark as explicitly modified
                sel.__explicit = true
                
                -- Save selection
                sel[templateID] = v and true or false
                
                -- Update counter
                local count = 0
                for _, checkbox in ipairs(checkboxes) do
                    if checkbox:GetChecked() then count = count + 1 end
                end
                counter:SetText(("Selected: %d / %d"):format(count, #checkboxes))
                
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            end)

            table.insert(checkboxes, cb)
            y = y - 24
        end
        
        content:SetHeight(-y + 8)
        counter:SetText(("Selected: %d / %d"):format(selectedCount, totalCount))
        Relayout()
        if C_Timer and C_Timer.After then C_Timer.After(0, Relayout) end
    end

    -- Initialize dropdown & content
    local langs = AvailableLangs()
    local function OnSelect(_, value)
        currentCode = value
        UIDropDownMenu_SetSelectedValue(drop, value)
        UIDropDownMenu_SetText(drop, value)
        LoadTemplatesFor(value)
        Relayout()
        if C_Timer and C_Timer.After then C_Timer.After(0, Relayout) end
    end

    UIDropDownMenu_Initialize(drop, function(self, level)
        local info = UIDropDownMenu_CreateInfo()
        info.func = OnSelect
        for _, code in ipairs(langs) do
            info.text = code
            info.arg1 = code
            info.value = code
            info.checked = (currentCode == code)
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    local defaultCode = BRH_Locale and BRH_Locale.SelectedCode and BRH_Locale:SelectedCode() or "enUS"
    currentCode = currentCode or defaultCode
    UIDropDownMenu_SetSelectedValue(drop, currentCode)
    UIDropDownMenu_SetText(drop, currentCode)
    LoadTemplatesFor(currentCode)

    panel:SetScript("OnShow", function()
        local code = currentCode or (BRH_Locale and BRH_Locale.SelectedCode and BRH_Locale:SelectedCode()) or "enUS"
        UIDropDownMenu_SetSelectedValue(drop, code)
        UIDropDownMenu_SetText(drop, code)
        LoadTemplatesFor(code)
        Relayout()
        if C_Timer and C_Timer.After then C_Timer.After(0, Relayout) end
    end)

    return panel
end

-- ===== Peepos Subpanel =====
local function CreatePeeposPanel()
    local panel = CreateFrame("Frame")
    panel:Hide()

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(PANEL_TITLE .. " - Peepos")

    local desc = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    desc:SetWidth(520)
    desc:SetJustifyH("LEFT")
    desc:SetText("Enable peepos and choose which icons BRH may use. Changes are saved per character.")

    -- forward declare so dropdown callbacks can call it
    local BuildCells
    -- Emote pack dropdown
    local packDrop = CreateFrame("Frame", "BRH_EmotePackDrop", panel, "UIDropDownMenuTemplate")
    packDrop:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", -16, -8)

    local function GetPackList()
        local list = {}
        local packs = _G.BRH_EmotePacks or {}
        for k,_ in pairs(packs) do table.insert(list, k) end
        table.sort(list)
        return list
    end

    local function GetSettingsSafeLocal()
        _G.BonusRollHistoryDB_Settings = _G.BonusRollHistoryDB_Settings or {}
        local key = (UnitName("player") or "Player") .. "-" .. (GetRealmName() or "Realm")
        _G.BonusRollHistoryDB_Settings[key] = _G.BonusRollHistoryDB_Settings[key] or {}
        return _G.BonusRollHistoryDB_Settings[key]
    end

    local currentPack = nil

    UIDropDownMenu_Initialize(packDrop, function(_, level)
        local packs = GetPackList()
        for _, name in ipairs(packs) do
            local info = UIDropDownMenu_CreateInfo()
            info.text, info.value = name, name
            info.func = function()
                local s = GetSettingsSafeLocal()
                s.peepoPack = name
                currentPack = name
                UIDropDownMenu_SetText(packDrop, name or "")
                BuildCells()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    -- Master toggle
    local cbEnable = CreateFrame("CheckButton", nil, panel, "InterfaceOptionsCheckButtonTemplate")
    cbEnable.Text:SetText("Show BRH peepos next to quotes")
    cbEnable:SetPoint("TOPLEFT", packDrop, "BOTTOMLEFT", 16, -8)
    cbEnable:SetScript("OnClick", function(self)
        BonusRollHistoryDB_Announce = BonusRollHistoryDB_Announce or { enabled=true, channel="SELF" }
        BonusRollHistoryDB_Announce.peeposEnabled = self:GetChecked() and true or false
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    end)

    -- Buttons: Select All / None
    local btnAll = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btnAll:SetSize(100, 22)
    btnAll:SetText("Select All")

    local btnNone = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btnNone:SetSize(100, 22)
    btnNone:SetText("Select None")

    btnAll:SetPoint("TOPLEFT", cbEnable, "BOTTOMLEFT", 0, -12)
    btnNone:SetPoint("LEFT", btnAll, "RIGHT", 8, 0)

    -- Scroll area with a 3-column grid of previews
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", btnAll, "BOTTOMLEFT", 0, -12)
    scroll:SetPoint("BOTTOMRIGHT", -30, 16)

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)

    local COLS = 3
    local CELL_W, CELL_H = 160, 46
    local PAD_X, PAD_Y = 8, 8

    local cells = {}

    function BuildCells()
        local packs = _G.BRH_EmotePacks or {}
        local s = GetSettingsSafeLocal()
        local packName = s.peepoPack or (next(packs) or "emotes")
        if not packs[packName] then
            packName = next(packs) or "emotes"
        end
        local list = packs[packName] or _G.BRH_Emotes or {}
        if type(list) ~= "table" then list = {} end
        s.peepoSelections = s.peepoSelections or {}
        local sel = s.peepoSelections

        local function TextureTag(name, px)
            px = px or 24
            local path = string.format("Interface/AddOns/BonusRollHistory/media/%s/%s.tga", packName, name)
            return string.format("|T%s:%d|t", path, px)
        end

        -- clear old cells
        for _, c in ipairs(cells) do c:Hide() end
        wipe(cells)

        local n = #list
        local rows = math.ceil(n / COLS)
        content:SetSize(COLS * (CELL_W + PAD_X), rows * (CELL_H + PAD_Y))

        for i, name in ipairs(list) do
            local row = math.floor((i-1)/COLS)
            local col = (i-1) % COLS

            local cell = CreateFrame("Frame", nil, content, "BackdropTemplate")
            cell:SetSize(CELL_W, CELL_H)
            cell:SetPoint("TOPLEFT", col * (CELL_W + PAD_X), -row * (CELL_H + PAD_Y))

            local preview = cell.preview or cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
            cell.preview = preview
            preview:SetPoint("TOPLEFT", 6, -6)
            preview:SetText(TextureTag(name, 24))

            local label = cell.label or cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            cell.label = label
            label:SetPoint("LEFT", preview, "RIGHT", 6, 0)
            local fullName = (name or ""):gsub("_", " ")
            local disp = fullName
            if #disp > 8 then disp = disp:sub(1, 8) .. ".." end
            label:SetText(disp)
            label:SetWordWrap(false)
            label:SetMaxLines(1)
            label:SetJustifyH("LEFT")
            label:SetWidth(96)
            label:HookScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(fullName, 1, 0.82, 0)
                GameTooltip:Show()
            end)
            label:HookScript("OnLeave", function() GameTooltip:Hide() end)

            local cb = cell.cb or CreateFrame("CheckButton", nil, cell, "InterfaceOptionsCheckButtonTemplate")
            cell.cb = cb
            cb:SetPoint("TOPRIGHT", -6, -6)
            if cb.Text then cb.Text:SetText("") cb.Text:Hide() end
            cb:SetSize(20, 20)
            cb:HookScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText("Use this emote", 1, 0.82, 0)
                GameTooltip:Show()
            end)
            cb:HookScript("OnLeave", function() GameTooltip:Hide() end)
            cell:EnableMouse(true)
            cell:HookScript("OnMouseDown", function() cb:Click() end)

            local function Refresh()
                cb:SetChecked(sel[packName .. ":" .. name] == true)
            end
            cb:SetScript("OnClick", function(self)
                local v = self:GetChecked()
                local key = packName .. ":" .. name
                if v then sel[key] = true else sel[key] = false end
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            end)

            Refresh()
            table.insert(cells, cell)
            cell:Show()
        end
    end

    btnAll:SetScript("OnClick", function()
        local s = GetSettingsSafeLocal()
        s.peepoSelections = s.peepoSelections or {}
        local packs = _G.BRH_EmotePacks or {}
        local packName = s.peepoPack or (next(packs) or "emotes")
        local list = packs[packName] or _G.BRH_Emotes or {}
        for _, name in ipairs(list) do s.peepoSelections[packName .. ":" .. name] = true end
        BuildCells()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    end)

    btnNone:SetScript("OnClick", function()
        local s = GetSettingsSafeLocal()
        s.peepoSelections = s.peepoSelections or {}
        local packs = _G.BRH_EmotePacks or {}
        local packName = s.peepoPack or (next(packs) or "emotes")
        local list = packs[packName] or _G.BRH_Emotes or {}
        for _, name in ipairs(list) do s.peepoSelections[packName .. ":" .. name] = false end
        BuildCells()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    end)

    panel:SetScript("OnShow", function()
        local s = GetSettingsSafeLocal()
        local packs = _G.BRH_EmotePacks or {}
        local packName = s.peepoPack or (next(packs) or "emotes")
        if not packs[packName] then packName = next(packs) or "emotes" end
        UIDropDownMenu_SetText(packDrop, packName or "")
        BonusRollHistoryDB_Announce = BonusRollHistoryDB_Announce or { enabled=true, channel="SELF" }
        if BonusRollHistoryDB_Announce.peeposEnabled == nil then BonusRollHistoryDB_Announce.peeposEnabled = false end
        cbEnable:SetChecked(BonusRollHistoryDB_Announce.peeposEnabled and true or false)
        BuildCells()
    end)

    return panel
end

-- ===== Announcements Subpanel =====
local function CreateAnnouncementsPanel()
    local panel = CreateFrame("Frame")
    panel:Hide()

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(PANEL_TITLE .. " - Announcements")

    local cbAnn = CreateFrame("CheckButton", nil, panel, "InterfaceOptionsCheckButtonTemplate")
    cbAnn.Text:SetText("Announce bonus roll results in chat")
    cbAnn:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -16)
    AttachTooltip(cbAnn, "Enable/disable announcements when you get a bonus roll result.")

    local drop = CreateFrame("Frame", "BRH_AnnounceChannelDrop_Settings", panel, "UIDropDownMenuTemplate")
    drop:SetPoint("TOPLEFT", cbAnn, "BOTTOMLEFT", -16, -8)
    AttachTooltip(drop, "Select the chat channel for announcements.")

    local function SetChannelText(v)
        local names = { RAID="Raid", GUILD="Guild", PARTY="Party", SAY="Say", SELF="Self", OFF="Off" }
        UIDropDownMenu_SetText(drop, names[v] or v)
    end

    UIDropDownMenu_Initialize(drop, function(_, level)
        local function add(text, val)
            local info = UIDropDownMenu_CreateInfo()
            info.text = text
            info.func = function()
                BonusRollHistoryDB_Announce = BonusRollHistoryDB_Announce or { enabled=true, channel="SELF" }
                if val == "OFF" then
                    BonusRollHistoryDB_Announce.enabled = false
                    cbAnn:SetChecked(false)
                else
                    BonusRollHistoryDB_Announce.enabled = true
                    BonusRollHistoryDB_Announce.channel = val
                    cbAnn:SetChecked(true)
                end
                SetChannelText(val)
            end
            UIDropDownMenu_AddButton(info, level)
        end
        add("Raid","RAID"); add("Guild","GUILD"); add("Party","PARTY"); add("Say","SAY"); add("Self","SELF"); add("Off","OFF")
    end)

    cbAnn:SetScript("OnClick", function(self)
        BonusRollHistoryDB_Announce = BonusRollHistoryDB_Announce or { enabled=true, channel="SELF" }
        BonusRollHistoryDB_Announce.enabled = self:GetChecked()
    end)

    panel:SetScript("OnShow", function()
        BonusRollHistoryDB_Announce = BonusRollHistoryDB_Announce or { enabled=true, channel="SELF" }
        cbAnn:SetChecked(BonusRollHistoryDB_Announce.enabled and true or false)
        SetChannelText(BonusRollHistoryDB_Announce.channel or "SELF")
    end)

    return panel
end

-- ===== Sync Subpanel =====
local function CreateSyncPanel()
    local panel = CreateFrame("Frame")
    panel:Hide()

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(PANEL_TITLE .. " - Sync")

    local cbAB = CreateFrame("CheckButton", nil, panel, "InterfaceOptionsCheckButtonTemplate")
    cbAB.Text:SetText("Auto-broadcast my stats")
    cbAB:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -16)
    AttachTooltip(cbAB, "Broadcast your stats on login and after bonus rolls (throttled).")
    cbAB:SetScript("OnClick", function(self)
        BonusRollHistoryDB_FailBoard = BonusRollHistoryDB_FailBoard or {}
        BonusRollHistoryDB_FailBoard.settings = BonusRollHistoryDB_FailBoard.settings or {}
        BonusRollHistoryDB_FailBoard.settings.autoBroadcast = self:GetChecked() and true or false
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    end)

    local cbAS = CreateFrame("CheckButton", nil, panel, "InterfaceOptionsCheckButtonTemplate")
    cbAS.Text:SetText("Auto-request guild stats on login")
    cbAS:SetPoint("TOPLEFT", cbAB, "BOTTOMLEFT", 0, -8)
    AttachTooltip(cbAS, "Automatically request stats from all guild members with BRH addon shortly after logging in. This helps keep your leaderboard up-to-date!")
    cbAS:SetScript("OnClick", function(self)
        local s = GetSettingsSafe()
        s.autoSyncLogin = self:GetChecked() and true or false
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    end)

    local throttle = CreateFrame("Slider", "BRH_SyncThrottleSlider_Settings", panel, "OptionsSliderTemplate")
    throttle:SetPoint("TOPLEFT", cbAS, "BOTTOMLEFT", 0, -18)
    throttle:SetMinMaxValues(1, 20)
    throttle:SetValueStep(1)
    throttle:SetObeyStepOnDrag(true)
    throttle:SetWidth(260)
    _G[throttle:GetName().."Low"]:SetText("1")
    _G[throttle:GetName().."High"]:SetText("20")
    _G[throttle:GetName().."Text"]:SetText("Sync throttle (entries/sec)")
    AttachTooltip(throttle, "Controls sync speed (default 4 entries/sec).")
    throttle:SetScript("OnValueChanged", function(self, value)
        local s = GetSettingsSafe()
        s.syncThrottle = math.max(1, math.min(20, math.floor(tonumber(value) or 4)))
        _G[self:GetName().."Text"]:SetText(("Sync throttle (entries/sec): %d"):format(s.syncThrottle))
    end)

    panel:SetScript("OnShow", function()
        BonusRollHistoryDB_FailBoard = BonusRollHistoryDB_FailBoard or {}
        BonusRollHistoryDB_FailBoard.settings = BonusRollHistoryDB_FailBoard.settings or {}
        cbAB:SetChecked(BonusRollHistoryDB_FailBoard.settings.autoBroadcast and true or false)

        local s = GetSettingsSafe()
        cbAS:SetChecked(s.autoSyncLogin and true or false)

        local v = tonumber(s.syncThrottle or 4) or 4
        v = math.max(1, math.min(20, v))
        throttle:SetValue(v)
        _G[throttle:GetName().."Text"]:SetText(("Sync throttle (entries/sec): %d"):format(v))
    end)

    return panel
end

-- ===== Registration (Settings API only) =====
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, event, addon)
    if addon ~= ADDON_NAME then return end
    if not Settings
        or not Settings.RegisterCanvasLayoutCategory
        or not Settings.RegisterCanvasLayoutSubcategory
        or not Settings.RegisterAddOnCategory
    then
        print("|cffff3333BRH Options: Settings API not available on this client.|r")
        return
    end

    local mainFrame = CreateParentPanel()
    local announceFrame = CreateAnnouncementsPanel()
    local syncFrame = CreateSyncPanel()
    local langFrame = CreateLanguagePanel()

    local category = Settings.RegisterCanvasLayoutCategory(mainFrame, PANEL_TITLE)
    Settings.RegisterCanvasLayoutSubcategory(category, announceFrame, "Announcements")
    Settings.RegisterCanvasLayoutSubcategory(category, syncFrame, "Sync")
    Settings.RegisterCanvasLayoutSubcategory(category, langFrame, "Language")
    Settings.RegisterAddOnCategory(category)

    local peepFrame = CreatePeeposPanel()
    Settings.RegisterCanvasLayoutSubcategory(category, peepFrame, "Peepos")

    local customFrame = CreateCustomizationPanel()
    Settings.RegisterCanvasLayoutSubcategory(category, customFrame, "Customization")
    
    self:UnregisterEvent("ADDON_LOADED")
end)