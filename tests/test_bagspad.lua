-- Offline checks for BagsPad.lua against a small WoW API mock.
-- Run from the repo root:  lua tests/test_bagspad.lua
-- The mock enforces the combat lockdown on the calls BagsPad makes, so a call
-- WoW would block in combat fails the test instead of passing silently.

local combat = false
local popup = false -- a StaticPopup of the game is up
StaticPopup_IsAnyDialogShown = function() return popup end
local function NoCombat(what) assert(not combat, what .. " called in combat (WoW blocks it)") end

---------------------------------------------------------------------------
-- Items: slots[bag][slot] = { id, guid, quality, locked }
---------------------------------------------------------------------------
local slots, cursor, used, deleted
local function Item(bag, slot) return slots[bag] and slots[bag][slot] end

C_Container = {
    GetContainerItemInfo = function(b, s)
        local it = Item(b, s)
        return it and { itemID = it.id, quality = it.quality, isLocked = it.locked, hasLoot = it.loot } or nil
    end,
    PickupContainerItem = function(b, s) if Item(b, s) then cursor = { bag = b, slot = s } end end,
    UseContainerItem = function(b, s, _, bankType)
        used[#used + 1] = ("sell %d %d"):format(b, s) .. (bankType and " bank" .. bankType or "")
    end,
}
ItemLocation = { CreateFromBagAndSlot = function(_, b, s) return { bag = b, slot = s } end }
C_Item = {
    DoesItemExist = function(loc) return Item(loc.bag, loc.slot) ~= nil end,
    GetItemGUID = function(loc) return Item(loc.bag, loc.slot).guid end,
    GetItemNameByID = function(id) return "Item" .. id end,
    CanBeRefunded = function(loc) return Item(loc.bag, loc.slot).refundable end,
    IsEquippableItem = function(id) return id == 11 end,
    IsUsableItem = function(id) return id == 10 end,
}
C_Cursor = { GetCursorItem = function() return cursor end }
ClearCursor = function() cursor = nil end
CursorHasItem = function() return cursor ~= nil end
DeleteCursorItem = function()
    deleted[#deleted + 1] = Item(cursor.bag, cursor.slot).guid
    slots[cursor.bag][cursor.slot] = nil
    cursor = nil
end
Enum = { ItemQuality = { Uncommon = 2 }, BagIndex = { ReagentBag = 5 }, BankType = { Character = 0, Account = 2 } }

---------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------
local frames, bindings = {}, {}
local F = {}
-- Unknown widget API (Capitalized) is a no-op; lowercase keys and child frames are plain fields.
local CHILD = { TabIndicators = true, FrameGlow = true }
F.__index = function(_, k) return F[k] or (not CHILD[k] and k:match("^%u") and function() end or nil) end

function CreateFrame(kind, name, parent, template)
    local f = setmetatable({ kind = kind, parent = parent, children = {}, scripts = {}, attrs = {},
        shown = true, events = {}, secure = template and template:find("Secure") ~= nil }, F)
    if parent then parent.children[#parent.children + 1] = f end
    if name then _G[name] = f; f.name = name end
    frames[#frames + 1] = f
    return f
end
function F:SetScript(k, fn) self.scripts[k] = fn end
function F:GetScript(k) return self.scripts[k] end
function F:HookScript(k, fn)
    local old = self.scripts[k]
    self.scripts[k] = function(...) if old then old(...) end fn(...) end
end
function F:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
function F:Hide() self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
function F:SetShown(on) if on then self:Show() else self:Hide() end end
function F:IsShown() return self.shown end
function F:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function F:GetChildren() return table.unpack(self.children) end
function F:SetAttribute(k, v) if self.secure then NoCombat("SetAttribute") end self.attrs[k] = v end
function F:GetAttribute(k) return self.attrs[k] end
function F:RegisterEvent(e) self.events[e] = true end
function F:IsObjectType(t) return self.kind == t end
function F:IsMouseEnabled() return true end
function F:GetWidth() return 30 end
function F:GetName() return self.name end
function F:GetEffectiveScale() return 1 end
function F:GetCenter() return self.x, self.y end
function F:GetParent() return self.parent end
-- A frame's own y, else its parent's: holders sit where their slots are
function F:GetTop() local y = self.y or self.parent and self.parent:GetTop() and self.parent:GetTop() - 15
    return y and y + 15 end
function F:GetBottom() local t = self:GetTop(); return t and t - 30 end
function F:SetPoint(_, rel) self.anchor = rel end
function F:EnableGamePadButton(on) NoCombat("EnableGamePadButton"); self.padOn = on end
function F:SetPropagateKeyboardInput(on) NoCombat("SetPropagateKeyboardInput"); self.propagate = on end
function F:CreateFontString() return CreateFrame("FontString", nil, self) end
function F:CreateTexture() return CreateFrame("Texture", nil, self) end
function F:SetAlpha(a) self.alpha = a end
function F:GetAlpha() return self.alpha or 1 end
function F:IsForbidden() return false end
function F:SetText(t) self.text = t end
function F:GetStringWidth() return #(self.text or "") * 7 end
function F:Click(button) if self.scripts.OnClick then self.scripts.OnClick(self, button) end end

function SetOverrideBindingClick(_, _, key, btn) NoCombat("SetOverrideBindingClick"); bindings[key] = btn end
function ClearOverrideBindings() NoCombat("ClearOverrideBindings"); for k in pairs(bindings) do bindings[k] = nil end end
function InCombatLockdown() return combat end
function hooksecurefunc() end
function debugstack() return "" end
function GetTime() return 0 end
function print() end
C_Timer = { After = function(_, fn) fn() end }
-- EllesmereUI replaces the game's function: it toggles its own window
function ToggleAllBags() if EUI_Bags:IsShown() then EUI_Bags:Hide() else EUI_Bags:Show() end end
UIParent = CreateFrame("Frame")
EllesmereUI = { PadGamepadUI = function() return true end }
-- Blizzard's global strings as a German client has them
DELETE, NO, CANCEL = "Löschen", "Nein", "Abbrechen"
BANK = "Bank"
ACTION_LABEL_SELECT, FRAME_ACTION_BACK, FRAME_ACTION_CLOSE = "select", "back", "close"
CONTEXT_ACTION_LABEL_SELL, CONTEXT_ACTION_LABEL_READ, CONTEXT_ACTION_LABEL_OPEN = "sell", "read", "open"
CONTEXT_ACTION_LABEL_EQUIP, CONTEXT_ACTION_LABEL_USE, CONTEXT_ACTION_LABEL_MOVE = "equip", "use", "move"
function GetLocale() return "deDE" end
C_CVar = { GetCVar = function(k) return k == "GamepadFocusStateOpacity" and "0.8" or "1" end }
unpack = unpack or table.unpack -- the game's Lua 5.1 has it as a global
function GetBindingText(key) return "<" .. key .. ">" end

---------------------------------------------------------------------------
-- Load the addon, build a 3-slot bag window, log in
---------------------------------------------------------------------------
local ns = {}
assert(loadfile("Locale.lua"))("!EllesmereUIBagsPad", ns)
assert(loadfile("BagsPad.lua"))("!EllesmereUIBagsPad", ns)

EUI_Bags = CreateFrame("Frame")
local slotBtn = {}
for i = 1, 3 do
    local holder = CreateFrame("Frame", nil, EUI_Bags)
    local b = CreateFrame("Button", nil, holder)
    b.x, b.y = i * 40, 100
    b.GetBagID = function() return 0 end
    b.GetID = function() return i end
    slotBtn[i] = b
end
EUI_Bags.shown = false

local function Fire(event)
    for _, f in ipairs(frames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event) end
    end
end
-- Log in as after a /reload mid-fight: no protected call until combat ends.
combat = true
Fire("PLAYER_LOGIN")
combat = false; Fire("PLAYER_REGEN_ENABLED")

local pad
for _, f in ipairs(frames) do if f.scripts.OnGamePadButtonDown then pad = f end end
assert(pad, "pad frame not created")

-- One pad press, routed the way WoW does: the pad frame first (if shown and
-- enabled), then, if it propagates, the override binding.
local function Press(button)
    local through = true
    if pad:IsVisible() and pad.padOn then
        pad.scripts.OnGamePadButtonDown(pad, button)
        through = pad.propagate
    end
    if through and bindings[button] == "EUIBagsPadUse" then
        used[#used + 1] = EUIBagsPadUse:GetAttribute("macrotext")
    end
end

local function Reset()
    if combat then combat = false; Fire("PLAYER_REGEN_ENABLED") end
    if EUI_Bags:IsShown() then EUI_Bags:Hide() end
    slots = { [0] = {
        { id = 10, guid = "A", quality = 1 },
        { id = 11, guid = "B", quality = 1 },
        { id = 12, guid = "C", quality = 1 },
    } }
    cursor, used, deleted = nil, {}, {}
    EUI_Bags:Show() -- focus lands on slot 1
end

local function Test(name, fn)
    Reset()
    local ok, err = pcall(fn)
    io.write(ok and "ok   " or "FAIL ", name, ok and "\n" or ("\n     " .. tostring(err) .. "\n"))
    if not ok then os.exit(1) end
end

---------------------------------------------------------------------------
Test("X uses the focused slot out of combat", function()
    Press("PADDRIGHT")
    Press("PAD3")
    assert(used[1] == "/use 0 2", tostring(used[1]))
end)

Test("A picks the item up and never uses it; B puts it back, the next B closes", function()
    Press("PAD1")
    assert(cursor and cursor.slot == 1 and #used == 0)
    Press("PAD3")
    assert(#used == 0, "X used an item while one is held")
    Press("PAD2")
    assert(cursor == nil and EUI_Bags:IsShown(), "B must only put the item back")
    Press("PAD2")
    assert(not EUI_Bags:IsShown(), "bags not closed")
end)

Test("D-pad down past the scrolled view scrolls the grid", function()
    -- a ScrollFrame from y 85 to 115: shows the row at y 100, not the row at y 40
    local sf = CreateFrame("ScrollFrame", nil, EUI_Bags)
    sf.y, sf.scroll = 100, 0
    function sf:GetVerticalScroll() return self.scroll end
    function sf:GetVerticalScrollRange() return 60 end
    function sf:SetVerticalScroll(v) self.scroll = v end
    local child = CreateFrame("Frame", nil, sf)
    local low = CreateFrame("Button", nil, child)
    low.x, low.y = 40, 40
    low.GetBagID = function() return 1 end
    low.GetID = function() return 1 end
    function low:GetTop() return self.y + 15 + sf.scroll end -- scrolling down lifts the content
    Press("PADDDOWN")
    assert(sf.scroll == 60, "not scrolled to the row below: " .. sf.scroll)
    low:Hide(); sf:Hide()
end)

Test("plain button: A presses it, X does nothing", function()
    local b = CreateFrame("Button", nil, EUI_Bags)
    b.x, b.y = 40, 200
    local clicked
    b:SetScript("OnClick", function() clicked = true end)
    Press("PADDUP"); Press("PAD3")
    assert(#used == 0 and not clicked, "X on a plain button used " .. tostring(used[1]))
    assert(EUIBagsPadUse:GetAttribute("macrotext") == "", "stale /use left on X")
    Press("PAD1")
    assert(clicked, "A did not press the button")
    table.remove(EUI_Bags.children)
end)

Test("delete: slot content swapped before confirm -> new item survives", function()
    Press("PAD4")      -- menu for item A in slot 1
    Press("PADDDOWN")  -- "Delete"
    Press("PAD1")      -- confirm rows: No / Yes
    Press("PADDDOWN")  -- "Yes"
    slots[0][1] = { id = 99, guid = "Z", quality = 1 } -- slot now holds another item
    Press("PAD1")
    assert(#deleted == 0, "deleted " .. tostring(deleted[1]))
    assert(Item(0, 1).guid == "Z")
end)

Test("delete: unchanged item is deleted", function()
    Press("PAD4"); Press("PADDDOWN"); Press("PAD1"); Press("PADDDOWN"); Press("PAD1")
    assert(deleted[1] == "A" and #deleted == 1)
end)

Test("delete: locked or emptied slot is skipped", function()
    Press("PAD4"); Press("PADDDOWN"); Press("PAD1"); Press("PADDDOWN")
    slots[0][1].locked = true
    Press("PAD1")
    assert(#deleted == 0)
    Press("PAD4"); Press("PADDDOWN"); Press("PAD1"); Press("PADDDOWN")
    slots[0][1] = nil
    Press("PAD1")
    assert(#deleted == 0)
end)

Test("delete: Rare item has no delete action", function()
    slots[0][1].quality = 3
    Press("PAD4"); Press("PADDDOWN"); Press("PAD1")
    Press("PADDDOWN"); Press("PAD1")
    assert(#deleted == 0)
end)

Test("menu text comes from the client's own strings", function()
    local function Shown(text)
        for _, f in ipairs(frames) do if f.kind == "FontString" and f.shown and f.text == text then return true end end
        error("no menu row: " .. text)
    end
    Press("PAD4")
    Shown("Anpinnen / Loslösen"); Shown("|cffff5555Löschen|r"); Shown("Abbrechen")
    Press("PADDDOWN"); Press("PAD1")
    Shown("Nein"); Shown("|cffff5555Löschen: Item10|r")
    for line in io.lines("BagsPad.lua") do
        assert(not line:find("[\128-\255]"), "untranslated text in BagsPad.lua: " .. line)
    end
end)

-- EllesmereUIBags pins on the slot's OnMouseUp; Button:Click() never runs that script.
Test("menu: Pin / Unpin runs the slot's middle-button OnMouseUp", function()
    local got
    slotBtn[2]:HookScript("OnMouseUp", function(self, button) got = self == slotBtn[2] and button end)
    Press("PADDRIGHT"); Press("PAD4"); Press("PAD1")
    assert(got == "MiddleButton", "pin handler not called")
end)

Test("bind to the action bar: the button pressed on the game's active bar gets the item", function()
    local placed
    local function Bar(first)
        return { GetActionButtonByIndex = function(_, i) return { GetID = function() return first + i - 1 end } end }
    end
    local bars = { base = Bar(1), lt = Bar(9) }
    local active = bars.base
    GamepadMainActionBarFrame = { PageUnit = { GetActiveBar = function() return active end } }
    GetBindingKey = function(b) return ({ GAMEPADACTIONBUTTON1 = "PAD1", GAMEPADACTIONBUTTON5 = "PADDUP" })[b] end
    GamepadActionBarBindingUtil = { AssignActionToGamepadStandardSlot = function(slot, pick, id)
        NoCombat("bind"); placed = { slot = slot, pick = pick, id = id }; return true
    end }
    Press("PAD4"); Press("PAD1")                -- first row: bind; now waiting for a button
    Press("PADLTRIGGER")
    assert(pad.propagate == true, "LT must reach the game (it switches the bar)")
    active = bars.lt
    Press("PADDUP")
    assert(placed and placed.slot == 13 and placed.id == 10 and placed.pick == C_Item.PickupItem)
    placed = nil
    Press("PADDUP")                             -- picker closed: D-pad moves again
    assert(not placed)
    Press("PADDDOWN"); Press("PAD4"); Press("PAD1"); Press("PAD2") -- B cancels
    Press("PAD1")
    assert(not placed, "B did not cancel")
    GamepadMainActionBarFrame, GetBindingKey, GamepadActionBarBindingUtil = nil, nil, nil
end)

Test("Rare item: greyed delete says why", function()
    slots[0][1].quality = 3
    Press("PAD4")
    for _, f in ipairs(frames) do
        if f.shown and f.text == "|cff808080Löschen (nur in Blizzards Taschen)|r" then return end
    end
    error("no greyed row")
end)

Test("locales: every client language has every text, unknown ones get English", function()
    local real = GetLocale
    local function Load(code)
        GetLocale = function() return code end
        local ns = {}
        assert(loadfile("Locale.lua"))("x", ns)
        return ns.L
    end
    local en = Load("enUS")
    for _, code in ipairs({ "deDE", "frFR", "esES", "esMX", "itIT", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
        local L = Load(code)
        for key in pairs(en) do
            assert(rawget(L, key) and L[key] ~= en[key], code .. " misses " .. key)
        end
    end
    assert(Load("xxXX").PIN == en.PIN)
    GetLocale = real
end)

Test("combat start closes open bags and puts a held item back", function()
    Press("PAD1")
    Fire("PLAYER_REGEN_DISABLED"); combat = true
    assert(not EUI_Bags:IsShown() and cursor == nil)
    combat = false; Fire("PLAYER_REGEN_ENABLED")
    assert(not EUI_Bags:IsShown(), "bags reopened after combat")
end)

Test("combat start: closed bags stay closed, bags at a panel stay open", function()
    EUI_Bags:Hide()
    Fire("PLAYER_REGEN_DISABLED"); combat = true
    assert(not EUI_Bags:IsShown(), "combat opened the bags")
    combat = false; Fire("PLAYER_REGEN_ENABLED")
    CreateFrame("Frame", "MerchantFrame")
    EUI_Bags:Show()
    Fire("PLAYER_REGEN_DISABLED"); combat = true
    assert(EUI_Bags:IsShown(), "bags closed from addon code at a merchant")
    MerchantFrame = nil
end)

Test("combat: move focus to #2, X never uses #1", function()
    Press("PAD3")                               -- X on #1 before the fight (X passes through)
    Fire("PLAYER_REGEN_DISABLED"); combat = true
    Press("PADDRIGHT")
    Press("PAD3")
    assert(#used == 1, "used in combat: " .. tostring(used[2]))
end)

Test("combat: after combat X follows the current focus", function()
    Fire("PLAYER_REGEN_DISABLED"); combat = true
    EUI_Bags:Show()                             -- reopened by hand in the fight
    slotBtn[1].shown = false                    -- so the focus has to land on #2
    combat = false; Fire("PLAYER_REGEN_ENABLED")
    Press("PAD3")
    slotBtn[1].shown = true
    assert(used[1] == "/use 0 2", tostring(used[1]))
end)

Test("combat: bags closed mid-fight -> X does nothing", function()
    Fire("PLAYER_REGEN_DISABLED"); combat = true
    EUI_Bags:Hide()
    Press("PAD3")
    EUI_Bags:Show(); EUI_Bags:Hide()            -- reopen and close in the same fight
    Press("PAD3")
    assert(#used == 0, "used " .. tostring(used[1]))
end)

Test("combat: bags opened mid-fight -> X works after combat", function()
    EUI_Bags:Hide()
    Fire("PLAYER_REGEN_DISABLED"); combat = true
    EUI_Bags:Show()
    Press("PAD3")
    assert(#used == 0)
    combat = false; Fire("PLAYER_REGEN_ENABLED")
    Press("PAD3")
    assert(used[1] == "/use 0 1", tostring(used[1]))
end)

Test("bags closed out of combat -> X binding cleared", function()
    EUI_Bags:Hide()
    Press("PAD3")
    assert(#used == 0 and next(bindings) == nil)
end)

for _, panel in ipairs({ "MerchantFrame", "MailFrame", "CharacterFrame" }) do
Test(panel .. ": game nav first, R2 to bags (X acts), L2 back", function()
    local f = CreateFrame("Frame", panel)
    EUI_Bags:Hide(); EUI_Bags:Show()   -- bags open with the panel
    pad.propagate = nil
    Press("PADDDOWN")                  -- the panel owns the pad: passes through
    assert(pad.propagate == true, "D-pad not passed to the panel")
    assert(bindings.PAD3 == nil, "our X binding shadows the panel's X")
    Press("PADRTRIGGER")               -- into our bags
    assert(bindings.PAD3 == "EUIBagsPadUse", "X binding not restored")
    Press("PAD3")
    -- Merchant: UseContainerItem sells. Inbox, character window: a usable item needs the secure /use.
    assert(used[1] == (panel == "MerchantFrame" and "sell 0 1" or "/use 0 1"), tostring(used[1]))
    Press("PAD2")                      -- B in the bags still goes to the game (it closes the panel)
    assert(pad.propagate == true and EUI_Bags:IsShown(), "B closed the panel from addon code")
    Press("PADLTRIGGER")
    Press("PAD3")
    assert(pad.propagate == true and #used == 1, "X not handed back to the panel")
    f:Hide()
    Press("PADRIGHT")                  -- panel gone: bags take the pad and X back
    assert(bindings.PAD3 == "EUIBagsPadUse")
    _G[panel] = nil
end)
end

Test("quest from an item: the quest window takes A at once, the bags get it back", function()
    local f = CreateFrame("Frame", "QuestFrame") -- opens while the bags are open
    Press("PAD1")
    assert(pad.propagate == true and cursor == nil, "A picked up an item instead of accepting the quest")
    assert(bindings.PAD3 == nil, "our X binding shadows the quest window")
    Press("PAD2")
    assert(pad.propagate == true and EUI_Bags:IsShown(), "B closed the bags instead of the quest window")
    f:Hide(); QuestFrame = nil
    Press("PAD1")                      -- quest accepted: A picks up again
    assert(cursor and cursor.slot == 1, "bags did not get the pad back")
    assert(bindings.PAD3 == "EUIBagsPadUse", "X binding not restored")
end)

Test("bank: L2 / R2 switch with the bags, X moves items both ways", function()
    local bank = CreateFrame("Frame", "EUI_BankFrame")
    local b = CreateFrame("Button", nil, CreateFrame("Frame", nil, bank))
    b.x, b.y = 40, 50                  -- under bag slot 1
    b.GetBagID = function() return 6 end
    b.GetID = function() return 1 end
    slots[6] = { { id = 13, guid = "D", quality = 1 } }
    Press("PAD3")                      -- bag item into the bank tab shown
    assert(used[1] == "sell 0 1 bank0", tostring(used[1]))
    Addon_GetBankType = function() return 2 end -- warband tab
    Press("PAD3")
    assert(used[2] == "sell 0 1 bank2", tostring(used[2]))
    slots[0][1].refundable = true      -- warband bank asks to confirm: not from the pad
    Press("PAD3")
    assert(#used == 2, "refundable item deposited without the game's confirm")
    local glow, hint
    for _, fr in ipairs(frames) do if fr.texture and fr.parent == pad then glow = fr end end
    local function Hint()
        pad.scripts.OnUpdate(pad, 1)
        for _, f in ipairs(frames) do
            if f.text and f.text:find("TRIGGER") and f:IsVisible() then return f.text end
        end
    end
    assert(Hint() == "<PADLTRIGGER> Bank", tostring(Hint()))
    assert(glow.anchor == EUI_Bags, "glow not on the bags")
    Press("PADDDOWN")                  -- the D-pad stays in the bags
    Press("PAD3")
    assert(used[3] == nil, "D-pad left the bags")
    Press("PADLTRIGGER")               -- into the bank window
    assert(Hint() == "<PADRTRIGGER> Taschen", tostring(Hint()))
    assert(glow.anchor == bank, "glow not on the bank")
    Press("PAD3")                      -- bank item back to the bags
    assert(used[3] == "sell 6 1", tostring(used[3]))
    Press("PAD1")
    assert(cursor and cursor.bag == 6, "A did not pick up the bank item")
    Press("PADRTRIGGER")               -- back to the bags
    Press("PAD1")
    assert(cursor and cursor.bag == 0, "R2 did not bring the D-pad back to the bags")
    Press("PADLTRIGGER")
    bank:Hide()                        -- bank closed while the D-pad was in it
    assert(Hint() == nil and glow.anchor == EUI_Bags, "hint or glow left on the closed bank")
    EUI_BankFrame, Addon_GetBankType = nil, nil
end)

Test("send mail: X attaches; character window: X equips gear", function()
    local f, send = CreateFrame("Frame", "MailFrame"), CreateFrame("Frame", "SendMailFrame")
    EUI_Bags:Hide(); EUI_Bags:Show()
    Press("PADRTRIGGER"); Press("PAD3")
    assert(used[1] == "sell 0 1", tostring(used[1]))
    MailFrame, SendMailFrame = nil, nil
    CreateFrame("Frame", "CharacterFrame")
    Press("PADRTRIGGER"); Press("PADDRIGHT"); Press("PAD3")
    assert(used[2] == "sell 0 2", tostring(used[2]))
    CharacterFrame = nil
end)

Test("actions: the bar names what the buttons do to the focused item", function()
    local function Bar()
        pad.scripts.OnUpdate(pad, 1)
        for _, f in ipairs(frames) do
            if f.text and f.text:find("<PAD2>", 1, true) and f:IsVisible() then return f.text end
        end
    end
    local function Is(want) local got = Bar(); assert(got == want, tostring(got)) end
    Is("<PAD1> select   <PAD3> use   <PAD4> Mehr   <PAD2> close")
    -- With icons for the connected controller the bar uses them, not the numbered buttons.
    InputIconTextureSetUtility = { GetNormalActiveInputIconButtonTexture = function(k) return "xbox-" .. k end }
    CreateAtlasMarkup = function(a) return "<" .. a:gsub("xbox%-PAD3", "X"):gsub("xbox%-", "") .. ">" end
    Is("<PAD1> select   <X> use   <PAD4> Mehr   <PAD2> close")
    InputIconTextureSetUtility = nil
    Press("PADDRIGHT")
    Is("<PAD1> select   <PAD3> equip   <PAD4> Mehr   <PAD2> close")
    Press("PADDRIGHT")
    Is("<PAD1> select   <PAD4> Mehr   <PAD2> close")
    slots[0][3].loot = true
    Is("<PAD1> select   <PAD3> open   <PAD4> Mehr   <PAD2> close")
    Press("PAD1")
    Is("<PAD1> select   <PAD2> back")
    Press("PAD2")
    CreateFrame("Frame", "MerchantFrame")
    EUI_Bags:Hide(); EUI_Bags:Show()
    Is(nil)                            -- the merchant has the pad
    Press("PADRTRIGGER")
    Is("<PAD1> select   <PAD3> sell   <PAD4> Mehr   <PAD2> close")
    MerchantFrame = nil
    Fire("PLAYER_REGEN_DISABLED"); combat = true
    Is(nil)
end)

Test("equip and bind popup: A and X are the game's, our bar hides, X works again after it", function()
    Press("PADDRIGHT"); Press("PAD3")
    assert(#used == 1, "X did not equip")
    popup = true
    Press("PAD3"); Press("PAD1")
    assert(#used == 1, "X used the item again behind the popup")
    assert(cursor == nil, "A on the popup picked up the item")
    pad.scripts.OnUpdate(pad, 1)
    for _, f in ipairs(frames) do
        assert(not (f.text and f.text:find("<PAD2>", 1, true) and f:IsVisible()), "our bar over the popup")
    end
    popup = false
    pad.scripts.OnUpdate(pad, 1)
    Press("PAD3")
    assert(#used == 2, "X stayed off after the popup")
end)

Test("hint: shows which trigger switches, only while a panel is open", function()
    local function Hint()
        pad.scripts.OnUpdate(pad, 1)
        for _, f in ipairs(frames) do
            if f.text and f.text:find("TRIGGER") and f:IsVisible() then return f.text end
        end
    end
    assert(Hint() == nil, "hint without a panel")
    local f = CreateFrame("Frame", "MerchantFrame")
    EUI_Bags:Hide(); EUI_Bags:Show()
    assert(Hint() == "<PADRTRIGGER> Taschen", tostring(Hint()))
    Press("PADRTRIGGER")
    assert(Hint() == "<PADLTRIGGER> Zurück zum Fenster", tostring(Hint()))
    Fire("PLAYER_REGEN_DISABLED"); combat = true
    assert(Hint() == nil, "hint in combat, where the triggers do nothing")
    combat = false; Fire("PLAYER_REGEN_ENABLED")
    f:Hide(); MerchantFrame = nil
    assert(Hint() == nil, "hint left after the panel closed")
end)

Test("focus glow: on the window that has the pad, never on both", function()
    local f = CreateFrame("Frame", "MerchantFrame")
    f.FrameGlow = CreateFrame("Frame"); f.FrameGlow.alpha = 0.8
    f.TabIndicators = CreateFrame("Frame", nil, f)
    local legend = CreateFrame("Frame", nil, CreateFrame("Frame", nil, f)) -- on a page of the window
    legend.promptContainerFrame = CreateFrame("Frame", nil, legend)
    SmartNavigation = { Pointer = CreateFrame("Frame") }
    GamepadMode = { FrameControlsManager = { focusedFrame = f } }
    local glow
    for _, fr in ipairs(frames) do if fr.texture and fr.parent == pad then glow = fr end end
    local function Is(bags, why)
        pad.scripts.OnUpdate(pad, 0.01) -- at once, not at the next poll
        assert(glow:IsVisible() == bags and f.FrameGlow.alpha == (bags and 0 or 0.8)
            and SmartNavigation.Pointer:GetAlpha() == (bags and 0 or 1)
            and legend:GetAlpha() == (bags and 0 or 1) and f.TabIndicators:GetAlpha() == (bags and 0 or 1), why)
    end
    EUI_Bags:Hide(); EUI_Bags:Show()
    Is(false, "merchant has the pad")
    Press("PADRTRIGGER"); Is(true, "bags have the pad")
    Press("PADLTRIGGER"); Is(false, "back at the merchant")
    Press("PADRTRIGGER"); Is(true, "bags again")
    EUI_Bags:Hide()
    assert(f.FrameGlow.alpha == 0.8 and SmartNavigation.Pointer:GetAlpha() == 1 and legend:GetAlpha() == 1, "left transparent after the bags closed")
    EUI_Bags:Show(); Press("PADRTRIGGER"); Is(true, "reopened")
    Fire("PLAYER_REGEN_DISABLED"); combat = true
    pad.scripts.OnUpdate(pad, 1)
    assert(f.FrameGlow.alpha == 0.8 and not glow:IsVisible(), "still transparent in combat")
    MerchantFrame, SmartNavigation, GamepadMode = nil, nil, nil
end)

for _, key in ipairs({ "PAD1", "PAD3" }) do
Test("auction house: " .. key .. " on a bag item puts it on the cursor and hands the pad back", function()
    local f = CreateFrame("Frame", "AuctionHouseFrame")
    EUI_Bags:Hide(); EUI_Bags:Show()
    Press("PADRTRIGGER")
    Press(key)
    assert(cursor and cursor.bag == 0 and cursor.slot == 1, "item not on the cursor")
    assert(#used == 0, "item used instead")
    assert(bindings.PAD3 == nil, "our X binding still shadows the auction house")
    Press("PAD1")                      -- next A goes to the game (drops on its sell slot)
    assert(pad.propagate == true)
    f:Hide(); AuctionHouseFrame = nil
end)
end
