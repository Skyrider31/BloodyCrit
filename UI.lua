local _, ns = ...

local WHITE8X8    = "Interface\\Buttons\\WHITE8X8"
local ICON_BLOOD  = "Interface\\AddOns\\BloodyCrit\\Textures\\splatter_2.tga"
local ICON_POISON = "Interface\\AddOns\\BloodyCrit\\Textures\\poison_1.tga"
local ICON_CAST   = "Interface\\AddOns\\BloodyCrit\\Textures\\light_5.tga"

-- Modern Elevated Dark-Slate Surface Palette
local C = {
    BG_SHELL       = { 0.035, 0.043, 0.055, 0.96 }, -- #090B0E
    BG_SURFACE     = { 0.063, 0.078, 0.106, 0.96 }, -- #10141B
    BG_ELEVATED    = { 0.086, 0.106, 0.141, 1.00 }, -- #161B24
    BG_HOVER       = { 0.118, 0.145, 0.192, 1.00 }, -- #1E2531
    BG_TRACK       = { 0.047, 0.059, 0.078, 1.00 }, -- #0C0F14
    HAIRLINE       = { 0.125, 0.153, 0.200, 0.95 }, -- #202733
    SWITCH_OFF     = { 0.149, 0.176, 0.224, 1.00 }, -- #262D39
    TEXT           = { 0.898, 0.914, 0.941, 1.00 }, -- #E5E9F0
    TEXT_BRIGHT    = { 0.980, 0.984, 0.992, 1.00 }, -- #FAFBFD
    TEXT_MUTED     = { 0.569, 0.616, 0.690, 1.00 }, -- #919DB0
    STATUS_ON      = { 0.639, 0.902, 0.208, 1.00 }, -- #A3E635
    STATUS_ON_BG   = { 0.102, 0.180, 0.055, 0.95 },
    STATUS_OFF     = { 0.937, 0.267, 0.267, 1.00 }, -- #EF4444
    STATUS_OFF_BG  = { 0.200, 0.067, 0.078, 0.95 },
}

-- Dynamic Accent Palettes per Visual Style
local THEMES = {
    blood = {
        accent        = { 0.863, 0.149, 0.149, 1.00 }, -- #DC2626
        accentDark    = { 0.560, 0.098, 0.102, 1.00 }, -- #8F191A
        accentHover   = { 0.725, 0.110, 0.110, 1.00 }, -- #B91C1C
        accentPressed = { 0.440, 0.086, 0.090, 1.00 },
        accentBright  = { 0.988, 0.502, 0.502, 1.00 },
        accentSubtle  = { 0.180, 0.055, 0.063, 0.95 },
        border        = { 0.240, 0.098, 0.110, 1.00 },
        hex           = "DC2626",
    },
    poison = {
        accent        = { 0.639, 0.902, 0.208, 1.00 }, -- #A3E635
        accentDark    = { 0.282, 0.459, 0.055, 1.00 }, -- #48750E
        accentHover   = { 0.396, 0.639, 0.051, 1.00 }, -- #65A30D
        accentPressed = { 0.220, 0.353, 0.063, 1.00 },
        accentBright  = { 0.851, 0.976, 0.616, 1.00 }, -- #D9F99D
        accentSubtle  = { 0.110, 0.180, 0.051, 0.95 },
        border        = { 0.184, 0.278, 0.090, 1.00 },
        hex           = "A3E635",
    },
    mix = {
        accent        = { 0.290, 0.871, 0.502, 1.00 }, -- #4ADE80
        accentDark    = { 0.086, 0.396, 0.204, 1.00 }, -- #166534
        accentHover   = { 0.082, 0.502, 0.239, 1.00 }, -- #15803D
        accentPressed = { 0.075, 0.310, 0.165, 1.00 },
        accentBright  = { 0.733, 0.969, 0.816, 1.00 },
        accentSubtle  = { 0.078, 0.173, 0.114, 0.95 },
        border        = { 0.180, 0.235, 0.157, 1.00 },
        hex           = "4ADE80",
    },
    cast = {
        accent        = { 0.220, 0.741, 0.973, 1.00 }, -- #38BDF8
        accentDark    = { 0.016, 0.380, 0.588, 1.00 }, -- #046196
        accentHover   = { 0.008, 0.518, 0.780, 1.00 }, -- #0284C7
        accentPressed = { 0.047, 0.290, 0.431, 1.00 },
        accentBright  = { 0.992, 0.878, 0.320, 1.00 }, -- #FDE052
        accentSubtle  = { 0.051, 0.137, 0.204, 0.95 },
        border        = { 0.110, 0.240, 0.325, 1.00 },
        hex           = "38BDF8",
    },
}

local BACKDROP_1PX = {
    bgFile   = WHITE8X8,
    edgeFile = WHITE8X8,
    edgeSize = 1,
    insets   = { left = 1, right = 1, top = 1, bottom = 1 },
}

local configFrame
local minimapButton
local isRefreshing = false
local activeTab = 1 -- 1 = Display, 2 = Combat & Options
local localeUpdaters = {}
local valueUpdaters = {}
local themeUpdaters = {}

local function GetThemeKey()
    local key = ns.db and ns.db.theme
    if key == "light" then
        key = "cast"
    end
    if THEMES[key] then
        return key
    end
    return "blood"
end

local function GetCastClassRGB()
    if ns.GetPlayerClassCastAccent then
        local c = ns.GetPlayerClassCastAccent()
        if c and c[1] then
            return c[1], c[2], c[3]
        end
    end
    return 1.00, 0.89, 0.44
end

local function GetThemeByKey(key)
    if key == "cast" then
        local r, g, b = GetCastClassRGB()
        local hex = string.format("%02X%02X%02X",
            math.floor(r * 255 + 0.5),
            math.floor(g * 255 + 0.5),
            math.floor(b * 255 + 0.5)
        )
        return {
            accent        = { r, g, b, 1.00 },
            accentDark    = { r * 0.42, g * 0.42, b * 0.42, 1.00 },
            accentHover   = { r * 0.58, g * 0.58, b * 0.58, 1.00 },
            accentPressed = { r * 0.30, g * 0.30, b * 0.30, 1.00 },
            accentBright  = { math.min(1.0, r * 0.75 + 0.25), math.min(1.0, g * 0.75 + 0.25), math.min(1.0, b * 0.75 + 0.25), 1.00 },
            accentSubtle  = { r * 0.16, g * 0.16, b * 0.16, 0.95 },
            border        = { math.max(0.14, r * 0.40), math.max(0.14, g * 0.40), math.max(0.14, b * 0.40), 1.00 },
            hex           = hex,
        }
    end
    return THEMES[key] or THEMES.blood
end

local function GetTheme()
    return GetThemeByKey(GetThemeKey())
end

local function ApplyBackdrop(frame, bgColor, borderColor)
    frame:SetBackdrop(BACKDROP_1PX)
    frame:SetBackdropColor(bgColor[1], bgColor[2], bgColor[3], bgColor[4])
    frame:SetBackdropBorderColor(borderColor[1], borderColor[2], borderColor[3], borderColor[4])
end

local function SafeHookScript(widget, scriptName, fn)
    if widget:GetScript(scriptName) then
        widget:HookScript(scriptName, fn)
    else
        widget:SetScript(scriptName, fn)
    end
end

local function AttachTooltip(widget, getTitleKey, getBodyKey)
    SafeHookScript(widget, "OnEnter", function(self)
        local bodyKey = getBodyKey and getBodyKey()
        if not bodyKey then
            return
        end
        local th = GetTheme()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        if getTitleKey then
            GameTooltip:AddLine(ns.L(getTitleKey()), th.accent[1], th.accent[2], th.accent[3])
        end
        GameTooltip:AddLine(ns.L(bodyKey), C.TEXT[1], C.TEXT[2], C.TEXT[3], true)
        GameTooltip:Show()
    end)
    SafeHookScript(widget, "OnLeave", function()
        GameTooltip:Hide()
    end)
end

-- Modern Sliding Toggle Switch (34x18 pill track + sliding knob)
local function CreateSwitchVisual(parent)
    local track = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    track:SetSize(34, 18)
    ApplyBackdrop(track, C.SWITCH_OFF, C.HAIRLINE)

    local knob = track:CreateTexture(nil, "OVERLAY")
    knob:SetTexture(WHITE8X8)
    knob:SetSize(12, 12)
    knob:SetVertexColor(0.95, 0.96, 0.98, 1.0)

    local function SetChecked(checked)
        local th = GetTheme()
        knob:ClearAllPoints()
        if checked then
            track:SetBackdropColor(th.accentDark[1], th.accentDark[2], th.accentDark[3], 1.0)
            track:SetBackdropBorderColor(th.accent[1], th.accent[2], th.accent[3], 1.0)
            knob:SetPoint("RIGHT", track, "RIGHT", -3, 0)
            knob:SetVertexColor(1.0, 1.0, 1.0, 1.0)
        else
            track:SetBackdropColor(C.SWITCH_OFF[1], C.SWITCH_OFF[2], C.SWITCH_OFF[3], 1.0)
            track:SetBackdropBorderColor(C.HAIRLINE[1], C.HAIRLINE[2], C.HAIRLINE[3], 1.0)
            knob:SetPoint("LEFT", track, "LEFT", 3, 0)
            knob:SetVertexColor(0.65, 0.70, 0.78, 1.0)
        end
    end

    track.SetChecked = SetChecked
    return track
end

-- Compact Switch Card (used in 2-col bottom row on Display tab)
local function CreateSwitchCard(parent, width, labelKey, tipKey, dbKey, onToggle)
    local card = CreateFrame("Button", nil, parent, "BackdropTemplate")
    card:SetSize(width, 40)
    ApplyBackdrop(card, C.BG_SURFACE, C.HAIRLINE)

    local sw = CreateSwitchVisual(card)
    sw:SetPoint("RIGHT", card, "RIGHT", -10, 0)

    local label = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", card, "LEFT", 12, 0)
    label:SetPoint("RIGHT", sw, "LEFT", -8, 0)
    label:SetJustifyH("LEFT")
    label:SetTextColor(C.TEXT[1], C.TEXT[2], C.TEXT[3], 1.0)

    local function UpdateVisual()
        local checked = ns.db and ns.db[dbKey] and true or false
        sw.SetChecked(checked)
        if checked then
            card:SetBackdropBorderColor(GetTheme().border[1], GetTheme().border[2], GetTheme().border[3], 1.0)
        else
            card:SetBackdropBorderColor(C.HAIRLINE[1], C.HAIRLINE[2], C.HAIRLINE[3], 1.0)
        end
    end

    card:SetScript("OnEnter", function(self)
        self:SetBackdropColor(C.BG_ELEVATED[1], C.BG_ELEVATED[2], C.BG_ELEVATED[3], 1.0)
        label:SetTextColor(C.TEXT_BRIGHT[1], C.TEXT_BRIGHT[2], C.TEXT_BRIGHT[3], 1.0)
    end)
    card:SetScript("OnLeave", function(self)
        self:SetBackdropColor(C.BG_SURFACE[1], C.BG_SURFACE[2], C.BG_SURFACE[3], C.BG_SURFACE[4])
        label:SetTextColor(C.TEXT[1], C.TEXT[2], C.TEXT[3], 1.0)
    end)
    card:SetScript("OnClick", function()
        if not ns.db then
            return
        end
        ns.db[dbKey] = not ns.db[dbKey]
        UpdateVisual()
        if onToggle then
            onToggle(ns.db[dbKey])
        end
    end)

    AttachTooltip(card, function() return labelKey end, function() return tipKey end)
    table.insert(localeUpdaters, function() label:SetText(ns.L(labelKey)) end)
    table.insert(valueUpdaters, UpdateVisual)
    table.insert(themeUpdaters, UpdateVisual)

    return card
end

-- Modern Settings Row with Title + Subtitle + Sliding Switch (used on Combat tab)
local function CreateSettingsSwitchRow(parent, yOffset, labelKey, descKey, tipKey, dbKey, showDivider, onToggle)
    local row = CreateFrame("Button", nil, parent)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 1, yOffset)
    row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -1, yOffset)
    row:SetHeight(42)

    local hoverBg = row:CreateTexture(nil, "BACKGROUND")
    hoverBg:SetTexture(WHITE8X8)
    hoverBg:SetAllPoints(row)
    hoverBg:SetVertexColor(C.BG_ELEVATED[1], C.BG_ELEVATED[2], C.BG_ELEVATED[3], 0.0)

    local sw = CreateSwitchVisual(row)
    sw:SetPoint("RIGHT", row, "RIGHT", -14, 0)

    local title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    title:SetPoint("TOPLEFT", row, "TOPLEFT", 14, -7)
    title:SetPoint("RIGHT", sw, "LEFT", -10, 0)
    title:SetJustifyH("LEFT")
    title:SetTextColor(C.TEXT_BRIGHT[1], C.TEXT_BRIGHT[2], C.TEXT_BRIGHT[3], 1.0)

    local desc = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
    desc:SetPoint("RIGHT", sw, "LEFT", -10, 0)
    desc:SetJustifyH("LEFT")
    desc:SetTextColor(C.TEXT_MUTED[1], C.TEXT_MUTED[2], C.TEXT_MUTED[3], 1.0)

    if showDivider then
        local sep = row:CreateTexture(nil, "ARTWORK")
        sep:SetTexture(WHITE8X8)
        sep:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 14, 0)
        sep:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -14, 0)
        sep:SetHeight(1)
        sep:SetVertexColor(C.HAIRLINE[1], C.HAIRLINE[2], C.HAIRLINE[3], 0.55)
    end

    local function UpdateVisual()
        local checked = ns.db and ns.db[dbKey] and true or false
        sw.SetChecked(checked)
    end

    row:SetScript("OnEnter", function()
        hoverBg:SetVertexColor(C.BG_ELEVATED[1], C.BG_ELEVATED[2], C.BG_ELEVATED[3], 0.75)
    end)
    row:SetScript("OnLeave", function()
        hoverBg:SetVertexColor(C.BG_ELEVATED[1], C.BG_ELEVATED[2], C.BG_ELEVATED[3], 0.0)
    end)
    row:SetScript("OnClick", function()
        if not ns.db then
            return
        end
        ns.db[dbKey] = not ns.db[dbKey]
        UpdateVisual()
        if onToggle then
            onToggle(ns.db[dbKey])
        end
    end)

    AttachTooltip(row, function() return labelKey end, function() return tipKey end)
    table.insert(localeUpdaters, function()
        title:SetText(ns.L(labelKey))
        desc:SetText(ns.L(descKey))
    end)
    table.insert(valueUpdaters, UpdateVisual)
    table.insert(themeUpdaters, UpdateVisual)

    return row
end

-- Modern Slider with Readout Pill Badge
local function CreateModernSlider(parent, yOffset, labelKey, dbKey, minVal, maxVal, step, formatFn)
    local container = CreateFrame("Frame", nil, parent)
    container:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, yOffset)
    container:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -14, yOffset)
    container:SetHeight(36)

    local label = container:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -1)
    label:SetJustifyH("LEFT")
    label:SetTextColor(C.TEXT[1], C.TEXT[2], C.TEXT[3], 1.0)

    local pill = CreateFrame("Frame", nil, container, "BackdropTemplate")
    pill:SetSize(46, 16)
    pill:SetPoint("TOPRIGHT", container, "TOPRIGHT", 0, 1)
    ApplyBackdrop(pill, C.BG_TRACK, C.HAIRLINE)

    local valText = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    valText:SetPoint("CENTER", pill, "CENTER", 0, 0)

    local track = CreateFrame("Frame", nil, container, "BackdropTemplate")
    track:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -21)
    track:SetPoint("TOPRIGHT", container, "TOPRIGHT", 0, -21)
    track:SetHeight(6)
    ApplyBackdrop(track, C.BG_TRACK, C.HAIRLINE)

    local fillBar = track:CreateTexture(nil, "ARTWORK")
    fillBar:SetTexture(WHITE8X8)
    fillBar:SetPoint("TOPLEFT", track, "TOPLEFT", 1, -1)
    fillBar:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 1, 1)
    fillBar:SetWidth(1)

    local slider = CreateFrame("Slider", nil, container)
    slider:SetOrientation("HORIZONTAL")
    slider:SetPoint("TOPLEFT", track, "TOPLEFT", 0, 5)
    slider:SetPoint("BOTTOMRIGHT", track, "BOTTOMRIGHT", 0, -5)
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step)
    if slider.SetObeyStepOnDrag then
        slider:SetObeyStepOnDrag(true)
    end
    slider:EnableMouse(true)

    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(WHITE8X8)
    thumb:SetSize(10, 14)
    slider:SetThumbTexture(thumb)

    local function UpdateThemeColors()
        local th = GetTheme()
        valText:SetTextColor(th.accent[1], th.accent[2], th.accent[3], 1.0)
        pill:SetBackdropBorderColor(th.border[1], th.border[2], th.border[3], 0.85)
        fillBar:SetVertexColor(th.accent[1], th.accent[2], th.accent[3], 0.90)
        thumb:SetVertexColor(1.0, 1.0, 1.0, 1.0)
    end

    local function UpdateFill(val)
        local span = maxVal - minVal
        local pct = (span > 0) and ((val - minVal) / span) or 0
        if pct < 0 then
            pct = 0
        elseif pct > 1 then
            pct = 1
        end
        local trackW = track:GetWidth()
        if trackW and trackW > 2 then
            fillBar:SetWidth(math.max(1, (trackW - 2) * pct))
        end
        valText:SetText(formatFn(val))
    end

    slider:SetScript("OnValueChanged", function(_, rawVal)
        local snapped = math.floor((rawVal / step) + 0.5) * step
        snapped = ns.Clamp(snapped, minVal, maxVal)
        UpdateFill(snapped)
        if isRefreshing or not ns.db then
            return
        end
        ns.db[dbKey] = snapped
    end)

    slider:SetScript("OnEnter", function()
        local th = GetTheme()
        track:SetBackdropBorderColor(th.accent[1], th.accent[2], th.accent[3], 0.85)
        thumb:SetVertexColor(th.accentBright[1], th.accentBright[2], th.accentBright[3], 1.0)
    end)
    slider:SetScript("OnLeave", function()
        track:SetBackdropBorderColor(C.HAIRLINE[1], C.HAIRLINE[2], C.HAIRLINE[3], 1.0)
        thumb:SetVertexColor(1.0, 1.0, 1.0, 1.0)
    end)

    track:SetScript("OnSizeChanged", function()
        if ns.db and ns.db[dbKey] ~= nil then
            UpdateFill(ns.db[dbKey])
        end
    end)

    table.insert(localeUpdaters, function() label:SetText(ns.L(labelKey)) end)
    table.insert(valueUpdaters, function()
        local v = (ns.db and ns.db[dbKey]) or minVal
        slider:SetValue(v)
        UpdateFill(v)
    end)
    table.insert(themeUpdaters, UpdateThemeColors)

    return container
end

-- 4 Visual Style Cards with Miniature Preview Textures (Blood / Poison / Hybrid / Cast)
local function CreateStyleCardDeck(parent, yOffset)
    local deck = CreateFrame("Frame", nil, parent)
    deck:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, yOffset)
    deck:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -16, yOffset)
    deck:SetHeight(58)

    local defs = {
        { key = "blood",  labelKey = "THEME_BLOOD",  tipKey = "THEME_BLOOD_TIP" },
        { key = "poison", labelKey = "THEME_POISON", tipKey = "THEME_POISON_TIP" },
        { key = "mix",    labelKey = "THEME_MIX",    tipKey = "THEME_MIX_TIP" },
        { key = "cast",   labelKey = "THEME_CAST",   tipKey = "THEME_CAST_TIP" },
    }

    local cardW = 96
    local gap = 8
    local cards = {}

    local function UpdateCards()
        local activeKey = GetThemeKey()
        local cr, cg, cb = GetCastClassRGB()
        for i = 1, #cards do
            local card = cards[i]
            local th = GetThemeByKey(card.themeKey)
            local isSelected = (card.themeKey == activeKey)

            if card.themeKey == "cast" and card.iconMain then
                card.iconMain:SetVertexColor(cr, cg, cb, 1.0)
            end

            if isSelected then
                ApplyBackdrop(card, th.accentSubtle, th.accent)
                card.label:SetTextColor(C.TEXT_BRIGHT[1], C.TEXT_BRIGHT[2], C.TEXT_BRIGHT[3], 1.0)
                card.bar:SetVertexColor(th.accent[1], th.accent[2], th.accent[3], 1.0)
                card.bar:Show()
            else
                ApplyBackdrop(card, C.BG_SURFACE, C.HAIRLINE)
                card.label:SetTextColor(C.TEXT_MUTED[1], C.TEXT_MUTED[2], C.TEXT_MUTED[3], 1.0)
                card.bar:Hide()
            end
        end
    end

    for i = 1, #defs do
        local def = defs[i]
        local th = THEMES[def.key]
        local card = CreateFrame("Button", nil, deck, "BackdropTemplate")
        card.themeKey = def.key
        card:SetSize(cardW, 58)
        card:SetPoint("LEFT", deck, "LEFT", (i - 1) * (cardW + gap), 0)

        -- Active bottom highlight bar
        local bar = card:CreateTexture(nil, "OVERLAY")
        bar:SetTexture(WHITE8X8)
        bar:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 1)
        bar:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -1, 1)
        bar:SetHeight(2)
        card.bar = bar

        -- Real miniature icon preview inside each style card
        if def.key == "mix" then
            local i1 = card:CreateTexture(nil, "ARTWORK")
            i1:SetTexture(ICON_BLOOD)
            i1:SetSize(22, 22)
            i1:SetPoint("TOP", card, "TOP", -7, -7)

            local i2 = card:CreateTexture(nil, "ARTWORK", nil, 1)
            i2:SetTexture(ICON_POISON)
            i2:SetSize(20, 20)
            i2:SetPoint("TOP", card, "TOP", 7, -9)
            card.iconMain = i1
        else
            local icon = card:CreateTexture(nil, "ARTWORK")
            icon:SetSize(26, 26)
            icon:SetPoint("TOP", card, "TOP", 0, -6)
            if def.key == "poison" then
                icon:SetTexture(ICON_POISON)
            elseif def.key == "cast" then
                icon:SetTexture(ICON_CAST)
                icon:SetBlendMode("ADD")
                local cr, cg, cb = GetCastClassRGB()
                icon:SetVertexColor(cr, cg, cb, 1.0)
            else
                icon:SetTexture(ICON_BLOOD)
            end
            card.iconMain = icon
        end

        local label = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("BOTTOM", card, "BOTTOM", 0, 7)
        card.label = label

        card:SetScript("OnEnter", function(self)
            if GetThemeKey() ~= self.themeKey then
                local hth = GetThemeByKey(self.themeKey)
                self:SetBackdropColor(C.BG_ELEVATED[1], C.BG_ELEVATED[2], C.BG_ELEVATED[3], 1.0)
                self:SetBackdropBorderColor(hth.accent[1], hth.accent[2], hth.accent[3], 0.75)
                self.label:SetTextColor(C.TEXT_BRIGHT[1], C.TEXT_BRIGHT[2], C.TEXT_BRIGHT[3], 1.0)
            end
        end)
        card:SetScript("OnLeave", UpdateCards)
        card:SetScript("OnClick", function(self)
            if ns.SetTheme then
                ns.SetTheme(self.themeKey, true)
            end
        end)

        AttachTooltip(card, function() return def.labelKey end, function() return def.tipKey end)
        table.insert(localeUpdaters, function() label:SetText(ns.L(def.labelKey)) end)
        table.insert(cards, card)
    end

    table.insert(valueUpdaters, UpdateCards)
    table.insert(themeUpdaters, UpdateCards)

    return deck
end

-- Modern Button (Primary CTA or Secondary Ghost)
local function CreateModernButton(parent, width, height, isPrimary)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width, height)

    local text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("CENTER", btn, "CENTER", 0, 0)
    if isPrimary then
        text:SetTextColor(C.TEXT_BRIGHT[1], C.TEXT_BRIGHT[2], C.TEXT_BRIGHT[3], 1.0)
    else
        text:SetTextColor(C.TEXT[1], C.TEXT[2], C.TEXT[3], 1.0)
    end
    btn.label = text

    local function GetColors()
        local th = GetTheme()
        if isPrimary then
            return th.accentDark, th.accentHover, th.accentPressed, th.accent, th.accentBright
        end
        return C.BG_SURFACE, C.BG_ELEVATED, C.BG_TRACK, C.HAIRLINE, th.accent
    end

    local function ApplyNormal()
        local bgN, _, _, bdN = GetColors()
        ApplyBackdrop(btn, bgN, bdN)
    end

    ApplyNormal()

    btn:SetScript("OnEnter", function(self)
        local _, bgH, _, _, bdH = GetColors()
        self:SetBackdropColor(bgH[1], bgH[2], bgH[3], bgH[4])
        self:SetBackdropBorderColor(bdH[1], bdH[2], bdH[3], bdH[4])
    end)
    btn:SetScript("OnLeave", ApplyNormal)
    btn:SetScript("OnMouseDown", function(self)
        local _, _, bgP = GetColors()
        self:SetBackdropColor(bgP[1], bgP[2], bgP[3], bgP[4])
    end)
    btn:SetScript("OnMouseUp", function(self)
        if self:IsMouseOver() then
            local _, bgH = GetColors()
            self:SetBackdropColor(bgH[1], bgH[2], bgH[3], bgH[4])
        else
            ApplyNormal()
        end
    end)

    table.insert(themeUpdaters, ApplyNormal)
    return btn
end

-- Compact Segmented Strata Row (inside Combat & Options tab)
local function CreateStrataRow(parent, yOffset)
    local row = CreateFrame("Frame", nil, parent)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, yOffset)
    row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -14, yOffset)
    row:SetHeight(40)
    row:EnableMouse(true)

    local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", row, "LEFT", 0, 0)
    label:SetTextColor(C.TEXT[1], C.TEXT[2], C.TEXT[3], 1.0)

    local tray = CreateFrame("Frame", nil, row, "BackdropTemplate")
    tray:SetSize(230, 24)
    tray:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    ApplyBackdrop(tray, C.BG_TRACK, C.HAIRLINE)

    local strataButtons = {}
    local strataSpecs = {
        { key = "TOOLTIP",    labelKey = "STRATA_FRONT" },
        { key = "HIGH",       labelKey = "STRATA_MID" },
        { key = "BACKGROUND", labelKey = "STRATA_BACKGROUND" },
    }

    local function UpdateButtons()
        local th = GetTheme()
        local current = (ns.db and ns.db.strata) or "TOOLTIP"
        for i = 1, #strataButtons do
            local entry = strataButtons[i]
            local isSel = (current == entry.key)
            ApplyBackdrop(entry.btn, isSel and th.accentDark or C.BG_TRACK, isSel and th.accent or C.BG_TRACK)
            entry.lbl:SetTextColor(
                isSel and C.TEXT_BRIGHT[1] or C.TEXT_MUTED[1],
                isSel and C.TEXT_BRIGHT[2] or C.TEXT_MUTED[2],
                isSel and C.TEXT_BRIGHT[3] or C.TEXT_MUTED[3],
                1.0
            )
        end
    end

    for i = 1, #strataSpecs do
        local spec = strataSpecs[i]
        local btn = CreateFrame("Button", nil, tray, "BackdropTemplate")
        btn:SetSize(74, 20)
        btn:SetPoint("LEFT", tray, "LEFT", 2 + (i - 1) * 76, 0)
        local lbl = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("CENTER")
        btn:SetScript("OnClick", function()
            if ns.db then
                ns.db.strata = spec.key
                ns.db.strataVersion = 2
                if ns.ApplyEngineSettings then ns.ApplyEngineSettings() end
                UpdateButtons()
            end
        end)
        AttachTooltip(btn, function() return "OPT_STRATA" end, function() return "OPT_STRATA_TIP" end)
        strataButtons[i] = { key = spec.key, labelKey = spec.labelKey, btn = btn, lbl = lbl }
    end

    AttachTooltip(row, function() return "OPT_STRATA" end, function() return "OPT_STRATA_TIP" end)

    table.insert(localeUpdaters, function()
        label:SetText(ns.L("OPT_STRATA"))
        for i = 1, #strataButtons do
            strataButtons[i].lbl:SetText(ns.L(strataButtons[i].labelKey))
        end
    end)
    table.insert(valueUpdaters, UpdateButtons)
    table.insert(themeUpdaters, UpdateButtons)

    return row
end

local function RestorePosition(frame)
    frame:ClearAllPoints()
    local pos = ns.db and ns.db.windowPos
    if pos and pos.point and pos.relPoint and pos.x and pos.y then
        frame:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

local function BuildConfigFrame()
    local frame = CreateFrame("Frame", "BloodyCritConfigFrame", UIParent, "BackdropTemplate")
    frame:SetSize(440, 456)
    frame:SetFrameStrata("TOOLTIP")
    frame:SetFrameLevel(900)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if ns.db then
            local point, _, relPoint, x, y = self:GetPoint()
            ns.db.windowPos = { point = point, relPoint = relPoint, x = x, y = y }
        end
    end)

    ApplyBackdrop(frame, C.BG_SHELL, C.HAIRLINE)
    RestorePosition(frame)
    frame:Hide()
    table.insert(UISpecialFrames, "BloodyCritConfigFrame")

    -- Top 2px glowing accent strip
    local topAccentLeft = frame:CreateTexture(nil, "OVERLAY")
    topAccentLeft:SetTexture(WHITE8X8)
    topAccentLeft:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    topAccentLeft:SetPoint("TOPRIGHT", frame, "TOP", 0, -1)
    topAccentLeft:SetHeight(2)

    local topAccentRight = frame:CreateTexture(nil, "OVERLAY")
    topAccentRight:SetTexture(WHITE8X8)
    topAccentRight:SetPoint("TOPLEFT", frame, "TOP", 0, -1)
    topAccentRight:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
    topAccentRight:SetHeight(2)

    -- Modern Header (52px)
    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -3)
    header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -3)
    header:SetHeight(50)

    -- Header Icon Badge (28x28)
    local badge = CreateFrame("Frame", nil, header, "BackdropTemplate")
    badge:SetSize(28, 28)
    badge:SetPoint("LEFT", header, "LEFT", 15, 0)
    ApplyBackdrop(badge, C.BG_SURFACE, C.HAIRLINE)

    local badgeIcon = badge:CreateTexture(nil, "ARTWORK")
    badgeIcon:SetSize(20, 20)
    badgeIcon:SetPoint("CENTER")

    local titleText = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    titleText:SetPoint("LEFT", badge, "RIGHT", 10, 0)
    titleText:SetTextColor(C.TEXT_BRIGHT[1], C.TEXT_BRIGHT[2], C.TEXT_BRIGHT[3], 1.0)

    -- Clickable live status pill (ACTIF / PAUSE)
    local statusPill = CreateFrame("Button", nil, header, "BackdropTemplate")
    statusPill:SetSize(64, 20)
    statusPill:SetPoint("LEFT", titleText, "RIGHT", 10, 0)

    local statusDot = statusPill:CreateTexture(nil, "OVERLAY")
    statusDot:SetTexture(WHITE8X8)
    statusDot:SetSize(6, 6)
    statusDot:SetPoint("LEFT", statusPill, "LEFT", 7, 0)

    local statusText = statusPill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusText:SetPoint("LEFT", statusDot, "RIGHT", 5, 0)

    local function UpdateStatusPill()
        local enabled = ns.db and ns.db.enabled and true or false
        if enabled then
            ApplyBackdrop(statusPill, C.STATUS_ON_BG, C.STATUS_ON)
            statusDot:SetVertexColor(C.STATUS_ON[1], C.STATUS_ON[2], C.STATUS_ON[3], 1.0)
            statusText:SetTextColor(C.STATUS_ON[1], C.STATUS_ON[2], C.STATUS_ON[3], 1.0)
            statusText:SetText(ns.L("STATUS_ACTIVE"))
        else
            ApplyBackdrop(statusPill, C.STATUS_OFF_BG, C.STATUS_OFF)
            statusDot:SetVertexColor(C.STATUS_OFF[1], C.STATUS_OFF[2], C.STATUS_OFF[3], 1.0)
            statusText:SetTextColor(C.STATUS_OFF[1], C.STATUS_OFF[2], C.STATUS_OFF[3], 1.0)
            statusText:SetText(ns.L("STATUS_PAUSED"))
        end
    end

    statusPill:SetScript("OnClick", function()
        if ns.SetEnabled and ns.db then
            ns.SetEnabled(not ns.db.enabled, true)
        end
    end)
    AttachTooltip(statusPill, function() return "OPT_ENABLED" end, function() return "STATUS_TOGGLE_TIP" end)
    table.insert(valueUpdaters, UpdateStatusPill)
    table.insert(localeUpdaters, UpdateStatusPill)

    -- Ghost Close Button (×)
    local closeBtn = CreateFrame("Button", nil, header, "BackdropTemplate")
    closeBtn:SetSize(24, 24)
    closeBtn:SetPoint("RIGHT", header, "RIGHT", -15, 0)
    ApplyBackdrop(closeBtn, { 0, 0, 0, 0 }, { 0, 0, 0, 0 })

    local closeGlyph = closeBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    closeGlyph:SetPoint("CENTER", closeBtn, "CENTER", 0, 1)
    closeGlyph:SetText("×")
    closeGlyph:SetTextColor(C.TEXT_MUTED[1], C.TEXT_MUTED[2], C.TEXT_MUTED[3], 1.0)

    closeBtn:SetScript("OnEnter", function(self)
        local th = GetTheme()
        ApplyBackdrop(self, th.accentDark, th.accent)
        closeGlyph:SetTextColor(1, 1, 1, 1)
    end)
    closeBtn:SetScript("OnLeave", function(self)
        ApplyBackdrop(self, { 0, 0, 0, 0 }, { 0, 0, 0, 0 })
        closeGlyph:SetTextColor(C.TEXT_MUTED[1], C.TEXT_MUTED[2], C.TEXT_MUTED[3], 1.0)
    end)
    closeBtn:SetScript("OnClick", function() frame:Hide() end)
    AttachTooltip(closeBtn, nil, function() return "BTN_CLOSE_TIP" end)

    -- Minimal Language Pill (FR / EN)
    local langBtn = CreateFrame("Button", nil, header, "BackdropTemplate")
    langBtn:SetSize(54, 24)
    langBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
    ApplyBackdrop(langBtn, C.BG_SURFACE, C.HAIRLINE)

    local langText = langBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    langText:SetPoint("CENTER")

    local function UpdateLangBadge()
        local cur = ns.GetLanguage()
        local hex = GetTheme().hex
        if cur == "fr" then
            langText:SetText("|cff" .. hex .. "FR|r |cff475569/|r |cff919DB0EN|r")
        else
            langText:SetText("|cff919DB0FR|r |cff475569/|r |cff" .. hex .. "EN|r")
        end
    end

    langBtn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(C.BG_ELEVATED[1], C.BG_ELEVATED[2], C.BG_ELEVATED[3], 1.0)
        self:SetBackdropBorderColor(GetTheme().accent[1], GetTheme().accent[2], GetTheme().accent[3], 0.8)
    end)
    langBtn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(C.BG_SURFACE[1], C.BG_SURFACE[2], C.BG_SURFACE[3], C.BG_SURFACE[4])
        self:SetBackdropBorderColor(C.HAIRLINE[1], C.HAIRLINE[2], C.HAIRLINE[3], 1.0)
    end)
    langBtn:SetScript("OnClick", function() ns.ToggleLanguage(true) end)
    AttachTooltip(langBtn, nil, function() return "BTN_LANG_TIP" end)

    table.insert(localeUpdaters, function()
        titleText:SetText(ns.L("ADDON_TITLE"))
        UpdateLangBadge()
    end)

    -- Subtle Header Hairline
    local hdrSep = frame:CreateTexture(nil, "ARTWORK")
    hdrSep:SetTexture(WHITE8X8)
    hdrSep:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, 0)
    hdrSep:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, 0)
    hdrSep:SetHeight(1)
    hdrSep:SetVertexColor(C.HAIRLINE[1], C.HAIRLINE[2], C.HAIRLINE[3], 0.8)

    -- Visual Style 4-Card Deck
    CreateStyleCardDeck(frame, -64)

    -- Compact Cast Color Swatch Bar (shown only when Cast mode is active)
    local castColorBar = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    castColorBar:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -130)
    castColorBar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -130)
    castColorBar:SetHeight(34)
    ApplyBackdrop(castColorBar, C.BG_SURFACE, C.HAIRLINE)
    castColorBar:Hide()

    local ccLabel = castColorBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ccLabel:SetPoint("LEFT", castColorBar, "LEFT", 12, 0)
    ccLabel:SetTextColor(C.TEXT[1], C.TEXT[2], C.TEXT[3], 1.0)

    local ccAutoBtn = CreateFrame("Button", nil, castColorBar, "BackdropTemplate")
    ccAutoBtn:SetSize(48, 22)
    ccAutoBtn:SetPoint("RIGHT", castColorBar, "RIGHT", -222, 0)
    local ccAutoLbl = ccAutoBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ccAutoLbl:SetPoint("CENTER")

    local SWATCH_SPECS = {
        { key = "holy",      labelKey = "CAST_COLOR_HOLY",      rgb = { 1.00, 0.89, 0.38 } },
        { key = "celestial", labelKey = "CAST_COLOR_CELESTIAL", rgb = { 0.96, 0.97, 1.00 } },
        { key = "fire",      labelKey = "CAST_COLOR_FIRE",      rgb = { 1.00, 0.46, 0.12 } },
        { key = "frost",     labelKey = "CAST_COLOR_FROST",     rgb = { 0.24, 0.78, 1.00 } },
        { key = "shadow",    labelKey = "CAST_COLOR_SHADOW",    rgb = { 0.72, 0.34, 1.00 } },
        { key = "nature",    labelKey = "CAST_COLOR_NATURE",    rgb = { 0.56, 0.94, 0.26 } },
        { key = "crimson",   labelKey = "CAST_COLOR_CRIMSON",   rgb = { 1.00, 0.24, 0.30 } },
    }
    local swatchButtons = {}

    local function UpdateCastColorBar()
        local cur = (ns.db and ns.db.castColor) or "auto"
        local th = GetTheme()
        local isAuto = (cur == "auto")
        ApplyBackdrop(ccAutoBtn, isAuto and th.accentDark or C.BG_TRACK, isAuto and th.accent or C.HAIRLINE)
        ccAutoLbl:SetTextColor(
            isAuto and C.TEXT_BRIGHT[1] or C.TEXT_MUTED[1],
            isAuto and C.TEXT_BRIGHT[2] or C.TEXT_MUTED[2],
            isAuto and C.TEXT_BRIGHT[3] or C.TEXT_MUTED[3],
            1.0
        )
        for i = 1, #swatchButtons do
            local entry = swatchButtons[i]
            local isSel = (cur == entry.key)
            if isSel then
                ApplyBackdrop(entry.btn, C.BG_ELEVATED, { 1.0, 1.0, 1.0, 1.0 })
            else
                ApplyBackdrop(entry.btn, C.BG_TRACK, C.HAIRLINE)
            end
            entry.fill:SetVertexColor(entry.rgb[1], entry.rgb[2], entry.rgb[3], isSel and 1.0 or 0.82)
        end
    end

    ccAutoBtn:SetScript("OnClick", function()
        if ns.SetCastColor then
            ns.SetCastColor("auto", true)
        end
        if ns.TriggerTestCrit then
            ns.TriggerTestCrit()
        end
    end)
    AttachTooltip(ccAutoBtn, function() return "CAST_COLOR_AUTO" end, function() return "CAST_COLOR_AUTO_TIP" end)

    for i = 1, #SWATCH_SPECS do
        local spec = SWATCH_SPECS[i]
        local swBtn = CreateFrame("Button", nil, castColorBar, "BackdropTemplate")
        swBtn:SetSize(24, 22)
        swBtn:SetPoint("RIGHT", castColorBar, "RIGHT", -12 - (#SWATCH_SPECS - i) * 30, 0)

        local fill = swBtn:CreateTexture(nil, "ARTWORK")
        fill:SetTexture(WHITE8X8)
        fill:SetPoint("TOPLEFT", swBtn, "TOPLEFT", 3, -3)
        fill:SetPoint("BOTTOMRIGHT", swBtn, "BOTTOMRIGHT", -3, 3)

        swBtn:SetScript("OnClick", function()
            if ns.SetCastColor then
                ns.SetCastColor(spec.key, true)
            end
            if ns.TriggerTestCrit then
                ns.TriggerTestCrit()
            end
        end)
        swBtn:SetScript("OnEnter", function(self)
            self:SetBackdropBorderColor(1, 1, 1, 0.9)
        end)
        swBtn:SetScript("OnLeave", function()
            UpdateCastColorBar()
        end)
        AttachTooltip(swBtn, nil, function() return spec.labelKey end)
        swatchButtons[i] = { key = spec.key, rgb = spec.rgb, btn = swBtn, fill = fill }
    end

    table.insert(localeUpdaters, function()
        ccLabel:SetText(ns.L("CAST_COLOR_LABEL"))
        ccAutoLbl:SetText(ns.L("CAST_COLOR_AUTO"))
    end)
    table.insert(valueUpdaters, UpdateCastColorBar)
    table.insert(themeUpdaters, UpdateCastColorBar)

    -- Segmented 2-Tab Navigation Bar
    local tabTray = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    tabTray:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -132)
    tabTray:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -132)
    tabTray:SetHeight(28)
    ApplyBackdrop(tabTray, C.BG_TRACK, C.HAIRLINE)

    local tabBtn1 = CreateFrame("Button", nil, tabTray, "BackdropTemplate")
    tabBtn1:SetSize(201, 22)
    tabBtn1:SetPoint("LEFT", tabTray, "LEFT", 3, 0)
    local tabLbl1 = tabBtn1:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tabLbl1:SetPoint("CENTER")

    local tabBtn2 = CreateFrame("Button", nil, tabTray, "BackdropTemplate")
    tabBtn2:SetSize(201, 22)
    tabBtn2:SetPoint("RIGHT", tabTray, "RIGHT", -3, 0)
    local tabLbl2 = tabBtn2:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tabLbl2:SetPoint("CENTER")

    -- Tab 1 Container: Display & Physics
    local tabPage1 = CreateFrame("Frame", nil, frame)
    tabPage1:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -170)
    tabPage1:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -170)
    tabPage1:SetHeight(224)

    local sliderCard = CreateFrame("Frame", nil, tabPage1, "BackdropTemplate")
    sliderCard:SetPoint("TOPLEFT", tabPage1, "TOPLEFT", 0, 0)
    sliderCard:SetPoint("TOPRIGHT", tabPage1, "TOPRIGHT", 0, 0)
    sliderCard:SetHeight(170)
    ApplyBackdrop(sliderCard, C.BG_SURFACE, C.HAIRLINE)

    CreateModernSlider(sliderCard, -12,  "SLIDER_OPACITY",  "maxOpacity",   0.10, 1.00, 0.01, function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end)
    CreateModernSlider(sliderCard, -51,  "SLIDER_SIZE",     "splatterSize", 0.30, 2.00, 0.05, function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end)
    CreateModernSlider(sliderCard, -90,  "SLIDER_DEADZONE", "deadZone",     0.00, 0.60, 0.01, function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end)
    CreateModernSlider(sliderCard, -129, "SLIDER_DURATION", "duration",     0.80, 4.00, 0.10, function(v) return string.format("%.1fs", v) end)

    local dripCard = CreateSwitchCard(tabPage1, 200, "OPT_DRIPS", "OPT_DRIPS_TIP", "enableDrips")
    dripCard:SetPoint("BOTTOMLEFT", tabPage1, "BOTTOMLEFT", 0, 4)

    local scaleCard = CreateSwitchCard(tabPage1, 200, "OPT_SCALE_DAMAGE", "OPT_SCALE_DAMAGE_TIP", "scaleByDamage")
    scaleCard:SetPoint("BOTTOMRIGHT", tabPage1, "BOTTOMRIGHT", 0, 4)

    -- Tab 2 Container: Combat & Options
    local tabPage2 = CreateFrame("Frame", nil, frame)
    tabPage2:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -170)
    tabPage2:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -170)
    tabPage2:SetHeight(224)
    tabPage2:Hide()

    local optsCard = CreateFrame("Frame", nil, tabPage2, "BackdropTemplate")
    optsCard:SetPoint("TOPLEFT", tabPage2, "TOPLEFT", 0, 0)
    optsCard:SetPoint("TOPRIGHT", tabPage2, "TOPRIGHT", 0, 0)
    optsCard:SetHeight(214)
    ApplyBackdrop(optsCard, C.BG_SURFACE, C.HAIRLINE)

    CreateSettingsSwitchRow(optsCard, -2,   "OPT_INCLUDE_DOTS", "OPT_INCLUDE_DOTS_DESC", "OPT_INCLUDE_DOTS_TIP", "includeDots", true)
    CreateSettingsSwitchRow(optsCard, -44,  "OPT_INCLUDE_PET",  "OPT_INCLUDE_PET_DESC",  "OPT_INCLUDE_PET_TIP",  "includePet",  true)
    CreateSettingsSwitchRow(optsCard, -86,  "OPT_PLAY_SOUND",   "OPT_PLAY_SOUND_DESC",   "OPT_PLAY_SOUND_TIP",   "playSound",   true)
    CreateSettingsSwitchRow(optsCard, -128, "OPT_MINIMAP",      "OPT_MINIMAP_DESC",      "OPT_MINIMAP_TIP",      "showMinimap", true, function()
        if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
    end)
    CreateStrataRow(optsCard, -172)

    local function UpdateTabs()
        local th = GetTheme()
        local is1 = (activeTab == 1)
        tabPage1:SetShown(is1)
        tabPage2:SetShown(not is1)

        ApplyBackdrop(tabBtn1, is1 and C.BG_ELEVATED or C.BG_TRACK, is1 and th.border or C.BG_TRACK)
        tabLbl1:SetTextColor(
            is1 and C.TEXT_BRIGHT[1] or C.TEXT_MUTED[1],
            is1 and C.TEXT_BRIGHT[2] or C.TEXT_MUTED[2],
            is1 and C.TEXT_BRIGHT[3] or C.TEXT_MUTED[3],
            1.0
        )

        ApplyBackdrop(tabBtn2, (not is1) and C.BG_ELEVATED or C.BG_TRACK, (not is1) and th.border or C.BG_TRACK)
        tabLbl2:SetTextColor(
            (not is1) and C.TEXT_BRIGHT[1] or C.TEXT_MUTED[1],
            (not is1) and C.TEXT_BRIGHT[2] or C.TEXT_MUTED[2],
            (not is1) and C.TEXT_BRIGHT[3] or C.TEXT_MUTED[3],
            1.0
        )
    end

    tabBtn1:SetScript("OnClick", function() activeTab = 1; UpdateTabs() end)
    tabBtn2:SetScript("OnClick", function() activeTab = 2; UpdateTabs() end)
    table.insert(localeUpdaters, function()
        tabLbl1:SetText(ns.L("TAB_DISPLAY"))
        tabLbl2:SetText(ns.L("TAB_COMBAT"))
    end)
    table.insert(themeUpdaters, UpdateTabs)

    -- Footer Divider & Action Bar
    local ftrSep = frame:CreateTexture(nil, "ARTWORK")
    ftrSep:SetTexture(WHITE8X8)
    ftrSep:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 52)
    ftrSep:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 52)
    ftrSep:SetHeight(1)
    ftrSep:SetVertexColor(C.HAIRLINE[1], C.HAIRLINE[2], C.HAIRLINE[3], 0.8)

    local resetBtn = CreateModernButton(frame, 118, 32, false)
    resetBtn:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 10)
    resetBtn:SetScript("OnClick", function()
        if ns.ResetDefaults then ns.ResetDefaults() end
    end)

    local testBtn = CreateModernButton(frame, 278, 32, true)
    testBtn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -16, 10)
    testBtn:SetScript("OnClick", function()
        if ns.TriggerTestCrit then ns.TriggerTestCrit() end
    end)

    table.insert(localeUpdaters, function()
        testBtn.label:SetText(ns.L("BTN_TEST"))
        resetBtn.label:SetText(ns.L("BTN_RESET"))
    end)

    -- Dynamic Window Chrome Theme Updater
    table.insert(themeUpdaters, function()
        local key = GetThemeKey()
        local th = GetTheme()

        -- Dynamically show/hide Cast Color Bar & adjust window height smoothly
        local showCastColors = (key == "cast")
        castColorBar:SetShown(showCastColors)
        local extraY = showCastColors and 42 or 0
        frame:SetHeight(456 + extraY)
        tabTray:ClearAllPoints()
        tabTray:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -132 - extraY)
        tabTray:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -132 - extraY)
        tabPage1:ClearAllPoints()
        tabPage1:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -170 - extraY)
        tabPage1:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -170 - extraY)
        tabPage2:ClearAllPoints()
        tabPage2:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -170 - extraY)
        tabPage2:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -170 - extraY)

        frame:SetBackdropBorderColor(th.border[1], th.border[2], th.border[3], 1.0)
        badge:SetBackdropBorderColor(th.border[1], th.border[2], th.border[3], 1.0)

        if key == "poison" then
            badgeIcon:SetBlendMode("BLEND")
            badgeIcon:SetVertexColor(1, 1, 1, 1)
            badgeIcon:SetTexture(ICON_POISON)
        elseif key == "cast" then
            badgeIcon:SetBlendMode("ADD")
            local cr, cg, cb = GetCastClassRGB()
            badgeIcon:SetVertexColor(cr, cg, cb, 1.0)
            badgeIcon:SetTexture(ICON_CAST)
        else
            badgeIcon:SetBlendMode("BLEND")
            badgeIcon:SetVertexColor(1, 1, 1, 1)
            badgeIcon:SetTexture(ICON_BLOOD)
        end

        if key == "mix" then
            topAccentLeft:SetVertexColor(THEMES.blood.accent[1], THEMES.blood.accent[2], THEMES.blood.accent[3], 1.0)
            topAccentRight:SetVertexColor(THEMES.mix.accent[1], THEMES.mix.accent[2], THEMES.mix.accent[3], 1.0)
        elseif key == "cast" then
            local cr, cg, cb = GetCastClassRGB()
            topAccentLeft:SetVertexColor(cr, cg, cb, 1.0)
            topAccentRight:SetVertexColor(th.accentBright[1], th.accentBright[2], th.accentBright[3], 1.0)
        else
            topAccentLeft:SetVertexColor(th.accent[1], th.accent[2], th.accent[3], 1.0)
            topAccentRight:SetVertexColor(th.accent[1], th.accent[2], th.accent[3], 1.0)
        end

        UpdateLangBadge()
    end)

    UpdateTabs()
    return frame
end

-- ============================================================================
-- Custom Zero-Dependency Minimap Control Button
-- ============================================================================
local function PositionMinimapButton(btn, angleDeg)
    if not btn or not Minimap then
        return
    end
    local rad = math.rad(angleDeg or 225)
    local radius = ((Minimap:GetWidth() or 140) * 0.5) + 5
    local x = math.cos(rad) * radius
    local y = math.sin(rad) * radius
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function RefreshMinimapVisuals()
    if not minimapButton or not ns.db then
        return
    end
    if ns.db.showMinimap then
        minimapButton:Show()
    else
        minimapButton:Hide()
        return
    end

    local key = GetThemeKey()
    local th = GetTheme()
    local enabled = ns.db.enabled and true or false

    if key == "poison" then
        minimapButton.iconMain:SetBlendMode("BLEND")
        minimapButton.iconMain:SetVertexColor(1, 1, 1, 1)
        minimapButton.iconMain:SetTexture(ICON_POISON)
        minimapButton.iconMain:SetSize(22, 22)
        minimapButton.iconMain:ClearAllPoints()
        minimapButton.iconMain:SetPoint("CENTER", minimapButton, "CENTER", 0, 0)
        minimapButton.iconSecondary:Hide()
    elseif key == "cast" then
        local cr, cg, cb = GetCastClassRGB()
        minimapButton.iconMain:SetBlendMode("ADD")
        minimapButton.iconMain:SetVertexColor(cr, cg, cb, 1.0)
        minimapButton.iconMain:SetTexture(ICON_CAST)
        minimapButton.iconMain:SetSize(24, 24)
        minimapButton.iconMain:ClearAllPoints()
        minimapButton.iconMain:SetPoint("CENTER", minimapButton, "CENTER", 0, 0)
        minimapButton.iconSecondary:Hide()
    elseif key == "mix" then
        minimapButton.iconMain:SetBlendMode("BLEND")
        minimapButton.iconMain:SetVertexColor(1, 1, 1, 1)
        minimapButton.iconMain:SetTexture(ICON_BLOOD)
        minimapButton.iconMain:SetSize(18, 18)
        minimapButton.iconMain:ClearAllPoints()
        minimapButton.iconMain:SetPoint("CENTER", minimapButton, "CENTER", -3, 2)
        minimapButton.iconSecondary:SetBlendMode("BLEND")
        minimapButton.iconSecondary:SetVertexColor(1, 1, 1, 1)
        minimapButton.iconSecondary:SetTexture(ICON_POISON)
        minimapButton.iconSecondary:SetSize(16, 16)
        minimapButton.iconSecondary:ClearAllPoints()
        minimapButton.iconSecondary:SetPoint("CENTER", minimapButton, "CENTER", 4, -3)
        minimapButton.iconSecondary:Show()
    else
        minimapButton.iconMain:SetBlendMode("BLEND")
        minimapButton.iconMain:SetVertexColor(1, 1, 1, 1)
        minimapButton.iconMain:SetTexture(ICON_BLOOD)
        minimapButton.iconMain:SetSize(22, 22)
        minimapButton.iconMain:ClearAllPoints()
        minimapButton.iconMain:SetPoint("CENTER", minimapButton, "CENTER", 0, 0)
        minimapButton.iconSecondary:Hide()
    end

    if minimapButton.iconMain.SetDesaturated then
        minimapButton.iconMain:SetDesaturated(not enabled)
        minimapButton.iconSecondary:SetDesaturated(not enabled)
    end
    local iconAlpha = enabled and 1.0 or 0.40
    minimapButton.iconMain:SetAlpha(iconAlpha)
    minimapButton.iconSecondary:SetAlpha(iconAlpha)

    minimapButton.ring:SetVertexColor(
        enabled and (0.35 + th.accent[1] * 0.65) or 0.45,
        enabled and (0.35 + th.accent[2] * 0.65) or 0.45,
        enabled and (0.35 + th.accent[3] * 0.65) or 0.45,
        1.0
    )

    PositionMinimapButton(minimapButton, ns.db.minimapAngle)
end

local function ShowMinimapTooltip(self)
    if not GameTooltip then
        return
    end
    local key = GetThemeKey()
    local th = GetTheme()
    local themeLabelKey = (key == "poison" and "THEME_POISON")
        or (key == "mix" and "THEME_MIX")
        or (key == "cast" and "THEME_CAST")
        or "THEME_BLOOD"

    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:ClearLines()
    GameTooltip:AddLine(ns.L("ADDON_TITLE"), th.accent[1], th.accent[2], th.accent[3])
    GameTooltip:AddLine(
        (ns.db and ns.db.enabled) and ns.L("MINIMAP_STATUS_ON") or ns.L("MINIMAP_STATUS_OFF"),
        0.9, 0.9, 0.9
    )
    GameTooltip:AddLine(
        ns.L("MINIMAP_STYLE_LABEL") .. "|cff" .. th.hex .. ns.L(themeLabelKey) .. "|r",
        0.9, 0.9, 0.9
    )
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(ns.L("MINIMAP_LEFT_CLICK"))
    GameTooltip:AddLine(ns.L("MINIMAP_RIGHT_CLICK"))
    GameTooltip:AddLine(ns.L("MINIMAP_SHIFT_CLICK"))
    GameTooltip:AddLine(ns.L("MINIMAP_DRAG"))
    GameTooltip:Show()
end

local function BuildMinimapButton()
    if not Minimap then
        return nil
    end

    local btn = CreateFrame("Button", "BloodyCritMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:SetMovable(true)
    btn:EnableMouse(true)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
    btn:RegisterForDrag("LeftButton")

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture(WHITE8X8)
    bg:SetSize(24, 24)
    bg:SetPoint("CENTER", btn, "CENTER", 0, 0)
    bg:SetVertexColor(0.035, 0.043, 0.055, 0.95)

    if btn.CreateMaskTexture and bg.AddMaskTexture then
        local mask = btn:CreateMaskTexture()
        mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetSize(24, 24)
        mask:SetPoint("CENTER", btn, "CENTER", 0, 0)
        bg:AddMaskTexture(mask)
    end

    local iconMain = btn:CreateTexture(nil, "ARTWORK")
    iconMain:SetSize(22, 22)
    iconMain:SetPoint("CENTER", btn, "CENTER", 0, 0)
    btn.iconMain = iconMain

    local iconSecondary = btn:CreateTexture(nil, "ARTWORK", nil, 1)
    iconSecondary:SetSize(16, 16)
    iconSecondary:SetPoint("CENTER", btn, "CENTER", 4, -3)
    iconSecondary:Hide()
    btn.iconSecondary = iconSecondary

    local ring = btn:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(53, 53)
    ring:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    btn.ring = ring

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    hl:SetBlendMode("ADD")
    hl:SetAllPoints(btn)

    local isDragging = false
    btn:SetScript("OnDragStart", function(self)
        isDragging = true
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            if not mx or not my or not scale or scale <= 0 then
                return
            end
            cx = cx / scale
            cy = cy / scale
            local angle = math.deg(math.atan2(cy - my, cx - mx))
            if ns.db then
                ns.db.minimapAngle = angle
            end
            PositionMinimapButton(self, angle)
        end)
    end)

    btn:SetScript("OnDragStop", function(self)
        isDragging = false
        self:SetScript("OnUpdate", nil)
    end)

    btn:SetScript("OnClick", function(self, button)
        if isDragging then
            return
        end
        if button == "LeftButton" then
            if IsShiftKeyDown and IsShiftKeyDown() then
                if ns.TriggerTestCrit then
                    ns.TriggerTestCrit()
                end
            else
                ns.ToggleUI()
            end
        elseif button == "RightButton" then
            if ns.CycleTheme then
                ns.CycleTheme(true)
            end
            if GameTooltip and GameTooltip:IsOwned(self) then
                ShowMinimapTooltip(self)
            end
        elseif button == "MiddleButton" then
            if ns.SetEnabled and ns.db then
                ns.SetEnabled(not ns.db.enabled)
            end
            if GameTooltip and GameTooltip:IsOwned(self) then
                ShowMinimapTooltip(self)
            end
        end
    end)

    btn:SetScript("OnEnter", ShowMinimapTooltip)
    btn:SetScript("OnLeave", function()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)

    table.insert(themeUpdaters, RefreshMinimapVisuals)
    return btn
end

function ns.UpdateMinimapButton()
    if not minimapButton then
        minimapButton = BuildMinimapButton()
    end
    RefreshMinimapVisuals()
end

function ns.ApplyUITheme()
    for i = 1, #themeUpdaters do
        themeUpdaters[i]()
    end
end

function ns.RefreshUILocale()
    for i = 1, #localeUpdaters do
        localeUpdaters[i]()
    end
end

function ns.RefreshUIValues()
    isRefreshing = true
    for i = 1, #valueUpdaters do
        valueUpdaters[i]()
    end
    isRefreshing = false
end

function ns.ResetUIPosition()
    if configFrame then
        configFrame:ClearAllPoints()
        configFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

function ns.InitUI()
    if not configFrame then
        configFrame = BuildConfigFrame()
    end
    if not minimapButton then
        minimapButton = BuildMinimapButton()
    end
    ns.ApplyUITheme()
    ns.RefreshUILocale()
    ns.RefreshUIValues()
end

function ns.ToggleUI()
    if not configFrame then
        ns.InitUI()
    end
    if configFrame:IsShown() then
        configFrame:Hide()
    else
        configFrame:Show()
        ns.ApplyUITheme()
        ns.RefreshUILocale()
        ns.RefreshUIValues()
    end
end
