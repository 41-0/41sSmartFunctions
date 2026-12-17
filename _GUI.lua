local WINDOW_WIDTH, WINDOW_HEIGHT = 460, 400

-- ==========================================
-- 1. Initialization
-- ==========================================
if fo_Settings == nil then fo_Settings = {} end

-- ==========================================
-- 2. Minimap Button
-- ==========================================
local MyBtn = CreateFrame("Button", "fo_MinimapButton", UIParent)
MyBtn:SetWidth(32); MyBtn:SetHeight(32); MyBtn:SetFrameStrata("HIGH")
MyBtn:SetClampedToScreen(true)
MyBtn:EnableMouse(true)
MyBtn:RegisterForClicks("LeftButtonUp")

local icon = MyBtn:CreateTexture(nil, "BORDER")
icon:SetTexture("Interface\\Icons\\Spell_Nature_StoneSkinTotem")
icon:SetWidth(20); icon:SetHeight(20); icon:SetPoint("CENTER", MyBtn, "CENTER")

local border = MyBtn:CreateTexture(nil, "OVERLAY")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
border:SetWidth(52); border:SetHeight(52); border:SetPoint("TOPLEFT", MyBtn, "TOPLEFT")

local function isBagged()
    for _, name in ipairs(MBB_Buttons or {}) do
        if name == "fo_MinimapButton" then return true end
    end
    return false
end

local registeredInclude
local function registerWithButtonBag()
    if type(MBB_Include) ~= "table" or registeredInclude == MBB_Include then return end
    registeredInclude = MBB_Include
    local included = false
    for _, name in ipairs(MBB_Include) do
        if name == "fo_MinimapButton" then included = true; break end
    end
    if not included then table.insert(MBB_Include, "fo_MinimapButton") end

    if type(MBB_CallBack) == "table" and not MBB_CallBack.fo_MinimapButton then
        MBB_CallBack.fo_MinimapButton = function()
            -- Preserve MBB's Ctrl-right-click and keep left clicks on release for dragging.
            MyBtn:RegisterForClicks("LeftButtonUp", "RightButtonDown")
        end
    end
end

local function relativeScale()
    return MyBtn:GetEffectiveScale() / UIParent:GetEffectiveScale()
end

local function place()
    if isBagged() then return end
    local position = fo_Settings and fo_Settings.minimapPosition
    MyBtn:SetParent(UIParent)
    MyBtn:SetScale(1)
    MyBtn:SetUserPlaced(false)
    MyBtn:ClearAllPoints()
    if type(position) == "table" and type(position.x) == "number" and type(position.y) == "number" then
        local x,y=position.x,position.y
        if position.space=="screenFraction" then
            x=x*UIParent:GetWidth();y=y*UIParent:GetHeight()
        end
        MyBtn:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x,y)
    else
        MyBtn:SetPoint("TOP", Minimap, "BOTTOM", 0, -8)
    end
end

local restoreAt
local moving, offsetX, offsetY
local suppressClick
local function dragUpdate()
    if not moving or isBagged() then return end
    local x,y=GetCursorPosition()
    local scale=UIParent:GetEffectiveScale()
    fo_Settings.minimapPosition={
        space="screenFraction",
        x=(x/scale+offsetX-(UIParent:GetLeft() or 0))/UIParent:GetWidth(),
        y=(y/scale+offsetY-(UIParent:GetBottom() or 0))/UIParent:GetHeight()
    }
    place()
end
local function stopDrag()
    if not moving then return end
    dragUpdate()
    moving=nil
    MyBtn:SetScript("OnUpdate",nil)
    MyBtn:SetUserPlaced(false)
end
MyBtn:RegisterForDrag("LeftButton")
MyBtn:SetMovable(true)
MyBtn:SetScript("OnDragStart",function()
    if isBagged() then return end
    GameTooltip:Hide()
    local x,y=GetCursorPosition()
    local cx,cy=MyBtn:GetCenter()
    if not cx or not cy then return end
    local scale=UIParent:GetEffectiveScale()
    local ratio=relativeScale()
    offsetX=cx*ratio-x/scale
    offsetY=cy*ratio-y/scale
    restoreAt=nil
    moving=true;suppressClick=true
    MyBtn:SetScript("OnUpdate",dragUpdate)
end)
MyBtn:SetScript("OnDragStop",stopDrag)
MyBtn:SetScript("OnHide",stopDrag)
MyBtn:SetScript("OnMouseDown",function() suppressClick=nil end)

-- ==========================================
-- 3. Main Config Window
-- ==========================================
local ConfigFrame = CreateFrame("Frame", "fo_ConfigWindow", UIParent)
UISpecialFrames = UISpecialFrames or {}
table.insert(UISpecialFrames, "fo_ConfigWindow")
ConfigFrame:SetWidth(WINDOW_WIDTH)
ConfigFrame:SetHeight(WINDOW_HEIGHT)
ConfigFrame:SetPoint("CENTER", UIParent, "CENTER")
ConfigFrame:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 32,
    edgeSize = 32,
    insets = { left = 8, right = 8, top = 8, bottom = 8 }
})
ConfigFrame:SetMovable(true); ConfigFrame:EnableMouse(true)
ConfigFrame:RegisterForDrag("LeftButton")
ConfigFrame:SetScript("OnDragStart", function() this:StartMoving() end)
ConfigFrame:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
ConfigFrame:Hide()

-- Header Title
local title = ConfigFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOPLEFT", ConfigFrame, "TOPLEFT", 20, -15)
title:SetText("41's Smart Functions")

-- Close Button
local CloseBtn = CreateFrame("Button", nil, ConfigFrame, "UIPanelCloseButton")
CloseBtn:SetPoint("TOPRIGHT", ConfigFrame, "TOPRIGHT", -5, -5)

-- Toggle Window via Minimap Button
MyBtn:SetScript("OnClick", function()
    if suppressClick then suppressClick=nil;return end
    if arg1 and arg1 ~= "LeftButton" then return end
    if ConfigFrame:IsVisible() then ConfigFrame:Hide() else ConfigFrame:Show() end
    PlaySound(ConfigFrame:IsVisible() and "igMainMenuOpen" or "igMainMenuClose")
end)
MyBtn:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_LEFT")
    GameTooltip:SetText("41's Smart Functions")
    GameTooltip:AddLine(isBagged() and "Left-click: open. Ctrl-right-click: unbag." or "Left-click: open. Drag: move anywhere.", 1, 1, 1)
    GameTooltip:Show()
end)
MyBtn:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

local function buildWindow()
local panels, tabs, entries, rows = {}, {}, {}, {}
local category, browsing, offset = "GLOBAL", true, 0
local results, limit = {}, 0
local function button(parent, text, x, y, w, click)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetWidth(w); b:SetHeight(22)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    b:SetText(text); b:SetScript("OnClick", click)
    return b
end
local function label(parent, x, y, text)
    local l = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    l:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    l:SetText(text)
    return l
end
local list = CreateFrame("Frame", nil, ConfigFrame)
list:SetAllPoints(ConfigFrame)
local function field(x,y,w)
    local f = CreateFrame("EditBox", nil, list)
    f:SetPoint("TOPLEFT",list,"TOPLEFT",x,-y)
    f:SetWidth(w); f:SetHeight(26)
    f:SetBackdrop({bgFile="Interface\\Buttons\\White8x8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
    f:SetBackdropColor(0,0,0,0.85)
    f:SetBackdropBorderColor(.52,.46,.35,1)
    f:SetFontObject("GameFontHighlightSmall")
    f:SetTextInsets(8,8,0,0)
    f:SetAutoFocus(false)
    f:SetScript("OnEscapePressed",function() this:ClearFocus(); ConfigFrame:Hide() end)
    f:SetScript("OnEnterPressed",function() this:ClearFocus() end)
    f:SetScript("OnHide",function() this:ClearFocus() end)
    return f
end
label(list,20,83,"Search all")
local search = field(83,75,290)
button(list,"Clear",378,77,62,function() search:SetText(""); search:ClearFocus() end)
local status = label(list,20,366,"")
local empty = label(list,155,209,"No matching snippets")
-- Vanilla EditBoxes can remain scrolled to the end after SetText.
-- Use a measured, left-aligned label until the user selects a row.
local function showPreview(f)
    local line = f.preview
    local code = f.entry.code
    line:Show()
    line:SetText(code)
    if line:GetStringWidth() <= 406 then return end
    local short = string.gsub(code, "^/script%s+", "")
    line:SetText(short)
    if line:GetStringWidth() <= 406 then return end
    local n = string.len(short)
    repeat
        n = n - 1
        line:SetText(string.sub(short, 1, n) .. "...")
    until n <= 0 or line:GetStringWidth() <= 406
end
local pageSize = 6
local previousPage, nextPage
local function draw()
    GameTooltip:Hide()
    local count = table.getn(results)
    offset = math.max(0,math.min(limit,offset))
    if count == 0 then empty:Show() else empty:Hide() end
    for i,f in ipairs(rows) do
        local entry = results[offset*pageSize+i]
        f:ClearFocus()
        f.entry = entry
        if entry then
            f:SetText("")
            f.caption:SetText(entry.desc)
            showPreview(f)
            f:Show()
        else f:Hide() end
    end
    if offset > 0 then previousPage:Enable() else previousPage:Disable() end
    if offset < limit then nextPage:Enable() else nextPage:Disable() end
    status:SetText(count == 0 and "0 results" or
        string.format("Page %d / %d     Click, then Ctrl+C to copy",offset+1,limit+1))
end
local function filter()
    local q = strlower(search:GetText() or "")
    results = {}
    for _,e in ipairs(entries) do
        if (q == "" and e.key == category) or (q ~= "" and string.find(e.index,q,1,true)) then
            table.insert(results,e)
        end
    end
    offset,limit = 0,math.max(0,math.ceil(table.getn(results)/pageSize)-1)
    for _,b in ipairs(tabs) do
        local active = b.key == category and (not browsing or q == "")
        if active then b:LockHighlight() else b:UnlockHighlight() end
    end
    draw()
end
search:SetScript("OnTextChanged",filter)
local function wheel() offset = offset - arg1; draw() end
list:EnableMouseWheel(true)
list:SetScript("OnMouseWheel",wheel)
previousPage = button(list,"Prev",323,360,57,function() offset=offset-1; draw() end)
nextPage = button(list,"Next",383,360,57,function() offset=offset+1; draw() end)
for i=1,pageSize do
    local f = field(18,120+42*(i-1),424)
    f:SetHeight(24)
    f.caption = label(f,5,-13,"")
    f.caption:SetJustifyH("LEFT")
    local preview = f:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    preview:SetPoint("LEFT",f,"LEFT",8,0)
    preview:SetJustifyH("LEFT")
    f.preview = preview
    f:SetScript("OnEditFocusGained",function()
        this.preview:Hide()
        if this.entry then this:SetText(this.entry.code) end
        this:HighlightText()
    end)
    f:SetScript("OnMouseUp",function() this:HighlightText() end)
    f:SetScript("OnEditFocusLost",function()
        this:SetText("")
        this.preview:Show()
    end)
    f:SetScript("OnEnter",function()
        local e = this.entry
        if not e then return end
        GameTooltip:SetOwner(this,"ANCHOR_RIGHT")
        GameTooltip:SetText(e.key.."  |  "..e.desc)
        GameTooltip:AddLine(e.code,1,1,1,true)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave",function() GameTooltip:Hide() end)
    table.insert(rows,f)
end
local function AddApiAuto(panel,key,code,desc)
    table.insert(entries,{key=key,code=code,desc=desc,index=strlower(key.." "..code.." "..desc)})
end
local function CreateClassPanel(key)
    local p = CreateFrame("Frame",nil,ConfigFrame)
    p:SetWidth(460); p:SetHeight(315)
    p:SetPoint("TOPLEFT",ConfigFrame,"TOPLEFT",0,-75)
    p:Hide(); panels[key]=p
    return p
end
local function AddPanelDescription(p,text)
    local d = label(p,23,14,text)
    d:SetWidth(414); d:SetJustifyH("LEFT")
end
local settings, snippets
local function selectView(mode,key)
    browsing,category = mode,key
    for _,p in pairs(panels) do p:Hide() end
    for i,b in ipairs(tabs) do
        if browsing or i<=3 then b:Show() else b:Hide() end
    end
    search:ClearFocus(); search:SetText("")
    if browsing then
        snippets:Disable(); settings:Enable(); list:Show()
    else
        settings:Disable(); snippets:Enable(); list:Hide()
        panels[category]:Show()
    end
    filter()
end
settings=button(ConfigFrame,"Settings",17,-16,105,function()
    if category=="HUNTER" or category=="PALADIN" or category=="ROGUE" then category="GLOBAL" end
    selectView(false,category)
end)
snippets=button(ConfigFrame,"Snippets",123,-16,105,function() selectView(true,category) end)
local function CreateTabButton(id,text,key)
    local b=button(ConfigFrame,text,18+(id-1)*71,44,69,function() selectView(browsing,key) end)
    b.key=key; table.insert(tabs,b)
end

local GlobalPanel = CreateClassPanel("GLOBAL")
CreateTabButton(1, "Global", "GLOBAL", 15)

-- Tab Description
AddPanelDescription(GlobalPanel,
    "General settings and utility snippets for all classes.\nThese settings only apply to scripts this addon provides.")


-- Checkbox: Self Cast
local G_SelfCast_CB = CreateFrame("CheckButton", "fo_CB_Global_SelfCast", GlobalPanel, "UICheckButtonTemplate")
G_SelfCast_CB:SetPoint("TOPLEFT", GlobalPanel, "TOPLEFT", 20, -70)
_G[G_SelfCast_CB:GetName() .. "Text"]:SetText("Enable Self Cast")
G_SelfCast_CB:SetChecked(fo_GetSettings().selfCastEnabled)
G_SelfCast_CB:SetScript("OnClick", function() fo_GetSettings().selfCastEnabled = this:GetChecked() and true or false end)
G_SelfCast_CB:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
    GameTooltip:SetText("Scripts from this addon self-casts helpful spells if mouseover and target does not exist.")
    GameTooltip:Show()
end)
G_SelfCast_CB:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)


-- Character-specific travel-form options for fo_dismount.
local dismountCheckboxes = {}
local function DismountCheckbox(name, key, label, y)
    local checkbox = CreateFrame("CheckButton", name, GlobalPanel, "UICheckButtonTemplate")
    checkbox:SetPoint("TOPLEFT", GlobalPanel, "TOPLEFT", 20, y - 43)
    getglobal(name .. "Text"):SetText(label)
    checkbox:SetChecked(fo_GetSettings()[key] ~= false)
    checkbox:SetScript("OnClick", function()
        local checked = this:GetChecked()
        fo_GetSettings()[key] = checked == 1 or checked == true
    end)
    dismountCheckboxes[key] = checkbox
end
DismountCheckbox("FoDismountTravelForm", "dismountTravelForm", "Dismount: include Travel Form", -70)
DismountCheckbox("FoDismountAquaticForm", "dismountAquaticForm", "Dismount: include Aquatic Form", -94)
DismountCheckbox("FoDismountGhostWolf", "dismountGhostWolf", "Dismount: include Ghost Wolf", -118)

AddApiAuto(GlobalPanel, "GLOBAL", "/script fo_cast('Renew')", "Targets Mouseover > Target > Self")
AddApiAuto(GlobalPanel, "GLOBAL", "/script fo_cast('Renew', 's')", "Force self cast")
AddApiAuto(GlobalPanel, "GLOBAL", "/script fo_cast('Moonfire', 'm')", "Enable mouseover on enemy")
AddApiAuto(GlobalPanel, "GLOBAL", "/script fo_castDual('Rejuvenation', 'Moonfire')", "Helpful/Harmful. 'm','s' still works")
AddApiAuto(GlobalPanel, "GLOBAL", "fo_aura('moonfire')", "Aura Checker (same rule as fo_cast)")
AddApiAuto(GlobalPanel, "GLOBAL", "fo_auraUnit('Faerie Fire', 'targettarget')", "Aura Checker (Manual Target)")
AddApiAuto(GlobalPanel, "GLOBAL", "fo_playerAuraTimeLeft(\"Tiger's Fury\", 2)", "Checks aura's remaining seconds")

AddApiAuto(GlobalPanel, "GLOBAL", "/script fo_showTargetTexture()", "Show all textures on current target")
AddApiAuto(GlobalPanel, "GLOBAL", "fo_RS('p>80%')", "Resource Checker l=life, p=power")
AddApiAuto(GlobalPanel, "GLOBAL", "fo_RS('ld>1000', 's')", "ld = life deficit, pd = power deficit")
AddApiAuto(GlobalPanel, "GLOBAL", "fo_CD('Swiftmend')", "Cooldown Checker (Self only)")

AddApiAuto(GlobalPanel, "GLOBAL", "/script fo_startAttack()", "Spammable auto attack")
AddApiAuto(GlobalPanel, "GLOBAL", "/script fo_startShoot()", "Shoots ALL ranged weapon")
AddApiAuto(GlobalPanel, "GLOBAL", "/script fo_startStealth()", "Spammable Stealth")
AddApiAuto(GlobalPanel, "GLOBAL", "/script fo_petAttack()", "Pet attack: avoid breaking CC")
AddApiAuto(GlobalPanel, "GLOBAL", "/script fo_petAutoCast('Growl', 'on')", "Pet autocast: on / off / toggle")
AddApiAuto(GlobalPanel, "GLOBAL", "/script fo_toggleFind()", "Cycle learned Find tracking")
AddApiAuto(GlobalPanel, "GLOBAL", "/script fo_break()", "Stop actions except channeling")

AddApiAuto(GlobalPanel, "GLOBAL", "fo_hasSpell('swiftmend')", "True if the spell is in your spellbook")
AddApiAuto(GlobalPanel, "GLOBAL", "fo_isCombat()", "Combat check on smart target")
AddApiAuto(GlobalPanel, "GLOBAL", "fo_playerInCombat()", "Returns true if you are in combat")
AddApiAuto(GlobalPanel, "GLOBAL", "fo_isStealth()", "Returns true if Stealthed(any kind)")
AddApiAuto(GlobalPanel, "GLOBAL", "fo_isAttacking()", "Returns true if attacking")
AddApiAuto(GlobalPanel, "GLOBAL", "fo_isShooting()", "Returns true if shooting")
AddApiAuto(GlobalPanel, "GLOBAL", "fo_isCasting()", "Returns true if Casting")
AddApiAuto(GlobalPanel, "GLOBAL", "fo_isBreakableCC()", "Damage-breakable CC on target")
AddApiAuto(GlobalPanel, "GLOBAL", "/script fo_dismount()", "Dismount")



AddApiAuto(GlobalPanel, "GLOBAL", "https://github.com/41-0/41sSmartFunctions", "GitHub URL")



-- ==========================================================
-- Item Tab
-- ==========================================================
local ItemPanel = CreateClassPanel("ITEM")
CreateTabButton(2, "Item", "ITEM", 75)
AddPanelDescription(ItemPanel,
    "Item use, consumables, cooldowns and equipment checks.\nFood and Drink preferences apply to this character.")
-- Automated List (Starts from Y = -110)
-- Recovery preferences align with the first/second snippet columns.
local recoveryLabels = {"1: Conserve", "2: Conserve more", "3: Balanced", "4: Faster", "5: Fastest"}
recoveryLabels[2] = "2: Conserve leaning"
local recoverySliders = {}
local function RecoverySlider(name, key, title, x)
    local slider = CreateFrame("Slider", name, ItemPanel, "OptionsSliderTemplate")
    slider:SetPoint("TOPLEFT", ItemPanel, "TOPLEFT", x, -105)
    slider:SetWidth(190); slider:SetHeight(16)
    slider:SetMinMaxValues(1, 5); slider:SetValueStep(1)
    getglobal(name .. "Low"):SetText("Conserve")
    getglobal(name .. "High"):SetText("Speed")
    local function refresh(value)
        getglobal(name .. "Text"):SetText(title .. " - " .. recoveryLabels[value])
    end
    slider:SetScript("OnValueChanged", function()
        local value = math.max(1, math.min(5, math.floor(this:GetValue() + 0.5)))
        fo_GetRecoverySettings()[key] = value
        refresh(value)
    end)
    slider:SetValue(tonumber(fo_GetRecoverySettings()[key]) or 3)
    refresh(tonumber(fo_GetRecoverySettings()[key]) or 3)
    slider:SetScript("OnEnter", function()
        GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
        GameTooltip:SetText(title .. " selection")
        GameTooltip:AddLine("Accept up to 60 / 30 / 15 / 5 / 0 extra seconds to save stronger items.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    slider:SetScript("OnLeave", function() GameTooltip:Hide() end)
    recoverySliders[key] = slider
end
RecoverySlider("FoFoodPrioritySlider", "foodPriority", "Food (HP)", 25)
RecoverySlider("FoDrinkPrioritySlider", "drinkPriority", "Drink (Mana)", 235)
local function RecoveryCheckbox(name, key, label, y)
    local checkbox = CreateFrame("CheckButton", name, ItemPanel, "UICheckButtonTemplate")
    checkbox:SetPoint("TOPLEFT", ItemPanel, "TOPLEFT", 25, y - 35)
    getglobal(name .. "Text"):SetText(label)
    checkbox:SetChecked(fo_GetRecoverySettings()[key] ~= false)
    checkbox:SetScript("OnClick", function()
        fo_GetRecoverySettings()[key] = this:GetChecked() == 1 or this:GetChecked() == true
    end)
    return checkbox
end
local recoveryConjured = RecoveryCheckbox("FoRecoveryConjured", "recoveryPreferConjured", "Always prioritize conjured food / drink", -120)
local recoveryBuffFood = RecoveryCheckbox("FoRecoveryBuffFood", "recoveryAvoidBuffFood", "Do not use buff food / drink", -148)
local function RefreshRecoveryControls()
    for key, slider in pairs(recoverySliders) do slider:SetValue(tonumber(fo_GetRecoverySettings()[key]) or 3) end
    recoveryConjured:SetChecked(fo_GetRecoverySettings().recoveryPreferConjured ~= false)
    recoveryBuffFood:SetChecked(fo_GetRecoverySettings().recoveryAvoidBuffFood ~= false)
end

AddApiAuto(ItemPanel, "ITEM", "/script fo_item('name')", "Uses the item by name.")
AddApiAuto(ItemPanel, "ITEM", "fo_itemCD('name')", "Item Cooldown Checker (Self only)")
AddApiAuto(ItemPanel, "ITEM", "/script fo_food()", "Smart Eat")
AddApiAuto(ItemPanel, "ITEM", "/script fo_drink()", "Smart Drink")
AddApiAuto(ItemPanel, "ITEM", "/script fo_bandage()", "Highest bandage on smart target")
AddApiAuto(ItemPanel, "ITEM", "/script fo_healthPot()", "Drink highest health potion")
AddApiAuto(ItemPanel, "ITEM", "/script fo_manaPot()", "Drink highest mana potion")
AddApiAuto(ItemPanel, "ITEM", "/script fo_wizardOil()", "Apply highest usable Wizard Oil to main hand")
AddApiAuto(ItemPanel, "ITEM", "/script fo_manaOil()", "Apply highest usable Mana Oil to main hand")
AddApiAuto(ItemPanel, "ITEM", "fo_has1H()", "True if 1H equipped (Self Only)")
AddApiAuto(ItemPanel, "ITEM", "fo_hasShield()", "Returns true if Shield equipped")
AddApiAuto(ItemPanel, "ITEM", "fo_has2H()", "True if 2H equipped (Self Only)")
AddApiAuto(ItemPanel, "ITEM", "fo_hasDW()", "Returns true if Dual-Wielding")


-- ==========================================================
-- Druid Tab
-- ==========================================================
local DruidPanel = CreateClassPanel("DRUID")
CreateTabButton(3, "Druid", "DRUID", 135)

-- Tab Description
AddPanelDescription(DruidPanel,
    "Advanced Druid logic and macro-friendly shapeshift settings.\nThese settings only apply to scripts this addon provides (e.g., fo_cast).")


-- Checkbox: Auto Cancelform
local Dru_AutoCancelForm_CB = CreateFrame("CheckButton", "fo_CB_Druid_AutoCancelform", DruidPanel,
    "UICheckButtonTemplate")
Dru_AutoCancelForm_CB:SetPoint("TOPLEFT", DruidPanel, "TOPLEFT", 20, -70)
_G[Dru_AutoCancelForm_CB:GetName() .. "Text"]:SetText("Enable Auto Cancelform")
Dru_AutoCancelForm_CB:SetChecked(fo_GetSettings().autoCancelForm)
Dru_AutoCancelForm_CB:SetScript("OnClick",
    function() fo_GetSettings().autoCancelForm = this:GetChecked() and true or false end)
Dru_AutoCancelForm_CB:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
    GameTooltip:SetText("Automatically cancels form when casting spells restricted to other forms.")
    GameTooltip:Show()
end)
Dru_AutoCancelForm_CB:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

-- Checkbox: Auto Shapeshift
local Dru_AutoShapeshift_CB = CreateFrame("CheckButton", "fo_CB_Druid_AutoShapeshift", DruidPanel,
    "UICheckButtonTemplate")
Dru_AutoShapeshift_CB:SetPoint("TOPLEFT", DruidPanel, "TOPLEFT", 20, -95)
_G[Dru_AutoShapeshift_CB:GetName() .. "Text"]:SetText("Enable Auto Shapeshift")
Dru_AutoShapeshift_CB:SetChecked(fo_GetSettings().autoShapeshift)
Dru_AutoShapeshift_CB:SetScript("OnClick",
    function() fo_GetSettings().autoShapeshift = this:GetChecked() and true or false end)
Dru_AutoShapeshift_CB:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
    GameTooltip:SetText("Automatically shifts into the correct form for the spell being cast.")
    GameTooltip:Show()
end)
Dru_AutoShapeshift_CB:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

-- Checkbox: Prioritize Bear
local Dru_PrioritizeBear_CB = CreateFrame("CheckButton", "fo_CB_Druid_PrioritizeBear", DruidPanel,
    "UICheckButtonTemplate")
Dru_PrioritizeBear_CB:SetPoint("TOPLEFT", DruidPanel, "TOPLEFT", 45, -115)
_G[Dru_PrioritizeBear_CB:GetName() .. "Text"]:SetText("Prioritize Bear")
Dru_PrioritizeBear_CB:SetChecked(fo_GetSettings().prioritizeBear)
Dru_PrioritizeBear_CB:SetScript("OnClick",
    function() fo_GetSettings().prioritizeBear = this:GetChecked() and true or false end)
Dru_PrioritizeBear_CB:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
    GameTooltip:SetText("Prefer Bear Form for spells shared with Cat Form.")
    GameTooltip:Show()
end)
Dru_PrioritizeBear_CB:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

-- Checkbox: Save Rage during Frenzied Regeneration
local Dru_SaveRageWhenFR_CB = CreateFrame("CheckButton", "fo_CB_Druid_SaveRageWhenFR", DruidPanel,
    "UICheckButtonTemplate")
Dru_SaveRageWhenFR_CB:SetPoint("TOPLEFT", DruidPanel, "TOPLEFT", 20, -145)
_G[Dru_SaveRageWhenFR_CB:GetName() .. "Text"]:SetText("Save rage during FR")
Dru_SaveRageWhenFR_CB:SetChecked(fo_GetSettings().preventRageWasteDuringFR)
Dru_SaveRageWhenFR_CB:SetScript("OnClick",
    function() fo_GetSettings().preventRageWasteDuringFR = this:GetChecked() and true or false end)
Dru_SaveRageWhenFR_CB:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
    GameTooltip:SetText("Prevent using Maul, Swipe and Savage Bite during Frenzied Regeneration.")
    GameTooltip:Show()
end)
Dru_SaveRageWhenFR_CB:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

-- Checkbox: Bear Lock
local Dru_BearLock_CB = CreateFrame("CheckButton", "fo_CB_Druid_BearLock", DruidPanel, "UICheckButtonTemplate")
Dru_BearLock_CB:SetPoint("TOPLEFT", DruidPanel, "TOPLEFT", 246, -70)
_G[Dru_BearLock_CB:GetName() .. "Text"]:SetText("Lock Bear Form")
Dru_BearLock_CB:SetChecked(fo_GetSettings().lockBearForm)
Dru_BearLock_CB:SetScript("OnClick", function() fo_GetSettings().lockBearForm = this:GetChecked() and true or false end)
Dru_BearLock_CB:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
    GameTooltip:SetText("Prevent leaving Bear Form when using other spells, ignoring Auto-Cancel settings.")
    GameTooltip:Show()
end)
Dru_BearLock_CB:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)


-- Checkbox: Cat Lock
local Dru_CatLock_CB = CreateFrame("CheckButton", "fo_CB_Druid_CatLock", DruidPanel, "UICheckButtonTemplate")
Dru_CatLock_CB:SetPoint("TOPLEFT", DruidPanel, "TOPLEFT", 246, -95)
_G[Dru_CatLock_CB:GetName() .. "Text"]:SetText("Lock Cat Form")
Dru_CatLock_CB:SetChecked(fo_GetSettings().lockCatForm)
Dru_CatLock_CB:SetScript("OnClick", function() fo_GetSettings().lockCatForm = this:GetChecked() and true or false end)
Dru_CatLock_CB:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
    GameTooltip:SetText("Prevent leaving Cat Form when using other spells, ignoring Auto-Cancel settings.")
    GameTooltip:Show()
end)
Dru_CatLock_CB:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

-- Checkbox: Moonkin Lock
local Dru_MoonkinLock_CB = CreateFrame("CheckButton", "fo_CB_Druid_MoonkinLock", DruidPanel, "UICheckButtonTemplate")
Dru_MoonkinLock_CB:SetPoint("TOPLEFT", DruidPanel, "TOPLEFT", 246, -120)
_G[Dru_MoonkinLock_CB:GetName() .. "Text"]:SetText("Lock Moonkin Form")
Dru_MoonkinLock_CB:SetChecked(fo_GetSettings().lockMoonkinForm)
Dru_MoonkinLock_CB:SetScript("OnClick", function() fo_GetSettings().lockMoonkinForm = this:GetChecked() and true or false end)
Dru_MoonkinLock_CB:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
    GameTooltip:SetText("Prevent leaving Moonkin Form when using other spells, ignoring Auto-Cancel settings.")
    GameTooltip:Show()
end)
Dru_MoonkinLock_CB:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

-- Checkbox: Tree Lock
local Dru_TreeLock_CB = CreateFrame("CheckButton", "fo_CB_Druid_TreeLock", DruidPanel, "UICheckButtonTemplate")
Dru_TreeLock_CB:SetPoint("TOPLEFT", DruidPanel, "TOPLEFT", 246, -145)
_G[Dru_TreeLock_CB:GetName() .. "Text"]:SetText("Lock Tree Form")
Dru_TreeLock_CB:SetChecked(fo_GetSettings().lockTreeForm)
Dru_TreeLock_CB:SetScript("OnClick", function() fo_GetSettings().lockTreeForm = this:GetChecked() and true or false end)
Dru_TreeLock_CB:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
    GameTooltip:SetText("Prevent leaving Tree Form when using other spells, ignoring Auto-Cancel settings.")
    GameTooltip:Show()
end)
Dru_TreeLock_CB:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

-- Automated List
AddApiAuto(DruidPanel, "DRUID", "/script fo_bear('maul')", "Cast spell if Bear form")
AddApiAuto(DruidPanel, "DRUID", "/script fo_cat('claw')", "Cast spell if Cat form")
AddApiAuto(DruidPanel, "DRUID", "/script fo_moonkin('thorns', 'Wrath')", "Cast spell if Moonkin form")
AddApiAuto(DruidPanel, "DRUID", "/script fo_tree('rejuvenation', 'hibernate', 'm')", "Cast spell if Tree form")
AddApiAuto(DruidPanel, "DRUID", "/script fo_caster('healing touch', 'starfire')", "Cast spell if Caster form (no form)")
AddApiAuto(DruidPanel, "DRUID", "/script fo_castBearForm()", "Spammable Bear Form")
AddApiAuto(DruidPanel, "DRUID", "/script fo_castCatForm()", "Spammable Cat Form")
AddApiAuto(DruidPanel, "DRUID", "/script fo_castAquaForm()", "Spammable Aquatic Form")
AddApiAuto(DruidPanel, "DRUID", "/script fo_castTravelForm()", "Spammable Travel Form")
AddApiAuto(DruidPanel, "DRUID", "/script fo_castMoonkinForm()", "Spammable Moonkin Form")
AddApiAuto(DruidPanel, "DRUID", "/script fo_castTreeForm()", "Spammable Tree Form")
AddApiAuto(DruidPanel, "DRUID", "/script fo_cancelForm()", "Cancels All Forms")

AddApiAuto(DruidPanel, "DRUID", "fo_isBear()", "Check current Druid form")
AddApiAuto(DruidPanel, "DRUID", "fo_isCat()", "Check current Druid form")
AddApiAuto(DruidPanel, "DRUID", "fo_isTravel()", "Check current Druid form")
AddApiAuto(DruidPanel, "DRUID", "fo_isAqua()", "Check current Druid form")
AddApiAuto(DruidPanel, "DRUID", "fo_isMoonkin()", "Check current Druid form")
AddApiAuto(DruidPanel, "DRUID", "fo_isTree()", "Check current Druid form")
AddApiAuto(DruidPanel, "DRUID", "fo_isCaster()", "Check current Druid form")
AddApiAuto(DruidPanel, "DRUID", "fo_isFrenziedRegen()", "True during Frenzied Regeneration")



-- ==========================================
-- Hunter Tab
-- ==========================================
local HunterPanel = CreateClassPanel("HUNTER")
CreateTabButton(4, "Hunter", "HUNTER", 195)

AddPanelDescription(HunterPanel,
    "Macro helpers for Hunters.\nCheck your active pet's Focus before using a pet ability.")
AddApiAuto(HunterPanel, "HUNTER", "fo_hunterPetFocus('>=50')", "True if your pet has at least 50 Focus")
AddApiAuto(HunterPanel, "HUNTER", "fo_isAspectActive()", "Any listed Aspect on yourself")
AddApiAuto(HunterPanel, "HUNTER", "fo_isAspectActive('hawk')", "Aspect of the Hawk on yourself")
AddApiAuto(HunterPanel, "HUNTER", "/script fo_castAspect('cheetah')", "Activate Cheetah without toggling it off")
AddApiAuto(HunterPanel, "HUNTER", "/script fo_petCallDismiss()", "Call pet if absent; dismiss if present")
AddApiAuto(HunterPanel, "HUNTER", "/script fo_castMendPet()", "Mend Pet: choose rank by missing HP and urgency")

-- ==========================================
-- Paladin Tab
-- ==========================================
local PaladinPanel = CreateClassPanel("PALADIN")
CreateTabButton(5, "Paladin", "PALADIN", 255)
AddPanelDescription(PaladinPanel,
    "Blessings follow Smart Targeting; Seals always check yourself.\nUse a short name such as 'might' or 'wisdom'; omit it to check any listed aura.")
AddApiAuto(PaladinPanel, "PALADIN", "fo_isRegularBlessingActive()", "Any regular Blessing on smart target")
AddApiAuto(PaladinPanel, "PALADIN", "fo_isGreaterBlessingActive()", "Any Greater Blessing on smart target")
AddApiAuto(PaladinPanel, "PALADIN", "fo_isBlessingActive()", "Any regular or Greater Blessing")
AddApiAuto(PaladinPanel, "PALADIN", "fo_isBlessingActive('might')", "Might: regular or Greater")
AddApiAuto(PaladinPanel, "PALADIN", "fo_isRegularBlessingActive('wisdom')", "Regular Wisdom only")
AddApiAuto(PaladinPanel, "PALADIN", "fo_isGreaterBlessingActive('kings')", "Greater Kings only")
AddApiAuto(PaladinPanel, "PALADIN", "fo_isBlessingActive(nil, 's')", "Any listed Blessing on yourself")
AddApiAuto(PaladinPanel, "PALADIN", "fo_isBlessingActive('might', 'party1')", "Might on an explicit unit")
AddApiAuto(PaladinPanel, "PALADIN", "fo_isSealActive()", "Any listed Seal on yourself")
AddApiAuto(PaladinPanel, "PALADIN", "fo_isSealActive('wisdom')", "Seal of Wisdom on yourself")
AddApiAuto(PaladinPanel, "PALADIN", "/script fo_castSeal('wisdom')", "Cast SoW only if no listed Seal is active")
AddApiAuto(PaladinPanel, "PALADIN", "fo_isPaladinAuraActive()", "Any listed Paladin Aura on yourself")
AddApiAuto(PaladinPanel, "PALADIN", "fo_isPaladinAuraActive('devotion')", "Devotion Aura on yourself")
AddApiAuto(PaladinPanel, "PALADIN", "fo_isPaladinAuraActive('fire resistance')", "Fire Resistance Aura on yourself")
AddApiAuto(PaladinPanel, "PALADIN", "/script fo_castPaladinAura('devotion')", "Activate Devotion without toggling it off")

-- ==========================================
-- Rogue Tab
-- ==========================================
local RoguePanel = CreateClassPanel("ROGUE")
CreateTabButton(6, "Rogue", "ROGUE", 315)
AddPanelDescription(RoguePanel,
    "Apply the highest usable poison rank in your bags.\nLeft click: main hand. Right click: off hand. Keyboard: main hand.")
AddApiAuto(RoguePanel, "ROGUE", "/script fo_poison('instant')", "Instant Poison: left MH / right OH")
AddApiAuto(RoguePanel, "ROGUE", "/script fo_poison('deadly')", "Deadly Poison: left MH / right OH")
AddApiAuto(RoguePanel, "ROGUE", "/script fo_poison('crippling')", "Crippling Poison: left MH / right OH")
AddApiAuto(RoguePanel, "ROGUE", "/script fo_poison('mind-numbing')", "Mind-numbing Poison: left MH / right OH")
AddApiAuto(RoguePanel, "ROGUE", "/script fo_poison('wound')", "Wound Poison: left MH / right OH")
AddApiAuto(RoguePanel, "ROGUE", "/script fo_poison('dissolvent')", "Dissolvent Poison: left MH / right OH")
AddApiAuto(RoguePanel, "ROGUE", "/script fo_poison('corrosive')", "Corrosive Poison: left MH / right OH")
AddApiAuto(RoguePanel, "ROGUE", "/script fo_poison('agitating')", "Agitating Poison: left MH / right OH")
AddApiAuto(RoguePanel, "ROGUE", "/script fo_poison('instant', 'off')", "Instant Poison: always off hand")
AddApiAuto(RoguePanel, "ROGUE", "/script fo_poison('Custom Poison Name')", "Custom poison: exact item name")

-- ==========================================
-- 6. Events & Launch
-- ==========================================
function fo_SyncUI()
    for key, checkbox in pairs(dismountCheckboxes) do
        checkbox:SetChecked(fo_GetSettings()[key] ~= false)
    end
    RefreshRecoveryControls()
    if fo_CB_Global_SelfCast then fo_CB_Global_SelfCast:SetChecked(fo_GetSettings().selfCastEnabled) end
    if Dru_AutoCancelForm_CB then Dru_AutoCancelForm_CB:SetChecked(fo_GetSettings().autoCancelForm) end
    if Dru_AutoShapeshift_CB then Dru_AutoShapeshift_CB:SetChecked(fo_GetSettings().autoShapeshift) end
    if Dru_PrioritizeBear_CB then Dru_PrioritizeBear_CB:SetChecked(fo_GetSettings().prioritizeBear) end
    if Dru_SaveRageWhenFR_CB then Dru_SaveRageWhenFR_CB:SetChecked(fo_GetSettings().preventRageWasteDuringFR) end
    if Dru_BearLock_CB then Dru_BearLock_CB:SetChecked(fo_GetSettings().lockBearForm) end
    if Dru_CatLock_CB then Dru_CatLock_CB:SetChecked(fo_GetSettings().lockCatForm) end
    if Dru_MoonkinLock_CB then Dru_MoonkinLock_CB:SetChecked(fo_GetSettings().lockMoonkinForm) end
    if Dru_TreeLock_CB then Dru_TreeLock_CB:SetChecked(fo_GetSettings().lockTreeForm) end
end

    selectView(true,"GLOBAL")
end
local built = false
ConfigFrame:SetScript("OnShow",function()
    if not built then buildWindow(); built=true end
    fo_SyncUI()
end)
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_ENTERING_WORLD")
loader:SetScript("OnEvent", function()
    -- Sync UI state as a safety measure on login
    if built then fo_SyncUI() end

    registerWithButtonBag()
    place()
end)

MyBtn:RegisterEvent("ADDON_LOADED")
MyBtn:SetScript("OnEvent",function() registerWithButtonBag() end)
registerWithButtonBag()
place()

-- Reapply after login layout restoration, without taking ownership from MBB.
local minimapRestoreFrame=CreateFrame("Frame")
minimapRestoreFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
minimapRestoreFrame:SetScript("OnEvent",function() restoreAt=GetTime()+2 end)
minimapRestoreFrame:SetScript("OnUpdate",function()
    if restoreAt and GetTime()>=restoreAt then
        restoreAt=nil
        if not moving then place() end
    end
end)
