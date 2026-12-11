local _, ns = ...

-- Localized globals for zero-overhead combat hot path
local CombatLogGetCurrentEventInfo = CombatLogGetCurrentEventInfo
local UnitGUID = UnitGUID
local UnitClass = UnitClass
local UnitAffectingCombat = UnitAffectingCombat
local UnitExists = UnitExists
local UnitCanAttack = UnitCanAttack
local UnitIsTapDenied = UnitIsTapDenied
local UnitIsDeadOrGhost = UnitIsDeadOrGhost
local UIParent = UIParent
local GetTime = GetTime
local PlaySound = PlaySound
local issecretvalue = issecretvalue
local pcall = pcall
local bit_band = bit and bit.band
local math_random = math.random
local math_rad = math.rad
local math_atan2 = math.atan2
local math_cos = math.cos
local math_sin = math.sin
local math_sqrt = math.sqrt
local math_min = math.min
local math_max = math.max

-- Engine constants (hyper-realistic camera-lens adhesion & real-time drip physics)
local POOL_SIZE        = 28
local DRIP_POOL_SIZE   = 48
local TEXTURE_COUNT    = 8
local BASE_PIXEL_SIZE  = 200
local IMPACT_DURATION  = 0.028
local FADE_DELAY_RATIO = 0.38
local DRIP_REF_LEN     = 190.0
local HALF_PI          = 1.57079632679
local SOUND_KIT_IMPACT = 3134 -- Classic Era "RendTarget" dry flesh/blood impact SFX
local SOUND_COOLDOWN   = 0.09
local HISTORY_CAPACITY = 20

local NATURE_SCHOOL_MASK = 8 -- Classic / WoW Nature damage school (Instant Poison, Deadly Poison, etc.)

local BLOOD_TEXTURE_PATHS = {}
local POISON_TEXTURE_PATHS = {}
local LIGHT_TEXTURE_PATHS = {}
for i = 1, TEXTURE_COUNT do
    BLOOD_TEXTURE_PATHS[i]  = "Interface\\AddOns\\BloodyCrit\\Textures\\splatter_" .. i .. ".tga"
    POISON_TEXTURE_PATHS[i] = "Interface\\AddOns\\BloodyCrit\\Textures\\poison_" .. i .. ".tga"
    LIGHT_TEXTURE_PATHS[i]  = "Interface\\AddOns\\BloodyCrit\\Textures\\light_" .. i .. ".tga"
end

local DRIP_TRAIL_BLOOD  = "Interface\\AddOns\\BloodyCrit\\Textures\\drip_trail_blood.tga"
local DRIP_HEAD_BLOOD   = "Interface\\AddOns\\BloodyCrit\\Textures\\drip_head_blood.tga"
local DRIP_TRAIL_POISON = "Interface\\AddOns\\BloodyCrit\\Textures\\drip_trail_poison.tga"
local DRIP_HEAD_POISON  = "Interface\\AddOns\\BloodyCrit\\Textures\\drip_head_poison.tga"

-- Auto spell-school tint colors for Cast mode (WoW school bitmasks)
local SCHOOL_COLORS = {
    { mask = 2,  r = 1.00, g = 0.89, b = 0.36 }, -- Holy (radiant golden light)
    { mask = 4,  r = 1.00, g = 0.48, b = 0.14 }, -- Fire (molten fiery orange)
    { mask = 8,  r = 0.56, g = 0.94, b = 0.24 }, -- Nature (luminous emerald-lime)
    { mask = 16, r = 0.24, g = 0.78, b = 1.00 }, -- Frost (crystalline ice blue)
    { mask = 32, r = 0.70, g = 0.34, b = 1.00 }, -- Shadow (deep violet)
    { mask = 64, r = 0.90, g = 0.50, b = 1.00 }, -- Arcane (ethereal lavender-pink)
}

-- Manual Cast Color presets (user-selectable in /bc UI or via /bc color)
local CAST_COLOR_PRESETS = {
    holy      = { { 1.00, 0.89, 0.38 }, { 1.00, 0.96, 0.68 } }, -- Radiant Holy Gold
    celestial = { { 1.00, 0.98, 0.92 }, { 0.92, 0.96, 1.00 } }, -- Pure Celestial White-Light
    fire      = { { 1.00, 0.46, 0.12 }, { 1.00, 0.62, 0.18 } }, -- Molten Fire / Demonic Orange
    frost     = { { 0.24, 0.78, 1.00 }, { 0.48, 0.88, 1.00 } }, -- Crystalline Frost Blue
    shadow    = { { 0.72, 0.34, 1.00 }, { 0.88, 0.50, 1.00 } }, -- Shadow / Arcane Violet
    nature    = { { 0.56, 0.94, 0.26 }, { 0.74, 0.98, 0.46 } }, -- Luminous Emerald Nature
    crimson   = { { 1.00, 0.24, 0.30 }, { 1.00, 0.44, 0.36 } }, -- Intense Blood Crimson
}
ns.CAST_COLOR_PRESETS = CAST_COLOR_PRESETS

-- Class-aware signature light palettes for Cast mode (used when castColor == "auto"):
local CLASS_CAST_PALETTES = {
    PALADIN = {
        alwaysClass = true, -- Paladin crits always shine as radiant Holy Light
        colors = {
            { 1.00, 0.91, 0.44 }, -- Radiant golden Holy Light
            { 1.00, 0.96, 0.68 }, -- Bright celestial gold-white
        },
    },
    PRIEST = {
        alwaysClass = false,
        -- Priest sticks to Holy Light (gold/white) or Shadow (violet) — never Frost Mage blue from wands/shared targets
        allowedSchools = { [2] = true, [32] = true },
        colors = {
            { 1.00, 0.92, 0.54 }, -- Radiant golden Holy Light
            { 1.00, 0.97, 0.78 }, -- Pure celestial Light
        },
    },
    WARLOCK = {
        alwaysClass = false,
        allowedSchools = { [4] = true, [32] = true },
        shadowOverride = { 1.00, 0.44, 0.12 }, -- Fiery hellfire orange for Warlock crits
        colors = {
            { 1.00, 0.46, 0.12 }, -- Molten demonic orange
            { 1.00, 0.36, 0.10 }, -- Deep hellfire ember
            { 1.00, 0.60, 0.18 }, -- Bright infernal amber
        },
    },
    MAGE = {
        alwaysClass = false, -- Adapts strictly to Frost (blue), Fire (orange), Arcane (violet)
        colors = {
            { 0.24, 0.78, 1.00 }, -- Frost blue
            { 1.00, 0.48, 0.14 }, -- Fire orange
            { 0.90, 0.50, 1.00 }, -- Arcane violet
        },
    },
    SHAMAN = {
        alwaysClass = false,
        natureOverride = { 0.24, 0.72, 1.00 }, -- Storm lightning blue-cyan for Shaman Nature crits
        colors = {
            { 0.24, 0.72, 1.00 }, -- Storm lightning blue
            { 1.00, 0.50, 0.16 }, -- Lava/Fire orange
            { 0.34, 0.84, 1.00 }, -- Frost Shock cyan
        },
    },
    DRUID = {
        alwaysClass = false,
        colors = {
            { 1.00, 0.88, 0.46 }, -- Astral solar gold
            { 0.58, 0.94, 0.28 }, -- Emerald nature
            { 0.78, 0.74, 1.00 }, -- Lunar starlight
        },
    },
    HUNTER = {
        alwaysClass = false,
        colors = {
            { 0.64, 0.92, 0.30 },
            { 0.40, 0.82, 1.00 },
        },
    },
    ROGUE = {
        alwaysClass = false,
        colors = {
            { 0.78, 0.42, 1.00 },
            { 0.64, 0.92, 0.20 },
        },
    },
    WARRIOR = {
        alwaysClass = false,
        colors = {
            { 1.00, 0.66, 0.24 },
            { 1.00, 0.84, 0.48 },
        },
    },
}

-- Runtime state (pre-allocated, zero GC during combat)
local overlayFrame
local eventFrame
local pool = {}
local dripPool = {}
local activeCount = 0
local activeDrips = 0
local lastBloodIndex = 0
local lastPoisonIndex = 0
local lastLightIndex = 0
local testSchoolCycle = 0
local mixNextPoison = false
local playerGUID = nil
local playerClass = nil
local lastSoundTime = 0
local useUnitCombatFallback = false
local isAutoAttacking = false
local lastPlayerActionTime = 0
local lastFallbackCritTime = 0
local FALLBACK_ACTION_WINDOW = 2.5
local FALLBACK_MIN_INTERVAL = 0.18

-- Rolling damage average ring buffer for crit-power scaling
local critHistory = {}
local historyCount = 0
local historyIndex = 0
local historySum = 0

function ns.ResetDamageHistory()
    for i = 1, HISTORY_CAPACITY do
        critHistory[i] = nil
    end
    historyCount = 0
    historyIndex = 0
    historySum = 0
end

local function ComputeDamageScale(amount, recordSample)
    local db = ns.db
    if not db or not db.scaleByDamage or not amount or amount <= 0 then
        return 1.0
    end

    local scale = 1.0
    if historyCount >= 2 and historySum > 0 then
        local avg = historySum / historyCount
        local ratio = amount / avg
        -- Smoothly map ratio around average crit: 1.0x -> 1.00, 1.5x -> 1.175, 2.0x+ -> 1.35, 0.5x -> 0.85
        scale = 1.0 + (ratio - 1.0) * 0.35
        if scale < 0.85 then
            scale = 0.85
        elseif scale > 1.35 then
            scale = 1.35
        end
    end

    if recordSample then
        historyIndex = (historyIndex % HISTORY_CAPACITY) + 1
        local prev = critHistory[historyIndex]
        if prev then
            historySum = historySum - prev
        else
            historyCount = historyCount + 1
        end
        critHistory[historyIndex] = amount
        historySum = historySum + amount
    end

    return scale
end

-- Pick a random texture index 1..8 without repeating the immediately previous one for that style
local function PickTextureForStyle(style)
    local lastIdx
    if style == "poison" then
        lastIdx = lastPoisonIndex
    elseif style == "light" then
        lastIdx = lastLightIndex
    else
        lastIdx = lastBloodIndex
    end

    local idx = math_random(1, TEXTURE_COUNT - 1)
    if idx >= lastIdx then
        idx = idx + 1
    end

    if style == "poison" then
        lastPoisonIndex = idx
        return POISON_TEXTURE_PATHS[idx], idx
    elseif style == "light" then
        lastLightIndex = idx
        return LIGHT_TEXTURE_PATHS[idx], idx
    else
        lastBloodIndex = idx
        return BLOOD_TEXTURE_PATHS[idx], idx
    end
end

local function IsNatureSchool(schoolMask)
    if not schoolMask or type(schoolMask) ~= "number" then
        return false
    end
    if bit_band then
        return bit_band(schoolMask, NATURE_SCHOOL_MASK) ~= 0
    end
    return schoolMask == NATURE_SCHOOL_MASK
end

local function GetPlayerClassToken()
    if not playerClass and UnitClass then
        local _, cls = UnitClass("player")
        playerClass = cls
    end
    return playerClass
end

function ns.GetPlayerClassCastAccent()
    local overrideKey = ns.db and ns.db.castColor
    if overrideKey and overrideKey ~= "auto" then
        local preset = CAST_COLOR_PRESETS[overrideKey]
        if preset and preset[1] then
            return preset[1]
        end
    end
    local cls = GetPlayerClassToken()
    local profile = cls and CLASS_CAST_PALETTES[cls]
    if profile and profile.colors and profile.colors[1] then
        return profile.colors[1]
    end
    return { 1.00, 0.89, 0.44 }
end

local function ResolveLightColor(schoolMask, isTest)
    -- 1. Explicit user Cast color override always takes highest priority
    local overrideKey = ns.db and ns.db.castColor
    if overrideKey and overrideKey ~= "auto" then
        local preset = CAST_COLOR_PRESETS[overrideKey]
        if preset and #preset > 0 then
            local c = preset[math_random(1, #preset)]
            return c[1], c[2], c[3]
        end
    end

    local cls = GetPlayerClassToken()
    local profile = cls and CLASS_CAST_PALETTES[cls]

    -- 2. On Test Crit in Auto mode, preview the player's own class signature palette
    if isTest and (not schoolMask or schoolMask == 0) then
        if profile and profile.colors and #profile.colors > 0 then
            testSchoolCycle = (testSchoolCycle % #profile.colors) + 1
            local c = profile.colors[testSchoolCycle]
            return c[1], c[2], c[3]
        end
        testSchoolCycle = (testSchoolCycle % #SCHOOL_COLORS) + 1
        local s = SCHOOL_COLORS[testSchoolCycle]
        return s.r, s.g, s.b
    end

    -- 3. Class-locked iconic light (e.g. Paladin always radiates Holy Light)
    if profile and profile.alwaysClass and profile.colors and #profile.colors > 0 then
        local c = profile.colors[math_random(1, #profile.colors)]
        return c[1], c[2], c[3]
    end

    -- 4. Spell-school detection with class-specific thematic overrides & school filter
    if schoolMask and type(schoolMask) == "number" and schoolMask > 1 then
        if profile and profile.shadowOverride and ((bit_band and bit_band(schoolMask, 32) ~= 0) or schoolMask == 32) then
            local c = profile.shadowOverride
            return c[1], c[2], c[3]
        end
        if profile and profile.natureOverride and ((bit_band and bit_band(schoolMask, 8) ~= 0) or schoolMask == 8) then
            local c = profile.natureOverride
            return c[1], c[2], c[3]
        end

        local rSum, gSum, bSum, hits = 0, 0, 0, 0
        local allowed = profile and profile.allowedSchools
        for i = 1, #SCHOOL_COLORS do
            local s = SCHOOL_COLORS[i]
            if not allowed or allowed[s.mask] then
                local matched
                if bit_band then
                    matched = bit_band(schoolMask, s.mask) ~= 0
                else
                    matched = (schoolMask == s.mask)
                end
                if matched then
                    rSum = rSum + s.r
                    gSum = gSum + s.g
                    bSum = bSum + s.b
                    hits = hits + 1
                end
            end
        end
        if hits > 0 then
            return rSum / hits, gSum / hits, bSum / hits
        end
    end

    -- 5. Smart fallback when schoolMask is Physical/wand/filtered/unavailable: player's own class palette
    if profile and profile.colors and #profile.colors > 0 then
        local c = profile.colors[math_random(1, #profile.colors)]
        return c[1], c[2], c[3]
    end

    return 1.00, 0.89, 0.48
end

local function ResolveVisualStyle(schoolMask)
    local theme = (ns.db and ns.db.theme) or "blood"
    if theme == "poison" then
        return "poison"
    elseif theme == "cast" or theme == "light" then
        return "light"
    elseif theme == "mix" then
        if IsNatureSchool(schoolMask) then
            return "poison"
        end
        mixNextPoison = not mixNextPoison
        return mixNextPoison and "poison" or "blood"
    end
    return "blood"
end

-- Acquire a free slot from the pre-allocated pool, or recycle the oldest active slot
local function AcquireSlot()
    local oldestSlot = nil
    local oldestProgress = -1

    for i = 1, POOL_SIZE do
        local slot = pool[i]
        if not slot.active then
            return slot, false
        end
        local progress = slot.age / slot.duration
        if progress > oldestProgress then
            oldestProgress = progress
            oldestSlot = slot
        end
    end

    return oldestSlot, true
end

-- Compute peripheral screen coordinates strictly outside the configurable elliptical dead zone
local function PickPeripheralPosition(deadZoneRatio)
    local width = overlayFrame:GetWidth()
    local height = overlayFrame:GetHeight()
    if not width or width <= 0 then
        width = UIParent:GetWidth() or 1280
    end
    if not height or height <= 0 then
        height = UIParent:GetHeight() or 720
    end

    local halfW = width * 0.5
    local halfH = height * 0.5
    local maxX = halfW * 0.90
    local maxY = halfH * 0.88

    if deadZoneRatio <= 0.005 then
        return (math_random() * 2.0 - 1.0) * maxX, (math_random() * 2.0 - 1.0) * maxY
    end

    local deadRx = halfW * deadZoneRatio
    local deadRy = halfH * deadZoneRatio
    local invDeadRx = 1.0 / deadRx
    local invDeadRy = 1.0 / deadRy

    -- Uniform rejection sampling outside central ellipse
    for _ = 1, 18 do
        local rx = (math_random() * 2.0 - 1.0) * maxX
        local ry = (math_random() * 2.0 - 1.0) * maxY
        local ex = rx * invDeadRx
        local ey = ry * invDeadRy
        if (ex * ex + ey * ey) >= 1.0 then
            return rx, ry
        end
    end

    -- Deterministic polar annulus fallback (guarantees zero hang even at 60% dead zone)
    local angle = math_random() * 6.28318530718
    local minR2 = deadZoneRatio * deadZoneRatio
    local maxR2 = 0.88 * 0.88
    local r = math_sqrt(minR2 + math_random() * (maxR2 - minR2))
    local px = math_cos(angle) * halfW * r
    local py = math_sin(angle) * halfH * r

    px = math_max(-maxX, math_min(maxX, px))
    py = math_max(-maxY, math_min(maxY, py))
    return px, py
end

-- Acquire a free drip rivulet slot, or recycle the oldest active drip
local function AcquireDripSlot()
    local oldestSlot = nil
    local oldestProgress = -1

    for i = 1, DRIP_POOL_SIZE do
        local d = dripPool[i]
        if not d.active then
            return d, false
        end
        local progress = d.age / d.totalDuration
        if progress > oldestProgress then
            oldestProgress = progress
            oldestSlot = d
        end
    end

    return oldestSlot, true
end

-- Spawn 1 to 3 independent gravity drip rivulets emerging organically from a liquid impact
local function SpawnGravityDrips(style, px, py, finalSize, radialAngle, totalDuration, maxOpacity)
    local db = ns.db
    if not db or not db.enableDrips then
        return
    end
    if style ~= "blood" and style ~= "poison" then
        return
    end

    local isPoison = (style == "poison")
    local trailPath = isPoison and DRIP_TRAIL_POISON or DRIP_TRAIL_BLOOD
    local headPath  = isPoison and DRIP_HEAD_POISON  or DRIP_HEAD_BLOOD

    -- Larger crits spawn more drips (1-2 on normal crits, 2-3 on big crits)
    local numDrips = (finalSize >= 165) and math_random(2, 3) or math_random(1, 2)
    local ca = math_cos(radialAngle)
    local sa = math_sin(radialAngle)

    for k = 1, numDrips do
        local d, recycled = AcquireDripSlot()
        if not d then
            break
        end

        -- Pick anchor point inside the wet liquid body of the rotated splatter
        local localU = (-0.20 + math_random() * 0.34) * finalSize
        local localV = (-0.13 + math_random() * 0.26) * finalSize
        local startX = px + (localU * ca - localV * sa)
        local startY = py + (localU * sa + localV * ca)

        -- Natural size & speed variation per rivulet
        local sizeScale = 0.72 + math_random() * 0.50
        local trailW = (11.0 + math_random() * 9.0) * (finalSize / 160.0) * sizeScale
        trailW = math_max(8.0, math_min(26.0, trailW))
        local headSize = trailW * (0.94 + math_random() * 0.22)

        local minLen = isPoison and 68.0 or 52.0
        local maxLenRange = isPoison and 112.0 or 98.0
        local maxLen = (minLen + math_random() * maxLenRange) * math_max(0.60, db.splatterSize)
        if maxLen > DRIP_REF_LEN then
            maxLen = DRIP_REF_LEN
        end

        -- Surface-tension hesitation before breaking free (staggered across multiple drips)
        local delay = 0.08 + (k - 1) * 0.12 + math_random() * 0.22
        local extraTail = 0.30 + math_random() * 0.35
        local dripTotalDur = totalDuration + extraTail
        local runDuration = math_max(0.55, (dripTotalDur - delay) * (0.72 + math_random() * 0.22))
        local fadeDelay = math_max(delay + 0.22, dripTotalDur * 0.44)
        local fadeDuration = math_max(0.25, dripTotalDur - fadeDelay)

        -- Natural directional flow: blend downward gravity + outward radial impact momentum + organic divergence
        -- Drops on the right flow down-right, drops on the left flow down-left, never rigid parallel bars!
        local momWeight = 0.28 + math_random() * 0.32
        local vx = ca * momWeight
        local vy = sa * (momWeight * 0.35) - 1.0
        local travelAngle = math_atan2(vy, vx) + math_rad(math_random(-11, 11))
        local dirX = math_cos(travelAngle)
        local dirY = math_sin(travelAngle)

        d.active        = true
        d.age           = 0
        d.delay         = delay
        d.runDuration   = runDuration
        d.totalDuration = dripTotalDur
        d.fadeDelay     = fadeDelay
        d.fadeDuration  = fadeDuration
        d.x             = startX
        d.y             = startY
        d.dirX          = dirX
        d.dirY          = dirY
        d.travelAngle   = travelAngle
        d.trailW        = trailW
        d.maxLen        = maxLen
        d.headSize      = headSize
        d.maxAlpha      = math_min(1.0, maxOpacity * (0.88 + math_random() * 0.22))
        d.stickPhase    = math_random() * 6.28318

        d.trailLine:SetTexture(trailPath)
        d.trailLine:SetThickness(trailW)
        d.trailLine:SetStartPoint("CENTER", overlayFrame, startX, startY)
        d.trailLine:SetEndPoint("CENTER", overlayFrame, startX + dirX * 2.0, startY + dirY * 2.0)
        d.trailLine:SetAlpha(0)
        d.trailLine:Hide()

        d.headTex:SetTexture(headPath)
        d.headTex:SetRotation(travelAngle + HALF_PI)
        d.headTex:ClearAllPoints()
        d.headTex:SetPoint("CENTER", overlayFrame, "CENTER", startX, startY)
        d.headTex:SetSize(headSize * 0.50, headSize * 0.65)
        d.headTex:SetAlpha(0)
        d.headTex:Show()

        if not recycled then
            activeDrips = activeDrips + 1
        end
    end
end

-- Frame-by-frame animation updater (detached automatically when activeCount == 0 and activeDrips == 0)
local function OnUpdate(_, elapsed)
    if elapsed > 0.1 then
        elapsed = 0.1
    end

    for i = 1, POOL_SIZE do
        local slot = pool[i]
        if slot.active then
            local age = slot.age + elapsed
            slot.age = age

            if age >= slot.duration then
                slot.active = false
                slot.tex:Hide()
                activeCount = activeCount - 1
            else
                local tex = slot.tex

                if slot.isLight then
                    -- Optical Caster Light physics: snappy bloom + subtle outward kinetic drift + silky decay
                    local lightPeak = 0.045
                    local scaleMult
                    local driftProgress = 0
                    if age < lightPeak then
                        local t = age / lightPeak
                        local invT = 1.0 - t
                        scaleMult = 0.78 + 0.24 * (1.0 - invT * invT * invT)
                    else
                        local span = slot.duration - lightPeak
                        local t = (span > 0.001) and ((age - lightPeak) / span) or 1.0
                        if t > 1.0 then
                            t = 1.0
                        end
                        local inv = 1.0 - t
                        driftProgress = 1.0 - inv * inv
                        scaleMult = 1.02 + 0.10 * driftProgress
                    end

                    local curSz = slot.baseSize * scaleMult
                    tex:SetSize(curSz, curSz)
                    tex:SetPoint("CENTER", overlayFrame, "CENTER", slot.x + slot.driftX * driftProgress, slot.y + slot.driftY * driftProgress)

                    local alpha
                    if age < 0.032 then
                        alpha = slot.maxAlpha * (0.45 + 0.55 * (age / 0.032))
                    elseif age < slot.fadeDelay then
                        alpha = slot.maxAlpha
                    else
                        local fadeT = (age - slot.fadeDelay) / slot.fadeDuration
                        if fadeT >= 1.0 then
                            alpha = 0
                        else
                            local rem = 1.0 - fadeT
                            alpha = slot.maxAlpha * rem * rem * math_sqrt(rem)
                        end
                    end
                    tex:SetAlpha(alpha)
                else
                    -- Liquid Glass-Adhesion physics (Blood / Poison):
                    -- Stage 1: Instant wet lens impact (0.00s -> 0.028s: physical spread 0.90 -> 1.00, zero cartoon bounce)
                    local scaleMult
                    if age < IMPACT_DURATION then
                        local t = age / IMPACT_DURATION
                        local invT = 1.0 - t
                        scaleMult = 0.90 + 0.10 * (1.0 - invT * invT * invT)
                    else
                        scaleMult = 1.00
                    end

                    -- Stage 2: Realistic glass adhesion + subtle gravity sag (top stays pinned to impact spot)
                    local sagProgress = 0
                    if age > IMPACT_DURATION then
                        local sagSpan = slot.duration - IMPACT_DURATION
                        if sagSpan > 0.001 then
                            local t = (age - IMPACT_DURATION) / sagSpan
                            if t > 1.0 then
                                t = 1.0
                            end
                            local inv = 1.0 - t
                            sagProgress = 1.0 - inv * math_sqrt(inv)
                        end
                    end

                    local curW = slot.baseSize * scaleMult
                    local sagStretch = slot.sagStretch * sagProgress
                    local curH = curW * (1.0 + sagStretch)
                    tex:SetSize(curW, curH)

                    -- Pin upper impact edge while lower fluid gently sags under gravity
                    local yOffset = (curW * sagStretch * 0.5) + (slot.creepDistance * sagProgress)
                    tex:SetPoint("CENTER", overlayFrame, "CENTER", slot.x, slot.y - yOffset)

                    -- Stage 3: Instant wet appearance -> wet hold -> smooth organic dissipation
                    local alpha
                    if age < 0.022 then
                        alpha = slot.maxAlpha * (0.40 + 0.60 * (age / 0.022))
                    elseif age < slot.fadeDelay then
                        alpha = slot.maxAlpha
                    else
                        local fadeT = (age - slot.fadeDelay) / slot.fadeDuration
                        if fadeT >= 1.0 then
                            alpha = 0
                        else
                            local rem = 1.0 - fadeT
                            alpha = slot.maxAlpha * rem * rem
                        end
                    end
                    tex:SetAlpha(alpha)
                end
            end
        end
    end

    -- Update real-time independent gravity drip rivulets
    if activeDrips > 0 then
        for i = 1, DRIP_POOL_SIZE do
            local d = dripPool[i]
            if d.active then
                local age = d.age + elapsed
                d.age = age

                if age >= d.totalDuration then
                    d.active = false
                    d.trailLine:Hide()
                    d.headTex:Hide()
                    activeDrips = activeDrips - 1
                else
                    -- Alpha lifecycle: smooth emergence during hesitation, then gentle evaporation
                    local alpha
                    if age < d.delay then
                        local swellT = (d.delay > 0.001) and (age / d.delay) or 1.0
                        alpha = d.maxAlpha * (0.20 + 0.80 * swellT)
                        local sc = 0.48 + 0.52 * swellT
                        d.headTex:SetSize(d.headSize * sc, d.headSize * 1.32 * sc)
                        d.headTex:SetPoint(
                            "CENTER", overlayFrame, "CENTER",
                            d.x + d.dirX * (d.headSize * 0.14 * swellT),
                            d.y + d.dirY * (d.headSize * 0.14 * swellT)
                        )
                        d.headTex:SetAlpha(alpha)
                    else
                        if age < d.fadeDelay then
                            alpha = d.maxAlpha
                        else
                            local ft = (age - d.fadeDelay) / d.fadeDuration
                            if ft >= 1.0 then
                                alpha = 0
                            else
                                local rem = 1.0 - ft
                                alpha = d.maxAlpha * rem * rem
                            end
                        end

                        -- Stick-slip directional descent combining gravity + outward impact momentum
                        local runT = (age - d.delay) / d.runDuration
                        if runT > 1.0 then
                            runT = 1.0
                        end
                        local inv = 1.0 - runT
                        local baseP = 1.0 - inv * inv
                        local stickMod = 0.022 * math_sin(baseP * 12.56637 + d.stickPhase) * baseP * (1.0 - baseP) * 4.0
                        local progress = baseP + stickMod
                        if progress < 0.0 then
                            progress = 0.0
                        elseif progress > 1.0 then
                            progress = 1.0
                        end

                        local curLen = math_max(2.0, d.maxLen * progress)
                        local endX = d.x + d.dirX * curLen
                        local endY = d.y + d.dirY * curLen

                        -- Directional wet trail along exact slanted trajectory via native CreateLine
                        local tLine = d.trailLine
                        tLine:SetEndPoint("CENTER", overlayFrame, endX, endY)
                        tLine:SetAlpha(alpha * 0.90)
                        tLine:Show()

                        -- Swollen teardrop bead aligned with travel direction at the leading tip
                        local headScale = 1.0 - 0.28 * progress
                        local hW = d.headSize * headScale
                        local hH = hW * 1.32
                        d.headTex:SetSize(hW, hH)
                        d.headTex:SetPoint(
                            "CENTER", overlayFrame, "CENTER",
                            endX - d.dirX * (hW * 0.16),
                            endY - d.dirY * (hW * 0.16)
                        )
                        d.headTex:SetAlpha(alpha)
                    end
                end
            end
        end
    end

    if activeCount <= 0 and activeDrips <= 0 then
        activeCount = 0
        activeDrips = 0
        overlayFrame:SetScript("OnUpdate", nil)
    end
end

local function PlayImpactSoundIfEnabled()
    local db = ns.db
    if not db or not db.playSound or not PlaySound then
        return
    end
    local now = GetTime()
    if (now - lastSoundTime) < SOUND_COOLDOWN then
        return
    end
    lastSoundTime = now
    PlaySound(SOUND_KIT_IMPACT, "SFX", true)
end

-- Spawn a single blood or poison splatter into the pool
function ns.SpawnSplatter(amount, isTest, schoolMask)
    if not overlayFrame or not ns.db then
        return
    end
    local db = ns.db

    local slot, recycled = AcquireSlot()
    if not slot then
        return
    end

    local style = ResolveVisualStyle(schoolMask)
    local texPath = PickTextureForStyle(style)
    local tex = slot.tex
    tex:SetTexture(texPath)

    -- Damage-scaled size + subtle organic variance
    local dmgScale
    if isTest then
        -- Simulate realistic crit variance during live preview
        dmgScale = db.scaleByDamage and (0.88 + math_random() * 0.44) or 1.0
    else
        dmgScale = ComputeDamageScale(amount, true)
    end

    local organicVar = 0.92 + math_random() * 0.16
    local finalSize = BASE_PIXEL_SIZE * db.splatterSize * dmgScale * organicVar

    -- Realistic glass adhesion: when real-time drips are active, the impact stays firmly pinned on glass
    local sizeRatio = (finalSize - 70) / 220
    if sizeRatio < 0 then
        sizeRatio = 0
    elseif sizeRatio > 1 then
        sizeRatio = 1
    end
    local sagStretch, creepDistance
    if db.enableDrips then
        sagStretch    = 0.015 + sizeRatio * 0.015 -- stays firmly pinned while independent drips run down!
        creepDistance = 0.5   + sizeRatio * 1.0
    elseif style == "poison" then
        sagStretch    = 0.06 + sizeRatio * 0.05
        creepDistance = 3.0  + sizeRatio * 4.5
    else
        sagStretch    = 0.04 + sizeRatio * 0.04
        creepDistance = 1.5  + sizeRatio * 3.0
    end

    local px, py = PickPeripheralPosition(db.deadZone)

    -- True 3D screen-glass perspective: orient ballistic splash radially outward from screen center!
    -- All textures are canonically aligned along +X; atan2(py, px) points outward on every quadrant.
    local radialAngle = math_atan2(py, px) + math_rad(math_random(-14, 14))
    tex:SetRotation(radialAngle)

    local isLight = (style == "light")
    local totalDuration = db.duration
    local fadeDelay, fadeDuration
    local driftX, driftY = 0, 0
    local effectiveMaxAlpha = db.maxOpacity

    if isLight then
        tex:SetBlendMode("ADD")
        local lr, lg, lb = ResolveLightColor(schoolMask, isTest)
        tex:SetVertexColor(lr, lg, lb, 1.0)
        local driftDist = 5.0 + sizeRatio * 7.0
        driftX = math_cos(radialAngle) * driftDist
        driftY = math_sin(radialAngle) * driftDist
        effectiveMaxAlpha = math_min(1.0, db.maxOpacity * 1.35)
        fadeDelay = math_max(0.08, totalDuration * 0.24)
        fadeDuration = math_max(0.22, totalDuration - fadeDelay)
    else
        tex:SetBlendMode("BLEND")
        tex:SetVertexColor(1.0, 1.0, 1.0, 1.0)
        fadeDelay = math_max(IMPACT_DURATION + 0.08, totalDuration * FADE_DELAY_RATIO)
        fadeDuration = math_max(0.18, totalDuration - fadeDelay)
    end

    slot.active        = true
    slot.isLight       = isLight
    slot.age           = 0
    slot.duration      = totalDuration
    slot.fadeDelay     = fadeDelay
    slot.fadeDuration  = fadeDuration
    slot.x             = px
    slot.y             = py
    slot.baseSize      = finalSize
    slot.maxAlpha      = effectiveMaxAlpha
    slot.sagStretch    = sagStretch
    slot.creepDistance = creepDistance
    slot.driftX        = driftX
    slot.driftY        = driftY

    local initialSize = finalSize * (isLight and 0.78 or 0.90)
    tex:ClearAllPoints()
    tex:SetSize(initialSize, initialSize)
    tex:SetPoint("CENTER", overlayFrame, "CENTER", px, py)
    tex:SetAlpha(effectiveMaxAlpha * 0.45)
    tex:Show()

    if not recycled then
        activeCount = activeCount + 1
    end

    -- Spawn independent real-time gravity drips for liquid styles (Blood / Poison)
    if not isLight then
        SpawnGravityDrips(style, px, py, finalSize, radialAngle, totalDuration, db.maxOpacity)
    end

    if not overlayFrame:GetScript("OnUpdate") then
        overlayFrame:SetScript("OnUpdate", OnUpdate)
    end

    PlayImpactSoundIfEnabled()
end

function ns.TriggerTestCrit()
    ns.SpawnSplatter(nil, true)
end

function ns.ClearAllSplatters()
    for i = 1, POOL_SIZE do
        local slot = pool[i]
        if slot and slot.active then
            slot.active = false
            slot.tex:Hide()
        end
    end
    for i = 1, DRIP_POOL_SIZE do
        local d = dripPool[i]
        if d and d.active then
            d.active = false
            d.trailLine:Hide()
            d.headTex:Hide()
        end
    end
    activeCount = 0
    activeDrips = 0
    if overlayFrame then
        overlayFrame:SetScript("OnUpdate", nil)
    end
end

local function IsSecret(val)
    return issecretvalue and issecretvalue(val) or false
end

function ns.ApplyEngineSettings()
    if not ns.db then
        return
    end
    if overlayFrame then
        local strata = ns.db.strata or "TOOLTIP"
        overlayFrame:SetFrameStrata(strata)
        overlayFrame:SetFrameLevel(strata == "TOOLTIP" and 500 or (strata == "HIGH" and 50 or 0))
    end
    if eventFrame then
        if ns.db.enabled then
            local ok = CombatLogGetCurrentEventInfo and pcall(eventFrame.RegisterEvent, eventFrame, "COMBAT_LOG_EVENT_UNFILTERED")
            if ok then
                useUnitCombatFallback = false
                pcall(eventFrame.UnregisterEvent, eventFrame, "UNIT_COMBAT")
                pcall(eventFrame.UnregisterEvent, eventFrame, "PLAYER_ENTER_COMBAT")
                pcall(eventFrame.UnregisterEvent, eventFrame, "PLAYER_LEAVE_COMBAT")
                pcall(eventFrame.UnregisterEvent, eventFrame, "UNIT_SPELLCAST_SUCCEEDED")
                pcall(eventFrame.UnregisterEvent, eventFrame, "UNIT_SPELLCAST_SENT")
            else
                -- Fallback for restricted clients (e.g. Interface 16001 / 12.x API) where CLEU is blocked
                useUnitCombatFallback = true
                if eventFrame.RegisterUnitEvent then
                    pcall(eventFrame.RegisterUnitEvent, eventFrame, "UNIT_COMBAT", "target")
                    pcall(eventFrame.RegisterUnitEvent, eventFrame, "UNIT_SPELLCAST_SUCCEEDED", "player")
                    pcall(eventFrame.RegisterUnitEvent, eventFrame, "UNIT_SPELLCAST_SENT", "player")
                else
                    pcall(eventFrame.RegisterEvent, eventFrame, "UNIT_COMBAT")
                    pcall(eventFrame.RegisterEvent, eventFrame, "UNIT_SPELLCAST_SUCCEEDED")
                    pcall(eventFrame.RegisterEvent, eventFrame, "UNIT_SPELLCAST_SENT")
                end
                pcall(eventFrame.RegisterEvent, eventFrame, "PLAYER_ENTER_COMBAT")
                pcall(eventFrame.RegisterEvent, eventFrame, "PLAYER_LEAVE_COMBAT")
            end
        else
            pcall(eventFrame.UnregisterEvent, eventFrame, "COMBAT_LOG_EVENT_UNFILTERED")
            pcall(eventFrame.UnregisterEvent, eventFrame, "UNIT_COMBAT")
            pcall(eventFrame.UnregisterEvent, eventFrame, "PLAYER_ENTER_COMBAT")
            pcall(eventFrame.UnregisterEvent, eventFrame, "PLAYER_LEAVE_COMBAT")
            pcall(eventFrame.UnregisterEvent, eventFrame, "UNIT_SPELLCAST_SUCCEEDED")
            pcall(eventFrame.UnregisterEvent, eventFrame, "UNIT_SPELLCAST_SENT")
            isAutoAttacking = false
            ns.ClearAllSplatters()
        end
    end
end

-- Combat log handler (WoW Classic Era 1.15.5+ exact indices, with safe fallback for Interface 16001)
-- SWING_DAMAGE:          amount = 12, school = 14, critical = 18
-- RANGE_DAMAGE:          spellSchool = 14, amount = 15, school = 17, critical = 21
-- SPELL_DAMAGE:          spellSchool = 14, amount = 15, school = 17, critical = 21
-- SPELL_PERIODIC_DAMAGE: spellSchool = 14, amount = 15, school = 17, critical = 21
local function OnCombatEvent(_, event, unitTarget, action, flagText, unitAmount, unitSchool)
    if event == "PLAYER_ENTERING_WORLD" then
        playerGUID = UnitGUID("player")
        GetPlayerClassToken()
        isAutoAttacking = false
        return
    elseif event == "PLAYER_ENTER_COMBAT" then
        isAutoAttacking = true
        lastPlayerActionTime = GetTime()
        return
    elseif event == "PLAYER_LEAVE_COMBAT" then
        isAutoAttacking = false
        return
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" or event == "UNIT_SPELLCAST_SENT" then
        if not IsSecret(unitTarget) and unitTarget == "player" then
            lastPlayerActionTime = GetTime()
        end
        return
    end

    local db = ns.db
    if not db or not db.enabled then
        return
    end

    if event == "UNIT_COMBAT" then
        if not useUnitCombatFallback then
            return
        end
        if IsSecret(unitTarget) or IsSecret(action) or IsSecret(flagText) then
            return
        end
        if unitTarget ~= "target" or action ~= "WOUND" or flagText ~= "CRITICAL" then
            return
        end

        -- Strict player ownership & combat guard: never fire while idle/out-of-combat on other players' crits
        if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then
            return
        end
        if not UnitExists("target") or not UnitCanAttack("player", "target") then
            return
        end
        if UnitIsTapDenied and UnitIsTapDenied("target") then
            return
        end

        local now = GetTime()
        local recentAction = (now - lastPlayerActionTime) <= FALLBACK_ACTION_WINDOW
        local inCombat = UnitAffectingCombat and UnitAffectingCombat("player")
        -- Must be actively fighting (auto-attacking or recently cast/used an ability) AND either in combat or opening combat
        if not (isAutoAttacking or recentAction) then
            return
        end
        if not (inCombat or recentAction) then
            return
        end
        if (now - lastFallbackCritTime) < FALLBACK_MIN_INTERVAL then
            return
        end
        lastFallbackCritTime = now

        local safeAmount = (not IsSecret(unitAmount) and type(unitAmount) == "number") and unitAmount or nil
        local safeSchool = (not IsSecret(unitSchool) and type(unitSchool) == "number") and unitSchool or nil
        ns.SpawnSplatter(safeAmount, false, safeSchool)
        return
    end

    if not CombatLogGetCurrentEventInfo then
        return
    end

    local _, subevent, _, sourceGUID, _, _, _, _, _, _, _, arg12, _, arg14, arg15, _, arg17, arg18, _, _, arg21 = CombatLogGetCurrentEventInfo()
    if IsSecret(subevent) or IsSecret(sourceGUID) then
        return
    end

    -- Fast reject on non-matching subevent before any GUID lookup
    local amount, schoolMask
    if subevent == "SWING_DAMAGE" then
        if IsSecret(arg18) or not arg18 then
            return
        end
        amount = (not IsSecret(arg12)) and arg12 or nil
        schoolMask = (not IsSecret(arg14)) and arg14 or nil
    elseif subevent == "SPELL_DAMAGE" or subevent == "RANGE_DAMAGE" then
        if IsSecret(arg21) or not arg21 then
            return
        end
        amount = (not IsSecret(arg15)) and arg15 or nil
        schoolMask = (not IsSecret(arg17) and arg17) or ((not IsSecret(arg14)) and arg14) or nil
    elseif subevent == "SPELL_PERIODIC_DAMAGE" then
        if not db.includeDots or IsSecret(arg21) or not arg21 then
            return
        end
        amount = (not IsSecret(arg15)) and arg15 or nil
        schoolMask = (not IsSecret(arg17) and arg17) or ((not IsSecret(arg14)) and arg14) or nil
    else
        return
    end

    if not playerGUID then
        playerGUID = UnitGUID("player")
    end

    if sourceGUID ~= playerGUID then
        if not db.includePet then
            return
        end
        local petGUID = UnitGUID("pet")
        if not petGUID or IsSecret(petGUID) or sourceGUID ~= petGUID then
            return
        end
    end

    ns.SpawnSplatter(amount, false, schoolMask)
end

function ns.InitEngine()
    if overlayFrame then
        ns.ApplyEngineSettings()
        return
    end

    -- Non-blocking full-screen overlay (top-most foreground glass by default, always click-through)
    local initStrata = (ns.db and ns.db.strata) or "TOOLTIP"
    overlayFrame = CreateFrame("Frame", "BloodyCritOverlay", UIParent)
    overlayFrame:SetAllPoints(UIParent)
    overlayFrame:SetFrameStrata(initStrata)
    overlayFrame:SetFrameLevel(initStrata == "TOOLTIP" and 500 or (initStrata == "HIGH" and 50 or 0))
    overlayFrame:EnableMouse(false)

    -- Pre-allocate 28 reusable Texture objects (zero allocation during combat)
    for i = 1, POOL_SIZE do
        local tex = overlayFrame:CreateTexture(nil, "OVERLAY", nil, (i % 8) - 4)
        tex:SetBlendMode("BLEND")
        tex:Hide()
        pool[i] = {
            tex          = tex,
            active       = false,
            age          = 0,
            duration     = 2.0,
            fadeDelay    = 0.6,
            fadeDuration = 1.4,
            x            = 0,
            y            = 0,
            baseSize      = BASE_PIXEL_SIZE,
            maxAlpha      = 0.35,
            sagStretch    = 0.06,
            creepDistance = 3.0,
            isLight       = false,
            driftX        = 0,
            driftY        = 0,
        }
    end

    -- Pre-allocate 48 reusable directional gravity drip rivulets (CreateLine trail + rotated bead head)
    for i = 1, DRIP_POOL_SIZE do
        local trailLine = overlayFrame:CreateLine(nil, "OVERLAY", nil, 5)
        trailLine:SetBlendMode("BLEND")
        trailLine:Hide()

        local headTex = overlayFrame:CreateTexture(nil, "OVERLAY", nil, 6)
        headTex:SetBlendMode("BLEND")
        headTex:Hide()

        dripPool[i] = {
            trailLine     = trailLine,
            headTex       = headTex,
            active        = false,
            age           = 0,
            delay         = 0.15,
            runDuration   = 1.4,
            totalDuration = 2.4,
            fadeDelay     = 1.0,
            fadeDuration  = 1.4,
            x             = 0,
            y             = 0,
            dirX          = 0,
            dirY          = -1,
            travelAngle   = -HALF_PI,
            trailW        = 14,
            maxLen        = 110,
            headSize      = 15,
            maxAlpha      = 0.35,
            stickPhase    = 0,
        }
    end

    -- Combat log & player GUID listener
    eventFrame = CreateFrame("Frame")
    eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    eventFrame:SetScript("OnEvent", OnCombatEvent)

    playerGUID = UnitGUID("player")
    GetPlayerClassToken()
    ns.ApplyEngineSettings()
end
