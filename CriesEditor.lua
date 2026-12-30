-- Parley: every battle cry, to change as you like. Kept as you type.
local ADDON, ns = ...
local UI = ns.UI
local E = {}
ns.CriesEditor = E
local win
local cur = "any"
local shown -- the group whose text is in the box

local function rows()
  local r = {}
  for _, g in ipairs(ns.BARKS) do
    local c = g.key == cur and "|cffffe08a" or "|cffffffff"
    r[#r + 1] = { cells = { c .. g.name .. (ns.db.cries[g.key] and " *" or "") .. "|r", c .. #ns.Cries.Lines(g.key) .. "|r" }, data = g.key }
  end
  win.list:SetRows(r)
  win.count:SetText(ns.Cries.Count() .. " battle cries. * marks a group you've changed.")
  win.restore:SetEnabled(ns.db.cries[cur] ~= nil)
end

local function build()
  local f = CreateFrame("Frame", "ParleyCries", UIParent, "BackdropTemplate")
  UI.Backdrop(f)
  f:SetSize(680, 460)
  f:SetPoint("CENTER", 20, 20)
  f:SetFrameStrata("HIGH")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f.title = f:CreateFontString(nil, "OVERLAY")
  UI.Title(f.title, 19)
  f.title:SetPoint("TOP", 0, -16)
  f.title:SetText("Battle Cries")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -4, -4)
  tinsert(UISpecialFrames, "ParleyCries")

  f.on = UI.Check(f, "Give cries in a fight", function() return ns.db.cry.on end, function(v) ns.db.cry.on = v; ns.Refresh() end)
  f.on:SetPoint("TOPLEFT", 18, -40)
  f.yell = UI.Check(f, "Yell them", function() return ns.db.cry.yell end, function(v) ns.db.cry.yell = v end)
  f.yell:SetPoint("TOPLEFT", 200, -40)
  local l = UI.Label(f, "About how many seconds apart", "GameFontHighlight")
  l:SetPoint("TOPLEFT", 330, -46)
  f.wait = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  f.wait:SetSize(50, 22)
  f.wait:SetPoint("TOPLEFT", 540, -41)
  f.wait:SetAutoFocus(false)
  f.wait:SetNumeric(true)
  f.wait:SetMaxLetters(4)
  f.wait:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  f.wait:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  f.wait:SetScript("OnTextChanged", function(self) local n = tonumber(self:GetText()); if n then ns.db.cry.wait = n end end)

  f.list = UI.List(f, { { "Said against", 160 }, { "Cries", 40 } }, function(k) cur = k; E.Refresh() end)
  f.list:SetPoint("TOPLEFT", 18, -72)
  f.list:SetSize(240, 262)

  local box = CreateFrame("Frame", nil, f, "BackdropTemplate")
  UI.Backdrop(box, true)
  box:SetPoint("TOPLEFT", 268, -72)
  box:SetPoint("BOTTOMRIGHT", -18, 50)
  local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 8, -8)
  scroll:SetPoint("BOTTOMRIGHT", -28, 8)
  f.scroll = scroll
  f.text = CreateFrame("EditBox", nil, scroll)
  f.text:SetMultiLine(true)
  f.text:SetAutoFocus(false)
  f.text:SetFontObject("ChatFontNormal")
  f.text:SetWidth(355)
  f.text:SetMaxLetters(0)
  scroll:SetScrollChild(f.text)
  f.text:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  f.text:SetScript("OnTextChanged", function(self)
    if not shown then return end
    local t = self:GetText() or ""
    if t == ns.Cries.Text(shown) then return end
    ns.Cries.SetText(shown, t)
    rows()
  end)
  f.text:SetScript("OnCursorChanged", function(_, _, y, _, h)
    if not f.text:HasFocus() then return end
    local top, view = scroll:GetVerticalScroll(), scroll:GetHeight()
    if -y < top then scroll:SetVerticalScroll(math.max(0, -y)) elseif -y + h > top + view then scroll:SetVerticalScroll(-y + h - view) end
  end)
  box:EnableMouse(true)
  box:SetScript("OnMouseDown", function() f.text:SetFocus() end)

  f.help = UI.Label(f, "One cry per row. Change, add or remove any; empty a group and it's never used. {name} becomes your target's name.", "GameFontHighlightSmall", 236)
  f.help:SetPoint("TOPLEFT", 20, -342)
  f.count = UI.Label(f, "", "GameFontDisableSmall", 236)
  f.count:SetPoint("TOPLEFT", 20, -390)
  f.restore = UI.Button(f, "Restore this group", 140, 22, function(self)
    if not self.sure then self.sure = true; self:SetText("Lose my changes?"); return end
    ns.Cries.SetText(cur, ns.Cries.GROUP[cur].text)
    shown = nil
    E.Refresh()
  end)
  f.restore:SetPoint("BOTTOMLEFT", 268, 18)
  f.try = UI.Button(f, "Say one now", 110, 22, function() ns.Cries.Now(cur) end)
  f.try:SetPoint("BOTTOMRIGHT", -18, 18)
  return f
end

function E.Refresh()
  if not win then return end
  win.on:SetChecked(ns.db.cry.on and true or false)
  win.yell:SetChecked(ns.db.cry.yell and true or false)
  if tonumber(win.wait:GetText()) ~= ns.db.cry.wait then win.wait:SetText(tostring(ns.db.cry.wait or 45)) end
  win.restore.sure = nil
  win.restore:SetText("Restore this group")
  if shown ~= cur then
    shown = cur
    win.text:SetText(ns.Cries.Text(cur))
    win.scroll:SetVerticalScroll(0)
  end
  rows()
end

function E.Toggle()
  if win and win:IsShown() then return win:Hide() end
  win = win or build()
  E.win = win
  win:Show()
  E.Refresh()
end
