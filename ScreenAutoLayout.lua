-- ScreenAutoLayout: switches to the Edit Mode layout chosen for the screen in
-- use. One thing only: a screen (its physical resolution, e.g. 3440x1440) maps
-- to a layout name, and that layout is applied at login and when the
-- resolution changes. SavedVariables live on each machine, the layouts
-- themselves are account-wide on Blizzard's side.
--
-- Choices drawn from existing addons (DynamicUI, DeviceLayoutPreset):
-- - GetPhysicalScreenSize(), not GetScreenWidth/Height (those are UI units).
-- - Layouts are matched by name: their index shifts when one is added or deleted.
-- - EditModeManagerFrame:SelectLayout handles the preset layouts' offset;
--   C_EditMode.SetActiveLayout is the fallback.
-- - A layout change you make by hand is kept until the next login or screen change.

local ADDON = ...
local L = GetLocale() == "frFR" and {
    title = "ScreenAutoLayout",
    intro = "Choisis la disposition Edit Mode à utiliser sur cet écran. Elle s'appliquera toute seule à chaque connexion sur un écran de cette résolution.",
    screen = "Écran actuel : |cffffffff%s|r",
    active = "Disposition active : |cffffffff%s|r",
    pick = "Disposition pour cet écran",
    none = "Ne rien changer",
    known = "Écrans enregistrés",
    forget = "Oublier",
    noKnown = "Aucun pour l'instant.",
    switched = "Disposition |cffffffff%s|r appliquée pour l'écran %s.",
    missing = "La disposition |cffffffff%s|r prévue pour l'écran %s n'existe plus. /sal pour en choisir une autre.",
    unknown = "Écran %s sans disposition choisie. /sal pour en choisir une.",
    combat = "En combat : la disposition sera appliquée à la fin du combat.",
    saved = "Écran %s : %s.",
    noLayouts = "Les dispositions ne sont pas encore chargées.",
} or {
    title = "ScreenAutoLayout",
    intro = "Pick the Edit Mode layout to use on this screen. It will be applied by itself at every login on a screen with this resolution.",
    screen = "Current screen: |cffffffff%s|r",
    active = "Active layout: |cffffffff%s|r",
    pick = "Layout for this screen",
    none = "Don't change anything",
    known = "Saved screens",
    forget = "Forget",
    noKnown = "None yet.",
    switched = "Layout |cffffffff%s|r applied for screen %s.",
    missing = "Layout |cffffffff%s|r set for screen %s no longer exists. /sal to pick another one.",
    unknown = "Screen %s has no layout yet. /sal to pick one.",
    combat = "In combat: the layout will be applied when combat ends.",
    saved = "Screen %s: %s.",
    noLayouts = "Layouts are not loaded yet.",
}

local function Print(fmt, ...)
    print("|cff4fc3f7ScreenAutoLayout|r " .. fmt:format(...))
end

-- "3440x1440": the key a screen is saved under.
local function ScreenKey()
    local w, h = GetPhysicalScreenSize()
    return ("%dx%d"):format(w, h)
end

-- Every layout, presets included, in the order SelectLayout indexes them:
-- { index, name }. Empty until the client has loaded them.
local function Layouts()
    local out = {}
    if EditModeManagerFrame and EditModeManagerFrame.GetLayouts then
        for i, l in ipairs(EditModeManagerFrame:GetLayouts() or {}) do
            out[#out + 1] = { index = i, name = l.layoutName or ("#" .. i) }
        end
    end
    if #out == 0 and C_EditMode and C_EditMode.GetLayouts then
        -- Custom layouts only: the two presets (Modern, Classic) come first.
        local info = C_EditMode.GetLayouts()
        for k, l in pairs(info and info.layouts or {}) do
            if type(k) == "number" then out[#out + 1] = { index = k + 2, name = l.layoutName } end
        end
        table.sort(out, function(a, b) return a.index < b.index end)
    end
    return out
end

local function ActiveIndex()
    local info = C_EditMode and C_EditMode.GetLayouts and C_EditMode.GetLayouts()
    return info and info.activeLayout
end

local function ActiveName()
    local active = ActiveIndex()
    for _, l in ipairs(Layouts()) do
        if l.index == active then return l.name end
    end
    return "?"
end

local function Select(index)
    if EditModeManagerFrame and EditModeManagerFrame.SelectLayout then
        EditModeManagerFrame:SelectLayout(index)
    else
        C_EditMode.SetActiveLayout(index)
    end
end

-- Applies the layout saved for the current screen. Returns false while the
-- layouts are not loaded yet, true once it could decide.
local pendingCombat = false
local lastNotice
local function Apply()
    local key = ScreenKey()
    local wanted = ScreenAutoLayoutDB.screens[key]
    local layouts = Layouts()
    if #layouts == 0 then return false end

    if wanted == nil then
        if lastNotice ~= key then Print(L.unknown, key) end
        lastNotice = key
        return true
    end
    if wanted == false then return true end -- "don't change anything"

    for _, l in ipairs(layouts) do
        if l.name == wanted then
            if l.index == ActiveIndex() then return true end
            if InCombatLockdown() then
                if not pendingCombat then Print(L.combat) end
                pendingCombat = true
                return true
            end
            Select(l.index)
            Print(L.switched, wanted, key)
            return true
        end
    end
    if lastNotice ~= key then Print(L.missing, wanted, key) end
    lastNotice = key
    return true
end

-- Several events can land together (entering the world, layouts loaded,
-- resolution change): one Apply a moment after the last of them.
local scheduled = false
local function ScheduleApply()
    if scheduled then return end
    scheduled = true
    C_Timer.After(0.5, function()
        scheduled = false
        Apply()
    end)
end

-- Options panel ---------------------------------------------------------------

local panel = CreateFrame("Frame")
panel.name = L.title
local category

local function MakeText(parent, template, text)
    local fs = parent:CreateFontString(nil, "ARTWORK", template)
    fs:SetJustifyH("LEFT")
    if text then fs:SetText(text) end
    return fs
end

local title = MakeText(panel, "GameFontNormalLarge", L.title)
title:SetPoint("TOPLEFT", 16, -16)
local intro = MakeText(panel, "GameFontHighlight", L.intro)
intro:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
intro:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
local screenLine = MakeText(panel, "GameFontNormal")
screenLine:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -16)
local activeLine = MakeText(panel, "GameFontNormal")
activeLine:SetPoint("TOPLEFT", screenLine, "BOTTOMLEFT", 0, -6)
local pickTitle = MakeText(panel, "GameFontNormalLarge", L.pick)
pickTitle:SetPoint("TOPLEFT", activeLine, "BOTTOMLEFT", 0, -18)

local pool = {}
local function Button(i)
    local b = pool[i]
    if not b then
        b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        b:SetSize(260, 24)
        pool[i] = b
    end
    b:Show()
    return b
end

local Refresh
local function Choose(key, value, label)
    ScreenAutoLayoutDB.screens[key] = value
    lastNotice = nil
    Print(L.saved, key, label)
    Apply()
    Refresh()
end

-- The chosen layout's button is green, the others gold.
local function Paint(b, selected)
    b:GetFontString():SetTextColor(selected and 0.3 or 1, selected and 1 or 0.82, selected and 0.4 or 0)
end

function Refresh()
    if not panel:IsVisible() then return end
    for _, b in ipairs(pool) do b:Hide() end
    local key = ScreenKey()
    local wanted = ScreenAutoLayoutDB.screens[key]
    screenLine:SetFormattedText(L.screen, key)
    activeLine:SetFormattedText(L.active, ActiveName())

    local n, y = 0, -8
    local function Row(text, selected, onClick, x, anchor)
        n = n + 1
        local b = Button(n)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", anchor or pickTitle, "BOTTOMLEFT", x or 0, y)
        b:SetText(text)
        Paint(b, selected)
        b:SetScript("OnClick", onClick)
        return b
    end

    local layouts = Layouts()
    if #layouts == 0 then
        Row(L.noLayouts, false, function() Refresh() end)
        y = y - 28
    end
    for _, l in ipairs(layouts) do
        Row(l.name, wanted == l.name, function() Choose(key, l.name, l.name) end)
        y = y - 28
    end
    Row(L.none, wanted == false, function() Choose(key, false, L.none) end)
    y = y - 44

    -- Screens saved on this machine, to forget an old one.
    panel.knownTitle = panel.knownTitle or MakeText(panel, "GameFontNormalLarge", L.known)
    panel.knownTitle:ClearAllPoints()
    panel.knownTitle:SetPoint("TOPLEFT", pickTitle, "BOTTOMLEFT", 0, y)
    panel.knownLines = panel.knownLines or {}
    for _, fs in ipairs(panel.knownLines) do fs:Hide() end
    local keys = {}
    for k in pairs(ScreenAutoLayoutDB.screens) do keys[#keys + 1] = k end
    table.sort(keys)
    local line = 0
    local function Line(text, offset)
        line = line + 1
        local fs = panel.knownLines[line] or MakeText(panel, "GameFontHighlight")
        panel.knownLines[line] = fs
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", panel.knownTitle, "BOTTOMLEFT", 0, offset)
        fs:SetText(text)
        fs:Show()
    end
    if #keys == 0 then Line(L.noKnown, -10) end
    for i, k in ipairs(keys) do
        local v = ScreenAutoLayoutDB.screens[k]
        local offset = -10 - (i - 1) * 28
        Line(("%s  →  %s"):format(k, v == false and L.none or v), offset - 5)
        local b = Row(L.forget, false, function()
            ScreenAutoLayoutDB.screens[k] = nil
            lastNotice = nil
            Refresh()
        end, 300, panel.knownTitle)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", panel.knownTitle, "BOTTOMLEFT", 300, offset)
        b:SetWidth(100)
    end
end
panel:SetScript("OnShow", Refresh)

local function RegisterPanel()
    if Settings and Settings.RegisterCanvasLayoutCategory then
        category = Settings.RegisterCanvasLayoutCategory(panel, L.title)
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

local function OpenPanel()
    if category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(category:GetID())
    elseif InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(panel)
        InterfaceOptionsFrame_OpenToCategory(panel) -- the old frame needs it twice
    end
end

SLASH_SCREENAUTOLAYOUT1 = "/sal"
SLASH_SCREENAUTOLAYOUT2 = "/screenautolayout"
SlashCmdList.SCREENAUTOLAYOUT = function(msg)
    if (msg or ""):lower():match("debug") then
        local w, h = GetPhysicalScreenSize()
        Print("GetPhysicalScreenSize = %dx%d, activeLayout = %s, EditModeManagerFrame = %s",
            w, h, tostring(ActiveIndex()), tostring(EditModeManagerFrame ~= nil))
        for _, l in ipairs(Layouts()) do Print("  %d = %s", l.index, l.name) end
        Print("saved for this screen: %s", tostring(ScreenAutoLayoutDB.screens[ScreenKey()]))
        return
    end
    OpenPanel()
end

-- Events ----------------------------------------------------------------------

-- Layout changes are only followed until the first decision after login: past
-- that, EDIT_MODE_LAYOUTS_UPDATED is also what a manual change fires, and a
-- hand-picked layout must stay.
local settled = false
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
f:RegisterEvent("DISPLAY_SIZE_CHANGED")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        ScreenAutoLayoutDB = ScreenAutoLayoutDB or {}
        ScreenAutoLayoutDB.screens = ScreenAutoLayoutDB.screens or {}
        RegisterPanel()
    elseif event == "PLAYER_ENTERING_WORLD" then
        if not settled then settled = Apply() end
    elseif event == "EDIT_MODE_LAYOUTS_UPDATED" then
        if not settled then settled = Apply() end
        Refresh()
    elseif event == "DISPLAY_SIZE_CHANGED" then
        lastNotice = nil
        ScheduleApply()
        Refresh()
    elseif event == "PLAYER_REGEN_ENABLED" and pendingCombat then
        pendingCombat = false
        Apply()
    end
end)
