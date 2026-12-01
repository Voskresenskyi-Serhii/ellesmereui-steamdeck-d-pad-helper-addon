-- EllesmereUI Bags Pad
-- 1) Under WoW Forever's Gamepad interface style EllesmereUIBags stands down and
--    leaves Blizzard's bags. We answer "not Gamepad style" to the bags module only.
-- 2) While Ellesmere's bag window is open the pad drives it:
--    D-pad = move over item slots, sidebar and header buttons (and the merchant window)
--    L2/R2 at a merchant = jump to its goods / to the bags
--    L2/R2 at a mailbox = hand the pad to the game's mail navigation / back to the bags
--    A = use/equip/sell item, or press the focused button
--    X = pick up / put down item     Y = item menu     B = close menu / bags
local EUI = EllesmereUI
if not (EUI and EUI.PadGamepadUI) then return end
if EUI_Bags then print("|cffff5555BagsPad:|r loaded after EllesmereUIBags, takeover may not apply") end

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

local function IsItem(b) return b.GetBagID and b:GetBagID() ~= nil end
local function IsMerchantItem(b) return (b:GetName() or ""):find("^MerchantItem%d+ItemButton$") ~= nil end
-- Gamepad style hides the merchant's page buttons and shows these arrows instead;
-- A on an arrow clicks the hidden button (a disabled one ignores Click). Paging only
-- redraws goods (no panel show/hide), so it does not trip the gamepad block.
local MERCHANT_PAGE = { MerchantPageTurnIndicatorLeft = "MerchantPrevPageButton",
                        MerchantPageTurnIndicatorRight = "MerchantNextPageButton" }
local function PageButton(b) return _G[MERCHANT_PAGE[b:GetName() or ""] or ""] end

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

local function Targets()
    local out = {}
    if EUI_Bags and EUI_Bags:IsVisible() then Collect(EUI_Bags, out) end
    if EUI_BagsWindow and EUI_BagsWindow:IsVisible() then Collect(EUI_BagsWindow, out) end
    -- Merchant goods and page arrows only, never its tabs/close: running Blizzard panel code from
    -- here taints the gamepad frame manager and the client then blocks
    -- SetPreferredGamepadInteractTarget() when the merchant closes. LB/RB tabs stay native.
    if MerchantFrame and MerchantFrame:IsVisible() then
        for _, b in ipairs(Collect(MerchantFrame, {})) do
            if IsMerchantItem(b) then out[#out + 1] = b end
        end
        for arrow in pairs(MERCHANT_PAGE) do
            if _G[arrow] and _G[arrow]:IsVisible() then out[#out + 1] = _G[arrow] end
        end
    end
    return out
end

-- Merchant open: start on its goods, where the game's own pad focus already sits.
local function FirstItem(list)
    for _, b in ipairs(list) do if IsMerchantItem(b) then return b end end
    for _, b in ipairs(list) do if IsItem(b) then return b end end
    return list[1]
end

local useBtn = CreateFrame("Button", "EUIBagsPadUse", UIParent, "SecureActionButtonTemplate")
useBtn:SetAttribute("type", "macro")
useBtn:RegisterForClicks("AnyDown") -- binding clicks fire on down and up; once is enough

local function Focus(btn)
    if cur and cur ~= btn then
        if IsMerchantItem(cur) then GameTooltip:Hide()
        elseif cur:GetScript("OnLeave") then pcall(cur:GetScript("OnLeave"), cur) end
    end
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
    if IsMerchantItem(btn) then
        -- own tooltip, not the button's OnEnter (same taint as above); button ID = merchant index
        GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
        if MerchantFrame.selectedTab == 2 then GameTooltip:SetBuybackItem(btn:GetID())
        else GameTooltip:SetMerchantItem(btn:GetID()) end
        GameTooltip:Show()
    elseif not PageButton(btn) and btn:GetScript("OnEnter") then pcall(btn:GetScript("OnEnter"), btn) end
    if IsItem(btn) and not InCombatLockdown() then
        useBtn:SetAttribute("macrotext", ("/use %d %d"):format(btn:GetBagID(), btn:GetID()))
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

local function Pick()
    if cur and cur:IsVisible() and IsItem(cur) then C_Container.PickupContainerItem(cur:GetBagID(), cur:GetID()) end
end

local function CloseBags()
    ClearCursor()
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

local function MenuPaint()
    for i, fs in ipairs(menu.rows) do
        if i == menuSel then fs:SetTextColor(1, 0.82, 0) else fs:SetTextColor(1, 1, 1) end
    end
end

local function MenuOpen(items)
    menuItems, menuSel = items, 1
    for i, it in ipairs(items) do
        local fs = menu.rows[i] or menu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        menu.rows[i] = fs
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", 10, -8 - (i - 1) * 20)
        fs:SetText(it.text)
        fs:Show()
    end
    for i = #items + 1, #menu.rows do menu.rows[i]:Hide() end
    menu:SetSize(240, 16 + #items * 20)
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
        print("|cffff5555BagsPad:|r the item in that slot changed, nothing deleted")
        return
    end
    ClearCursor()
    C_Container.PickupContainerItem(bag, slot)
    if GUIDAt(C_Cursor.GetCursorItem()) ~= guid then ClearCursor(); return end
    DeleteCursorItem()
end

-- Blizzard asks to type DELETE for Rare and better; that stays Blizzard's job.
local DELETE_MAX_QUALITY = Enum.ItemQuality.Uncommon

local function ItemMenu()
    if not (cur and IsItem(cur)) then return end
    menuBtn = cur
    local bag, slot = cur:GetBagID(), cur:GetID()
    local info = C_Container.GetContainerItemInfo(bag, slot)
    local guid = SlotGUID(bag, slot)
    if not (info and guid) then return end
    local name = C_Item.GetItemNameByID(info.itemID) or "?"
    local delete = { text = "|cff808080Видалити (лише через меню Blizzard)|r" }
    if (info.quality or 0) <= DELETE_MAX_QUALITY then
        delete = { text = "|cffff5555Видалити|r", fn = function()
            MenuOpen({
                { text = "Ні" },
                { text = "|cffff5555Так, видалити " .. name .. "|r", fn = function() SafeDelete(bag, slot, guid) end },
            })
            return true -- keep the menu open on the confirm rows
        end }
    end
    MenuOpen({
        { text = "Закріпити / відкріпити", fn = function() menuBtn:Click("MiddleButton") end },
        delete,
        { text = "Скасувати" },
    })
end

local function MenuAccept()
    local it = menuItems[menuSel]
    local keep = it and it.fn and it.fn()
    if not keep then menu:Hide() end
end

---------------------------------------------------------------------------
-- Pad input. Gamepad style: WorldFrame takes pad buttons before key bindings
-- run, so a gamepad-enabled frame shown with the bags grabs them first.
-- Unhandled buttons propagate on; A on an item propagates to the override
-- binding below (secure item use).
---------------------------------------------------------------------------
local NOOP = function() end
local PAD = {
    PADDUP = function() Move(0, 1) end, PADDDOWN = function() Move(0, -1) end,
    PADDLEFT = function() Move(-1, 0) end, PADDRIGHT = function() Move(1, 0) end,
    PAD3 = Pick, PAD4 = ItemMenu, PAD2 = CloseBags,
}
local MENU = {
    PADDUP = function() menuSel = math.max(1, menuSel - 1); MenuPaint() end,
    PADDDOWN = function() menuSel = math.min(#menuItems, menuSel + 1); MenuPaint() end,
    PAD1 = MenuAccept, PAD2 = function() menu:Hide() end,
    PADDLEFT = NOOP, PADDRIGHT = NOOP, PAD3 = NOOP, PAD4 = NOOP,
}

-- L2/R2 at a merchant: jump between its goods and the bags, as the game's own UI did.
local function JumpTo(pred)
    return function() for _, b in ipairs(Targets()) do if pred(b) then return Focus(b) end end end
end
local TRIGGER = { PADLTRIGGER = JumpTo(IsMerchantItem), PADRTRIGGER = JumpTo(IsItem) }

-- Mail: the game's own pad nav drives the mailbox (opening a letter shows a panel,
-- which from addon code trips the gamepad block). The pad only lends it the
-- buttons: L2 = mailbox (game), R2 = our bags.
local function MailOpen() return MailFrame and MailFrame:IsVisible() end
local owner = CreateFrame("Frame")
local mailNative = false
-- The mail nav takes A through a binding, which our A override would shadow.
local function SetMailNative(on)
    mailNative = on
    if on then
        Focus(nil)
        ClearOverrideBindings(owner)
    else
        SetOverrideBindingClick(owner, true, "PAD1", "EUIBagsPadUse")
    end
end

local function Handler(button)
    if StaticPopup1 and StaticPopup1:IsShown() then return nil end -- popups: Blizzard's pad nav
    if menu:IsShown() then return MENU[button] end
    if mailNative and not MailOpen() then SetMailNative(false) end
    if MailOpen() and button == "PADLTRIGGER" then return function() SetMailNative(true) end end
    if MailOpen() and button == "PADRTRIGGER" then
        return function() SetMailNative(false); Focus(FirstItem(Targets())) end
    end
    if mailNative then return nil end
    -- Merchant/mail open: its own pad nav eats a propagated A (buys its selection),
    -- so act here. UseContainerItem = sell at a merchant, attach on the Send Mail tab.
    if button == "PAD1" and cur and cur:IsVisible() and IsItem(cur) and (MailOpen() or MerchantFrame and MerchantFrame:IsVisible()) then
        return function() C_Container.UseContainerItem(cur:GetBagID(), cur:GetID()) end
    end
    if TRIGGER[button] and MerchantFrame and MerchantFrame:IsVisible() then return TRIGGER[button] end
    if button == "PAD1" and cur and cur:IsVisible() and PageButton(cur) then
        return function() PageButton(cur):Click() end
    end
    if button == "PAD1" and cur and cur:IsVisible() and IsMerchantItem(cur) then
        return function()
            if MerchantFrame.selectedTab == 2 then BuybackItem(cur:GetID()) else BuyMerchantItem(cur:GetID()) end
        end
    end
    if button == "PAD1" and cur and cur:IsVisible() and not IsItem(cur) then
        return function() cur:Click("LeftButton") end
    end
    return PAD[button]
end

local pad -- gamepad-enabled frame shown with the bags

-- Combat: propagation, attributes and bindings are all locked, so the pad can't
-- follow the focus. The whole fight belongs to the game instead: the pad frame
-- lets every button through and A has no binding (no stale /use ever fires).
local function PadEnable(on)
    pad:EnableGamePadButton(on)
    pad:SetPropagateKeyboardInput(true)
    if on then
        SetOverrideBindingClick(owner, true, "PAD1", "EUIBagsPadUse")
    else
        ClearOverrideBindings(owner)
    end
end

local function OnShow()
    if InCombatLockdown() then return end -- bags opened mid-fight: pad joins after combat
    PadEnable(true)
    C_Timer.After(0.1, function()
        if InCombatLockdown() or not EUI_Bags:IsVisible() then return end
        if MailOpen() then return SetMailNative(true) end -- mailbox first, like the game's own UI
        Focus(cur and cur:IsVisible() and cur or FirstItem(Targets())) -- also re-arms A for that slot
    end)
end

local function OnHide()
    menu:Hide()
    Focus(nil)
    if not InCombatLockdown() then PadEnable(false) end -- in combat it already is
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
    PadEnable(EUI_Bags:IsVisible())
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

