-- Hunter macro helpers (WoW 1.12 / Lua 5.0).
-- Example: fo_hunterPetFocus(">=50")
function fo_hunterPetFocus(condition)
    if type(condition) ~= "string" then return false end

    local _, _, op, amount = string.find(condition, "^%s*([<>=!~]+)%s*(%d+)%s*$")
    if not op then return false end

    if not fo_isHunter("player") or not UnitExists("pet")
        or UnitIsDead("pet") or UnitPowerType("pet") ~= 2 then
        return false
    end

    -- In 1.12, UnitMana reads the unit's current power, including focus.
    local focus = UnitMana("pet")
    local threshold = tonumber(amount)
    if type(focus) ~= "number" or not threshold then return false end

    if op == ">=" then return focus >= threshold end
    if op == "<=" then return focus <= threshold end
    if op == ">" then return focus > threshold end
    if op == "<" then return focus < threshold end
    if op == "=" or op == "==" then return focus == threshold end
    if op == "~=" or op == "!=" then return focus ~= threshold end
    return false
end

local aspectNames = {
    monkey = true, hawk = true, wolf = true, cheetah = true,
    pack = true, beast = true, wild = true, viper = true
}
local function normalizeAspect(name)
    if name == nil then return nil end
    if type(name) ~= "string" then return false end
    return string.lower((string.gsub(name, "^%s*(.-)%s*$", "%1")))
end

-- Inspect Aspects received by the player (including another Hunter's Pack).
function fo_isAspectActive(name)
    name = normalizeAspect(name)
    if name == false or (name and not aspectNames[name]) then return false end
    if not UnitExists("player") then return false end
    for i = 1, FO_MAX_UNIT_AURAS do
        if not UnitBuff("player", i) then break end
        local buffName = fo_scan(
            function(scanner) scanner:SetUnitBuff("player", i) end,
            function(scanner)
                local line = _G["FoAuraScannerTextLeft1"]
                return line and line:GetText()
            end
        )
        if type(buffName) == "string" then
            buffName = string.lower(buffName)
            if name then
                if buffName == "aspect of the " .. name then return true end
            else
                local shortName
                for shortName in pairs(aspectNames) do
                    if buffName == "aspect of the " .. shortName then return true end
                end
            end
        end
    end
    return false
end

-- Preserve the requested Aspect; switch from a different Aspect when needed.
function fo_castAspect(name)
    name = normalizeAspect(name)
    if not name or not aspectNames[name] then return end
    local spellName = "aspect of the " .. name
    if GetNumShapeshiftForms and GetShapeshiftFormInfo then
        for i = 1, GetNumShapeshiftForms() do
            local texture, formName, active = GetShapeshiftFormInfo(i)
            if type(formName) == "string" and string.lower(formName) == spellName then
                if active and active ~= 0 then return end
                fo_cast(spellName, "s")
                return
            end
        end
    end
    if not fo_isAspectActive(name) then fo_cast(spellName, "s") end
end


-- Call an absent pet, or dismiss the current pet.
function fo_petCallDismiss()
    if not fo_isHunter("player") then return false end
    local exists = UnitExists("pet")
    if exists == 1 or exists == true then
        CastSpellByName("Dismiss Pet")
    else
        CastSpellByName("Call Pet")
    end
    return true
end


-- Track channels with Vanilla events; never interrupt a channel on repeated calls.
local fo_mendChannelActive = false
local fo_mendLastRequest = -10
local fo_mendChannelFrame = CreateFrame("Frame")
fo_mendChannelFrame:RegisterEvent("SPELLCAST_CHANNEL_START")
fo_mendChannelFrame:RegisterEvent("SPELLCAST_CHANNEL_UPDATE")
fo_mendChannelFrame:RegisterEvent("SPELLCAST_CHANNEL_STOP")
fo_mendChannelFrame:SetScript("OnEvent", function()
    if event == "SPELLCAST_CHANNEL_STOP" then
        fo_mendChannelActive = false
    else
        fo_mendChannelActive = (tonumber(arg1) or 0) > 0
    end
end)

-- English tooltip totals, or healing per tick multiplied by channel duration.
local function fo_mendHealing(text)
    text = string.lower(text)
    text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
    text = string.gsub(text, "|r", "")
    text = string.gsub(text, "(%d),(%d)", "%1%2")
    text = string.gsub(text, "%s+", " ")
    local _, _, amount = string.find(text, "heals.-([%d%.]+)%s+health")
    if not amount then
        _, _, amount = string.find(text, "restores.-([%d%.]+)%s+health")
    end
    amount = tonumber(amount)
    if not amount or amount <= 0 then return nil end
    local _, _, interval = string.find(text, "every%s+([%d%.]+)%s+sec")
    if not interval and (string.find(text, "every second", 1, true)
        or string.find(text, "per second", 1, true)
        or string.find(text, "each second", 1, true)) then interval = 1 end
    if interval then
        local _, _, duration = string.find(text, "lasts%s+([%d%.]+)%s+sec")
        if not duration then _, _, duration = string.find(text, "for%s+([%d%.]+)%s+sec") end
        if not duration then _, _, duration = string.find(text, "([%d%.]+)%s+sec%s+channeled") end
        interval = tonumber(interval); duration = tonumber(duration)
        if not duration or interval <= 0 or duration < interval then return nil end
        return amount * math.floor(duration / interval)
    end
    -- A total over a duration is already the complete heal.
    if string.find(text, "over%s+[%d%.]+%s+sec") then return amount end
    return nil
end

local function fo_hasImprovedMendPet()
    for tab = 1, GetNumTalentTabs() do
        for index = 1, GetNumTalents(tab) do
            local name, _, _, _, rank = GetTalentInfo(tab, index)
            if name == "Improved Mend Pet" and (tonumber(rank) or 0) > 0 then
                return true
            end
        end
    end
    return false
end

function fo_castMendPet()
    if not fo_isHunter("player") then return false end
    local exists = UnitExists("pet")
    local dead = UnitIsDeadOrGhost("pet")
    if (exists ~= 1 and exists ~= true) or dead == 1 or dead == true then return false end
    local hp, maximum = UnitHealth("pet"), UnitHealthMax("pet")
    if not hp or not maximum or hp <= 0 or maximum <= 0 then return false end
    local fullHealth = hp >= maximum
    if fullHealth and not fo_hasImprovedMendPet() then return false end
    if fo_mendChannelActive or fo_isCasting() then return false end
    local now = GetTime()
    if now - fo_mendLastRequest < 0.75 then return false end

    local missing = maximum - hp
    local fraction = missing / maximum
    local multiplier = 1.3
    if fraction >= 0.5 then multiplier = 2
    elseif fraction >= 0.25 then multiplier = 1.5 end
    local goal = missing * multiplier
    local bestSlot, bestRank, highestSlot, highestRank, lowestSlot, lowestRank
    local allParsed = true
    for slot = 1, FO_MAX_SPELLBOOK_SLOTS or 1024 do
        local name, rankText = GetSpellName(slot, BOOKTYPE_SPELL)
        if not name then break end
        if name == "Mend Pet" then
            local _, _, rank = string.find(rankText or "", "(%d+)")
            rank = tonumber(rank) or 1
            if not highestRank or rank > highestRank then highestRank = rank; highestSlot = slot end
            if not lowestRank or rank < lowestRank then lowestRank = rank; lowestSlot = slot end
            local healing = fo_scan(function(scanner)
                scanner:SetSpell(slot, BOOKTYPE_SPELL)
            end, function(scanner)
                local text = ""
                for line = 1, scanner:NumLines() do
                    local font = getglobal("FoAuraScannerTextLeft" .. line)
                    if font and font:GetText() then text = text .. " " .. font:GetText() end
                end
                return fo_mendHealing(text)
            end)
            if not healing then allParsed = false
            elseif healing >= goal and (not bestRank or rank < bestRank) then
                bestSlot = slot; bestRank = rank
            end
        end
    end
    if not highestSlot then return false end
    -- Unknown tooltip formats must not silently select an insufficient low rank.
    if fullHealth then
        bestSlot = lowestSlot
    elseif fraction >= 0.7 or not allParsed or not bestSlot then
        bestSlot = highestSlot
    end
    CastSpell(bestSlot, BOOKTYPE_SPELL)
    fo_mendLastRequest = now
    return true
end
