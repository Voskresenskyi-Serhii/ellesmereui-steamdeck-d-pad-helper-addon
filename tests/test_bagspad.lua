-- Offline checks for BagsPad.lua against a small WoW API mock.
-- Run from the repo root:  lua tests/test_bagspad.lua
-- The mock enforces the combat lockdown on the calls BagsPad makes, so a call
-- WoW would block in combat fails the test instead of passing silently.

local combat = false
local function NoCombat(what) assert(not combat, what .. " called in combat (WoW blocks it)") end

---------------------------------------------------------------------------
-- Items: slots[bag][slot] = { id, guid, quality, locked }
---------------------------------------------------------------------------
local slots, cursor, used, deleted
local function Item(bag, slot) return slots[bag] and slots[bag][slot] end

C_Container = {
    GetContainerItemInfo = function(b, s)
        local it = Item(b, s)
        return it and { itemID = it.id, quality = it.quality, isLocked = it.locked } or nil
    end,
    PickupContainerItem = function(b, s) if Item(b, s) then cursor = { bag = b, slot = s } end end,
    UseContainerItem = function(b, s) used[#used + 1] = ("sell %d %d"):format(b, s) end,
}
ItemLocation = { CreateFromBagAndSlot = function(_, b, s) return { bag = b, slot = s } end }
C_Item = {
    DoesItemExist = function(loc) return Item(loc.bag, loc.slot) ~= nil end,
    GetItemGUID = function(loc) return Item(loc.bag, loc.slot).guid end,
    GetItemNameByID = function(id) return "Item" .. id end,
}
C_Cursor = { GetCursorItem = function() return cursor end }
ClearCursor = function() cursor = nil end
DeleteCursorItem = function()
    deleted[#deleted + 1] = Item(cursor.bag, cursor.slot).guid
    slots[cursor.bag][cursor.slot] = nil
    cursor = nil
end
Enum = { ItemQuality = { Uncommon = 2 } }

---------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------
local frames, bindings = {}, {}
local F = {}
-- Unknown widget API (Capitalized) is a no-op; lowercase keys are plain fields.
F.__index = function(_, k) return F[k] or (k:match("^%u") and function() end or nil) end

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
function F:EnableGamePadButton(on) NoCombat("EnableGamePadButton"); self.padOn = on end
function F:SetPropagateKeyboardInput(on) NoCombat("SetPropagateKeyboardInput"); self.propagate = on end
function F:CreateFontString() return CreateFrame("FontString", nil, self) end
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
UIParent = CreateFrame("Frame")
EllesmereUI = { PadGamepadUI = function() return true end }
-- Blizzard's global strings as a German client has them
DELETE, NO, CANCEL = "Löschen", "Nein", "Abbrechen"
function GetLocale() return "deDE" end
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
Fire("PLAYER_LOGIN")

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
Test("A uses the focused slot out of combat", function()
    Press("PADDRIGHT")
    Press("PAD1")
    assert(used[1] == "/use 0 2", tostring(used[1]))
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

Test("combat: move focus to #2, A never uses #1", function()
    Press("PAD1")                               -- A on #1 before the fight (A passes through)
    Fire("PLAYER_REGEN_DISABLED"); combat = true
    Press("PADDRIGHT")
    Press("PAD1")
    assert(#used == 1, "used in combat: " .. tostring(used[2]))
end)

Test("combat: after combat A follows the current focus", function()
    Press("PADDRIGHT")                          -- focus #2 out of combat
    Fire("PLAYER_REGEN_DISABLED"); combat = true
    combat = false; Fire("PLAYER_REGEN_ENABLED")
    Press("PAD1")
    assert(used[1] == "/use 0 2", tostring(used[1]))
end)

Test("combat: bags closed mid-fight -> A does nothing", function()
    Fire("PLAYER_REGEN_DISABLED"); combat = true
    EUI_Bags:Hide()
    Press("PAD1")
    EUI_Bags:Show(); EUI_Bags:Hide()            -- reopen and close in the same fight
    Press("PAD1")
    assert(#used == 0, "used " .. tostring(used[1]))
end)

Test("combat: bags opened mid-fight -> A works after combat", function()
    EUI_Bags:Hide()
    Fire("PLAYER_REGEN_DISABLED"); combat = true
    EUI_Bags:Show()
    Press("PAD1")
    assert(#used == 0)
    combat = false; Fire("PLAYER_REGEN_ENABLED")
    Press("PAD1")
    assert(used[1] == "/use 0 1", tostring(used[1]))
end)

Test("bags closed out of combat -> A binding cleared", function()
    EUI_Bags:Hide()
    Press("PAD1")
    assert(#used == 0 and next(bindings) == nil)
end)

for _, panel in ipairs({ "MerchantFrame", "MailFrame", "AuctionFrame", "CharacterFrame" }) do
Test(panel .. ": game nav first, R2 to bags (A sells/attaches), L2 back", function()
    local f = CreateFrame("Frame", panel)
    EUI_Bags:Hide(); EUI_Bags:Show()   -- bags open with the panel
    pad.propagate = nil
    Press("PADDDOWN")                  -- the panel owns the pad: passes through
    assert(pad.propagate == true, "D-pad not passed to the panel")
    assert(bindings.PAD1 == nil, "our A binding shadows the panel's A")
    Press("PADRTRIGGER")               -- into our bags
    assert(bindings.PAD1 == "EUIBagsPadUse", "A binding not restored")
    Press("PAD1")
    assert(used[1] == "sell 0 1", tostring(used[1])) -- UseContainerItem, not propagated
    Press("PAD2")                      -- B in the bags still goes to the game (it closes the panel)
    assert(pad.propagate == true and EUI_Bags:IsShown(), "B closed the panel from addon code")
    Press("PADLTRIGGER")
    Press("PAD1")
    assert(pad.propagate == true and #used == 1, "A not handed back to the panel")
    f:Hide()
    Press("PADRIGHT")                  -- panel gone: bags take the pad and A back
    assert(bindings.PAD1 == "EUIBagsPadUse")
    _G[panel] = nil
end)
end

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

Test("auction house: A on a bag item puts it on the cursor and hands the pad back", function()
    local f = CreateFrame("Frame", "AuctionHouseFrame")
    EUI_Bags:Hide(); EUI_Bags:Show()
    Press("PADRTRIGGER")
    Press("PAD1")
    assert(cursor and cursor.bag == 0 and cursor.slot == 1, "item not on the cursor")
    assert(#used == 0, "item used instead")
    assert(bindings.PAD1 == nil, "our A binding still shadows the auction house")
    Press("PAD1")                      -- next A goes to the game (drops on its sell slot)
    assert(pad.propagate == true)
    f:Hide(); AuctionHouseFrame = nil
end)
