local addonName, ns = ...

ns.ADDON_NAME = addonName
ns.VERSION = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version"))
    or (GetAddOnMetadata and GetAddOnMetadata(addonName, "Version"))
    or "1.0.0"

ns.DEFAULTS = {
    enabled       = true,
    theme         = "blood",      -- "blood", "poison", "mix", or "cast"
    castColor     = "auto",       -- "auto", "holy", "celestial", "fire", "frost", "shadow", "nature", "crimson"
    includeDots   = false,
    scaleByDamage = true,
    enableDrips   = true,
    includePet    = false,
    playSound     = false,
    showMinimap   = true,
    minimapAngle  = 225,
    strata        = "TOOLTIP",    -- "TOOLTIP" (Front), "HIGH" (Mid), or "BACKGROUND" (Back)
    strataVersion = 2,
    maxOpacity    = 0.90,         -- 0.10 .. 1.00
    splatterSize  = 1.45,         -- 0.30 .. 2.00
    deadZone      = 0.20,         -- 0.00 .. 0.60
    duration      = 2.50,         -- 0.80 .. 4.00
    lang          = nil,          -- auto-detected via GetLocale() on first launch
    windowPos     = nil,
}

local function Clamp(value, minVal, maxVal)
    if value < minVal then
        return minVal
    elseif value > maxVal then
        return maxVal
    end
    return value
end
ns.Clamp = Clamp

function ns.Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffDC2626[Bloody Crit]|r " .. tostring(msg))
    end
end

local function ApplyDefaultsAndValidate(db)
    for k, v in pairs(ns.DEFAULTS) do
        if db[k] == nil then
            db[k] = v
        end
    end

    db.enabled       = db.enabled and true or false
    db.includeDots   = db.includeDots and true or false
    db.scaleByDamage = db.scaleByDamage and true or false
    db.enableDrips   = db.enableDrips and true or false
    db.includePet    = db.includePet and true or false
    db.playSound     = db.playSound and true or false
    db.showMinimap   = db.showMinimap and true or false
    db.minimapAngle  = tonumber(db.minimapAngle) or ns.DEFAULTS.minimapAngle

    -- Migrate legacy "light" theme key seamlessly to "cast"
    if db.theme == "light" then
        db.theme = "cast"
    end
    if db.theme ~= "blood" and db.theme ~= "poison" and db.theme ~= "mix" and db.theme ~= "cast" then
        db.theme = ns.DEFAULTS.theme
    end

    local validCastColors = {
        auto = true, holy = true, celestial = true, fire = true,
        frost = true, shadow = true, nature = true, crimson = true,
    }
    if not validCastColors[db.castColor] then
        db.castColor = ns.DEFAULTS.castColor
    end

    -- Migrate legacy strata defaults (BACKGROUND/LOW/FULLSCREEN) to TOOLTIP top-most foreground layer
    if (tonumber(db.strataVersion) or 0) < 2 then
        db.strata = "TOOLTIP"
        db.strataVersion = 2
    end
    if db.strata == "LOW" then
        db.strata = "HIGH"
    elseif db.strata == "FULLSCREEN" then
        db.strata = "TOOLTIP"
    end
    if db.strata ~= "TOOLTIP" and db.strata ~= "HIGH" and db.strata ~= "BACKGROUND" then
        db.strata = ns.DEFAULTS.strata
    end

    db.maxOpacity   = Clamp(tonumber(db.maxOpacity) or ns.DEFAULTS.maxOpacity, 0.10, 1.00)
    db.splatterSize = Clamp(tonumber(db.splatterSize) or ns.DEFAULTS.splatterSize, 0.30, 2.00)
    db.deadZone     = Clamp(tonumber(db.deadZone) or ns.DEFAULTS.deadZone, 0.00, 0.60)
    db.duration     = Clamp(tonumber(db.duration) or ns.DEFAULTS.duration, 0.80, 4.00)
end

function ns.ResetDefaults()
    if not ns.db then
        return
    end
    local currentLang = ns.db.lang
    for k, v in pairs(ns.DEFAULTS) do
        ns.db[k] = v
    end
    ns.db.lang = currentLang
    ns.db.windowPos = nil

    if ns.ApplyEngineSettings then
        ns.ApplyEngineSettings()
    end
    if ns.ResetDamageHistory then
        ns.ResetDamageHistory()
    end
    if ns.ResetUIPosition then
        ns.ResetUIPosition()
    end
    if ns.RefreshUIValues then
        ns.RefreshUIValues()
    end
    if ns.ApplyUITheme then
        ns.ApplyUITheme()
    end
    if ns.UpdateMinimapButton then
        ns.UpdateMinimapButton()
    end
    ns.Print(ns.L("MSG_RESET"))
end

function ns.CycleTheme(silent)
    local cur = (ns.db and ns.db.theme) or "blood"
    local nextTheme = (cur == "blood" and "poison")
        or (cur == "poison" and "mix")
        or (cur == "mix" and "cast")
        or "blood"
    return ns.SetTheme(nextTheme, silent)
end

local THEME_ALIASES = {
    blood       = "blood",
    sang        = "blood",
    poison      = "poison",
    venin       = "poison",
    venom       = "poison",
    mix         = "mix",
    mixte       = "mix",
    hybrid      = "mix",
    hybride     = "mix",
    cast        = "cast",
    caster      = "cast",
    light       = "cast",
    lumiere     = "cast",
    ["lumière"] = "cast",
    magic       = "cast",
    magie       = "cast",
}

local THEME_MESSAGES = {
    blood  = "MSG_THEME_BLOOD",
    poison = "MSG_THEME_POISON",
    mix    = "MSG_THEME_MIX",
    cast   = "MSG_THEME_CAST",
}

local CAST_COLOR_ALIASES = {
    auto        = "auto",
    classe      = "auto",
    class       = "auto",
    holy        = "holy",
    gold        = "holy",
    ["or"]      = "holy",
    lumiere     = "holy",
    ["lumière"] = "holy",
    light       = "holy",
    celestial   = "celestial",
    white       = "celestial",
    blanc       = "celestial",
    pure        = "celestial",
    fire        = "fire",
    feu         = "fire",
    orange      = "fire",
    fel         = "fire",
    warlock     = "fire",
    frost       = "frost",
    givre       = "frost",
    ice         = "frost",
    blue        = "frost",
    bleu        = "frost",
    shadow      = "shadow",
    ombre       = "shadow",
    violet      = "shadow",
    purple      = "shadow",
    arcane      = "shadow",
    nature      = "nature",
    green       = "nature",
    vert        = "nature",
    crimson     = "crimson",
    red         = "crimson",
    rouge       = "crimson",
    sang        = "crimson",
}

local CAST_COLOR_LABELS = {
    auto      = "CAST_COLOR_AUTO",
    holy      = "CAST_COLOR_HOLY",
    celestial = "CAST_COLOR_CELESTIAL",
    fire      = "CAST_COLOR_FIRE",
    frost     = "CAST_COLOR_FROST",
    shadow    = "CAST_COLOR_SHADOW",
    nature    = "CAST_COLOR_NATURE",
    crimson   = "CAST_COLOR_CRIMSON",
}

function ns.SetCastColor(color, silent)
    local normalized = color and CAST_COLOR_ALIASES[string.lower(color)] or nil
    if not normalized then
        return false
    end
    if ns.db then
        ns.db.castColor = normalized
    end
    if ns.ApplyUITheme then
        ns.ApplyUITheme()
    end
    if ns.RefreshUIValues then
        ns.RefreshUIValues()
    end
    if ns.UpdateMinimapButton then
        ns.UpdateMinimapButton()
    end
    if not silent then
        local colorName = ns.L(CAST_COLOR_LABELS[normalized] or "CAST_COLOR_AUTO")
        ns.Print(string.format(ns.L("MSG_CAST_COLOR_SET"), colorName))
    end
    return true
end

function ns.SetTheme(theme, silent)
    local normalized = theme and THEME_ALIASES[string.lower(theme)] or nil
    if not normalized then
        return false
    end
    if ns.db then
        ns.db.theme = normalized
    end
    if ns.ApplyUITheme then
        ns.ApplyUITheme()
    end
    if ns.RefreshUIValues then
        ns.RefreshUIValues()
    end
    if ns.UpdateMinimapButton then
        ns.UpdateMinimapButton()
    end
    if not silent then
        ns.Print(ns.L(THEME_MESSAGES[normalized]))
    end
    return true
end

function ns.SetEnabled(state, silent)
    if not ns.db then
        return
    end
    ns.db.enabled = state and true or false
    if ns.ApplyEngineSettings then
        ns.ApplyEngineSettings()
    end
    if ns.RefreshUIValues then
        ns.RefreshUIValues()
    end
    if ns.UpdateMinimapButton then
        ns.UpdateMinimapButton()
    end
    if not silent then
        ns.Print(ns.db.enabled and ns.L("MSG_ENABLED") or ns.L("MSG_DISABLED"))
    end
end

local function PrintSlashHelp()
    ns.Print(ns.L("MSG_HELP_HEADER"))
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(ns.L("MSG_HELP_OPEN"))
        DEFAULT_CHAT_FRAME:AddMessage(ns.L("MSG_HELP_TEST"))
        DEFAULT_CHAT_FRAME:AddMessage(ns.L("MSG_HELP_TOGGLE"))
        DEFAULT_CHAT_FRAME:AddMessage(ns.L("MSG_HELP_THEME"))
        DEFAULT_CHAT_FRAME:AddMessage(ns.L("MSG_HELP_MINIMAP"))
        DEFAULT_CHAT_FRAME:AddMessage(ns.L("MSG_HELP_LANG"))
    end
end

local function HandleSlashCommand(input)
    local trimmed = (input or ""):match("^%s*(.-)%s*$")
    if trimmed == "" then
        if ns.ToggleUI then
            ns.ToggleUI()
        end
        return
    end

    local cmd, arg = trimmed:match("^(%S+)%s*(.-)$")
    cmd = string.lower(cmd or "")
    arg = string.lower(arg or "")

    if cmd == "test" then
        if ns.TriggerTestCrit then
            ns.TriggerTestCrit()
        end
        ns.Print(ns.L("MSG_TEST"))
    elseif cmd == "toggle" then
        ns.SetEnabled(not (ns.db and ns.db.enabled))
    elseif cmd == "theme" then
        if not ns.SetTheme(arg) then
            ns.Print(ns.L("MSG_THEME_USAGE"))
        end
    elseif cmd == "color" or cmd == "couleur" then
        if not ns.SetCastColor(arg) then
            ns.Print(ns.L("MSG_CAST_COLOR_USAGE"))
        end
    elseif cmd == "blood" or cmd == "poison" or cmd == "mix" or cmd == "cast" or cmd == "caster" or cmd == "light" or cmd == "lumiere" then
        ns.SetTheme(cmd)
    elseif cmd == "minimap" then
        if ns.db then
            ns.db.showMinimap = not ns.db.showMinimap
            if ns.UpdateMinimapButton then
                ns.UpdateMinimapButton()
            end
            if ns.RefreshUIValues then
                ns.RefreshUIValues()
            end
            ns.Print(ns.db.showMinimap and ns.L("MSG_MINIMAP_SHOWN") or ns.L("MSG_MINIMAP_HIDDEN"))
        end
    elseif cmd == "lang" then
        if arg == "" then
            ns.ToggleLanguage()
        elseif not ns.SetLanguage(arg) then
            ns.Print(ns.L("MSG_LANG_USAGE"))
        end
    elseif cmd == "reset" then
        ns.ResetDefaults()
    else
        PrintSlashHelp()
    end
end

SLASH_BLOODYCRIT1 = "/bc"
SLASH_BLOODYCRIT2 = "/bloodycrit"
SlashCmdList["BLOODYCRIT"] = HandleSlashCommand

-- Addon bootstrap
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, event, loadedAddon)
    if event == "ADDON_LOADED" and loadedAddon == addonName then
        if type(BloodyCritDB) ~= "table" then
            BloodyCritDB = {}
        end
        ns.db = BloodyCritDB
        ApplyDefaultsAndValidate(ns.db)

        if ns.InitLocale then
            ns.InitLocale()
        end
        if ns.InitEngine then
            ns.InitEngine()
        end
        if ns.InitUI then
            ns.InitUI()
        end

        ns.Print(ns.L("MSG_LOADED"))
        self:UnregisterEvent("ADDON_LOADED")
    end
end)
