-- Rogue poison helpers (WoW 1.12 / Lua 5.0).
local fo_PoisonFamilies = {
    instant = "instant poison", deadly = "deadly poison",
    crippling = "crippling poison", ["mind-numbing"] = "mind-numbing poison",
    wound = "wound poison",
    dissolvent = "dissolvent poison", corrosive = "corrosive poison",
    agitating = "agitating poison"
}
local fo_PoisonRanks = {"i", "ii", "iii", "iv", "v", "vi", "vii", "viii", "ix", "x"}

-- Chat macro execution can overwrite arg1 with the macro text.
-- Keep the originating click in a private, call-scoped value instead.
local fo_poisonClickButton
local fo_poisonClickHooks = {}
local function fo_hookPoisonClick(button)
    if not button or not button.GetScript then return end
    local original = button:GetScript("OnClick")
    if not original or fo_poisonClickHooks[button] == original then return end
    local wrapper = function()
        local previous = fo_poisonClickButton
        if arg1 == "LeftButton" or arg1 == "RightButton" then
            fo_poisonClickButton = arg1
        else
            fo_poisonClickButton = nil
        end
        local ok, err = pcall(original)
        fo_poisonClickButton = previous
        if not ok then error(err) end
    end
    fo_poisonClickHooks[button] = wrapper
    button:SetScript("OnClick", wrapper)
end
local function fo_installPoisonClickHooks()
    local prefixes = {"ActionButton", "BonusActionButton", "MultiBarBottomLeftButton",
        "MultiBarBottomRightButton", "MultiBarRightButton", "MultiBarLeftButton",
        "BActionButton"}
    for _, prefix in ipairs(prefixes) do
        for index = 1, 120 do fo_hookPoisonClick(getglobal(prefix .. index)) end
    end
end
local fo_poisonClickFrame = CreateFrame("Frame")
fo_poisonClickFrame:RegisterEvent("PLAYER_LOGIN")
fo_poisonClickFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
fo_poisonClickFrame:RegisterEvent("ADDON_LOADED")
fo_poisonClickFrame:SetScript("OnEvent", function()
    fo_installPoisonClickHooks()
    fo_poisonClickFrame.elapsed = 0
    fo_poisonClickFrame:Show()
end)
fo_poisonClickFrame:SetScript("OnUpdate", function()
    fo_poisonClickFrame.elapsed = (fo_poisonClickFrame.elapsed or 0) + (arg1 or 0)
    if fo_poisonClickFrame.elapsed >= 1 then
        fo_installPoisonClickHooks()
        fo_poisonClickFrame:Hide()
    end
end)
fo_poisonClickFrame:Hide()
fo_installPoisonClickHooks()

-- Left click / keyboard: main hand; right click: off hand.
-- An explicit hand (16/17, main/off) or mouse-button name overrides arg1.
function fo_poison(kind, button, debug)
    local _, class = UnitClass("player")
    if class ~= "ROGUE" or type(kind) ~= "string" then return false end
    kind = string.lower((string.gsub(kind, "^%s*(.-)%s*$", "%1")))
    local family = fo_PoisonFamilies[kind]
    if kind == "" then return false end
    local slot = 16
    if button == nil then
        button = fo_poisonClickButton
        if not button and (arg1 == "LeftButton" or arg1 == "RightButton") then button = arg1 end
    end
    if button == 17 or button == "off" or button == "RightButton" then
        slot = 17
    elseif button ~= nil and button ~= 16 and button ~= "main" and button ~= "LeftButton"
        and button ~= "" then
        -- Event arguments unrelated to clicks are ignored; explicit invalid input is avoided in macros.
        slot = 16
    end
    if not GetInventoryItemLink("player", slot) then return false end
    if slot == 17 and (fo_occupiedBy(17, "Shield") or fo_occupiedBy(17, "Held in Off-hand")) then
        return false
    end
    local ranks = {}
    if family then
        ranks[family] = 1
        for i = 1, table.getn(fo_PoisonRanks) do
            ranks[family .. " " .. fo_PoisonRanks[i]] = i
        end
    else
        -- Unregistered input is one exact item name, not a rank family.
        ranks[kind] = 1
    end
    return fo_applyWeaponCoating(ranks, slot, debug)
end
