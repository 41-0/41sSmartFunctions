-- ==========================================================
-- SETTINGS INITIALIZATION
-- ==========================================================
fo_Settings = fo_Settings or {}

-- Character preferences live inside one account-level SavedVariables table.
local fo_CurrentProfile
local function fo_copySetting(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = fo_copySetting(item) end
    return result
end
function fo_GetSettings()
    return fo_CurrentProfile or fo_Settings or {}
end
function fo_GetRecoverySettings() return fo_GetSettings() end
local function fo_InitializeCharacterSettings()
    local realm = GetRealmName()
    local name = UnitName("player")
    if not realm or realm == "" or not name or name == "" or name == "Unknown"
        or name == UNKNOWNOBJECT then return end
    if type(fo_CharacterSettings) ~= "table" then fo_CharacterSettings = {} end
    if type(fo_CharacterSettings[realm]) ~= "table" then fo_CharacterSettings[realm] = {} end
    local profile = fo_CharacterSettings[realm][name]
    local fresh = type(profile) ~= "table"
    if fresh then profile = {}; fo_CharacterSettings[realm][name] = profile end
    local defaults = fo_copySetting(fo_DefaultSettings or {})
    defaults.foodPriority = 3; defaults.drinkPriority = 3
    defaults.recoveryPreferConjured = true; defaults.recoveryAvoidBuffFood = true
    defaults.dismountTravelForm = true
    defaults.dismountAquaticForm = true
    defaults.dismountGhostWolf = true
    for key, default in pairs(defaults) do
        if profile[key] == nil then
            local value
            if fresh and fo_Settings then value = fo_Settings[key] end
            if value == nil then value = default end
            profile[key] = fo_copySetting(value)
        end
    end
    -- Import the preceding release's per-character recovery table once.
    if not profile.recoveryMigrated then
        if type(fo_RecoverySettings) == "table" then
            for _, key in ipairs({"foodPriority", "drinkPriority", "recoveryPreferConjured", "recoveryAvoidBuffFood"}) do
                if fo_RecoverySettings[key] ~= nil then profile[key] = fo_RecoverySettings[key] end
            end
        end
        profile.recoveryMigrated = true
    end
    fo_RecoverySettings = nil -- read compatibility only; do not keep character-folder preferences.
    fo_CurrentProfile = profile
end

-- Safety limit for spellbook scans.
-- Shared with druid.lua, which is loaded after core.lua.
FO_MAX_SPELLBOOK_SLOTS = 1024

-- Maximum number of Buffs
FO_MAX_UNIT_AURAS = 32


-- ==========================================================
-- SCANNER
-- ==========================================================

function fo_GetScanner()
    if not _G["FoAuraScanner"] then
        local frame = CreateFrame("GameTooltip", "FoAuraScanner", nil, "GameTooltipTemplate")
    end
    return _G["FoAuraScanner"]
end

-- ==========================================================
-- SAFE SCANNER WRAPPER
-- ==========================================================
-- func: A function that describes the task to be performed using the scanner
function fo_scan(setupFunc, readFunc)
    local scanner = fo_GetScanner()

    -- Remove data left by the previous scan.
    scanner:Hide()
    scanner:SetOwner(WorldFrame, "ANCHOR_NONE")
    scanner:ClearLines()

    -- Phase 1: Set the buff, debuff or item to scan.
    local setupStatus, setupResult = pcall(setupFunc, scanner)

    if not setupStatus then
        scanner:Hide()
        scanner:ClearLines()
        return nil
    end

    -- Force the tooltip contents to be prepared before reading them.
    scanner:Show()

    local result = setupResult

    -- Phase 2: Read the prepared tooltip when requested.
    if readFunc then
        local readStatus
        readStatus, result = pcall(readFunc, scanner, setupResult)

        if not readStatus then
            result = nil
        end
    end

    -- Always clean up after the scan.
    scanner:Hide()
    scanner:ClearLines()

    return result
end

-- ==========================================================
-- Public API (Functions to use in Macros)
-- ==========================================================

-- Debug Tool: Show all textures on your current target
function fo_showTargetTexture()
    local unit = "target"
    if not UnitExists(unit) then
        DEFAULT_CHAT_FRAME:AddMessage("No target selected.")
        return
    end
    DEFAULT_CHAT_FRAME:AddMessage("|cff00ffff--- Target Buff/Debuff Textures ---|r")
    local types = { "HELPFUL", "HARMFUL" }
    for _, auraType in pairs(types) do
        DEFAULT_CHAT_FRAME:AddMessage("|cffaaaaaa[" .. auraType .. "]|r")
        -- UnitBuff, UnitDebuff starts from 1
        for i = 1, FO_MAX_UNIT_AURAS do
            local texture
            if auraType == "HELPFUL" then
                texture = UnitBuff(unit, i)
            else
                texture = UnitDebuff(unit, i)
            end

            if not texture then break end
            DEFAULT_CHAT_FRAME:AddMessage(string.format("|cffffff00[%d]|r %s", i, texture))
        end
    end
end

-- ==========================================================
-- Class Detection
-- ==========================================================

function fo_class(class, unit)
	if class then
		local unit = unit or "target"
		local _, c = UnitClass(unit)
		if c then
			if string.lower(c) == string.lower(class) then
				return true
			end
		end
	end
	return false
end
function fo_isDruid(unit)
	return fo_class("DRUID", unit)
end
function fo_isHunter(unit)
	return fo_class("HUNTER", unit)
end
function fo_isPaladin(unit)
	return fo_class("PALADIN", unit)
end
function fo_isPriest(unit)
	return fo_class("PRIEST", unit)
end
function fo_isMage(unit)
	return fo_class("MAGE", unit)
end
function fo_isRogue(unit)
	return fo_class("ROGUE", unit)
end
function fo_isShaman(unit)
	return fo_class("SHAMAN", unit)
end
function fo_isWarlock(unit)
	return fo_class("WARLOCK", unit)
end
function fo_isWarrior(unit)
	return fo_class("WARRIOR", unit)
end

-- ==========================================================
-- Universal Logic Engine
-- ==========================================================

--- [CORE LOGIC: TARGET ACQUISITION]
-- The "Brain" of the system. Centralizes all targeting decisions into one place.
-- It normalizes position-independent arguments (arg2, arg3) into logic flags.
-- Priority: ForceSelf > Mouseover (Helpful > Harmful w/ Flag) > Target > Auto-Self Setting.
-- ==========================================================
-- SMART TARGETING ENGINE (Refined)
-- ==========================================================
local function _GetSmartTarget(spellName, ...)
    local flags = {
        isSelf = false,
        isSmartHostile = false,
        isDisableSelf = false,
        unitID = nil
    }

    -- Standardize input from variable args or table relay
    local argsToProcess = arg
    if type(arg[1]) == "table" then
        argsToProcess = arg[1]
    end

    local n = argsToProcess.n or table.getn(argsToProcess)
    for i = 1, n do
        local v = argsToProcess[i]
        if type(v) == "string" then
            local l = string.lower(v)
            -- 1. Scan for known flags
            if l == "s" or l == "self" then
                flags.isSelf = true
            elseif l == "m" or l == "mo" then
                flags.isSmartHostile = true
            elseif l == "d" or l == "no-self" then
                flags.isDisableSelf = true
                -- 2. Ignore PCC and empty strings, treat rest as UnitID
            elseif v ~= "" and not string.find(l, "^pcc") then
                flags.unitID = v
            end
        end
    end

    -- Priority-based unit resolution
    if flags.isSelf then return "player" end
    if flags.unitID then return flags.unitID end

    if UnitExists("mouseover") then
        if UnitCanAssist("player", "mouseover") then return "mouseover" end
        if flags.isSmartHostile and UnitCanAttack("player", "mouseover") then
            return "mouseover"
        end
    end

    if UnitExists("target") then return "target" end

    -- The "d" flag guard: prevents fallback to self
    if flags.isDisableSelf then return nil end

    -- Final fallback to player if enabled in settings
    if fo_GetSettings().selfCastEnabled then
        return "player"
    end

    return nil
end

function fo_getSmartTarget(spellName, arg2, arg3)
    return _GetSmartTarget(spellName, arg2, arg3)
end

-- DUAL LOGIC ENGINE
-- This logic is decoupled to support both spells (fo_castDual) and items (something like fo_itemDual).
-- It is designed as a standalone function to allow for future expansion of
-- decision criteria (e.g., checking for specific buffs, debuffs, or spell reflection)
-- without needing to modify the core casting or item usage functions.
function fo_dualLogic(helpVal, harmVal, unit)
    -- If the resolved unit exists and is an enemy, pick the Harmful side.
    if unit and UnitExists(unit) and UnitCanAttack("player", unit) then
        return harmVal
    end
    -- Default to the Helpful side.
    return helpVal
end

--- SPELL NAME NORMALIZER
-- Removes " (Rank X)" suffix from spell names for logic comparisons.
-- Necessary because CastingBarFrame.spellName often excludes rank info.
-- ==========================================================
-- UTILS: SPELL NAME NORMALIZATION
-- ==========================================================
local function _GetPureName(spellName)
    if not spellName then return "" end

    -- 1. First, convert to lowercase to handle any case sensitivity
    local name = string.lower(spellName)

    -- 2. Remove rank info.
    -- Vanilla patterns: " (rank 1)", "(rank 1)", " rank 1"
    -- We use a more aggressive pattern to strip anything after 'rank'
    name = string.gsub(name, "%s?%(?rank%s?%d+%)?", "")

    -- 3. Trim extra spaces from ends
    name = string.gsub(name, "^%s*(.-)%s*$", "%1")

    return name
end
function fo_getPureName(spellName)
    return _GetPureName(spellName)
end

--- Interceptor
fo_castFilters = {}
function fo_registerFilter(func)
    table.insert(fo_castFilters, func)
end

-- ==========================================================
-- CORE CASTING FUNCTION (With Immediate Nil Guard)
-- ==========================================================
function fo_cast(spellName, ...)
    -- [1] Capture arguments using the built-in 'arg' table
    -- In Lua 5.0, 'arg' is automatically created for any vararg function.
    -- We've confirmed 'arg' can be used directly.
    local args = arg or {}
    if not spellName or spellName == "" then return end

    -- [2] Filter Check (e.g., Shapeshift/Stance checks)
    local lowerName = string.lower(spellName)
    if fo_castFilters then
        for i = 1, table.getn(fo_castFilters) do
            local filterFunc = fo_castFilters[i]
            if filterFunc(lowerName) == false then return end
        end
    end

    -- [3] Rank Handling
    if string.find(spellName, "[^0-9]%)$") and not string.find(spellName, "%(%)$") then
        spellName = spellName .. "()"
    end

    -- [4] Target Resolution
    -- Use the captured 'args' for smart targeting logic.
    local target = _GetSmartTarget(spellName, unpack(args))
    if not target then return end

    -- [6] Execution
    CastSpellByName(spellName, target)
end

-- Hybrid Dual Cast (Re-implemented using the Logic Engine)
function fo_castDual(helpSpell, harmSpell, ...)
    -- 1. Identify the target unit using the shared engine (resolves m, d, s, etc.)
    local args = arg or {}

    local unit = _GetSmartTarget(helpSpell, unpack(args))

    -- 2. Guard: If "d" is set and no target is found, stop immediately to prevent auto-self cast.
    if not unit then return end

    -- 3. Determine which spell to use based on the unit's reaction.
    local spell = fo_dualLogic(helpSpell, harmSpell, unit)

    -- 4. Relay the final decision to fo_cast for execution and PCC handling.
    -- We unpack the original arguments to ensure PCC options are passed.
    fo_cast(spell, unit, unpack(args))
end

-- ==========================================================
-- Aura Checker
-- ==========================================================

--- Core logic for aura scanning using texture paths and tooltip text.

-- Extract the stack condition while preserving other argument positions.
local function _ParseAuraArgs(...)
    local condition
    local targets = {}
    local count = 0

    for i = 1, arg.n do
        local value = arg[i]

        if type(value) == "string"
            and string.find(value, "^%s*[<>=~]") then

            -- Multiple conditions are treated as invalid.
            if condition then
                return false
            end

            condition = value
        else
            count = count + 1
            targets[count] = value
        end
    end

    return condition, targets[1], targets[2], targets[3]
end

-- No condition means the original existence check.
local function _CheckAuraStacks(stacks, condition)
    if condition == nil then
        return true
    end
    if type(condition) ~= "string" then
        return false
    end

    local _, _, operator, number = string.find(
        condition,
        "^%s*([<>=~]+)%s*(%d+)%s*$"
    )

    if not operator then
        return false
    end

    local required = tonumber(number)

    -- Non-stacking auras may report zero; treat their presence as one.
    stacks = tonumber(stacks) or 0
    if stacks < 1 then
        stacks = 1
    end

    if operator == "=" or operator == "==" then
        return stacks == required
    elseif operator == "~=" then
        return stacks ~= required
    elseif operator == ">" then
        return stacks > required
    elseif operator == ">=" then
        return stacks >= required
    elseif operator == "<" then
        return stacks < required
    elseif operator == "<=" then
        return stacks <= required
    end

    return false
end

-- Only player tooltip names are reused. Read textures and stacks live.
local playerNames = { {}, {} }
local namesExpire = 0
local function readAuraName()
    local line = _G["FoAuraScannerTextLeft1"]
    local name = line and line:GetText()
    if name and name ~= "" then return strlower(name) end
end

local function auraMatches(texture, name, query)
    return name == query or string.find(texture, query, 1, true)
end

local function matchesAny(texture, name, query)
    if query then return auraMatches(texture, name, query) end
    -- Preserve the original texture substring and exact tooltip comparisons.
    return auraMatches(texture, name, "stealth")
        or auraMatches(texture, name, "shadowmeld")
        or auraMatches(texture, name, "prowl")
        or auraMatches(texture, name, "ability_stealth")
        or auraMatches(texture, name, "ability_ambush")
end

local function scanAuras(unit, query, condition)
    if not unit or not UnitExists(unit) then return false end
    local player = unit == "player"
    local now = player and GetTime()
    if player and now >= namesExpire then
        namesExpire = now + 1
        for kind = 1, 2 do
            for _, entry in pairs(playerNames[kind]) do entry.name = nil end
        end
    end
    for kind = 1, 2 do
        local getAura = kind == 1 and UnitBuff or UnitDebuff
        local slots = player and playerNames[kind]
        for i = 1, FO_MAX_UNIT_AURAS do
            local texture, stacks = getAura(unit, i)
            if not texture then break end
            if _CheckAuraStacks(stacks, condition) then
                local entry = slots and slots[i]
                if slots and not entry then
                    entry = {}
                    slots[i] = entry
                end
                if entry and entry.texture ~= texture then
                    entry.texture, entry.lower, entry.name = texture, strlower(texture), nil
                end
                local lower = entry and entry.lower or strlower(texture)
                local name = entry and entry.name
                if matchesAny(lower, name, query) then return true end
                if not name then
                    name = fo_scan(function(scanner)
                        if kind == 1 then scanner:SetUnitBuff(unit, i)
                        else scanner:SetUnitDebuff(unit, i) end
                    end, readAuraName)
                    if entry then entry.name = name end
                    if name and matchesAny("", name, query) then return true end
                end
            end
        end
    end
    return false
end

local function _CheckAuraByName(spellName, unit, condition)
    if not spellName or spellName == "" then return false end
    return scanAuras(unit, strlower(spellName), condition)
end

-- Smart Aura Check
-- @param spellName: e.g., "Moonfire(Rank 1)" or "Moonfire"
-- @param unit: The unit to inspect. Accepts standard WoW unit IDs such as "target", "player", "pet", "party1", or "mouseover". Defaults to "target" if omitted.
-- Matches fo_cast behavior: uses the Brain to resolve target.
-- Usage in Macro: fo_aura("Rejuvenation", "s") -> Self
--                 fo_aura("Moonfire", "m")     -> Mouseover/Target

function fo_aura(spellName, ...)
    local condition, arg2, arg3, arg4 = _ParseAuraArgs(unpack(arg, 1, arg.n))
    if condition == false then return false end

    local unit = _GetSmartTarget(spellName, arg2, arg3, arg4)
    if not unit then return false end

    return _CheckAuraByName(_GetPureName(spellName), unit, condition)
end


--- [Direct Interface] Manual Unit ID Check
-- For specific needs: "targettarget", "raid1", "focus", etc.
-- This is kept separate to prevent interference with Smart Logic.
function fo_auraUnit(spellName, ...)
    local condition, unit = _ParseAuraArgs(unpack(arg, 1, arg.n))
    if condition == false then return false end

    return _CheckAuraByName(
        _GetPureName(spellName),
        unit or "target",
        condition
    )
end

--- [Shortcut Interface] Dedicated Player Check
-- The most common check, optimized for speed and clarity.
function fo_auraSelf(spellName, condition)
    return _CheckAuraByName(
        _GetPureName(spellName),
        "player",
        condition
    )
end


-- Example: fo_playerAuraTimeLeft("Rejuvenation", 3)
-- Returns true when a matching player aura has <= seconds remaining.
function fo_playerAuraTimeLeft(spellName, seconds)
    if type(spellName) ~= "string" or spellName == "" then
        return false
    end
    if type(seconds) ~= "number" or seconds < 0 then
        return false
    end

    local searchName = strlower(_GetPureName(spellName))
    local filters = { "HELPFUL", "HARMFUL" }

    for _, filter in ipairs(filters) do
        for i = 0, FO_MAX_UNIT_AURAS - 1 do
            local buffIndex = GetPlayerBuff(i, filter)
            if not buffIndex or buffIndex < 0 then
                break
            end

            local texture = GetPlayerBuffTexture(buffIndex)
            local isMatch = texture
                and string.find(strlower(texture), searchName, 1, true)

            if not isMatch then
                isMatch = fo_scan(
                    function(scanner)
                        scanner:SetPlayerBuff(buffIndex)
                    end,
                    function(scanner)
                        local line = _G["FoAuraScannerTextLeft1"]
                        local name = line and line:GetText()
                        return name and strlower(name) == searchName
                    end
                )
            end

            if isMatch then
                local remaining = GetPlayerBuffTimeLeft(buffIndex)
                -- A zero timer also represents an aura without a duration.
                if type(remaining) == "number"
                    and remaining > 0
                    and remaining <= seconds then
                    return true
                end
            end
        end
    end

    return false
end

-- ==========================================================
-- RESOURCE CHECKER (Standardized & Fixed)
-- ==========================================================

-- PUBLIC FUNCTION: Returns absolute missing HP
function fo_lifeDeficit(unitArg)
    local unit = _GetSmartTarget(nil, unitArg) or "player"
    if UnitExists(unit) then
        return UnitHealthMax(unit) - UnitHealth(unit)
    end
    return 0
end

-- PUBLIC FUNCTION: Returns absolute missing Power
function fo_powerDeficit(unitArg)
    local unit = _GetSmartTarget(nil, unitArg) or "player"
    if UnitExists(unit) then
        return UnitManaMax(unit) - UnitMana(unit)
    end
    return 0
end

local function _ResourceLogic(input, arg2, arg3, unit)
    -- 1. Initial validation
    if not input or not unit or not UnitExists(unit) then return false end

    local stat, op, threshold

    -- 2. Parsing (Splitting "pd > 100")
    if type(input) == "string" then
        local _, _, s, o, v = string.find(input, "([^%s<>!=]+)%s*([<>!=]+)%s*(.*)")
        if s and o and v then
            stat, op, threshold = s, o, v
        else
            stat, op, threshold = input, arg2, arg3
        end
    else
        stat, op, threshold = input, arg2, arg3
    end

    -- [CRITICAL] Safety check: If parsing failed or args are missing, stop here!
    if not stat or not op or not threshold then return false end

    -- 3. Now it is safe to normalize
    stat = string.lower(stat)
    local current, max = 0, 0

    if stat == "ld" or stat == "hd" then
        current = fo_lifeDeficit(unit)
        max = UnitHealthMax(unit)
    elseif stat == "pd" or stat == "md" then
        current = fo_powerDeficit(unit)
        max = UnitManaMax(unit)
    elseif stat == "l" or stat == "hp" then
        current, max = UnitHealth(unit), UnitHealthMax(unit)
    elseif stat == "p" or stat == "mana" then
        current, max = UnitMana(unit), UnitManaMax(unit)
    else
        return false
    end

    -- 4. Threshold Conversion (Handle % and tonumber)
    local targetVal = 0
    if type(threshold) == "string" and string.find(threshold, "%%") then
        local num = tonumber((string.gsub(threshold, "%%", ""))) or 0
        targetVal = (max * num) / 100
    else
        targetVal = tonumber(threshold) or 0
    end

    -- 5. Final Comparison Logic
    if op == ">" then return current > targetVal end
    if op == "<" then return current < targetVal end
    if op == ">=" then return current >= targetVal end
    if op == "<=" then return current <= targetVal end
    if op == "==" or op == "=" then return current == targetVal end
    if op == "!=" or op == "~=" then return current ~= targetVal end

    return false
end

-- [Main] Smart Targeting Entry Point
function fo_RS(input, arg2, arg3)
    -- This correctly identifies the unit before logic starts
    local unit = _GetSmartTarget("RSCheck", arg2, arg3)
    return _ResourceLogic(input, arg2, arg3, unit)
end

-- [Sub] Manual Targeting Entry Point
function fo_RSUnit(input, unit)
    return _ResourceLogic(input, nil, nil, unit or "target")
end

-- ==========================================================
-- Coolddown Checker
-- ==========================================================
-- Returns true ONLY if the spell is on a real cooldown (longer than the GCD).
-- Useful for skipping spells that are not ready yet.
-- Build the index lazily, never inside spellbook change events.
local spellSlots, spellRanks
local function spellKey(spellName)
    if not spellSlots then
        local slots, ranks = {}, {}
        for i = 1, FO_MAX_SPELLBOOK_SLOTS do
            local name, rank = GetSpellName(i, "spell")
            if not name then break end
            local key = string.lower(name)
            slots[key] = slots[key] or i
            if rank then
                local _, _, number = string.find(rank, "(%d+)")
                local n = tonumber(number)
                if n and n > (ranks[key] or 1) then ranks[key] = n end
            end
        end
        if next(slots) then spellSlots, spellRanks = slots, ranks end
        return string.lower(spellName), slots, ranks
    end
    return string.lower(spellName), spellSlots, spellRanks
end

function fo_CD(spellName)
    local key, slots = spellKey(spellName)
    if not slots[key] then return false end
    local _, duration = GetSpellCooldown(slots[key], "spell")
    return (duration or 0) > 1.5
end

function fo_hasSpell(spellName)
    local key, slots = spellKey(spellName)
    return slots[key] ~= nil
end

function fo_getMaxRank(spellName)
    local key, slots, ranks = spellKey(spellName)
    return ranks[key] or 1
end

-- ==========================================================
-- Combat Utilities
-- ==========================================================

local fo_isMeleeActive = false  -- Flag based on PLAYER_ENTER_COMBAT
local fo_attackSlot = nil       -- Cached slot for Attack
local fo_shootSlot = nil        -- Cached slot for Shoot (Wand)

-- Update the cache for action bar slots to avoid 120-loop every frame
local attackRetry = 0
function fo_UpdateActionCache()
    attackRetry = GetTime() + 0.5
    fo_attackSlot = nil
    fo_shootSlot = nil

    -- Get the texture of the currently equipped wand (Slot 18 is Ranged)
    local rangedTexture = GetInventoryItemTexture("player", 18)

    for i = 1, 120 do
        -- 1. Melee Attack (Standard API)
        if IsAttackAction(i) then
            fo_attackSlot = i
        end

        -- 2. Shoot (Wand)
        -- Compare the action's texture with the equipped wand's texture
        local actionTexture = GetActionTexture(i)
        if actionTexture and rangedTexture and actionTexture == rangedTexture then
            fo_shootSlot = i
        end

        -- Optimization: Stop if both found
        if fo_attackSlot and fo_shootSlot then break end
    end
end


-- ==========================================================
-- Deferred Action Bar Cache Update
-- ==========================================================

local FO_ACTION_CACHE_UPDATE_DELAY = 0.5
local fo_actionCacheElapsed = 0
local fo_actionCacheUpdateFrame = CreateFrame("Frame")

fo_actionCacheUpdateFrame:Hide()

local function fo_RequestActionCacheUpdate()
    -- Restart the delay whenever another related event arrives.
    fo_actionCacheElapsed = 0
    fo_actionCacheUpdateFrame:Show()
end

fo_actionCacheUpdateFrame:SetScript("OnUpdate", function()
    fo_actionCacheElapsed = fo_actionCacheElapsed + (arg1 or 0)

    if fo_actionCacheElapsed >= FO_ACTION_CACHE_UPDATE_DELAY then
        fo_actionCacheUpdateFrame:Hide()
        fo_actionCacheElapsed = 0
        fo_UpdateActionCache()
    end
end)




-- Resolve the unit using the shared Smart Targeting System.
function fo_isCombat(arg2, arg3)
    local unit = _GetSmartTarget(nil, arg2, arg3)
    if not unit or not UnitExists(unit) then return false end
    if UnitAffectingCombat(unit) then return true end
    return false
end

-- Player-only check, independent of targeting and self-cast settings.
function fo_playerInCombat()
    if UnitAffectingCombat("player") then return true end
    return false
end

-- Returns true if the player is currently casting a spell,
-- based on the latest server-side events.
function fo_isCasting()
    -- Returns the boolean state from our event monitor
    if fo_castState and fo_castState.isCasting then
        return true
    end
    return false
end

-- Returns true if the player is Stealthed or Shadowmelded.
-- Uses both name and texture checks for maximum reliability in Vanilla 1.12.
function fo_isStealth()
    return scanAuras("player")
end

-- Spamsafe stealth entry with Form-awareness for Druids.
function fo_startStealth()
    if fo_isStealth() or fo_playerInCombat() then
        return
    end
    local _, class = UnitClass("player")
    if class == "ROGUE" then
        CastSpellByName("Stealth")
    elseif class == "DRUID" and UnitPowerType("player") == 3 then
        CastSpellByName("Prowl")
    else
        CastSpellByName("Shadowmeld")
    end
end

-- Main function to check if Melee Attack is active (Two-tier detection)
function fo_isAttacking()
    if (fo_attackSlot and not IsAttackAction(fo_attackSlot))
        or (not fo_attackSlot and GetTime() >= attackRetry) then
        fo_UpdateActionCache()
    end
    if fo_attackSlot then
        if IsCurrentAction(fo_attackSlot) then
            return true
        end
    end
    return false
end

-- Starts auto-attack without toggling off.
-- Does not break Stealth/Shadowmeld unless 'force' is provided.
function fo_startAttack(force)
    if fo_isAttacking() then return end
    if force or not fo_isStealth() then AttackTarget() end
end

-- Main function to check if Auto-Shoot/Wand is active (Cache-based)
function fo_isShooting()
    if fo_autoRepeatActive then return true end

    -- Also detect active Hunter Auto Shot after reload, before a start event.
    local _, class = UnitClass("player")
    if class == "HUNTER" then
        for slot = 1, 120 do
            local active = IsAutoRepeatAction(slot)
            if active == 1 or active == true then return true end
        end
    end

    if fo_shootSlot then
        if IsAutoRepeatAction(fo_shootSlot) then
            return true
        end
    end

    -- if IsCurrentCast("Shoot") or IsCurrentCast("Auto Shot") then
    --     return true
    -- end

    return false
end

-- ==========================================================
-- Modular Healing Engines
-- ==========================================================

function fo_autoRankDual(helpSpell, harmSpell, lowHelpRank, midHelpRank, highHelpRank, lowThreshold, midThreshold)
    -- Default values
    lowHelpRank  = lowHelpRank or 3
    midHelpRank  = midHelpRank or 5
    highHelpRank = highHelpRank or "max"
    lowThreshold = lowThreshold or "25%"
    midThreshold = midThreshold or "50%"

    local heal   = fo_getPureName(helpSpell)

    -- Rank decision
    local rank
    if fo_RS("ld<" .. lowThreshold) then
        rank = lowHelpRank
    elseif fo_RS("ld<" .. midThreshold) then
        rank = midHelpRank
    else
        rank = highHelpRank
    end

    -- Construction
    local spellString
    if rank == "max" then
        spellString = heal
    else
        spellString = heal .. "(Rank " .. rank .. ")"
    end

    -- Debug Output
    -- Added logic for checking output in chat
    -- print("[Debug] Casting: " .. spellString .. " (Thresholds: " .. lowThreshold .. ", " .. midThreshold .. ")")
    -- Execute
    fo_castDual(spellString, harmSpell)
end


-- ==========================================================
-- MAIN EVENT HANDLER (Integrated & Fixed)
-- ==========================================================


local FO_EVENT_HANDLER = CreateFrame("Frame")

FO_EVENT_HANDLER:RegisterEvent("PLAYER_AURAS_CHANGED")
FO_EVENT_HANDLER:RegisterEvent("SPELLS_CHANGED")
-- [1] Utility Events
FO_EVENT_HANDLER:RegisterEvent("START_AUTOREPEAT_SPELL")
FO_EVENT_HANDLER:RegisterEvent("STOP_AUTOREPEAT_SPELL")
FO_EVENT_HANDLER:RegisterEvent("VARIABLES_LOADED")
FO_EVENT_HANDLER:RegisterEvent("PLAYER_ENTERING_WORLD")
FO_EVENT_HANDLER:RegisterEvent("UNIT_INVENTORY_CHANGED")

-- Intentionally disabled for stability.
-- On this client, ACTIONBAR_SLOT_CHANGED may fire repeatedly during
-- talent or Brainwasher operations and appears to cause client crashes.
-- Action caches are still refreshed on login and equipment changes.
-- *** Also see Line 796 ***
-- FO_EVENT_HANDLER:RegisterEvent("ACTIONBAR_SLOT_CHANGED")

FO_EVENT_HANDLER:SetScript("OnEvent", function()
    if event == "PLAYER_AURAS_CHANGED" then namesExpire = 0; return end
    if event == "SPELLS_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
        spellSlots, spellRanks = nil, nil
        namesExpire = 0
    end
    -- DEBUGG
    -- DEFAULT_CHAT_FRAME:AddMessage("DEBUG: Event received: " .. tostring(event))

    local event = event
    if event == "START_AUTOREPEAT_SPELL" then
        fo_autoRepeatActive = true
        return
    elseif event == "STOP_AUTOREPEAT_SPELL" then
        fo_autoRepeatActive = false
        return
    end
    -- CASE 1: Settings Initialization
    if event == "VARIABLES_LOADED" then
        fo_Settings = fo_Settings or {}
        fo_InitializeCharacterSettings()
        return
    end

    -- CASE 3: Action Bar Cache Management

    -- Intentionally disabled for stability.
    -- if event == "ACTIONBAR_SLOT_CHANGED" or event == "UNIT_INVENTORY_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
    if event == "UNIT_INVENTORY_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
        if event == "PLAYER_ENTERING_WORLD" then fo_InitializeCharacterSettings() end
        if event == "UNIT_INVENTORY_CHANGED" and arg1 ~= "player" then
            return
        end
        fo_RequestActionCacheUpdate()
        return
    end

end)

-- Report the client dependency once per login/reload, after addon loading.
local fo_LoadNotice = CreateFrame("Frame")
fo_LoadNotice:RegisterEvent("PLAYER_LOGIN")
fo_LoadNotice:SetScript("OnEvent", function()
    fo_LoadNotice:UnregisterEvent("PLAYER_LOGIN")
    local version = getglobal("SUPERWOW_VERSION")
    local detected = (type(version) == "string" and version ~= "")
        or (type(version) == "number" and version > 0)
        or type(getglobal("SetAutoloot")) == "function"

    if detected then
        DEFAULT_CHAT_FRAME:AddMessage(
            "|cff66ff6641's Smart Functions loaded. SuperWoW: Detected|r"
        )
    else
        DEFAULT_CHAT_FRAME:AddMessage(
            "|cffff333341's Smart Functions: SuperWoW not detected! Most features will not work. Please install and enable SuperWoW.|r"
        )
    end
end)


-- Food/drink selection: English tooltip effects, no fixed item catalogue.
local fo_RecoveryCache = {}
local fo_RecoveryScanner
local fo_LastRecoveryUse = -10
local function fo_recoveryTrue(value) return value == true or value == 1 end
local function fo_recoveryNumber(text)
    return tonumber((string.gsub(text or "", ",", "")))
end
local function fo_parseRecovery(lines)
    local text = string.lower(table.concat(lines, " "))
    text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
    text = string.gsub(text, "|r", "")
    text = string.gsub(text, "%s+", " ")
    text = string.gsub(text, "hit points", "health")
    local _, useEnd = string.find(text, "use:%s*")
    if not useEnd then return nil, "No Use effect" end
    local effect = string.sub(text, useEnd + 1)
    if not string.find(effect, "must remain seated", 1, true)
        and not string.find(effect, "must be seated", 1, true) then
        return nil, "No seated recovery effect"
    end
    if not string.find(effect, "restor") and not string.find(effect, "regenerat") then
        return nil, "Unrecognized recovery effect"
    end
    local result = {conjured = string.find(text, "conjured", 1, true) ~= nil}
    local _, _, level = string.find(text, "requires level (%d+)")
    result.level = tonumber(level) or 1
    result.buff = false
    for _, word in ipairs({"well fed", "stamina", "spirit", "strength", "agility", "intellect", "attack power", "spell power", "increases", "improves", "grants", "bonus"}) do
        if string.find(effect, word, 1, true) then result.buff = true end
    end
    for _, resource in ipairs({"health", "mana"}) do
        local first, last = string.find(effect, resource, 1, true)
        if first then
            local prefix = string.sub(effect, 1, first - 1)
            local amount, percent
            -- The nearest preceding quantity supports a shared 'health and mana' amount.
            for value, mark in string.gfind(prefix, "([%d,]+%.?%d*)%s*(%%?)") do
                amount = fo_recoveryNumber(value); percent = mark == "%"
            end
            local tail = string.sub(effect, last + 1)
            local _, _, duration = string.find(tail, "over%s+([%d%.]+)%s*sec")
            local total = duration ~= nil
            if not duration then _, _, duration = string.find(tail, "for%s+([%d%.]+)%s*sec") end
            local _, _, interval = string.find(effect, "every%s+([%d%.]+)%s*sec")
            if string.find(effect, "per second", 1, true) or string.find(effect, "each second", 1, true)
                or string.find(effect, "per sec", 1, true) then interval = "1" end
            -- Also accept '5% per second ... health ... for 20 sec'.
            if not duration then
                _, _, duration = string.find(effect, "for%s+([%d%.]+)%s*sec")
            end
            duration = tonumber(duration); interval = tonumber(interval)
            if amount and amount > 0 and duration and duration > 0
                and (interval or total) and (not interval or interval > 0) then
                result[resource] = {amount = amount, percent = percent,
                    duration = duration, interval = interval}
            end
        end
    end
    if not result.health and not result.mana then return nil, "Ambiguous amount or timing" end
    return result
end

local function fo_recoveryInfo(bag, slot, link)
    if fo_RecoveryCache[link] then return fo_RecoveryCache[link] end
    if not fo_RecoveryScanner then
        fo_RecoveryScanner = CreateFrame("GameTooltip", "FoRecoveryScanner", UIParent, "GameTooltipTemplate")
    end
    local scanner = fo_RecoveryScanner
    scanner:SetOwner(UIParent, "ANCHOR_NONE"); scanner:ClearLines()
    scanner:SetBagItem(bag, slot)
    local lines = {}
    for i = 1, scanner:NumLines() do
        local font = getglobal("FoRecoveryScannerTextLeft" .. i)
        local text = font and font:GetText()
        if text then table.insert(lines, text) end
    end
    scanner:Hide()
    if table.getn(lines) < 2 then return nil end -- Retry uncached tooltips later.
    local info, reason = fo_parseRecovery(lines)
    info = info or {reason = reason}
    fo_RecoveryCache[link] = info
    return info
end

local function fo_recoveryRequestedNames(names)
    local ranks = {}
    if type(names) ~= "table" then return ranks end
    for i = 1, names.n or table.getn(names) do
        if type(names[i]) == "string" and names[i] ~= "" then
            local name = string.lower(names[i])
            if not ranks[name] then ranks[name] = i end
        end
    end
    return ranks
end
local function fo_recoveryExplicitUsable(bag, slot)
    if not fo_RecoveryScanner then
        fo_RecoveryScanner = CreateFrame("GameTooltip", "FoRecoveryScanner", UIParent, "GameTooltipTemplate")
    end
    local scanner = fo_RecoveryScanner
    scanner:SetOwner(UIParent, "ANCHOR_NONE"); scanner:ClearLines(); scanner:SetBagItem(bag, slot)
    local usable = scanner:NumLines() > 1
    for i = 1, scanner:NumLines() do
        local font = getglobal("FoRecoveryScannerTextLeft" .. i)
        local text = font and font:GetText()
        if text then
            local _, _, level = string.find(string.lower(text), "requires level (%d+)")
            if level and tonumber(level) > UnitLevel("player") then usable = false end
            if font.GetTextColor then
                local r, g, b = font:GetTextColor()
                if r and g and b and r > 0.8 and g < 0.3 and b < 0.3 then usable = false end
            end
        end
    end
    scanner:Hide()
    return usable
end

local function fo_useRecovery(resource, diagnose, requested)
    local maximum, current
    if resource == "health" then maximum = UnitHealthMax("player"); current = UnitHealth("player")
    else
        if UnitPowerType("player") ~= 0 then return false end
        maximum = UnitManaMax("player"); current = UnitMana("player")
    end
    local missing = maximum - current
    if maximum <= 0 or missing <= 0 then return false end
    if fo_recoveryTrue(UnitIsDeadOrGhost("player")) or fo_recoveryTrue(UnitAffectingCombat("player")) then return false end
    if not diagnose and GetTime() - fo_LastRecoveryUse < 0.75 then return false end
    -- Do not consume another item while the requested recovery is already active.
    for i = 0, 63 do
        local id = GetPlayerBuff(i, "HELPFUL")
        if not id or id == -1 then break end
        if not fo_RecoveryScanner then
            fo_RecoveryScanner = CreateFrame("GameTooltip", "FoRecoveryScanner", UIParent, "GameTooltipTemplate")
        end
        fo_RecoveryScanner:SetOwner(UIParent, "ANCHOR_NONE")
        fo_RecoveryScanner:ClearLines(); fo_RecoveryScanner:SetPlayerBuff(id)
        local font = getglobal("FoRecoveryScannerTextLeft1")
        local name = string.lower(font and font:GetText() or "")
        fo_RecoveryScanner:Hide()
        if name == "refreshment" or (resource == "health" and name == "food")
            or (resource == "mana" and name == "drink") then return false end
    end
    local candidates, available = {}, {}
    local ranks = fo_recoveryRequestedNames(requested)
    local explicit
    -- One bag walk for all names, preserving the caller's order.
    for bag = 0, 4 do
        for slot = 1, GetContainerNumSlots(bag) do
            local link = GetContainerItemLink(bag, slot)
            if link then
                local texture, count, locked = GetContainerItemInfo(bag, slot)
                local start, duration, enabled = GetContainerItemCooldown(bag, slot)
                if not fo_recoveryTrue(locked) and enabled ~= 0 and (not count or count > 0)
                    and (not duration or duration == 0 or (start or 0) + duration <= GetTime()) then
                    table.insert(available, {bag=bag, slot=slot, link=link})
                    local _, _, name = string.find(link, "|h%[(.-)%]|h")
                    if not name then name = GetItemInfo(link) end
                    local rank = name and ranks[string.lower(name)]
                    if rank and (not explicit or rank < explicit.rank)
                        and fo_recoveryExplicitUsable(bag, slot) then
                        explicit = {bag=bag, slot=slot, link=link, rank=rank}
                    end
                end
            end
        end
    end
    if explicit then
        if diagnose then DEFAULT_CHAT_FRAME:AddMessage(explicit.link .. ": explicit priority " .. explicit.rank)
        else
            fo_LastRecoveryUse = GetTime()
            UseContainerItem(explicit.bag, explicit.slot)
        end
        return true
    end
    -- Only parse recovery effects when no requested item can be used.
    for _, item in ipairs(available) do
        local info = fo_recoveryInfo(item.bag, item.slot, item.link)
        local effect = info and info[resource]
        if diagnose and info and info.reason == "Ambiguous amount or timing" then
            DEFAULT_CHAT_FRAME:AddMessage(item.link .. ": " .. info.reason)
        end
        if effect and info.level <= UnitLevel("player")
            and not (fo_GetRecoverySettings().recoveryAvoidBuffFood ~= false and info.buff) then
            local amount = effect.amount
            if effect.percent then amount = maximum * amount / 100 end
            local ticks = effect.interval and math.floor(effect.duration / effect.interval) or 1
            local total = amount * ticks
            local seconds = effect.interval and math.ceil(missing / amount) * effect.interval
                or missing / amount * effect.duration
            if total > 0 then table.insert(candidates, {bag=item.bag, slot=item.slot, link=item.link,
                total=total, seconds=seconds, conjured=info.conjured}) end
        end
    end
    local prefer = fo_GetRecoverySettings().recoveryPreferConjured ~= false
    local hasConjured = false
    for _, item in ipairs(candidates) do if item.conjured then hasConjured = true end end
    local eligible, adequate = {}, false
    for _, item in ipairs(candidates) do
        if not prefer or not hasConjured or item.conjured then
            table.insert(eligible, item)
            if item.total >= missing then adequate = true end
        end
    end
    local best, fastest
    for _, item in ipairs(eligible) do
        if not adequate or item.total >= missing then
            if not fastest or item.seconds < fastest then fastest = item.seconds end
        end
    end
    if not fastest then return false end
    local key = resource == "health" and "foodPriority" or "drinkPriority"
    local priority = math.max(1, math.min(5, math.floor(tonumber(fo_GetRecoverySettings()[key]) or 3)))
    -- Upper tiers of conservation accept a longer wait in exchange for smaller items.
    local tolerances = {60, 30, 15, 5, 0}
    local tolerance = tolerances[priority]
    for _, item in ipairs(eligible) do
        if adequate and item.total >= missing and item.seconds <= fastest + tolerance then
            if not best or item.total < best.total
                or (item.total == best.total and item.seconds < best.seconds) then best = item end
        elseif not adequate then
            if not best or item.total > best.total
                or (item.total == best.total and item.seconds < best.seconds) then best = item end
        end
    end
    if not best then return false end
    if diagnose then
        DEFAULT_CHAT_FRAME:AddMessage(best.link .. ": " .. math.floor(best.total) .. " " .. resource
            .. ", estimated " .. string.format("%.1f", best.seconds) .. " sec to recover deficit")
        return true
    end
    fo_LastRecoveryUse = GetTime()
    UseContainerItem(best.bag, best.slot)
    return true
end
-- Lua 5.0 provides varargs in the implicit local arg table (including arg.n).
function fo_food(...) return fo_useRecovery("health", false, arg) end
function fo_drink(...) return fo_useRecovery("mana", false, arg) end
function fo_recoveryDebug(kind) return fo_useRecovery(kind == "drink" and "mana" or "health", true) end

-- Damage-breakable crowd control only; roots, stuns and fear are not included.
local fo_BreakableCCNames = {
    ["polymorph"]=true, ["polymorph: pig"]=true, ["polymorph: turtle"]=true,
    ["hibernate"]=true, ["sleep"]=true, ["shackle undead"]=true,
    ["sap"]=true, ["seduction"]=true, ["scatter shot"]=true,
    ["freezing trap"]=true, ["freezing trap effect"]=true
}
local function fo_ccTrue(value) return value == true or value == 1 end
function fo_isBreakableCC(unit)
    unit = unit or "target"
    if not fo_ccTrue(UnitExists(unit)) then return false end
    for i = 1, FO_MAX_UNIT_AURAS do
        local texture = UnitDebuff(unit, i)
        if not texture then break end
        local found = fo_scan(function(scanner)
            scanner:SetUnitDebuff(unit, i)
        end, function(scanner)
            local font = getglobal("FoAuraScannerTextLeft1")
            local name = font and font:GetText()
            name = name and string.lower(name)
            if name and fo_BreakableCCNames[name] then return true end
            -- Wyvern Sting's damage phase shares its name/icon with sleep.
            if name == "wyvern sting" then
                for line = 2, scanner:NumLines() do
                    local text = getglobal("FoAuraScannerTextLeft" .. line)
                    text = text and text:GetText()
                    text = text and string.lower(text)
                    if text and (string.find(text, "asleep", 1, true)
                        or string.find(text, "sleep", 1, true)) then return true end
                end
            end
            return false
        end)
        if found then return true end
    end
    return false
end

function fo_petAttack()
    if not fo_ccTrue(UnitExists("pet")) or UnitHealth("pet") <= 0 then return false end
    local hasPetTarget = fo_ccTrue(UnitExists("pettarget"))
    if fo_ccTrue(UnitExists("target")) and fo_ccTrue(UnitCanAttack("player", "target"))
        and not fo_ccTrue(UnitIsDeadOrGhost("target"))
        and not fo_isBreakableCC("target") then
        if not hasPetTarget or not fo_ccTrue(UnitIsUnit("pettarget", "target")) then
            PetAttack()
            return true
        end
    end
    if hasPetTarget and fo_isBreakableCC("pettarget") then PetFollow() end
    return false
end

-- Cycle through learned gathering/treasure tracking spells.
local fo_FindSpells = {
    "Find Herbs", "Find Minerals", "Find Trees", "Find Treasure"
}
local fo_FindTextures = {
    "inv_misc_flower_02", "spell_nature_earthquake",
    "inv_tradeskillitem_03", "racial_dwarf_findtreasure"
}

function fo_toggleFind()
    local known = {}
    local i = 1
    while true do
        local name = GetSpellName(i, BOOKTYPE_SPELL)
        if not name then break end
        for j = 1, 4 do
            if name == fo_FindSpells[j] then known[j] = true end
        end
        i = i + 1
    end

    local texture = GetTrackingTexture()
    local current = 0
    if texture then
        texture = string.lower(texture)
        for j = 1, 4 do
            if known[j] and string.find(texture, fo_FindTextures[j], 1, true) then
                current = j
                break
            end
        end
    end

    for offset = 1, 4 do
        local j = math.mod(current + offset - 1, 4) + 1
        if known[j] then
            -- Casting the only learned, already-active tracking would cancel it.
            if j == current then return false end
            CastSpellByName(fo_FindSpells[j])
            return true
        end
    end
    return false
end

function fo_petAutoCast(spellName, mode)
    if mode ~= "on" and mode ~= "off" and mode ~= "toggle" then
        return false
    end

    for slot = 1, NUM_PET_ACTION_SLOTS or 10 do
        local name, rank, texture, isToken, isActive, allowed, enabled =
            GetPetActionInfo(slot)

        if name == spellName and not isToken
            and (allowed == 1 or allowed == true) then
            local isEnabled = enabled == 1 or enabled == true

            if mode == "toggle" or isEnabled ~= (mode == "on") then
                TogglePetAutocast(slot)
            end

            return true
        end
    end

    return false
end
