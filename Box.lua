-- Parley: the Horde chat box. Small, it's a bar: the line buttons you chose, a place to type, and an arrow.
-- The arrow opens the whole of it: what the Horde says nearby, every button, and what they'll read.
local ADDON, ns = ...
local UI = ns.UI
local Box = {}
ns.Box = Box
local win
local MOST = 12
local SMALL = { per = 4, w = 74, h = 18, gap = 2, left = 7, base = 29 }
local BIG = { per = 4, w = 104, h = 22, gap = 3, left = 18, base = 72 }

function Box.Add(e) if win then win.log:AddMessage(e.text, e.r, e.g, e.b) end end

local function preview()
  local text = win.input:GetText() or ""
  local parts = ns.Tongue.Encode(text)
  if #parts == 0 then win.read:SetText("|cff8a8a8aWhat the Horde will read shows here as you type.|r"); return end
  local seen = {}
  for i, p in ipairs(parts) do seen[i] = p.read end
  win.read:SetText("|cffa89f88They read:|r " .. table.concat(seen, " |cffe8d27a/|r ") .. (#parts > 1 and " |cffe8d27a(" .. #parts .. " lines, one key press each)|r" or ""))
end

function Box.Waiting(item, n)
  if not win then return end
  if item then
    win.wait:SetText("|cffe8d27aWaiting" .. (n > 1 and " (" .. n .. ")" or "") .. ":|r " .. item.read)
  else
    win.wait:SetText(ns.db.big and not ns.db.triggers and "|cff8a8a8aTriggers are off.|r" or "")
  end
  win.next:SetShown(item ~= nil and ns.db.big); win.drop:SetShown(item ~= nil and ns.db.big)
end

local function send()
  local text = win.input:GetText() or ""
  if not text:find("%S") then
    -- Enter on an empty box: the next part of a long line, or back to walking
    if #ns.Speak.queue > 0 then ns.Speak.Press() else win.input:ClearFocus() end
    return
  end
  if not ns.Speak.Say(text, ns.db.yell and "YELL" or "SAY") then return end
  win.input:AddHistoryLine(text)
  win.input:SetText("")
  if #ns.Speak.queue == 0 then win.input:ClearFocus() end
end

-- Held by its bottom left corner, so opening it grows up and to the right.
local function settle()
  local l, b = win:GetLeft(), win:GetBottom()
  if not l or not b then return end
  ns.db.boxAt = { l, b }
  win:ClearAllPoints()
  win:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b)
end

local function tip(b, title, ...)
  local lines = { ... }
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(title)
    for _, l in ipairs(lines) do GameTooltip:AddLine(l, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function build()
  local f = CreateFrame("Frame", "ParleyBox", UIParent, "BackdropTemplate")
  local p = ns.db.boxAt or { 40, 260 }
  f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", p[1], p[2])
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); settle() end)

  -- only in the big box
  f.title = f:CreateFontString(nil, "OVERLAY")
  UI.Title(f.title, 17)
  f.title:SetPoint("TOPLEFT", 20, -16)
  f.title:SetText("Parley")
  f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  f.close:SetPoint("TOPRIGHT", -4, -4)
  f.close:SetScript("OnClick", function() Box.Toggle() end)
  f.lines = UI.Button(f, "Lines", 70, 20, function() ns.Editor.Toggle() end)
  f.lines:SetPoint("TOPRIGHT", -42, -14)
  f.cries = UI.Button(f, "Battle cries", 96, 20, function() ns.CriesEditor.Toggle() end)
  f.cries:SetPoint("RIGHT", f.lines, "LEFT", -4, 0)
  f.bless = UI.Button(f, "Blessings", 84, 20, function() ns.BlessingsEditor.Toggle() end)
  f.bless:SetPoint("RIGHT", f.cries, "LEFT", -4, 0)
  f.panel = CreateFrame("Frame", nil, f, "BackdropTemplate")
  UI.Backdrop(f.panel, true)
  f.panel:SetPoint("TOPLEFT", 16, -40)
  f.log = CreateFrame("ScrollingMessageFrame", nil, f.panel)
  f.log:SetPoint("TOPLEFT", 8, -8)
  f.log:SetPoint("BOTTOMRIGHT", -8, 8)
  f.log:SetFontObject("GameFontHighlight")
  f.log:SetJustifyH("LEFT")
  f.log:SetFading(false)
  f.log:SetMaxLines(200)
  f.log:EnableMouseWheel(true)
  f.log:SetScript("OnMouseWheel", function(self, d) if d > 0 then self:ScrollUp() else self:ScrollDown() end end)
  f.next = UI.Button(f, "Say it", 60, 20, function() ns.Speak.Press() end)
  f.drop = UI.Button(f, "Drop", 54, 20, function() ns.Speak.Clear() end)
  f.read = UI.Label(f, "", "GameFontHighlightSmall", 420)
  f.read:SetPoint("BOTTOMLEFT", 22, 16)
  f.read:SetHeight(24)
  f.read:SetJustifyV("TOP")

  -- in both
  f.wait = UI.Label(f, "", "GameFontHighlightSmall", 290)
  f.wait:SetWordWrap(false)
  f.buttons = {}
  f.input = CreateFrame("EditBox", "ParleyInput", f, "InputBoxTemplate")
  f.input:SetHeight(20)
  f.input:SetAutoFocus(false)
  f.input:SetMaxLetters(400)
  f.input:SetHistoryLines(20)
  f.input:SetScript("OnEnterPressed", send)
  f.input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  f.input:SetScript("OnTextChanged", preview)
  f.voice = UI.Button(f, "", 44, 20, function() ns.db.yell = not ns.db.yell; Box.Refresh() end)
  f.voice:SetNormalFontObject("GameFontNormalSmall")
  tip(f.voice, "Say or Yell", "How what you type goes out.")
  f.arrow = CreateFrame("Button", nil, f)
  f.arrow:SetSize(20, 20)
  f.arrow:SetScript("OnClick", function() settle(); ns.db.big = not ns.db.big; Box.Refresh() end)
  tip(f.arrow, "Open or fold the Horde box")
  for _, e in ipairs(ns.Speak.log) do f.log:AddMessage(e.text, e.r, e.g, e.b) end
  return f
end

local function entryButton(i)
  local b = win.buttons[i]
  if b then return b end
  b = UI.Button(win, "", 74, 18)
  win.buttons[i] = b
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", function(self, which)
    if not self.entry then return end
    if which == "RightButton" then self.entry.bar = not self.entry.bar; ns.Refresh() else ns.Triggers.SayEntry(self.entry) end
  end)
  b:SetScript("OnEnter", function(self)
    if not self.entry then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(self.entry.name or "")
    for _, l in ipairs(ns.Triggers.Lines(self.entry)) do GameTooltip:AddLine(l, 1, 1, 1, true) end
    GameTooltip:AddLine(self.entry.bar and "Right-click: take it off the small bar" or "Right-click: put it on the small bar", 0.91, 0.82, 0.48, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

function Box.Refresh()
  if not win then return end
  local big = ns.db.big
  local m = big and BIG or SMALL
  local list = {}
  for _, e in ipairs(ns.Triggers.Buttons()) do if (big or e.bar) and #list < MOST then list[#list + 1] = e end end
  local nrows = math.ceil(#list / m.per)

  for i = 1, math.max(#list, #win.buttons) do
    local e, b = list[i], entryButton(i)
    b.entry = e
    b:SetShown(e ~= nil)
    if e then
      -- in the big box, gold names are the ones on the small bar
      b:SetText(big and not e.bar and "|cffb8b8b8" .. (e.name or "") .. "|r" or e.name or "")
      b:SetNormalFontObject(big and "GameFontNormal" or "GameFontNormalSmall")
      b:SetSize(m.w, m.h)
      local r, c = math.floor((i - 1) / m.per), (i - 1) % m.per
      b:ClearAllPoints()
      b:SetPoint("BOTTOMLEFT", m.left + c * (m.w + m.gap), m.base + (nrows - 1 - r) * (m.h + 3))
    end
  end

  UI.Backdrop(win, not big)
  for _, k in ipairs({ "title", "close", "lines", "cries", "bless", "panel", "read" }) do win[k]:SetShown(big) end
  local dir = big and "Down" or "Up"
  local tex = "Interface\\Buttons\\UI-ScrollBar-Scroll" .. dir .. "Button-"
  win.arrow:SetNormalTexture(tex .. "Up")
  win.arrow:SetPushedTexture(tex .. "Down")
  win.arrow:SetHighlightTexture(tex .. "Highlight")
  win.voice:SetText(ns.db.yell and "Yell" or "Say")

  for _, k in ipairs({ "input", "voice", "arrow", "wait" }) do win[k]:ClearAllPoints() end
  local top = m.base + nrows * (m.h + 3)
  if big then
    win:SetSize(460, 340)
    win.arrow:SetPoint("BOTTOMRIGHT", -18, 42)
    win.wait:SetPoint("BOTTOMLEFT", 22, top + 7)
    win.drop:ClearAllPoints(); win.drop:SetPoint("BOTTOMRIGHT", -18, top + 3)
    win.next:ClearAllPoints(); win.next:SetPoint("RIGHT", win.drop, "LEFT", -4, 0)
    win.panel:SetPoint("BOTTOMRIGHT", -16, top + 27)
  else
    win:SetSize(m.left * 2 + m.per * (m.w + m.gap) - m.gap, top + 4)
    win.arrow:SetPoint("BOTTOMRIGHT", -6, 6)
    win.wait:SetPoint("BOTTOMLEFT", win, "TOPLEFT", 6, 3)
  end
  win.voice:SetPoint("RIGHT", win.arrow, "LEFT", -2, 0)
  win.input:SetPoint("BOTTOMLEFT", big and 26 or 14, big and 42 or 6)
  win.input:SetPoint("RIGHT", win.voice, "LEFT", -4, 0)
  Box.Waiting(ns.Speak.queue[1], #ns.Speak.queue)
  preview()
end

function Box.Toggle()
  if win and win:IsShown() then win:Hide(); ns.db.boxOpen = false; return end
  win = win or build()
  Box.win = win
  win:Show()
  ns.db.boxOpen = true
  Box.Refresh()
end

function Box.Type()
  if not (win and win:IsShown()) then Box.Toggle() end
  -- a moment later, or the key that opened it is typed into it
  C_Timer.After(0, function() win.input:SetFocus() end)
end
