-- Blessings: the window. Left, each blessing: on or off, and how often it speaks. Right, each of its lines:
-- on or off, the words, and how often that one comes up. Kept as you change it.
local ADDON, ns = ...
local UI = ns.UI
local E = {}
ns.BlessingsEditor = E
local win
local cur, top, listTop = "kings", 0, 0
local ROWS, GROUPS = 9, 11

local function cycle(v, list, back) return (v - 1 + (back and -1 or 1)) % #list + 1 end
local function tip(b, title, text)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(title)
    if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
-- Left click steps on, right click steps back.
local function stepper(parent, w, fn)
  local b = UI.Button(parent, "", w, 20, function(_, which) fn(which == "RightButton") end)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetNormalFontObject("GameFontNormalSmall")
  return b
end
local function check(parent)
  local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  c:SetSize(22, 22)
  return c
end

local function groupRow(f, i)
  local r = CreateFrame("Button", nil, f)
  r:SetSize(236, 24)
  r:SetPoint("TOPLEFT", 18, -92 - (i - 1) * 25)
  r.sel = r:CreateTexture(nil, "BACKGROUND")
  r.sel:SetAllPoints()
  r.sel:SetColorTexture(1, 0.9, 0.5, 0.15)
  r.check = check(r)
  r.check:SetPoint("LEFT", 0, 0)
  r.check:SetScript("OnClick", function(self) ns.Blessings.Get(r.key).on = self:GetChecked() and true or false; E.Refresh() end)
  r.name = UI.Label(r, "", "GameFontHighlight", 110)
  r.name:SetWordWrap(false)
  r.name:SetPoint("LEFT", 26, 0)
  r.often = stepper(r, 98, function(back)
    local g = ns.Blessings.Get(r.key)
    g.chance = cycle(g.chance, ns.Blessings.CHANCES, back)
    E.Refresh()
  end)
  r.often:SetPoint("RIGHT", 0, 0)
  tip(r.often, "How often this blessing speaks", "Click to change it.")
  r:SetScript("OnClick", function() cur, top = r.key, 0; E.Refresh() end)
  return r
end

local function lineRow(f, i)
  local r = CreateFrame("Frame", nil, f)
  r:SetSize(470, 24)
  r:SetPoint("TOPLEFT", 268, -92 - (i - 1) * 27)
  r.check = check(r)
  r.check:SetPoint("LEFT", 0, 0)
  r.check:SetScript("OnClick", function(self) if r.line then r.line.on = self:GetChecked() and true or false; E.Refresh() end end)
  r.text = CreateFrame("EditBox", nil, r, "InputBoxTemplate")
  r.text:SetSize(300, 20)
  r.text:SetPoint("LEFT", 32, 0)
  r.text:SetAutoFocus(false)
  r.text:SetMaxLetters(230)
  r.text:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  r.text:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  r.text:SetScript("OnTextChanged", function(self, typed) if typed and r.line then r.line.text = self:GetText() or "" end end)
  r.often = stepper(r, 78, function(back) if r.line then r.line.freq = cycle(r.line.freq or 2, ns.Blessings.FREQS, back); E.Refresh() end end)
  r.often:SetPoint("LEFT", 338, 0)
  tip(r.often, "How often this line comes up", "Next to the others for this blessing. Click to change it.")
  r.cut = UI.Button(r, "X", 24, 20, function()
    local t = ns.Blessings.Get(cur).lines
    r.text:ClearFocus()
    for n, l in ipairs(t) do if l == r.line then table.remove(t, n); break end end
    E.Refresh()
  end)
  r.cut:SetPoint("LEFT", 420, 0)
  tip(r.cut, "Delete this line")
  return r
end

local function scrollTo(n) top = n; E.Refresh() end

local function build()
  local f = CreateFrame("Frame", "RoadBlessings", UIParent, "BackdropTemplate")
  UI.Backdrop(f)
  f:SetSize(740, 440)
  f:SetPoint("CENTER")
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
  f.title:SetText("Blessings")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -4, -4)
  tinsert(UISpecialFrames, "RoadBlessings")

  local db = ns.Blessings.DB()
  f.on = UI.Check(f, "Speak when I cast a blessing", function() return db.on end, function(v) db.on = v; if not v then ns.Blessings.Drop() end end)
  f.on:SetPoint("TOPLEFT", 18, -40)
  f.voice = stepper(f, 70, function(back) db.voice = cycle(db.voice, ns.Blessings.VOICES, back); E.Refresh() end)
  f.voice:SetPoint("TOPLEFT", 268, -42)
  tip(f.voice, "Say, Yell or Party", "With no party, Party becomes Say.")
  local l = UI.Label(f, "Seconds between lines, at least")
  l:SetPoint("TOPLEFT", 360, -46)
  f.wait = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  f.wait:SetSize(44, 20)
  f.wait:SetPoint("TOPLEFT", 580, -42)
  f.wait:SetAutoFocus(false)
  f.wait:SetNumeric(true)
  f.wait:SetMaxLetters(4)
  f.wait:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  f.wait:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  f.wait:SetScript("OnTextChanged", function(self) local n = tonumber(self:GetText()); if n then db.wait = n end end)

  UI.Label(f, "Blessing", "GameFontNormalSmall"):SetPoint("TOPLEFT", 44, -74)
  f.head = UI.Label(f, "", "GameFontNormalSmall")
  f.head:SetPoint("TOPLEFT", 298, -74)
  f.groups, f.rows = {}, {}
  for i = 1, GROUPS do f.groups[i] = groupRow(f, i) end
  for i = 1, ROWS do f.rows[i] = lineRow(f, i) end
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(self, d)
    -- the wheel turns whichever side the mouse is over
    local x, s = GetCursorPosition(), self:GetEffectiveScale()
    if x and s and self:GetLeft() and x / s < self:GetLeft() + 260 then listTop = listTop - d else top = top - d end
    E.Refresh()
  end)

  f.add = UI.Button(f, "Add a line", 90, 22, function()
    local t = ns.Blessings.Get(cur).lines
    t[#t + 1] = { text = "", on = true, freq = 2 }
    scrollTo(#t)
    for _, r in ipairs(f.rows) do if r.line == t[#t] then r.text:SetFocus() end end
  end)
  f.add:SetPoint("TOPLEFT", 268, -340)
  f.up = UI.Button(f, "Up", 44, 22, function() scrollTo(top - ROWS) end)
  f.up:SetPoint("LEFT", f.add, "RIGHT", 6, 0)
  f.down = UI.Button(f, "Down", 54, 22, function() scrollTo(top + ROWS) end)
  f.down:SetPoint("LEFT", f.up, "RIGHT", 4, 0)
  f.try = UI.Button(f, "Say one now", 100, 22, function() ns.Blessings.Try(cur) end)
  f.try:SetPoint("TOPRIGHT", -20, -340)
  f.restore = UI.Button(f, "", 130, 22, function(self)
    if not self.sure then self.sure = true; self:SetText("Are you sure?"); return end
    if ns.Blessings.BASE[cur] then ns.Blessings.Restore(cur) else ns.Blessings.RemoveSpell(cur); cur = "kings" end
    top = 0
    E.Refresh()
  end)
  f.restore:SetPoint("RIGHT", f.try, "LEFT", -4, 0)
  f.help = UI.Label(f, "{name} is whoever you blessed. {class}, {race}, {zone} and {me} work too. A spoken line goes out on your next key press or click after the blessing lands, so take a step.", "GameFontHighlightSmall", 450)
  f.help:SetPoint("TOPLEFT", 270, -374)

  UI.Label(f, "Speak with another spell:", "GameFontHighlightSmall"):SetPoint("TOPLEFT", 22, -374)
  f.spell = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  f.spell:SetSize(160, 20)
  f.spell:SetPoint("TOPLEFT", 26, -392)
  f.spell:SetAutoFocus(false)
  f.spell:SetMaxLetters(50)
  local function add()
    local key = ns.Blessings.AddSpell(f.spell:GetText())
    if not key then return end
    f.spell:SetText(""); f.spell:ClearFocus()
    cur, top = key, 0
    for i, g in ipairs(ns.Blessings.All()) do if g.key == key then listTop = i - GROUPS end end
    E.Refresh()
  end
  f.spell:SetScript("OnEnterPressed", add)
  f.spell:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  f.addSpell = UI.Button(f, "Add", 54, 20, add)
  f.addSpell:SetPoint("LEFT", f.spell, "RIGHT", 6, 0)
  return f
end

function E.Refresh()
  if not win then return end
  local B = ns.Blessings
  local db, all = B.DB(), B.All()
  win.on:SetChecked(db.on and true or false)
  win.voice:SetText(B.VOICES[db.voice][2])
  if tonumber(win.wait:GetText()) ~= db.wait then win.wait:SetText(tostring(db.wait)) end

  listTop = math.max(0, math.min(listTop, #all - GROUPS))
  for i, r in ipairs(win.groups) do
    local g = all[i + listTop]
    r:SetShown(g ~= nil)
    if g then
      local s = B.Get(g.key)
      r.key = g.key
      r.sel:SetShown(g.key == cur)
      r.check:SetChecked(s.on and true or false)
      r.name:SetText((s.on and "|cffffffff" or "|cff8a8a8a") .. g.name .. "|r")
      r.often:SetText((B.CHANCES[s.chance] or B.CHANCES[1])[2])
    end
  end

  local t = B.Get(cur).lines
  top = math.max(0, math.min(top, #t - ROWS))
  local on = 0
  for _, l in ipairs(t) do if l.on then on = on + 1 end end
  win.head:SetText(#t == 0 and "No lines yet. Add one below." or ("Lines: " .. on .. " of " .. #t .. " on" .. (#t > ROWS and ", showing " .. top + 1 .. " to " .. math.min(#t, top + ROWS) or "")))
  for i, r in ipairs(win.rows) do
    local l = t[i + top]
    r:SetShown(l ~= nil)
    if r.line ~= l then r.text:ClearFocus() end
    r.line = l
    if l then
      r.check:SetChecked(l.on and true or false)
      if r.text:GetText() ~= l.text then r.text:SetText(l.text); r.text:SetCursorPosition(0) end
      r.often:SetText((B.FREQS[l.freq] or B.FREQS[2])[2])
    end
  end
  win.up:SetEnabled(top > 0)
  win.down:SetEnabled(top + ROWS < #t)
  win.restore.sure = nil
  win.restore:SetText(B.BASE[cur] and "Restore originals" or "Remove this spell")
end

function E.Toggle()
  if win and win:IsShown() then return win:Hide() end
  win = win or build()
  E.win = win
  win:Show()
  E.Refresh()
end
