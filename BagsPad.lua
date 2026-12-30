-- EllesmereUI Bags Pad
-- 1) Under WoW Forever's Gamepad interface style EllesmereUIBags stands down and
--    leaves Blizzard's bags. We answer "not Gamepad style" to the bags module only.
-- 2) While Ellesmere's bag window is open the pad drives it:
--    D-pad = move over item slots, sidebar and header buttons
--    L2/R2 at a merchant, mailbox, auction house or character window = hand the pad to the game's own navigation / back to the bags
--    Face buttons as on the game's own bags:
--    A = pick up / put down item, or press the focused button
--    X = sell / attach / equip / use / open the item     Y = item menu
--    B = put the held item back, else close menu / bags
local _, ns = ...
local L = ns.L -- own texts (Locale.lua); DELETE, NO, CANCEL are the game's
local EUI = EllesmereUI
if not (EUI and EUI.PadGamepadUI) then return end
if EUI_Bags then print("|cffff5555BagsPad:|r " .. L.LOAD_ORDER) end

local origPadGamepadUI = EUI.PadGamepadUI
EUI.PadGamepadUI = function()
    -- ponytail: caller check by stack text, called only at login / bag toggle so the cost is nil
    if debugstack(2, 1, 0):find("EllesmereUIBags", 1, true) then return false end
    return origPadGamepadUI()
end

---------------------------------------------------------------------------
-- Focus over the bag window's buttons
---------------------------------------------------------------------------
local cur -- focused button (item slot or plain button)

local hl = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
hl:SetFrameStrata("TOOLTIP")
hl:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
hl:SetBackdropBorderColor(1, 0.82, 0, 1)
hl:Hide()

local function Visible(name) return _G[name] and _G[name]:IsVisible() end
local function IsItem(b) return b.GetBagID and b:GetBagID() ~= nil end

local function Collect(f, out)
    for _, c in ipairs({ f:GetChildren() }) do
        if c:IsVisible() then
            if c:IsObjectType("Button") and c:IsMouseEnabled() and c:GetWidth() >= 8
                and (IsItem(c) or c:GetScript("OnClick")) then
                out[#out + 1] = c
            end
            Collect(c, out)
        end
    end
    return out
end

-- The window the D-pad moves in: the bags, or Ellesmere's bank, a window of its own
-- left of them. L2 / R2 switch, as between a merchant and the bags.
local BAGS, BANK_WIN = "EUI_Bags", "EUI_BankFrame"
local WINDOWS = { [BAGS] = { "EUI_Bags", "EUI_BagsWindow" }, [BANK_WIN] = { BANK_WIN } }
local side = BAGS
local function Targets()
    if not Visible(side) then side = BAGS end
    local out = {}
    for _, name in ipairs(WINDOWS[side]) do
        if Visible(name) then Collect(_G[name], out) end
    end
    return out
end

local function FirstItem(list)
    for _, b in ipairs(list) do if IsItem(b) then return b end end
    return list[1]
end

local useBtn = CreateFrame("Button", "EUIBagsPadUse", UIParent, "SecureActionButtonTemplate")
useBtn:SetAttribute("type", "macro")
useBtn:RegisterForClicks("AnyDown") -- binding clicks fire on down and up; once is enough

-- Items below or above the scrolled view are still IsVisible (only clipped): scroll
-- the nearest ScrollFrame (item grid, category sidebar) until the button is in it.
local function ScrollTo(btn)
    local sf = btn:GetParent()
    while sf and not sf:IsObjectType("ScrollFrame") do sf = sf:GetParent() end
    if not sf then return end
    if not (btn:GetTop() and sf:GetTop()) then return end -- not laid out yet
    local k = btn:GetEffectiveScale() / sf:GetEffectiveScale()
    local over = btn:GetTop() * k - sf:GetTop()            -- > 0: cut off at the top
    local under = sf:GetBottom() - btn:GetBottom() * k     -- > 0: cut off at the bottom
    local d = over > 0 and -over or under > 0 and under or 0
    if d ~= 0 then
        local range = sf:GetVerticalScrollRange() or 0
        sf:SetVerticalScroll(math.max(0, math.min(range, sf:GetVerticalScroll() + d)))
    end
end

local function Focus(btn)
    if btn then ScrollTo(btn) end
    if cur and cur ~= btn and cur:GetScript("OnLeave") then pcall(cur:GetScript("OnLeave"), cur) end
    cur = btn
    if not btn then
        hl:Hide()
        if not InCombatLockdown() then useBtn:SetAttribute("macrotext", "") end -- no stale /use
        return
    end
    hl:ClearAllPoints()
    hl:SetPoint("TOPLEFT", btn, -2, 2)
    hl:SetPoint("BOTTOMRIGHT", btn, 2, -2)
    hl:Show()
    if btn:GetScript("OnEnter") then pcall(btn:GetScript("OnEnter"), btn) end
    if not InCombatLockdown() then
        useBtn:SetAttribute("macrotext", IsItem(btn) and ("/use %d %d"):format(btn:GetBagID(), btn:GetID()) or "")
    end
end

local function Center(b)
    local x, y = b:GetCenter()
    local s = b:GetEffectiveScale()
    return x * s, y * s
end

-- Nearest target in direction (dx,dy); off-axis distance weighs 3x so rows/columns win.
local function Move(dx, dy)
    local list = Targets()
    if #list == 0 then return end
    if not (cur and cur:IsVisible()) then return Focus(FirstItem(list)) end
    local cx, cy = Center(cur)
    local best, bestScore
    for _, b in ipairs(list) do
        if b ~= cur then
            local x, y = Center(b)
            local along = (x - cx) * dx + (y - cy) * dy
            if along > 1 then
                local score = along + 3 * math.abs((x - cx) * dy - (y - cy) * dx)
                if not bestScore or score < bestScore then best, bestScore = b, score end
            end
        end
    end
    if best then Focus(best) end
end

local function CloseBags()
    if EUI_Bags:IsVisible() then ToggleAllBags() end
end

---------------------------------------------------------------------------
-- Y: item menu (own frame, so the D-pad drives it like the bags)
---------------------------------------------------------------------------
local menu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
menu:SetFrameStrata("TOOLTIP")
menu:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
menu:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
menu:SetBackdropBorderColor(1, 0.82, 0, 1)
menu:Hide()
menu.rows = {}
local menuSel, menuItems, menuBtn = 1, {}, nil
local bindItem -- itemID waiting for an action bar button
menu:SetScript("OnHide", function() bindItem = nil end)

local function MenuPaint()
    for i, fs in ipairs(menu.rows) do
        if i == menuSel then fs:SetTextColor(1, 0.82, 0) else fs:SetTextColor(1, 1, 1) end
    end
end

local function MenuOpen(items)
    menuItems, menuSel = items, 1
    local width = 240
    for i, it in ipairs(items) do
        local fs = menu.rows[i] or menu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        menu.rows[i] = fs
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", 10, -8 - (i - 1) * 20)
        fs:SetText(it.text)
        width = math.max(width, fs:GetStringWidth() + 20) -- long translations, item names
        fs:Show()
    end
    for i = #items + 1, #menu.rows do menu.rows[i]:Hide() end
    menu:SetSize(width, 16 + #items * 20)
    menu:ClearAllPoints()
    menu:SetPoint("TOPRIGHT", menuBtn, "TOPLEFT", -6, 0)
    menu:Show()
    MenuPaint()
end

-- The GUID names this exact item instance (two copies of the same gear differ).
local function GUIDAt(loc)
    return loc and C_Item.DoesItemExist(loc) and C_Item.GetItemGUID(loc) or nil
end
local function SlotGUID(bag, slot) return GUIDAt(ItemLocation:CreateFromBagAndSlot(bag, slot)) end

-- Deletes only the item the player confirmed: same instance, still in that slot,
-- not locked, and actually the one on the cursor after the pickup.
local function SafeDelete(bag, slot, guid)
    if InCombatLockdown() then return end
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if not info or info.isLocked or SlotGUID(bag, slot) ~= guid then
        print("|cffff5555BagsPad:|r " .. L.ITEM_CHANGED)
        return
    end
    ClearCursor()
    C_Container.PickupContainerItem(bag, slot)
    if GUIDAt(C_Cursor.GetCursorItem()) ~= guid then ClearCursor(); return end
    DeleteCursorItem()
end

-- Blizzard asks to type DELETE for Rare and better; that stays Blizzard's job.
local DELETE_MAX_QUALITY = Enum.ItemQuality.Uncommon

-- Bind to the action bar without Blizzard's editor: its EnterBindingMode is blocked when an
-- addon starts it (tried). The player holds LT / RT (they go to the game, which shows that
-- bar) and presses the button; the slot is that button on the game's active bar.
local function BindTo(button)
    if button == "PAD2" then return function() menu:Hide() end end
    local page = GamepadMainActionBarFrame and GamepadMainActionBarFrame.PageUnit
    for i = 1, 8 do
        if GetBindingKey("GAMEPADACTIONBUTTON" .. i, 1) == button then
            return function()
                local bar = page and page:GetActiveBar()
                local btn = bar and bar:GetActionButtonByIndex(i)
                if not btn or InCombatLockdown() then return end
                local itemID = bindItem
                if GamepadActionBarBindingUtil.AssignActionToGamepadStandardSlot(btn:GetID(), C_Item.PickupItem, itemID) then
                    menu:Hide()
                end
            end
        end
    end
end

local function ItemMenu()
    if not (cur and IsItem(cur)) then return end
    menuBtn = cur
    local bag, slot = cur:GetBagID(), cur:GetID()
    local info = C_Container.GetContainerItemInfo(bag, slot)
    local guid = SlotGUID(bag, slot)
    if not (info and guid) then return end
    local name = C_Item.GetItemNameByID(info.itemID) or "?"
    local delete = { text = "|cff808080" .. DELETE .. " (" .. L.BLIZZARD_ONLY .. ")|r" }
    if (info.quality or 0) <= DELETE_MAX_QUALITY then
        delete = { text = "|cffff5555" .. DELETE .. "|r", fn = function()
            MenuOpen({
                { text = NO },
                { text = "|cffff5555" .. DELETE .. ": " .. name .. "|r", fn = function() SafeDelete(bag, slot, guid) end },
            })
            return true -- keep the menu open on the confirm rows
        end }
    end
    local items = {}
    if C_Item.IsUsableItem(info.itemID) and GamepadMainActionBarFrame then
        items[1] = { text = CONTEXT_ACTION_LABEL_BIND_TO_GAMEPAD_ACTION_BAR, fn = function()
            MenuOpen({
                { text = GAMEPAD_EDIT_FRAME_BIND_INFO_FRAME_BIND_INSTRUCTION },
                { text = name },
                { text = CANCEL },
            })
            bindItem = info.itemID
            return true
        end }
    end
    for _, it in ipairs({
        -- EllesmereUIBags pins on the slot's OnMouseUp, which Click() does not run.
        { text = L.PIN, fn = function()
            local up = menuBtn:GetScript("OnMouseUp")
            if up then up(menuBtn, "MiddleButton") end
        end },
        delete,
        { text = CANCEL },
    }) do items[#items + 1] = it end
    MenuOpen(items)
end

local function MenuAccept()
    local it = menuItems[menuSel]
    local keep = it and it.fn and it.fn()
    if not keep then menu:Hide() end
end

---------------------------------------------------------------------------
-- Pad input. Gamepad style: WorldFrame takes pad buttons before key bindings
-- run, so a gamepad-enabled frame shown with the bags grabs them first.
-- Unhandled buttons propagate on; X on an item propagates to the override
-- binding below (secure item use).
---------------------------------------------------------------------------
local NOOP = function() end
local PAD = {
    PADDUP = function() Move(0, 1) end, PADDDOWN = function() Move(0, -1) end,
    PADDLEFT = function() Move(-1, 0) end, PADDRIGHT = function() Move(1, 0) end,
    PAD4 = ItemMenu, PAD2 = CloseBags,
}
local MENU = {
    PADDUP = function() menuSel = math.max(1, menuSel - 1); MenuPaint() end,
    PADDDOWN = function() menuSel = math.min(#menuItems, menuSel + 1); MenuPaint() end,
    PAD1 = MenuAccept, PAD2 = function() menu:Hide() end,
    PADDLEFT = NOOP, PADDRIGHT = NOOP, PAD3 = NOOP, PAD4 = NOOP,
}

-- Merchant / mailbox / auction house / character / quest: the game's own pad nav drives the panel
-- (buy, pages, tabs, letters, auctions, accept a quest). Running any of that panel's code from here taints the gamepad frame
-- manager, and the client then blocks SetPreferredGamepadInteractTarget() when the
-- panel closes. So the pad only lends it the buttons: L2 = panel (game), R2 = bags.
local PANELS = { "MerchantFrame", "MailFrame", "AuctionHouseFrame", "CharacterFrame", "QuestFrame" }
local function PanelOpen()
    for _, name in ipairs(PANELS) do
        if Visible(name) then return true end
    end
end
local owner = CreateFrame("Frame")
local native = false
local nextPoll = 0 -- seconds until the hints and the focus glow are refreshed
-- X = the secure /use of the focused item (out of combat only: bindings are locked in it).
local armed = false
local function ArmX(on)
    if on == armed then return end
    armed = on
    if on then SetOverrideBindingClick(owner, true, "PAD3", "EUIBagsPadUse") else ClearOverrideBindings(owner) end
end
-- The panel nav takes the face buttons through bindings, which our X override would shadow.
local function SetNative(on)
    native = on
    nextPoll = 0
    if on then Focus(nil) end
    ArmX(not on)
end

-- Auction house: no API puts an item in its sell slot without running the frame's
-- own code (taint). So the item goes on the cursor and the pad back to the game,
-- where A on the sell slot drops it there the game's own way.
local function ToAuction()
    C_Container.PickupContainerItem(cur:GetBagID(), cur:GetID())
    SetNative(true)
end

-- A panel can open while the bags already are (a quest from an item): it gets the pad
-- at once, and the bags get it back when it closes.
local wasPanel = false
local function SyncPanel()
    local panel = PanelOpen() or false
    if panel == wasPanel then return end
    wasPanel = panel
    if panel then return SetNative(true) end
    SetNative(false)
    Focus(FirstItem(Targets()))
end

local function FocusedItem()
    if cur and cur:IsVisible() and IsItem(cur) then
        return C_Container.GetContainerItemInfo(cur:GetBagID(), cur:GetID())
    end
end

local function Press() -- A
    if not (cur and cur:IsVisible()) then return end
    if not IsItem(cur) then return cur:Click("LeftButton") end
    if Visible("AuctionHouseFrame") and FocusedItem() and not CursorHasItem() then return ToAuction() end
    C_Container.PickupContainerItem(cur:GetBagID(), cur:GetID())
end

-- Bank: X moves the item between the bags and the bank tab shown, as a right-click does.
-- From the bags the game needs the bank type, or it just uses the item. Ellesmere hides
-- Blizzard's bank window and tells which tab is shown through Addon_GetBankType().
local function BankMove()
    local bag, slot = cur:GetBagID(), cur:GetID()
    if bag > Enum.BagIndex.ReagentBag then return C_Container.UseContainerItem(bag, slot) end -- bank to bags
    local bankType = Addon_GetBankType and Addon_GetBankType() or Enum.BankType.Character
    -- ponytail: the warband bank asks to confirm a refundable item; that stays Blizzard's (mouse).
    if bankType == Enum.BankType.Account and C_Item.CanBeRefunded(ItemLocation:CreateFromBagAndSlot(bag, slot)) then
        return
    end
    C_Container.UseContainerItem(bag, slot, nil, bankType, false)
end

-- X on the focused item: its label, and the function when the addon may do it itself.
-- No function = the secure /use binding does it: only that may use an item.
local function ItemAction(info)
    local function Use() C_Container.UseContainerItem(cur:GetBagID(), cur:GetID()) end
    if Visible("MerchantFrame") then return CONTEXT_ACTION_LABEL_SELL, Use end
    if Visible("AuctionHouseFrame") then return CONTEXT_ACTION_LABEL_SELL, ToAuction end
    if Visible("SendMailFrame") then return L.ATTACH, Use end
    if Visible("EUI_BankFrame") then return CONTEXT_ACTION_LABEL_MOVE, BankMove end
    if info.isReadable then return CONTEXT_ACTION_LABEL_READ end
    if info.hasLoot then return CONTEXT_ACTION_LABEL_OPEN end
    if C_Item.IsEquippableItem(info.itemID) then
        return CONTEXT_ACTION_LABEL_EQUIP, Visible("CharacterFrame") and Use or nil
    end
    if C_Item.IsUsableItem(info.itemID) then return CONTEXT_ACTION_LABEL_USE end
end

local function Handler(button)
    if StaticPopup_IsAnyDialogShown() then -- popups: Blizzard's pad nav
        ArmX(false) -- "equip and bind?": X must not /use the item again behind the popup
        return nil
    end
    if menu:IsShown() then
        if bindItem then return BindTo(button) end
        return MENU[button]
    end
    SyncPanel()
    if PanelOpen() and button == "PADLTRIGGER" then return function() SetNative(true) end end
    if PanelOpen() and button == "PADRTRIGGER" then
        return function() SetNative(false); Focus(FirstItem(Targets())) end
    end
    if native then return nil end
    if Visible(BANK_WIN) and (button == "PADLTRIGGER" or button == "PADRTRIGGER") then
        return function()
            side = button == "PADLTRIGGER" and BANK_WIN or BAGS
            nextPoll = 0
            Focus(FirstItem(Targets()))
        end
    end
    if button == "PAD1" then return Press end
    if button == "PAD2" then
        if CursorHasItem() then return ClearCursor end
        -- B at a panel is the game's: our CloseBags would close the panel from addon code (same block).
        if PanelOpen() then return nil end
    end
    if button == "PAD3" then
        local info = FocusedItem()
        if not info or CursorHasItem() then return NOOP end
        local _, fn = ItemAction(info)
        return fn
    end
    return PAD[button]
end

local pad -- gamepad-enabled frame shown with the bags

-- Combat: propagation, attributes and bindings are all locked, so the pad can't
-- follow the focus. The whole fight belongs to the game instead: the pad frame
-- lets every button through and X has no binding (no stale /use ever fires).
local function PadEnable(on)
    pad:EnableGamePadButton(on)
    pad:SetPropagateKeyboardInput(true)
    ArmX(on)
end

local function OnShow()
    if InCombatLockdown() then return end -- bags opened mid-fight: pad joins after combat
    PadEnable(true)
    C_Timer.After(0.1, function()
        if InCombatLockdown() or not EUI_Bags:IsVisible() then return end
        wasPanel = PanelOpen() or false
        if wasPanel then return SetNative(true) end -- the panel first, like the game's own UI
        Focus(cur and cur:IsVisible() and cur or FirstItem(Targets())) -- also re-arms X for that slot
    end)
end

-- The game never learns that the pad is in the bags, so its own window keeps the focus
-- glow, the cursor, the button legend and the LB / RB marks. While the bags have the pad
-- these are made transparent (widget state only, none of the window's code runs) and the
-- bags get the same glow.
local glow
local dimmed = {} -- frame -> the alpha it had
local GLOW_COLOR = { [1] = { 1, 0.9, 0.4 }, [2] = { 0, 0, 0 }, [3] = { 0.3, 0.5, 1 } } -- as in FocusEffects.lua

local function Dim(f)
    if not f then return end
    dimmed[f] = dimmed[f] or f:GetAlpha()
    f:SetAlpha(0)
end

-- Legends hang on the window or on its pages (inbox, send mail), hence two levels.
local function DimLegends(f, depth)
    Dim(f.TabIndicators)
    for _, c in ipairs({ f:GetChildren() }) do
        if not c:IsForbidden() then
            if c.promptContainerFrame then Dim(c) elseif depth > 1 then DimLegends(c, depth - 1) end
        end
    end
end

local function ShowFocus(bags)
    glow:SetShown(bags)
    if not bags then
        for f, alpha in pairs(dimmed) do f:SetAlpha(alpha); dimmed[f] = nil end
        return
    end
    -- On the window the D-pad is in. Measured on a Deck screenshot: the glow line touches
    -- the bag window's flat border.
    local win = _G[Visible(side) and side or BAGS]
    glow:ClearAllPoints()
    glow:SetPoint("TOPLEFT", win, -14, 11)
    glow:SetPoint("BOTTOMRIGHT", win, 13, -11)
    glow.texture:SetVertexColor(unpack(GLOW_COLOR[tonumber(C_CVar.GetCVar("GamepadFocusStateColor"))] or GLOW_COLOR[1]))
    glow:SetAlpha(tonumber(C_CVar.GetCVar("GamepadFocusStateOpacity")) or 1)
    Dim(SmartNavigation and SmartNavigation.Pointer)
    local focused = GamepadMode and GamepadMode.FrameControlsManager and GamepadMode.FrameControlsManager.focusedFrame
    if focused then
        Dim(focused.FrameGlow)
        DimLegends(focused, 2)
    end
end

local function CreateGlow()
    glow = CreateFrame("Frame", nil, pad)
    glow.texture = glow:CreateTexture(nil, "BACKGROUND")
    glow.texture:SetScale(0.5)
    glow.texture:SetAllPoints()
    glow.texture:SetAtlas("gamepad-uiframemetal-focus")
    glow:Hide()
end

local function OnHide()
    ShowFocus(false)
    menu:Hide()
    Focus(nil)
    if not InCombatLockdown() then PadEnable(false) end -- in combat it already is
end

local function CreateBar(point, relPoint, y)
    local bar = CreateFrame("Frame", nil, pad, "BackdropTemplate")
    bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    bar:SetBackdropColor(0.05, 0.05, 0.05, 0.9)
    bar:SetPoint(point, pad, relPoint, 0, y)
    bar:SetClampedToScreen(true)
    bar:Hide()
    local text = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("CENTER")
    return function(str)
        if str then
            text:SetText(str)
            bar:SetSize(text:GetStringWidth() + 20, 28)
        end
        bar:SetShown(str ~= nil)
    end
end

-- The game's own icon for the connected controller (letters, shapes). GetBindingText
-- knows only numbered buttons here, so it is the fallback for a controller without icons.
local function Icon(key)
    local ok, atlas = pcall(function() return InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture(key) end)
    return ok and atlas and CreateAtlasMarkup(atlas, 24, 24) or GetBindingText(key)
end

-- "[A] Select  [X] Sell  ..." for the focused button, with the game's own labels.
local function ActionText()
    local out = {}
    local function Add(key, label) if label then out[#out + 1] = Icon(key) .. " " .. label end end
    local info, held = FocusedItem(), CursorHasItem()
    if cur and cur:IsVisible() and (info or held or not IsItem(cur)) then Add("PAD1", ACTION_LABEL_SELECT) end
    if info and not held then
        Add("PAD3", (ItemAction(info)))
        Add("PAD4", L.MORE)
    end
    Add("PAD2", held and FRAME_ACTION_BACK or FRAME_ACTION_CLOSE)
    return table.concat(out, "   ")
end

-- Above the bags, while a panel is open: "[R2] Bags" / "[L2] Back to the window".
-- Below them: what the face buttons do now.
local function CreateHints()
    local setSwitch = CreateBar("BOTTOMRIGHT", "TOPRIGHT", 4)
    local setActions = CreateBar("TOPRIGHT", "BOTTOMRIGHT", -4)
    -- ponytail: polled 5x a second while the bags are open; panels load on demand and
    -- hooking each one is more code than this.
    pad:SetScript("OnUpdate", function(_, elapsed)
        nextPoll = nextPoll - elapsed
        if nextPoll > 0 then return end
        nextPoll = 0.2
        local fight = InCombatLockdown()
        if not fight then SyncPanel() end
        local panel = PanelOpen()
        local inPanel = native and panel
        local hint
        if panel then
            hint = inPanel and Icon("PADRTRIGGER") .. " " .. L.HINT_BAGS or Icon("PADLTRIGGER") .. " " .. L.HINT_WINDOW
        elseif Visible(BANK_WIN) then
            hint = side == BANK_WIN and Icon("PADRTRIGGER") .. " " .. L.HINT_BAGS or Icon("PADLTRIGGER") .. " " .. BANK
        end
        setSwitch(not fight and hint or nil)
        local popup = StaticPopup_IsAnyDialogShown()
        if not fight then ArmX(not (native or popup)) end
        ShowFocus(not (fight or inPanel or popup))
        -- A popup (equip and bind?) has its own A / B labels: ours would name the wrong action.
        setActions(not (fight or inPanel or popup or menu:IsShown()) and ActionText() or nil)
    end)
end

local function HookPadFrame()
    pad = CreateFrame("Frame", nil, EUI_Bags)
    pad:SetFrameStrata("FULLSCREEN_DIALOG")
    pad:SetAllPoints(EUI_Bags)
    pad:SetScript("OnGamePadButtonDown", function(self, button)
        if InCombatLockdown() then return end
        local h = Handler(button)
        self:SetPropagateKeyboardInput(not h)
        if h then h() end
    end)
    CreateGlow()
    CreateHints()
    -- /reload in combat logs in under lockdown: PLAYER_REGEN_ENABLED takes the pad later.
    if not InCombatLockdown() then PadEnable(EUI_Bags:IsVisible()) end
end

owner:RegisterEvent("PLAYER_LOGIN")
owner:RegisterEvent("PLAYER_REGEN_DISABLED")
owner:RegisterEvent("PLAYER_REGEN_ENABLED")
owner:RegisterEvent("BAG_UPDATE_DELAYED")
owner:SetScript("OnEvent", function(_, event)
    if not EUI_Bags then return end
    if event == "PLAYER_LOGIN" then
        EUI_Bags:HookScript("OnShow", OnShow)
        EUI_Bags:HookScript("OnHide", OnHide)
        HookPadFrame()
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- Fires just before lockdown: the last moment protected changes are allowed.
        -- The pad cannot close the bags in combat, so they close now. Not with a panel
        -- open: closing them from addon code there can close the panel too (taint).
        if EUI_Bags:IsVisible() and not PanelOpen() then
            if CursorHasItem() then ClearCursor() end
            CloseBags()
        end
        menu:Hide()
        hl:Hide()
        PadEnable(false)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if EUI_Bags:IsVisible() then OnShow() end
    elseif not InCombatLockdown() and cur and cur:IsVisible() then
        Focus(cur) -- slot contents changed: refresh tooltip + use macro
    end
end)

-- The Gamepad style's bag button calls OpenBackpack (not ToggleAllBags, which
-- Ellesmere takes over). Blizzard's hidden bag reads "closed", so every press
-- lands here: treat it as a toggle. OpenAllBags (merchant, mail...) also runs
-- OpenBackpack inside; Ellesmere handles those itself, so skip them.
local lastAllBags
hooksecurefunc("OpenAllBags", function() lastAllBags = GetTime() end)
hooksecurefunc("OpenBackpack", function()
    local t = GetTime()
    C_Timer.After(0, function()
        if lastAllBags == t or not EUI_Bags then return end
        ToggleAllBags()
    end)
end)

