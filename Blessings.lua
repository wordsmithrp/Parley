-- Blessings: cast a blessing as you always do, and speak a line with it.
-- The same file serves Blessings of the Road and Parley.
-- Out in the world the game lets an addon /say only on your own key press or click, and the cast is only
-- known to have landed a moment after yours. So the line waits for your next key (a step will do) or click.
-- Nothing is ever cast or pressed for you.
local ADDON, ns = ...
local B = {}
ns.Blessings = B

local PATIENCE = 12 -- seconds before a waiting line is stale
B.CHANCES = { { 100, "Every time" }, { 75, "Most times" }, { 50, "Half the time" }, { 25, "Now and then" }, { 10, "Seldom" } }
B.FREQS = { { 8, "Often" }, { 3, "Sometimes" }, { 1, "Rarely" } }
B.VOICES = { { "SAY", "Say" }, { "YELL", "Yell" }, { "PARTY", "Party" } }

-- find: any of these in the spell's name. Greater Blessings hold the same words, so they match too.
B.GROUPS = {
{ key = "kings", name = "Kings", find = "Blessing of Kings", text = [[
The strength of kings be yours, {name}.
Stand tall, {name}. Kings have stood on less.
You need no crown, {name}. Only this.
May you be worthy of it, {name}. I think you are.
By the Light, take the bearing of kings.
Every king who kept faith with his people stands behind you now.
Lift your chin, {name}. There. Now you look the part.
A king's strength, and none of his paperwork.
Kings rule from thrones. The good ones walked the road first.
Mara blessed beggars and princes alike. So do I.
Wear this lightly, {name}, and use it well.
Royal enough for you, {name}?
The Light makes no difference between a crown and a traveler's hood.
Go on, {name}. The road is yours.]] },
{ key = "might", name = "Might", find = "Blessing of Might", text = [[
Strength to your arm, {name}.
Strike true, {name}, and only where you must.
May your blade be as sure as your cause.
The Light lends you its arm. Give it back in one piece.
Hit them once for me, {name}.
Might without mercy is only noise. Remember that.
Mara's strength was never for herself. Carry it the same way.
There. Try not to break the door this time.]] },
{ key = "wisdom", name = "Wisdom", find = "Blessing of Wisdom", text = [[
A clear mind and a deep well, {name}.
May the Light answer when you call on it.
Be patient, {name}. The well refills.
Wisdom is mostly listening. The Light will do the talking.
Drink deep, {name}. There is more where that came from.
May you know what to say, and when to say nothing.
Mara prayed before she ever raised a shield. Pray well.
For the thinking you do on behalf of the rest of us.]] },
{ key = "light", name = "Light", find = "Blessing of Light", text = [[
May the Light find you quickly, {name}.
If you fall, {name}, you will not be hard to find.
The Light knows your name now. It will come when I call.
Be easy to mend, {name}. That is all I ask.
Carry a little of the dawn with you.
You are not alone on this road, {name}.]] },
{ key = "sanctuary", name = "Sanctuary", find = "Blessing of Sanctuary", text = [[
Wherever you stand, {name}, let it be sanctuary.
Let their blows find a chapel wall.
Walls travel poorly, {name}. This will have to do.
Mara's shield before you, {name}.
Hold fast. The Light holds with you.
Let whoever strikes you regret it.]] },
{ key = "salvation", name = "Salvation", find = "Salvation", text = [[
Peace on you, {name}. Let their eyes pass you by.
Softly now, {name}. Let someone else be shouted at.
May the wicked forget your face.
Grace covers a great deal, {name}. Even that.
Be overlooked, {name}. It is a gift, truly.
The Light keeps watch, so that you need not be watched.]] },
{ key = "freedom", name = "Freedom", find = "Blessing of Freedom", text = [[
Be free, {name}! Go!
No chain holds on this road!
Run, {name}! Nothing has hold of you!
Loose their hands from you, by the Light!
The road is open, {name}!]] },
{ key = "protection", name = "Protection", find = "Blessing of Protection", text = [[
Not this one! {name} is under my protection!
Behind the Light, {name}! Breathe!
You will not touch them!
Mara, shield {name}!
Steady, {name}. Nothing can reach you.]] },
{ key = "sacrifice", name = "Sacrifice", find = "Blessing of Sacrifice", text = [[
Give your pain to me, {name}!
I will carry it with you, {name}!
Your wounds are mine!
As Mara stood for strangers, I stand for you!
Share it, {name}! I can bear it!]] },
{ key = "self", name = "Any, on myself", text = [[
Light, keep me on the road.
Mara, walk with me today.
One for me, then. I'll need it.
Make me strong enough to be gentle.
Light, steady my hands.
Let me be of use to someone today.]] },
}

local db, pending, casts, last, lastAt = nil, nil, {}, {}, -1000
local keys

local function lines(text)
  local t = {}
  for l in text:gmatch("[^\r\n]+") do if l:find("%S") then t[#t + 1] = { text = l, on = true, freq = 2 } end end
  return t
end
local function fresh(g) return { on = true, chance = 1, lines = lines(g.text or "") } end

B.BASE = {}
for _, g in ipairs(B.GROUPS) do B.BASE[g.key] = g end

-- Every group, the ones I added myself last.
function B.All()
  local out = {}
  for _, g in ipairs(B.GROUPS) do out[#out + 1] = g end
  for _, g in ipairs(db.mine) do out[#out + 1] = g end
  return out
end
function B.DB() return db end
function B.Get(key) return db.groups[key] end
function B.Restore(key) if B.BASE[key] then db.groups[key] = fresh(B.BASE[key]) end end

function B.AddSpell(name)
  name = (name or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if name == "" then return nil end
  for _, g in ipairs(B.All()) do
    if g.name:lower() == name:lower() or (g.find and g.find:lower() == name:lower()) then return g.key end
  end
  local key = "my:" .. name:lower()
  db.mine[#db.mine + 1] = { key = key, name = name, find = name }
  db.groups[key] = { on = true, chance = 1, lines = {} }
  return key
end
function B.RemoveSpell(key)
  for i, g in ipairs(db.mine) do if g.key == key then table.remove(db.mine, i); db.groups[key] = nil; return true end end
end

function B.GroupFor(spell)
  if type(spell) ~= "string" then return nil end
  spell = spell:lower()
  -- my own first, so one can stand in for part of a wider group
  for i = #db.mine, 1, -1 do if spell:find(db.mine[i].find:lower(), 1, true) then return db.mine[i].key end end
  for _, g in ipairs(B.GROUPS) do if g.find and spell:find(g.find:lower(), 1, true) then return g.key end end
end

----------------------------------------------------------------------
-- Choosing the words
----------------------------------------------------------------------
-- Lines that are switched on, weighted by how often I want them; the latest few sit out a while.
function B.Pick(key)
  local g = db.groups[key]
  local on = {}
  for _, l in ipairs(g and g.lines or {}) do if l.on and l.text:find("%S") then on[#on + 1] = l end end
  if #on == 0 then return nil end
  local heard = last[key] or {}
  last[key] = heard
  while #heard > math.floor(#on / 2) do table.remove(heard, 1) end
  local skip, total = {}, 0
  for _, l in ipairs(heard) do skip[l] = true end
  for _, l in ipairs(on) do if not skip[l] then total = total + (B.FREQS[l.freq] or B.FREQS[2])[1] end end
  local r = math.random() * total
  for _, l in ipairs(on) do
    if not skip[l] then
      r = r - (B.FREQS[l.freq] or B.FREQS[2])[1]
      if r <= 0 then heard[#heard + 1] = l; return l.text end
    end
  end
end

local function unitNamed(name)
  local function is(u) return ns.Ask(UnitExists, u) and ns.UnitName(u) == name end
  for _, u in ipairs({ "target", "mouseover", "focus" }) do if is(u) then return u end end
  for i = 1, 4 do if is("party" .. i) then return "party" .. i end end
  if ns.Ask(IsInRaid) then for i = 1, 40 do if is("raid" .. i) then return "raid" .. i end end end
end

function B.Fill(line, name)
  local u = name and unitNamed(name)
  local v = {
    name = ns.Short(name) or "friend",
    fullname = name or "friend",
    class = u and ns.Ask(UnitClass, u) or "friend",
    race = u and ns.Ask(UnitRace, u) or "friend",
    zone = ns.Ask(GetRealZoneText) or "this place",
    me = ns.Short(ns.UnitName("player")) or "a knight",
  }
  return (line:gsub("{(%a+)}", function(k) return v[k:lower()] end))
end

----------------------------------------------------------------------
-- Saying it
----------------------------------------------------------------------
-- Shieldshard's Vow of Silence, if she holds it.
local function silenced()
  local S = _G.Shieldshard
  if not (S and S.Vows and S.Vows.Active and S.Data and S.Data.Ready) then return false end
  local ok, held = pcall(function() return S.Data.Ready() and S.Vows.Active("silence") end)
  return ok and held and true or false
end

function B.Blocked()
  if ns.Ask(UnitIsDeadOrGhost, "player") then return "The dead don't speak." end
  if silenced() then return "You hold the Vow of Silence. Saying this aloud would break it." end
  if C_ChatInfo and ns.Ask(C_ChatInfo.InChatMessagingLockdown) then return "The game is stopping addons from speaking just now." end
end

local function voice()
  local v = (B.VOICES[db.voice] or B.VOICES[1])[1]
  if v == "PARTY" and not ns.Ask(IsInGroup) then v = "SAY" end
  return v
end

-- Parley may be in the middle of saying something of its own.
local function busy()
  local S = ns.Speak
  return S and S.queue and (#S.queue > 0 or #S.awaiting > 0) or false
end

local function send(text, channel)
  local fn = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  lastAt = ns.Now()
  fn((text:sub(1, 250):gsub("|", "||")), channel)
end

local function drop() pending = nil; if keys then keys:Hide() end end
B.Drop = drop
function B.Pending() return pending end

-- My key or click: say what's waiting.
function B.Press()
  if not pending then return end
  if ns.Now() > pending.till or B.Blocked() then return drop() end
  if busy() then return end
  local p = pending
  drop()
  send(p.text, p.channel)
end

local function offer(text)
  if B.Blocked() then return end
  local channel = voice()
  -- party chat, and anything inside a dungeon, needs no key press
  if (channel == "PARTY" or ns.Ask(IsInInstance)) and not busy() then drop(); return send(text, channel) end
  pending = { text = text, channel = channel, till = ns.Now() + PATIENCE }
  if keys and keys.ready then keys:Show() end
end

-- By a click in the window.
function B.Try(key, text)
  local why = B.Blocked()
  if why then return ns.Print(why) end
  text = text or B.Pick(key)
  if not text then return ns.Print("There are no lines switched on there.") end
  local name = key ~= "self" and ns.UnitName("target") or nil
  send(B.Fill(text, name), voice())
end

----------------------------------------------------------------------
-- Knowing a blessing when I cast one
----------------------------------------------------------------------
function B.OnSent(unit, target, guid)
  if ns.IsSecret(unit) or unit ~= "player" or ns.IsSecret(guid) or not guid then return end
  local n = 0
  for k, c in pairs(casts) do if ns.Now() - c.at > 15 then casts[k] = nil else n = n + 1 end end
  casts[guid] = { at = ns.Now(), name = not ns.IsSecret(target) and ns.Name(target) or nil }
end

function B.OnCast(unit, guid, spell)
  if not db.on or ns.IsSecret(unit) or unit ~= "player" or ns.IsSecret(spell) or not spell then return end
  local key = B.GroupFor(ns.Ask(C_Spell and C_Spell.GetSpellName or GetSpellInfo, spell))
  if not key then return end
  local c = not ns.IsSecret(guid) and guid and casts[guid]
  local name = c and c.name
  local me = ns.UnitName("player")
  -- the game names no target when a blessing falls back on me
  if not name then name = ns.Ask(UnitExists, "target") and ns.Ask(UnitCanAssist, "player", "target") and ns.UnitName("target") or me end
  local g = db.groups[key]
  if not g or not g.on then return end
  if name == me then
    -- a spell I added myself keeps its own words, whoever it lands on
    if B.BASE[key] then key = "self"; g = db.groups.self end
    if not g.on then return end
  end
  if ns.Now() - lastAt < (tonumber(db.wait) or 0) then return end
  if math.random() * 100 >= (B.CHANCES[g.chance] or B.CHANCES[1])[1] then return end
  local line = B.Pick(key)
  if line then offer(B.Fill(line, name)) end
end

----------------------------------------------------------------------
-- The next key. It is only watched, never swallowed: the key still does what it always does.
----------------------------------------------------------------------
local QUIET = { ENTER = 1, NUMPADENTER = 1, ESCAPE = 1, LSHIFT = 1, RSHIFT = 1, LCTRL = 1, RCTRL = 1, LALT = 1, RALT = 1, ["/"] = 1, SLASH = 1, PRINTSCREEN = 1 }

local function prepare()
  if keys.ready or ns.Ask(InCombatLockdown) then return end
  if not (keys.SetPropagateKeyboardInput and keys.EnableKeyboard) then return end
  keys:SetSize(1, 1)
  keys:SetPoint("CENTER")
  keys:SetFrameStrata("DIALOG")
  keys:SetPropagateKeyboardInput(true)
  keys:EnableKeyboard(true)
  keys.ready = true
  if pending then keys:Show() end
end

function B.Start(store, on)
  db = store
  if db.on == nil then db.on = on end
  db.wait = tonumber(db.wait) or 5
  db.voice = B.VOICES[db.voice or 1] and db.voice or 1
  db.mine = type(db.mine) == "table" and db.mine or {}
  db.groups = type(db.groups) == "table" and db.groups or {}
  for _, g in ipairs(B.GROUPS) do if type(db.groups[g.key]) ~= "table" then db.groups[g.key] = fresh(g) end end

  keys = CreateFrame("Frame", nil, UIParent)
  keys:Hide()
  B.keys = keys
  keys:SetScript("OnKeyDown", function(_, key)
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return end
    if QUIET[key] then return end
    B.Press()
  end)
  if WorldFrame then WorldFrame:HookScript("OnMouseDown", function() B.Press() end) end

  local ev = CreateFrame("Frame")
  B.events = ev
  for _, e in ipairs({ "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do ev:RegisterEvent(e) end
  ev:SetScript("OnEvent", function(_, e, ...)
    if e == "UNIT_SPELLCAST_SENT" then B.OnSent(...)
    elseif e == "UNIT_SPELLCAST_SUCCEEDED" then B.OnCast(...)
    else
      if e == "PLAYER_ENTERING_WORLD" then drop() end
      prepare()
    end
  end)
  prepare()
end
