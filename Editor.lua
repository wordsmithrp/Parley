-- Parley: your lines and what sets them off. Everything is kept as you type it.
local ADDON, ns = ...
local UI = ns.UI
local Editor = {}
ns.Editor = Editor
local win, cur
local filling = false

local function describe()
  local lines = ns.Triggers.Lines(cur)
  if #lines == 0 then return "|cffffb38aNo lines yet. Write one above; put each on its own row and one is picked at random.|r" end
  local out = {}
  for i = 1, math.min(#lines, 4) do
    local parts, seen = ns.Tongue.Encode(ns.Triggers.Fill(lines[i], { name = "Grok", race = "Orc", class = "Warrior" })), {}
    for j, p in ipairs(parts) do seen[j] = p.read end
    out[#out + 1] = "|cffa89f88They read:|r " .. table.concat(seen, " |cffe8d27a/|r ") .. (#parts > 1 and " |cffffb38a(takes " .. #parts .. " key presses)|r" or "")
  end
  if #lines > 4 then out[#out + 1] = "|cff8a8a8aand " .. #lines - 4 .. " more|r" end
  return table.concat(out, "\n")
end

local function rows()
  local r = {}
  for _, e in ipairs(ns.db.entries) do
    local k = ns.Triggers.KIND[e.trigger] or ns.Triggers.KINDS[1]
    local on = e.trigger == "button" or e.on
    local c = e == cur and "|cffffe08a" or on and "|cffffffff" or "|cff7a7a7a"
    r[#r + 1] = { cells = { c .. (e.name or "") .. "|r", c .. (e.trigger == "button" and "button" or on and "on" or "off") .. "|r" }, data = e }
    r[#r].kind = k
  end
  win.list:SetRows(r, "No lines. Press New.")
end

function Editor.Select(e)
  cur = e
  win.kinds:Hide()
  Editor.Refresh()
end

local function labeled(parent, text, x, y)
  local l = UI.Label(parent, text, "GameFontNormalSmall")
  l:SetPoint("TOPLEFT", x, y)
  return l
end

local function edit(parent, w, x, y, set)
  local b = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  b:SetSize(w, 22)
  b:SetPoint("TOPLEFT", x + 6, y)
  b:SetAutoFocus(false)
  b:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  b:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  b:SetScript("OnTextChanged", function(self) if cur and not filling then set(self:GetText() or "") end end)
  return b
end

local function build()
  local f = CreateFrame("Frame", "ParleyEditor", UIParent, "BackdropTemplate")
  UI.Backdrop(f)
  f:SetSize(700, 470)
  f:SetPoint("CENTER", 0, 40)
  f:SetFrameStrata("HIGH")
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f.title = f:CreateFontString(nil, "OVERLAY")
  UI.Title(f.title, 19)
  f.title:SetPoint("TOP", 0, -16)
  f.title:SetText("Lines and Triggers")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -4, -4)
  tinsert(UISpecialFrames, "ParleyEditor")

  f.list = UI.List(f, { { "Name", 145 }, { "", 45 } }, Editor.Select)
  f.list:SetPoint("TOPLEFT", 18, -46)
  f.list:SetSize(232, 338)
  f.new = UI.Button(f, "New", 74, 22, function()
    cur = { name = "New line", trigger = "button", lines = "", cooldown = 30, on = true }
    table.insert(ns.db.entries, cur)
    ns.Refresh()
    f.name:SetFocus(); f.name:HighlightText()
  end)
  f.new:SetPoint("TOPLEFT", 18, -390)
  f.up = UI.Button(f, "Up", 54, 22, function()
    for i, e in ipairs(ns.db.entries) do
      if e == cur and i > 1 then ns.db.entries[i], ns.db.entries[i - 1] = ns.db.entries[i - 1], e; break end
    end
    ns.Refresh()
  end)
  f.up:SetPoint("LEFT", f.new, "RIGHT", 4, 0)
  f.del = UI.Button(f, "Delete", 96, 22, function(self)
    if not cur then return end
    if not self.sure then self.sure = true; self:SetText("Sure?"); return end
    for i, e in ipairs(ns.db.entries) do if e == cur then table.remove(ns.db.entries, i); cur = ns.db.entries[math.min(i, #ns.db.entries)]; break end end
    ns.Refresh()
  end)
  f.del:SetPoint("LEFT", f.up, "RIGHT", 4, 0)

  local r = CreateFrame("Frame", nil, f)
  f.form = r
  r:SetPoint("TOPLEFT", 264, -46)
  r:SetPoint("BOTTOMRIGHT", -20, 50)
  labeled(r, "Name", 0, -2)
  f.name = edit(r, 180, 0, -16, function(t) cur.name = t; rows(); ns.Box.Refresh() end)
  f.name:SetMaxLetters(24)
  f.on = UI.Check(r, "On", function() return cur and cur.on end, function(v) if cur then cur.on = v; Editor.Refresh() end end)
  f.on:SetPoint("TOPLEFT", 210, -15)
  f.bar = UI.Check(r, "On the bar", function() return cur and cur.bar end, function(v) if cur then cur.bar = v; ns.Refresh() end end)
  f.bar:SetPoint("TOPLEFT", 296, -57)
  f.yell = UI.Check(r, "Yell it", function() return cur and cur.yell end, function(v) if cur then cur.yell = v end end)
  f.yell:SetPoint("TOPLEFT", 280, -15)

  labeled(r, "Said when", 0, -46)
  f.kind = UI.Button(r, "", 270, 22, function() f.kinds:SetShown(not f.kinds:IsShown()) end)
  f.kind:SetPoint("TOPLEFT", 0, -60)
  f.coolLabel = labeled(r, "Wait between (sec)", 290, -46)
  f.cool = edit(r, 60, 290, -60, function(t) cur.cooldown = tonumber(t) or 0 end)
  f.cool:SetNumeric(true)
  f.cool:SetMaxLetters(4)
  f.paramLabel = labeled(r, "", 0, -90)
  f.param = edit(r, 380, 0, -104, function(t) cur.param = t end)
  f.param:SetMaxLetters(120)

  labeled(r, "Lines, one per row", 0, -134)
  local box = CreateFrame("Frame", nil, r, "BackdropTemplate")
  UI.Backdrop(box, true)
  box:SetPoint("TOPLEFT", 0, -148)
  box:SetSize(410, 118)
  local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 8, -8)
  scroll:SetPoint("BOTTOMRIGHT", -28, 8)
  f.text = CreateFrame("EditBox", nil, scroll)
  f.text:SetMultiLine(true)
  f.text:SetAutoFocus(false)
  f.text:SetFontObject("ChatFontNormal")
  f.text:SetWidth(370)
  f.text:SetMaxLetters(3000)
  scroll:SetScrollChild(f.text)
  f.text:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  f.text:SetScript("OnTextChanged", function(self)
    if not cur or filling then return end
    cur.lines = self:GetText() or ""
    f.read:SetText(describe())
  end)
  f.text:SetScript("OnCursorChanged", function(_, _, y, _, h)
    local top, view = scroll:GetVerticalScroll(), scroll:GetHeight()
    if -y < top then scroll:SetVerticalScroll(math.max(0, -y)) elseif -y + h > top + view then scroll:SetVerticalScroll(-y + h - view) end
  end)
  box:EnableMouse(true)
  box:SetScript("OnMouseDown", function() f.text:SetFocus() end)
  f.hint = UI.Label(r, "Fills itself in: {name} {fullname} {race} {class} {zone} {me}", "GameFontDisableSmall", 410)
  f.hint:SetPoint("TOPLEFT", 0, -270)
  f.read = UI.Label(r, "", "GameFontHighlightSmall", 410)
  f.read:SetPoint("TOPLEFT", 0, -288)
  f.read:SetHeight(82)
  f.read:SetJustifyV("TOP")

  f.master = UI.Check(f, "All triggers", function() return ns.db.triggers end, function(v) ns.db.triggers = v; ns.Refresh() end)
  f.master:SetPoint("BOTTOMLEFT", 18, 16)
  f.table = UI.Button(f, "", 180, 22, function()
    ns.db.table = ns.db.table % #ns.Tongue.TABLES + 1
    ns.Refresh()
  end)
  f.table:SetPoint("BOTTOMLEFT", 264, 18)
  f.cries = UI.Button(f, "Battle cries", 100, 22, function() ns.CriesEditor.Toggle() end)
  f.cries:SetPoint("BOTTOMRIGHT", -136, 18)
  f.say = UI.Button(f, "Say it now", 110, 22, function() if cur then ns.Triggers.SayEntry(cur) end end)
  f.say:SetPoint("BOTTOMRIGHT", -20, 18)

  -- the list of triggers, over the form
  f.kinds = CreateFrame("Frame", nil, r, "BackdropTemplate")
  UI.Backdrop(f.kinds, true)
  f.kinds:SetBackdropColor(0.05, 0.06, 0.09, 1)
  f.kinds:SetPoint("TOPLEFT", f.kind, "BOTTOMLEFT", 0, -2)
  f.kinds:SetSize(270, #ns.Triggers.KINDS * 20 + 12)
  f.kinds:SetFrameLevel(r:GetFrameLevel() + 30)
  f.kinds:EnableMouse(true)
  for i, k in ipairs(ns.Triggers.KINDS) do
    local b = CreateFrame("Button", nil, f.kinds)
    b:SetSize(256, 20)
    b:SetPoint("TOPLEFT", 7, -6 - (i - 1) * 20)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.9, 0.5, 0.15)
    UI.Label(b, k.text, "GameFontHighlight"):SetPoint("LEFT", 4, 0)
    b:SetScript("OnClick", function() cur.trigger = k.key; f.kinds:Hide(); ns.Refresh() end)
  end
  f.kinds:Hide()
  return f
end

function Editor.Refresh()
  if not win then return end
  local found
  for _, e in ipairs(ns.db.entries) do if e == cur then found = true end end
  if not found then cur = ns.db.entries[1] end
  rows()
  win.del.sure = nil
  win.del:SetText("Delete")
  win.table:SetText("Letters: " .. ns.Tongue.Table().name)
  win.master:SetChecked(ns.db.triggers)
  win.form:SetShown(cur ~= nil)
  if not cur then return end
  local k = ns.Triggers.KIND[cur.trigger] or ns.Triggers.KINDS[1]
  filling = true
  local function put(b, t) if b:GetText() ~= t then b:SetText(t) end end
  put(win.name, cur.name or "")
  put(win.cool, tostring(cur.cooldown or 30))
  put(win.param, cur.param or "")
  put(win.text, cur.lines or "")
  filling = false
  win.kind:SetText(k.text)
  win.on:SetChecked(cur.on and true or false)
  win.yell:SetChecked(cur.yell and true or false)
  local auto = k.key ~= "button"
  win.bar:SetShown(not auto); win.bar:SetChecked(cur.bar and true or false)
  win.on:SetShown(auto); win.cool:SetShown(auto); win.coolLabel:SetShown(auto)
  win.param:SetShown(k.param ~= nil); win.paramLabel:SetShown(k.param ~= nil)
  win.paramLabel:SetText(k.param and k.param .. ", commas between" .. (k.key == "cast" and "" or "; empty means any") or "")
  win.read:SetText(describe())
end

function Editor.Toggle()
  if win and win:IsShown() then return win:Hide() end
  win = win or build()
  Editor.win = win
  win:Show()
  Editor.Refresh()
end
