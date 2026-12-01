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
function F:CreateFontString() return CreateFrame("FontString") end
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

---------------------------------------------------------------------------
-- Load the addon, build a 3-slot bag window, log in
---------------------------------------------------------------------------
assert(loadfile("BagsPad.lua"))()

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

Test("merchant open: D-pad reaches its goods, A buys", function()
    MerchantFrame = CreateFrame("Frame", "MerchantFrame")
    local item = CreateFrame("Button", "MerchantItem1ItemButton", MerchantFrame)
    item.x, item.y = -100, 100
    item.GetID = function() return 7 end
    item:SetScript("OnClick", function() end)
    local close = CreateFrame("Button", "MerchantFrameCloseButton", MerchantFrame)
    close.x, close.y = -100, 90 -- nearer than nothing: must never be a target
    close:SetScript("OnClick", function() error("Blizzard close clicked from addon code") end)
    local paged
    local nextPage = CreateFrame("Button", "MerchantNextPageButton", MerchantFrame)
    nextPage.shown = false -- Gamepad style hides it...
    nextPage:SetScript("OnClick", function() paged = true end)
    local arrow = CreateFrame("Button", "MerchantPageTurnIndicatorRight", MerchantFrame)
    arrow.x, arrow.y = -60, 50 -- ...and shows this arrow, which has no click of its own
    local bought
    BuyMerchantItem = function(i, n) bought = i .. "x" .. tostring(n) end
    GameTooltip = CreateFrame("Frame")
    EUI_Bags:Hide(); EUI_Bags:Show() -- reopen with the merchant: focus starts on its goods
    Press("PAD1")
    assert(bought == "7xnil", "stack buy: " .. tostring(bought))
    Press("PADDRIGHT") -- into the bag: A sells directly, not propagated to the merchant
    Press("PAD1")
    assert(used[1] == "sell 0 1", tostring(used[1]))
    used = {}; bought = nil
    Press("PADLTRIGGER") -- L2: back to the merchant's goods
    Press("PAD1")
    assert(bought == "7xnil", tostring(bought))
    Press("PADRTRIGGER"); Press("PAD1") -- R2: into the bags, A sells
    assert(used[1] == "sell 0 1", tostring(used[1]))
    used = {}; Press("PADLTRIGGER")
    Press("PADDDOWN")  -- close button is not a target: focus stays on the item
    Press("PAD1")
    assert(bought == "7xnil")
    assert(#used == 0, "bag item used instead")
    Press("PADDDOWN"); Press("PAD1") -- page arrow is reachable
    assert(paged, "next page not reached")
    MerchantFrame:Hide()
end)

Test("mailbox: game nav first, R2 to bags (A attaches), L2 back", function()
    MailFrame = CreateFrame("Frame", "MailFrame")
    EUI_Bags:Hide(); EUI_Bags:Show()   -- bags open with the mailbox
    pad.propagate = nil
    Press("PADDDOWN")                  -- mailbox owns the pad: passes through
    assert(pad.propagate == true, "D-pad not passed to the mailbox")
    assert(bindings.PAD1 == nil, "our A binding shadows the mailbox's A")
    Press("PADRTRIGGER")               -- into our bags
    assert(bindings.PAD1 == "EUIBagsPadUse", "A binding not restored")
    Press("PAD1")
    assert(used[1] == "sell 0 1", tostring(used[1])) -- UseContainerItem = attach here
    Press("PADLTRIGGER")
    Press("PAD1")
    assert(pad.propagate == true and #used == 1, "A not handed back to the mailbox")
    MailFrame:Hide()
    Press("PADRIGHT")                  -- mailbox gone: bags take the pad and A back
    assert(bindings.PAD1 == "EUIBagsPadUse")
end)
