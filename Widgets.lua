-- Parley: widget kit, taken from Shieldshard (GPLv3) so the two match.
local ADDON, ns = ...

local UI = {}
ns.UI = UI

UI.GOLD = { 0.91, 0.82, 0.48 }
UI.TITLE_FONT = "Fonts\\MORPHEUS.TTF"

local WINDOW_BACKDROP = {
  bgFile = "Interface\\Buttons\\WHITE8X8",
  edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
  tile = false, edgeSize = 28,
  insets = { left = 8, right = 8, top = 8, bottom = 8 },
}
local PANEL_BACKDROP = {
  bgFile = "Interface\\Buttons\\WHITE8X8",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = false, edgeSize = 12,
  insets = { left = 2, right = 2, top = 2, bottom = 2 },
}

function UI.Backdrop(f, panel)
  if not f.SetBackdrop then return end
  if panel then
    f:SetBackdrop(PANEL_BACKDROP)
    f:SetBackdropColor(0.05, 0.06, 0.09, 0.85)
    f:SetBackdropBorderColor(0.55, 0.5, 0.35, 1)
  else
    f:SetBackdrop(WINDOW_BACKDROP)
    f:SetBackdropColor(0.07, 0.08, 0.12, 0.96)
    f:SetBackdropBorderColor(1, 0.9, 0.6, 1)
  end
end

function UI.Title(fs, size)
  if not (fs.SetFont and fs:SetFont(UI.TITLE_FONT, size or 18, "")) then fs:SetFontObject("GameFontNormalLarge") end
  fs:SetTextColor(UI.GOLD[1], UI.GOLD[2], UI.GOLD[3])
end

function UI.Label(parent, text, font, width)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
  fs:SetJustifyH("LEFT")
  if width then fs:SetWidth(width); fs:SetWordWrap(true) end
  fs:SetText(text or "")
  return fs
end

function UI.Button(parent, text, w, h, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w or 110, h or 22)
  b:SetText(text)
  if onClick then b:SetScript("OnClick", onClick) end
  return b
end

function UI.Check(parent, text, get, set)
  local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  c:SetSize(24, 24)
  local l = UI.Label(c, text, "GameFontHighlight")
  l:SetPoint("LEFT", c, "RIGHT", 2, 0)
  c:SetScript("OnShow", function(self) self:SetChecked(get()) end)
  c:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
  return c
end

----------------------------------------------------------------------
-- Scrolling list. columns = { { title, width }, ... }; each row is { cells = {...}, data = any }
----------------------------------------------------------------------
function UI.List(parent, columns, onClick, rowH)
  rowH = rowH or 20
  local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  UI.Backdrop(box, true)
  local header = CreateFrame("Frame", nil, box)
  header:SetPoint("TOPLEFT", 6, -4)
  header:SetPoint("TOPRIGHT", -26, -4)
  header:SetHeight(18)
  local x = 0
  for _, c in ipairs(columns) do
    local fs = UI.Label(header, c[1], "GameFontNormalSmall")
    fs:SetPoint("LEFT", x, 0)
    fs:SetWidth(c[2])
    x = x + c[2]
  end
  local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 6, -24)
  scroll:SetPoint("BOTTOMRIGHT", -26, 6)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(x, 1)
  scroll:SetScrollChild(content)
  box.columns = columns
  box.rows, box.empty = {}, UI.Label(content, "", "GameFontDisable")
  box.empty:SetPoint("TOPLEFT", 4, -6)

  function box:SetRows(rows, emptyText)
    for i, r in ipairs(rows) do
      local row = self.rows[i]
      if not row then
        row = CreateFrame("Button", nil, content)
        row:SetHeight(rowH)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * rowH)
        row:SetPoint("RIGHT", content, "RIGHT")
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.9, 0.5, 0.12)
        row.cells = {}
        local cx = 0
        for ci, c in ipairs(columns) do
          local fs = UI.Label(row, "", "GameFontHighlightSmall")
          fs:SetPoint("LEFT", cx + 2, 0)
          fs:SetWidth(c[2] - 4)
          fs:SetWordWrap(false)
          row.cells[ci] = fs
          cx = cx + c[2]
        end
        row:SetScript("OnClick", function(self) if onClick and self.data ~= nil then onClick(self.data) end end)
        self.rows[i] = row
      end
      local cx = 0
      for ci = 1, #columns do
        local cell = row.cells[ci]
        cell:ClearAllPoints()
        cell:SetPoint("LEFT", cx + 2, 0)
        cell:SetWidth(columns[ci][2] - 4)
        cell:SetText(r.cells[ci] or "")
        cx = cx + columns[ci][2]
      end
      row.data = r.data
      row:Show()
    end
    for i = #rows + 1, #self.rows do self.rows[i]:Hide() end
    content:SetHeight(math.max(1, #rows * rowH))
    local total = 0
    for _, c in ipairs(columns) do total = total + c[2] end
    content:SetWidth(math.max(total, scroll:GetWidth() or 0))
    self.empty:SetText(#rows == 0 and (emptyText or "") or "")
  end
  return box
end

----------------------------------------------------------------------
-- A scrolling block of text (the Book, service records)
----------------------------------------------------------------------
function UI.TextBox(parent)
  local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  UI.Backdrop(box, true)
  local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 8, -8)
  scroll:SetPoint("BOTTOMRIGHT", -28, 8)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(400, 1)
  scroll:SetScrollChild(content)
  local fs = UI.Label(content, "", "GameFontHighlight")
  fs:SetPoint("TOPLEFT")
  fs:SetSpacing(2)
  function box:SetText(t)
    local w = (scroll:GetWidth() or 0) - 4
    if w < 100 then w = math.max(100, (box:GetWidth() or 540) - 40) end
    content:SetWidth(w)
    fs:SetWidth(w)
    fs:SetWordWrap(true)
    fs:SetText(t or "")
    content:SetHeight(math.max(1, (fs:GetStringHeight() or 0) + 8))
  end
  return box
end

