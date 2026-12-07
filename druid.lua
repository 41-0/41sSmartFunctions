-- ==========================================================
-- Form Detection Aliases
-- ==========================================================
function fo_getDruidForm()
	local i
	local max = GetNumShapeshiftForms()
	for i = 1 , max do
		local _, name, active = GetShapeshiftFormInfo(i)
		if active and active ~= 0 then
			return name
		end
	end
	return "Caster Form"
end

function fo_isCaster()
	if fo_isDruid("player") then
		if fo_getDruidForm() == "Caster Form" then
			return true
		end
	end
	return false
end

function fo_isBear()
	if fo_isDruid("player") then
        return UnitPowerType("player") == 1
   	end
end

function fo_isCat()
	if fo_isDruid("player") then
        return UnitPowerType("player") == 3
	end
	return false
end

function fo_isFeral()
    return fo_isBear() or fo_isCat()
end

function fo_isAqua()
	if fo_isDruid("player") then
		if fo_getDruidForm() == 'Aquatic Form' then
			return true
		end
	end
	return false
end

function fo_isTravel()
	if fo_isDruid("player") then
		if fo_getDruidForm() == 'Travel Form' then
			return true
		end
	end
	return false
end

function fo_isMoonkin()
	if fo_isDruid("player") then
		if fo_getDruidForm() == 'Moonkin Form' then
			return true
		end
	end
	return false
end

function fo_isTree()
	if fo_isDruid("player") then
		if fo_getDruidForm() == 'Tree of Life Form' then
			return true
		end
	end
	return false
end


-- ==========================================================
-- Spammable Shapeshift Script
-- ==========================================================
local function GetBestBearForm()
    for i = 1, FO_MAX_SPELLBOOK_SLOTS do
        local name = GetSpellName(i, "spell")
        if not name then break end

        if name == "Dire Bear Form" then
            return "Dire Bear Form"
        end
    end

    return "Bear Form"
end

function fo_castBearForm()
    if fo_isBear() then
        return
    end
    local bestForm = GetBestBearForm()
    fo_cast(bestForm)
end

function fo_castCatForm()
    if fo_isCat() then
        return
    end
    fo_cast("Cat Form")
end

function fo_castAquaForm()
    if fo_isAqua() then
        return
    end
    fo_cast("Aquatic Form")
end

function fo_castTravelForm()
    if fo_isTravel() then
        return
    end
    fo_cast("Travel Form")
end

function fo_castMoonkinForm()
    if fo_isMoonkin() then
        return
    end
    fo_cast("Moonkin Form")
end

function fo_castTreeForm()
    if fo_isTree() then
        return
    end
    fo_cast("Tree of Life Form")
end


-- Druid-only caster-form return; other classes' stance bars include auras/aspects.
FO_DRUID_FORMS = { "Bear Form", "Dire Bear Form", "Cat Form", "Aquatic Form", "Travel Form", "Moonkin Form", "Tree of Life Form", "Tree of Life" }
local function fo_isDruidFormName(name)
    if type(name) ~= "string" then return false end
    local lower = string.lower(name)
    for _, form in ipairs(FO_DRUID_FORMS) do
        if lower == string.lower(form) then return true end
    end
    return false
end

function fo_cancelForm()
    local _, class = UnitClass("player")
    if class ~= "DRUID" then return false end

    local currentFormName
    for i = 1, GetNumShapeshiftForms() do
        local texture, name, active = GetShapeshiftFormInfo(i)
        if (active == 1 or active == true) and fo_isDruidFormName(name) then
            currentFormName = name
            break
        end
    end
    if not currentFormName then return false end

    local limit = FO_MAX_UNIT_AURAS or 32
    local buffCount = 0
    -- Inspect one extra entry so exactly 32 buffs still use cancellation.
    for i = 0, limit do
        local id = GetPlayerBuff(i, "HELPFUL")
        if id == nil or id == -1 then break end
        buffCount = buffCount + 1
    end
    if buffCount <= limit then
        for i = 0, buffCount - 1 do
            local id = GetPlayerBuff(i, "HELPFUL")
            if id == nil or id == -1 then break end
            local buffName = fo_scan(function(scanner)
                scanner:SetPlayerBuff(id)
            end, function(scanner)
                local font = getglobal("FoAuraScannerTextLeft1")
                return font and font:GetText()
            end)
            if type(buffName) == "string" and fo_isDruidFormName(buffName)
                and string.lower(buffName) == string.lower(currentFormName) then
                CancelPlayerBuff(id)
                return true
            end
        end
    end

    -- Only the already-verified active Druid form may be recast.
    CastSpellByName(currentFormName)
    return true
end

-- ==========================================================
-- Form Specific Spellcasts (Refactored)
-- ==========================================================

-- Bear / Dire Bear Form
function fo_bear(spellName, ...)
    if fo_isBear() then
        local args = arg or {}
        fo_cast(spellName, unpack(args))
    end
end

-- Cat Form
function fo_cat(spellName, ...)
    if fo_isCat() then
        local args = arg or {}
        fo_cast(spellName, unpack(args))
    end
end

-- Moonkin Form (Dual support)
function fo_moonkin(helpSpell, harmSpell, ...)
    if fo_isMoonkin() then
        local args = arg or {}
        fo_castDual(helpSpell, harmSpell, unpack(args))
    end
end

-- Tree of Life Form (Dual support)
function fo_tree(helpSpell, harmSpell, ...)
    if fo_isTree() then
        local args = arg or {}
        fo_castDual(helpSpell, harmSpell, unpack(args))
    end
end

-- Humanoid (Caster) Form (Dual support)
-- Moonkin Form (Dual support)
function fo_caster(helpSpell, harmSpell, ...)
    if fo_isCaster() then
        local args = arg or {}
        fo_castDual(helpSpell, harmSpell, unpack(args))
    end
end


-- ==========================================================
-- DRUID Status
-- ==========================================================
function fo_isFrenziedRegen()
    return fo_aura('Frenzied Regeneration', 's')
end

-- ==========================================================
-- DRUID LOGIC - Form Lock & Permission Engine
-- ==========================================================

-- [A] BIT FLAGS for Permission Management
local F_HUMAN           = 1
local F_TREE            = 2
local F_MOONKIN         = 4

-- 1. CASTER SPELL PERMISSIONS
fo_spellPermissions     = {
    -- ***WRITE IN LOWER CASE***
    -- Shared by ALL Caster Forms (Human, Tree, Moonkin)
    ["barkskin"]            = 7, -- f_human + f_tree + f_moonkin
    ["faerie fire"]         = 7,
    ["entangling roots"]    = 7,
    ["hibernate"]           = 7,
    ["innervate"]           = 7,
    ["mark of the wild"]    = 7,
    ["nature's grasp"]      = 7,
    ["remove curse"]        = 7,
    ["soothe animal"]       = 7,
    ["thorns"]              = 7,
    ["teleport: moonglade"] = 7,

    -- Restoration Special (Human and Tree ONLY)
    ["abolish poison"]      = 3, -- f_human + f_tree
    ["cure poison"]         = 3,
    ["nature's swiftness"]  = 3,
    ["regrowth"]            = 3,
    ["rejuvenation"]        = 3,
    ["swiftmend"]           = 3,
    ["tranquility"]         = 3,

    -- Balance Special (Human and Moonkin ONLY)
    ["wrath"]               = 5, -- f_human + f_moonkin
    ["starfire"]            = 5,
    ["moonfire"]            = 5,
    ["insect swarm"]        = 5,
    ["hurricane"]           = 5,

    -- Human Only
    ["healing touch"]       = 1, -- F_HUMAN
}

-- 2. FERAL REQUIREMENTS (Bear, Cat, or Both)
fo_formRequirements     = {
    ["bash"] = { "bear form" },
    ["challenging roar"] = { "bear form" },
    ["demoralizing roar"] = { "bear form" },
    ["enrage"] = { "bear form" },
    ["feral charge"] = { "bear form" },
    ["frenzied regeneration"] = { "bear form" },
    ["growl"] = { "bear form" },
    ["maul"] = { "bear form" },
    ["savage bite"] = { "bear form" },
    ["swipe"] = { "bear form" },
    ["claw"] = { "cat form" },
    ["cower"] = { "cat form" },
    ["dash"] = { "cat form" },
    ["ferocious bite"] = { "cat form" },
    ["mangle"] = { "cat form" },
    ["pounce"] = { "cat form" },
    ["prowl"] = { "cat form" },
    ["rake"] = { "cat form" },
    ["ravage"] = { "cat form" },
    ["rip"] = { "cat form" },
    ["shred"] = { "cat form" },
    ["tiger's fury"] = { "cat form" },
    ["track humanoids"] = { "cat form" },
    ["barkskin (feral)"] = { "bear form", "cat form" },
    ["berserk"] = { "bear form", "cat form" },
    ["faerie fire (feral)"] = { "bear form", "cat form" },
}


-- ==========================================================
-- Druid Specific Filter Logic
-- Handles form locks, auto-shapeshifting, and spell permissions.
-- ==========================================================
local lastFRMessageTime = 0

function fo_druidFilter(spellName)
    -- Ensure input is valid
    if not spellName or spellName == "" then return true end

    -- Use pcall to protect against runtime errors during talent resets
    -- or API state inconsistencies.
    local status, result = pcall(function()
        -- Guard: Ensure settings are loaded
        if not fo_GetSettings() then return true end

        -- Normalize input to lowercase
        local name = string.lower(spellName)

        -- Extract base spell name (remove rank/parentheses)
        local baseName = name
        local openParen = string.find(name, "%(")
        if openParen and not string.find(name, "feral") then
            baseName = string.sub(name, 1, openParen - 1)
            baseName = string.gsub(baseName, "%s+$", "")
        end

        -- [PRE-STEP] Frenzied Regeneration Safety Check
        if fo_isFrenziedRegen() and fo_GetSettings().rageSpells and fo_GetSettings().rageSpells[baseName] then
            local threshold = fo_GetSettings().frenziedRegenThreshold or 0
            local condition = string.format("p<%d", threshold)
            if fo_RS(condition, 's') then
                local now = GetTime()
                if (now - lastFRMessageTime) > 3 then
                    UIErrorsFrame:AddMessage("Blocking " .. baseName .. " for Frenzied Regen", 1.0, 0.5, 0.0)
                    lastFRMessageTime = now
                end
                return false
            end
        end

        -- [STEP 1] Determine Form Lock Status
        local isFormLocked = false
        if fo_isBear() then
            isFormLocked = fo_GetSettings().lockBearForm
        elseif fo_isCat() then
            isFormLocked = fo_GetSettings().lockCatForm
        elseif fo_isMoonkin() then
            isFormLocked = fo_GetSettings().lockMoonkinForm
        elseif fo_isTree() then
            isFormLocked = fo_GetSettings().lockTreeForm
        end

        local isShapeshift = (baseName == "bear form") or (baseName == "dire bear form") or
            (baseName == "cat form") or (baseName == "travel form") or
            (baseName == "aquatic form") or (baseName == "moonkin form") or
            (baseName == "tree of life form")

        if isShapeshift then
            if isFormLocked then
                return false
            end
            return true
        end

        -- [STEP 2] Check Feral Requirements (Auto-Shapeshift)
        local reqForms = fo_formRequirements[baseName]
        if reqForms then
            local isCorrectForm = false
            for _, fName in ipairs(reqForms) do
                if (fName == "bear form" and fo_isBear()) or
                   (fName == "cat form" and fo_isCat()) then
                    isCorrectForm = true
                    break
                end
            end

            if isCorrectForm then return true end

            if fo_GetSettings().autoShapeshift and not isFormLocked then
                if reqForms[2] then
                    if fo_GetSettings().prioritizeBear then
                        fo_castBearForm()
                    else
                        fo_castCatForm()
                    end
                else
                    local target = string.lower(reqForms[1])
                    if target == "bear form" then fo_castBearForm()
                    elseif target == "cat form" then fo_castCatForm()
                    elseif target == "travel form" then fo_castTravelForm()
                    elseif target == "moonkin form" then fo_castMoonkinForm()
                    elseif target == "tree of life form" then fo_castTreeForm()
                    end
                end
            end
            return false
        end

        -- [STEP 3] Check Caster Permissions (Bitwise Validation)
        local allowedMask = fo_spellPermissions[baseName]

        if allowedMask then
            local currentFlag = 0
            if fo_isCaster() then currentFlag = 1
            elseif fo_isTree() then currentFlag = 2
            elseif fo_isMoonkin() then currentFlag = 4
            elseif fo_isBear() then currentFlag = 8
            elseif fo_isCat() then currentFlag = 16
            else currentFlag = 32 end

            -- Perform bitwise check
            local isAllowed = (math.mod(math.floor(allowedMask / currentFlag), 2) == 1)
            if isAllowed then return true end

            if not isFormLocked and fo_GetSettings().autoCancelForm then
                fo_cancelForm()
            end
            return false
        end

        return true
    end)

    -- If pcall fails, return true (fail-safe) to avoid blocking actions during resets
    if not status then return true end
    return result
end

-- [[ Filter Registration ]]
local _, class = UnitClass("player")
if class == "DRUID" then
    fo_registerFilter(fo_druidFilter)
end
