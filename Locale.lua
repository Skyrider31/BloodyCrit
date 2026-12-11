local _, ns = ...

local LOCALES = {
    en = {
        ADDON_TITLE            = "Bloody Crit",
        SUBTITLE               = "Critical Strike Screen Effects",

        -- Header status pill
        STATUS_ACTIVE          = "ACTIVE",
        STATUS_PAUSED          = "PAUSED",
        STATUS_TOGGLE_TIP      = "Click to enable or pause Bloody Crit.",

        -- Tabs
        TAB_DISPLAY            = "Display",
        TAB_COMBAT             = "Combat & Options",

        -- Sections
        SEC_STYLE              = "VISUAL STYLE",
        SEC_TUNING             = "FINE TUNING",
        SEC_EFFECTS            = "MOTION & SCALING",
        SEC_DETECTION          = "COMBAT TRIGGERS",
        SEC_INTERFACE          = "INTERFACE & AUDIO",

        -- Themes
        THEME_BLOOD            = "Blood",
        THEME_POISON           = "Poison",
        THEME_MIX              = "Hybrid",
        THEME_CAST             = "Cast",
        THEME_BLOOD_TIP        = "Translucent arterial blood projected onto the screen glass with real gravity drips.",
        THEME_POISON_TIP       = "Flashy translucent acid-lime venom droplets & trickles on the screen glass.",
        THEME_MIX_TIP          = "Rogue Hybrid: poison on Nature crits (e.g. Instant Poison), 50/50 blood & poison on physical crits.",
        THEME_CAST_TIP         = "Caster optical flares & sparks (additive light) adapted to your class & spell school, or pick any color below.",

        -- Cast Color Selector
        CAST_COLOR_LABEL       = "Cast color",
        CAST_COLOR_AUTO        = "Auto",
        CAST_COLOR_AUTO_TIP    = "Automatically adapts to your class & spell school (e.g. Priest Holy/Shadow, Warlock Fire, Frost Mage).",
        CAST_COLOR_HOLY        = "Holy Gold",
        CAST_COLOR_CELESTIAL   = "Pure Light",
        CAST_COLOR_FIRE        = "Fire / Fel",
        CAST_COLOR_FROST       = "Frost Blue",
        CAST_COLOR_SHADOW      = "Shadow / Violet",
        CAST_COLOR_NATURE      = "Nature Green",
        CAST_COLOR_CRIMSON     = "Crimson Red",
        MSG_CAST_COLOR_SET     = "Cast color set to: |cffE5E7EB%s|r.",
        MSG_CAST_COLOR_USAGE   = "Usage: |cffDC2626/bc color [auto|holy|celestial|fire|frost|shadow|nature|crimson]|r",

        -- Switches / Checkboxes
        OPT_ENABLED            = "Enable Bloody Crit",
        OPT_ENABLED_TIP        = "Toggle screen effects on your critical strikes.",
        OPT_INCLUDE_DOTS       = "Periodic crits (DoTs)",
        OPT_INCLUDE_DOTS_DESC  = "Trigger on critical damage-over-time ticks",
        OPT_INCLUDE_DOTS_TIP   = "Trigger effects on critical ticks from damage-over-time spells.",
        OPT_SCALE_DAMAGE       = "Scale by crit power",
        OPT_SCALE_DAMAGE_TIP   = "Bigger critical hits relative to your recent average produce larger impacts.",
        OPT_DRIPS              = "Gravity drips",
        OPT_DRIPS_TIP          = "Heavy droplets break loose and trickle down the screen leaving wet trails (Blood & Poison).",
        OPT_INCLUDE_PET        = "Include pet crits",
        OPT_INCLUDE_PET_DESC   = "Also react when your active pet crits",
        OPT_INCLUDE_PET_TIP    = "Also trigger effects when your active pet lands a critical strike.",
        OPT_PLAY_SOUND         = "Dry impact sound",
        OPT_PLAY_SOUND_DESC    = "Play a subtle crisp hit sound on crits",
        OPT_PLAY_SOUND_TIP     = "Play a subtle visceral impact sound on critical strikes.",
        OPT_MINIMAP            = "Minimap button",
        OPT_MINIMAP_DESC       = "Show quick-access control button around minimap",
        OPT_MINIMAP_TIP        = "Display the Bloody Crit control button around your minimap.",

        -- Minimap Tooltip
        MINIMAP_STATUS_ON      = "Status: |cffA3E635Enabled|r",
        MINIMAP_STATUS_OFF     = "Status: |cffEF4444Paused|r",
        MINIMAP_STYLE_LABEL    = "Style: ",
        MINIMAP_LEFT_CLICK     = "|cffE5E7EBLeft-click:|r Open configuration",
        MINIMAP_RIGHT_CLICK    = "|cffE5E7EBRight-click:|r Cycle style (Blood / Poison / Hybrid / Cast)",
        MINIMAP_SHIFT_CLICK    = "|cffE5E7EBShift + Left-click:|r Trigger test crit",
        MINIMAP_DRAG           = "|cff9CA3AFDrag to move around minimap|r",

        -- Strata selector
        OPT_STRATA             = "Overlay layer",
        OPT_STRATA_TIP         = "Front renders above action bars, keybinds & auras (still click-through). Mid sits behind menus; Back stays behind all UI.",
        STRATA_FRONT           = "Front",
        STRATA_MID             = "Mid",
        STRATA_BACKGROUND      = "Back",

        -- Sliders
        SLIDER_OPACITY         = "Max Opacity",
        SLIDER_SIZE            = "Effect Size",
        SLIDER_DEADZONE        = "Center Safe Zone",
        SLIDER_DURATION        = "Duration",

        -- Buttons
        BTN_TEST               = "Test Crit",
        BTN_RESET              = "Reset",
        BTN_LANG_TIP           = "Switch interface language (FR / EN)",
        BTN_CLOSE_TIP          = "Close configuration",

        -- Chat messages
        MSG_LOADED             = "Loaded. Type |cffDC2626/bc|r to configure.",
        MSG_ENABLED            = "Effects |cffA3E635enabled|r.",
        MSG_DISABLED           = "Effects |cffEF4444paused|r.",
        MSG_TEST               = "Triggered test critical strike effect.",
        MSG_RESET              = "Settings reset to defaults.",
        MSG_LANG_CHANGED       = "Language switched to |cffE5E7EBEnglish|r.",
        MSG_LANG_USAGE         = "Usage: |cffDC2626/bc lang [fr|en]|r",
        MSG_THEME_BLOOD        = "Visual style switched to |cffDC2626Blood|r.",
        MSG_THEME_POISON       = "Visual style switched to |cffA3E635Poison|r.",
        MSG_THEME_MIX          = "Visual style switched to |cff4ADE80Hybrid (Blood + Poison)|r.",
        MSG_THEME_CAST         = "Visual style switched to |cff38BDF8Cast (Class & Magic)|r.",
        MSG_THEME_USAGE        = "Usage: |cffDC2626/bc theme [blood|poison|mix|cast]|r",
        MSG_HELP_HEADER        = "Commands:",
        MSG_HELP_OPEN          = "  |cffDC2626/bc|r — Open or close configuration",
        MSG_HELP_TEST          = "  |cffDC2626/bc test|r — Trigger a test crit effect",
        MSG_HELP_TOGGLE        = "  |cffDC2626/bc toggle|r — Enable or pause effects",
        MSG_HELP_THEME         = "  |cffDC2626/bc theme [blood|poison|mix|cast]|r — Switch style (or |cffDC2626/bc blood|r, |cffA3E635/bc poison|r, |cff38BDF8/bc cast|r)",
        MSG_HELP_MINIMAP       = "  |cffDC2626/bc minimap|r — Show or hide minimap button",
        MSG_HELP_LANG          = "  |cffDC2626/bc lang [fr|en]|r — Switch language",
        MSG_MINIMAP_SHOWN      = "Minimap button |cffA3E635shown|r.",
        MSG_MINIMAP_HIDDEN     = "Minimap button |cffEF4444hidden|r.",
    },
    fr = {
        ADDON_TITLE            = "Bloody Crit",
        SUBTITLE               = "Effets d'écran sur coups critiques",

        -- Header status pill
        STATUS_ACTIVE          = "ACTIF",
        STATUS_PAUSED          = "PAUSE",
        STATUS_TOGGLE_TIP      = "Cliquer pour activer ou mettre en pause Bloody Crit.",

        -- Tabs
        TAB_DISPLAY            = "Apparence",
        TAB_COMBAT             = "Combat & Options",

        -- Sections
        SEC_STYLE              = "STYLE VISUEL",
        SEC_TUNING             = "RÉGLAGES D'AFFICHAGE",
        SEC_EFFECTS            = "PHYSIQUE & ÉCHELLE",
        SEC_DETECTION          = "DÉCLENCHEURS COMBAT",
        SEC_INTERFACE          = "INTERFACE & AUDIO",

        -- Themes
        THEME_BLOOD            = "Sang",
        THEME_POISON           = "Poison",
        THEME_MIX              = "Mixte",
        THEME_CAST             = "Cast",
        THEME_BLOOD_TIP        = "Sang artériel translucide projeté sur la vitre avec coulures gravitaires réalistes.",
        THEME_POISON_TIP       = "Gouttes et coulures de venin vert lime translucide sur la vitre de l'écran.",
        THEME_MIX_TIP          = "Idéal Voleur : poison sur critiques Nature (ex. Poison instantané) et alternance 50/50 sang/poison sur les critiques physiques.",
        THEME_CAST_TIP         = "Éclats lumineux et étincelles adaptés à votre classe et école de magie, ou choisissez une couleur ci-dessous.",

        -- Cast Color Selector
        CAST_COLOR_LABEL       = "Couleur Cast",
        CAST_COLOR_AUTO        = "Auto",
        CAST_COLOR_AUTO_TIP    = "S'adapte automatiquement à votre classe et école de sort (Prêtre Lumière/Ombre, Démo Feu, Mage Givre...).",
        CAST_COLOR_HOLY        = "Lumière / Or",
        CAST_COLOR_CELESTIAL   = "Blanc Pur",
        CAST_COLOR_FIRE        = "Feu / Orange",
        CAST_COLOR_FROST       = "Givre / Bleu",
        CAST_COLOR_SHADOW      = "Ombre / Violet",
        CAST_COLOR_NATURE      = "Nature / Vert",
        CAST_COLOR_CRIMSON     = "Écarlate / Rouge",
        MSG_CAST_COLOR_SET     = "Couleur Cast définie sur : |cffE5E7EB%s|r.",
        MSG_CAST_COLOR_USAGE   = "Utilisation : |cffDC2626/bc color [auto|holy|celestial|fire|frost|shadow|nature|crimson]|r",

        -- Switches / Checkboxes
        OPT_ENABLED            = "Activer Bloody Crit",
        OPT_ENABLED_TIP        = "Active ou met en pause les effets à l'écran lors de vos coups critiques.",
        OPT_INCLUDE_DOTS       = "Critiques périodiques (DoTs)",
        OPT_INCLUDE_DOTS_DESC  = "Déclenche sur les ticks critiques des DoTs",
        OPT_INCLUDE_DOTS_TIP   = "Déclenche aussi un effet sur les ticks critiques des dégâts sur la durée.",
        OPT_SCALE_DAMAGE       = "Échelle par dégâts",
        OPT_SCALE_DAMAGE_TIP   = "Les critiques puissants par rapport à votre moyenne récente génèrent un impact plus grand.",
        OPT_DRIPS              = "Coulures gravitaires",
        OPT_DRIPS_TIP          = "Des gouttes lourdes se détachent et dégoulinent réellement vers le bas (Sang & Poison).",
        OPT_INCLUDE_PET        = "Critiques du familier",
        OPT_INCLUDE_PET_DESC   = "Réagit aussi aux critiques de votre familier",
        OPT_INCLUDE_PET_TIP    = "Déclenche également l'effet lorsque votre familier inflige un coup critique.",
        OPT_PLAY_SOUND         = "Bruitage d'impact sec",
        OPT_PLAY_SOUND_DESC    = "Joue un léger son d'impact à chaque critique",
        OPT_PLAY_SOUND_TIP     = "Joue un léger son d'impact lors d'un coup critique.",
        OPT_MINIMAP            = "Bouton sur la minicarte",
        OPT_MINIMAP_DESC       = "Affiche le raccourci autour de la minicarte",
        OPT_MINIMAP_TIP        = "Affiche le bouton d'accès rapide Bloody Crit autour de la minicarte.",

        -- Minimap Tooltip
        MINIMAP_STATUS_ON      = "État : |cffA3E635Activé|r",
        MINIMAP_STATUS_OFF     = "État : |cffEF4444En pause|r",
        MINIMAP_STYLE_LABEL    = "Style : ",
        MINIMAP_LEFT_CLICK     = "|cffE5E7EBClic gauche :|r Ouvrir la configuration",
        MINIMAP_RIGHT_CLICK    = "|cffE5E7EBClic droit :|r Changer de style (Sang / Poison / Mixte / Cast)",
        MINIMAP_SHIFT_CLICK    = "|cffE5E7EBMaj + Clic gauche :|r Tester un critique",
        MINIMAP_DRAG           = "|cff9CA3AFGlisser pour déplacer autour de la minicarte|r",

        -- Strata selector
        OPT_STRATA             = "Plan d'affichage",
        OPT_STRATA_TIP         = "Devant s'affiche par-dessus les barres d'action, raccourcis et auras (sans jamais bloquer les clics). Moyen passe sous les menus ; Fond reste derrière l'UI.",
        STRATA_FRONT           = "Devant",
        STRATA_MID             = "Moyen",
        STRATA_BACKGROUND      = "Fond",

        -- Sliders
        SLIDER_OPACITY         = "Opacité max",
        SLIDER_SIZE            = "Taille des effets",
        SLIDER_DEADZONE        = "Zone libre centrale",
        SLIDER_DURATION        = "Durée d'affichage",

        -- Buttons
        BTN_TEST               = "Tester un critique",
        BTN_RESET              = "Réinitialiser",
        BTN_LANG_TIP           = "Changer la langue de l'interface (FR / EN)",
        BTN_CLOSE_TIP          = "Fermer la configuration",

        -- Chat messages
        MSG_LOADED             = "Chargé. Tapez |cffDC2626/bc|r pour ouvrir la configuration.",
        MSG_ENABLED            = "Effets |cffA3E635activés|r.",
        MSG_DISABLED           = "Effets |cffEF4444en pause|r.",
        MSG_TEST               = "Effet de critique de test déclenché.",
        MSG_RESET              = "Paramètres réinitialisés par défaut.",
        MSG_LANG_CHANGED       = "Langue basculée en |cffE5E7EBFrançais|r.",
        MSG_LANG_USAGE         = "Utilisation : |cffDC2626/bc lang [fr|en]|r",
        MSG_THEME_BLOOD        = "Style visuel basculé sur |cffDC2626Sang|r.",
        MSG_THEME_POISON       = "Style visuel basculé sur |cffA3E635Poison|r.",
        MSG_THEME_MIX          = "Style visuel basculé sur |cff4ADE80Mixte (Sang + Poison)|r.",
        MSG_THEME_CAST         = "Style visuel basculé sur |cff38BDF8Cast (Classe & Magie)|r.",
        MSG_THEME_USAGE        = "Utilisation : |cffDC2626/bc theme [blood|poison|mix|cast]|r",
        MSG_HELP_HEADER        = "Commandes :",
        MSG_HELP_OPEN          = "  |cffDC2626/bc|r — Ouvrir / fermer la fenêtre de réglage",
        MSG_HELP_TEST          = "  |cffDC2626/bc test|r — Déclencher un effet de test",
        MSG_HELP_TOGGLE        = "  |cffDC2626/bc toggle|r — Activer / mettre en pause",
        MSG_HELP_THEME         = "  |cffDC2626/bc theme [blood|poison|mix|cast]|r — Changer de style (ou |cffDC2626/bc blood|r, |cffA3E635/bc poison|r, |cff38BDF8/bc cast|r)",
        MSG_HELP_MINIMAP       = "  |cffDC2626/bc minimap|r — Afficher / masquer le bouton minicarte",
        MSG_HELP_LANG          = "  |cffDC2626/bc lang [fr|en]|r — Changer la langue instantanément",
        MSG_MINIMAP_SHOWN      = "Bouton de minicarte |cffA3E635affiché|r.",
        MSG_MINIMAP_HIDDEN     = "Bouton de minicarte |cffEF4444masqué|r.",
    },
}

local function DetectDefaultLanguage()
    local clientLocale = GetLocale and GetLocale() or "enUS"
    if clientLocale == "frFR" then
        return "fr"
    end
    return "en"
end

function ns.GetLanguage()
    if ns.db and (ns.db.lang == "fr" or ns.db.lang == "en") then
        return ns.db.lang
    end
    return DetectDefaultLanguage()
end

function ns.InitLocale()
    if not ns.db then
        return
    end
    if ns.db.lang ~= "fr" and ns.db.lang ~= "en" then
        ns.db.lang = DetectDefaultLanguage()
    end
end

function ns.SetLanguage(lang, silent)
    local normalized = lang and string.lower(lang) or nil
    if normalized ~= "fr" and normalized ~= "en" then
        return false
    end
    if ns.db then
        ns.db.lang = normalized
    end
    if ns.RefreshUILocale then
        ns.RefreshUILocale()
    end
    if not silent and ns.Print then
        ns.Print(ns.L("MSG_LANG_CHANGED"))
    end
    return true
end

function ns.ToggleLanguage(silent)
    local nextLang = (ns.GetLanguage() == "fr") and "en" or "fr"
    return ns.SetLanguage(nextLang, silent)
end

function ns.L(key, ...)
    local lang = ns.GetLanguage()
    local dict = LOCALES[lang] or LOCALES.en
    local text = dict[key] or LOCALES.en[key] or key
    if select("#", ...) > 0 then
        return string.format(text, ...)
    end
    return text
end
