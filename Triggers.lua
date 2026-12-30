-- Parley: what can set a line off. Each entry: { name, trigger, param, lines, yell, cooldown, on }.
local ADDON, ns = ...
local T = {}
ns.Triggers = T

-- rank: when two want to speak at once, the higher is heard
T.KINDS = {
  { key = "button",    text = "A button in the Horde box", rank = 90 },
  { key = "kill",      text = "I slay a Horde player", rank = 50 },
  { key = "foeemote",  text = "A Horde player emotes at me", rank = 70, param = "Which emotes (kneel, salute)" },
  { key = "myemote",   text = "I emote at a Horde player", rank = 60, param = "Which emotes (point, roar)" },
  { key = "target",    text = "I target a Horde player", rank = 10 },
  { key = "attacked",  text = "A Horde player attacks me", rank = 30 },
  { key = "lowhealth", text = "I'm near death, fighting the Horde", rank = 40 },
  { key = "cast",      text = "I cast a spell at a Horde player", rank = 20, param = "Which spells (Judgement)" },
  { key = "duelstart", text = "A duel with the Horde begins", rank = 60 },
  { key = "duelwon",   text = "I win a duel with the Horde", rank = 60 },
  { key = "duellost",  text = "I lose a duel with the Horde", rank = 60 },
}
T.KIND = {}
for _, k in ipairs(T.KINDS) do T.KIND[k.key] = k end

local FOUGHT = 20 -- seconds a fight with the Horde stays "just now"
local foes = {}   -- [full name] = { name, race, class, at }
local lastFoe, lastFought, lowWarned, inFight = nil, -100, false, false
local fired, lastLine = {}, {} -- by entry table
T.foes = foes

----------------------------------------------------------------------
-- Lines
----------------------------------------------------------------------
function T.Lines(e)
  local out = {}
  for l in tostring(e.lines or ""):gmatch("[^\r\n]+") do if l:find("%S") then out[#out + 1] = l end end
  return out
end

function T.Fill(line, foe)
  foe = foe or {}
  local zone = ns.Ask(GetRealZoneText) or "this place"
  local v = {
    name = ns.Short(foe.name) or "warrior", fullname = foe.name or "warrior", race = foe.race or "warrior", class = foe.class or "warrior",
    zone = zone, me = ns.Short(ns.UnitName("player")) or "a knight",
  }
  return (line:gsub("{(%a+)}", function(k) return v[k:lower()] end))
end

local function pick(e)
  local lines = T.Lines(e)
  if #lines == 0 then return nil end
  local i = math.random(#lines)
  if #lines > 1 and i == lastLine[e] then i = i % #lines + 1 end
  lastLine[e] = i
  return lines[i]
end

function T.Buttons()
  local out = {}
  for _, e in ipairs(ns.db.entries) do if e.trigger == "button" then out[#out + 1] = e end end
  return out
end

-- "kneel, surrender" against what happened. An empty box means any.
local function fits(param, what)
  if not param or not param:find("%S") then return true end
  what = (what or ""):lower()
  for w in param:gmatch("[^,]+") do
    w = w:lower():gsub("^%s+", ""):gsub("%s+$", "")
    if w ~= "" and what:find(w, 1, true) then return true end
  end
  return false
end

function T.Fire(kind, foe, what)
  if not ns.db.triggers or ns.Speak.Blocked() then return end
  local t, ready = ns.Now(), {}
  for _, e in ipairs(ns.db.entries) do
    if e.on and e.trigger == kind and (not T.KIND[kind].param or fits(e.param, what))
      and t - (fired[e] or -9999) >= (tonumber(e.cooldown) or 30) and #T.Lines(e) > 0 then ready[#ready + 1] = e end
  end
  if #ready == 0 then return end
  local e = ready[math.random(#ready)]
  if ns.Speak.Offer(T.Fill(pick(e), foe), e.yell and "YELL" or "SAY", T.KIND[kind].rank) then fired[e] = t end
end

----------------------------------------------------------------------
-- Knowing the Horde when I see them
----------------------------------------------------------------------
local function foeOf(unit)
  if not ns.Ask(UnitExists, unit) or not ns.Ask(UnitIsPlayer, unit) then return nil end
  local theirs, ours = ns.Ask(UnitFactionGroup, unit), ns.Ask(UnitFactionGroup, "player")
  if not theirs or not ours or theirs == ours or theirs == "Neutral" then return nil end
  local name = ns.UnitName(unit)
  if not name then return nil end
  local f = foes[name] or {}
  foes[name] = f
  f.name, f.race, f.class, f.at = name, ns.Ask(UnitRace, unit), ns.Ask(UnitClass, unit), ns.Now()
  return f
end
T.FoeOf = foeOf

-- Press or click a line of my own.
function T.SayEntry(e)
  local line = pick(e)
  if not line then return ns.Print("\"" .. (e.name or "That") .. "\" has no lines yet.") end
  ns.Speak.Say(T.Fill(line, foeOf("target")), e.yell and "YELL" or "SAY")
end

-- Whose emote is this? Forever sometimes gives the sender as "+?)", so look at how the line begins.
local function emoter(text, sender)
  local n = ns.Name(sender)
  local best
  for _, f in pairs(foes) do
    if ns.Now() - f.at < 600 then
      if n and ns.Same(f.name, n) then return f end
      for _, form in ipairs({ f.name, ns.Short(f.name) }) do
        if text:sub(1, #form + 1) == form .. " " and (not best or #form > best.n) then best = { f = f, n = #form } end
      end
    end
  end
  return best and best.f
end

function T.OnTextEmote(text, sender)
  if type(text) ~= "string" or ns.IsSecret(text) or ns.IsSecret(sender) then return end
  foeOf("target"); foeOf("mouseover")
  local f = emoter(text, sender)
  if not f then return end
  ns.Speak.Note(text, 1, 0.65, 0.35)
  local l = " " .. text:lower():gsub("%p", " ") .. " "
  if l:find(" you ", 1, true) then T.Fire("foeemote", f, text) end
end

function T.OnMyEmote(token)
  if type(token) ~= "string" or ns.IsSecret(token) then return end
  local f = foeOf("target")
  if f then T.Fire("myemote", f, token) end
end

local slain = {}
local function slew(f)
  if not f or not f.name then return end
  local t = ns.Now()
  if slain[f.name] and t - slain[f.name] < 15 then return end
  slain[f.name] = t
  T.Fire("kill", f)
end

function T.OnPartyKill(killer, victim)
  if type(killer) ~= "string" or ns.IsSecret(killer) then return end
  if killer ~= ns.Ask(UnitGUID, "player") and killer ~= ns.Ask(UnitGUID, "pet") then return end
  local v = ns.FromGUID(victim)
  if v and v.name and (v.horde or foes[v.name]) then slew(v) end
end

-- My target falls while I'm fighting them, whoever struck last.
local aliveTarget
local function watchTarget()
  local f = foeOf("target")
  if not f then aliveTarget = nil; return end
  local dead = ns.Ask(UnitIsDeadOrGhost, "target")
  if dead == false then aliveTarget = f
  elseif dead and aliveTarget == f then
    aliveTarget = nil
    if ns.Now() - (f.fought or -100) < FOUGHT then slew(f) end
  end
end

----------------------------------------------------------------------
-- In a fight: who is on me, and how near death am I? Looked at twice a second, only in combat.
----------------------------------------------------------------------
local function nearDeath()
  local hp, max = ns.Ask(UnitHealth, "player"), ns.Ask(UnitHealthMax, "player")
  if type(hp) == "number" and type(max) == "number" and max > 0 then
    if hp / max <= 0.3 then return true elseif hp / max >= 0.5 then return false end
    return nil
  end
  -- my health is hidden: the game's own red warning tells it, unless it's switched off or a full-screen panel is up
  if not LowHealthFrame or ns.Ask(GetCVarBool or (C_CVar and C_CVar.GetCVarBool), "doNotFlashLowHealthWarning") then return nil end
  if ns.Ask(GetUIPanel, "fullscreen") then return nil end
  return ns.Ask(LowHealthFrame.IsShown, LowHealthFrame)
end

T.NearDeath = nearDeath
function T.Fighting() return T.events and T.events.fighting or false end

local function fought(f)
  f.fought, lastFoe, lastFought = ns.Now(), f, ns.Now()
end

function T.CombatTick()
  if ns.Ask(UnitAffectingCombat, "player") == false then return end
  local on
  local function look(u)
    local f = foeOf(u)
    if f and ns.Ask(UnitAffectingCombat, u) and ns.Ask(UnitIsUnit, u .. "target", "player") then fought(f); on = on or f end
  end
  look("target")
  for i = 1, 40 do look("nameplate" .. i) end
  local mark = foeOf("target")
  if mark and ns.Ask(UnitAffectingCombat, "target") and ns.Ask(UnitIsDeadOrGhost, "target") == false then fought(mark) end
  if on and not inFight then inFight = true; T.Fire("attacked", on) end
  watchTarget()
  local low = nearDeath()
  if low == false then lowWarned = false
  elseif low and not lowWarned and ns.Now() - lastFought < FOUGHT then
    lowWarned = true
    T.Fire("lowhealth", lastFoe)
  end
end

----------------------------------------------------------------------
-- Duels
----------------------------------------------------------------------
local duel -- the Horde player I'm dueling
local function toPattern(fmt)
  if type(fmt) ~= "string" then return nil end
  local order = {}
  local p = fmt:gsub("%%(%d*)%$?([sd])", function(n, k) order[#order + 1] = tonumber(n) or #order + 1; return k == "d" and "\1" or "\2" end)
  p = p:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1"):gsub("\1", "(%%d+)"):gsub("\2", "(.+)")
  return "^" .. p .. "$", order
end
local function match(text, fmt)
  local p, order = toPattern(fmt)
  if not p then return nil end
  local got = { text:match(p) }
  if #got == 0 then return nil end
  local out = {}
  for i, v in ipairs(got) do out[order[i]] = v end
  return out
end

function T.OnSystem(text)
  if type(text) ~= "string" or ns.IsSecret(text) then return end
  if match(text, DUEL_COUNTDOWN) then
    local f = foeOf("target")
    if f and duel ~= f then duel = f; T.Fire("duelstart", f) end
    return
  end
  local r = match(text, DUEL_WINNER_KNOCKOUT) or match(text, DUEL_WINNER_RETREAT)
  if not r then return end
  local me = ns.UnitName("player")
  local won, lost = ns.Same(r[1], me), ns.Same(r[2], me)
  if not won and not lost then return end
  local other = won and r[2] or r[1]
  local f = duel and ns.Same(duel.name, other) and duel or nil
  duel = nil
  if not f then for _, x in pairs(foes) do if ns.Same(x.name, other) then f = x end end end
  if not f then return end
  slain[f.name] = ns.Now() -- a duel is no killing
  T.Fire(won and "duelwon" or "duellost", f)
end

function T.OnCast(spell)
  if not spell or ns.IsSecret(spell) then return end
  local name = ns.Ask(C_Spell and C_Spell.GetSpellName or GetSpellInfo, spell)
  local f = foeOf("target")
  -- with no spell named this would speak at every cast, so one must be
  if type(name) == "string" and f then T.OnCastNamed(name, f) end
end
function T.OnCastNamed(name, f)
  for _, e in ipairs(ns.db.entries) do
    if e.trigger == "cast" and e.on and e.param and e.param:find("%S") and fits(e.param, name) then return T.Fire("cast", f, name) end
  end
end

function T.Start()
  local ev = CreateFrame("Frame")
  T.events = ev
  local on = {
    PLAYER_TARGET_CHANGED = function()
      watchTarget()
      local f = foeOf("target")
      if f and ns.Ask(UnitIsDeadOrGhost, "target") == false then T.Fire("target", f) end
    end,
    UPDATE_MOUSEOVER_UNIT = function() foeOf("mouseover") end,
    NAME_PLATE_UNIT_ADDED = function(u) if not ns.IsSecret(u) then foeOf(u) end end,
    UNIT_HEALTH = function(u) if not ns.IsSecret(u) and u == "target" then watchTarget() end end,
    CHAT_MSG_TEXT_EMOTE = T.OnTextEmote,
    CHAT_MSG_SYSTEM = T.OnSystem,
    PARTY_KILL = T.OnPartyKill,
    UNIT_SPELLCAST_SUCCEEDED = function(u, _, spell) if not ns.IsSecret(u) and u == "player" then T.OnCast(spell) end end,
    PLAYER_REGEN_DISABLED = function() ev.fighting = true; ns.Cries.Begin(); ns.Speak.Sync() end,
    PLAYER_REGEN_ENABLED = function() ev.fighting, inFight, lowWarned = false, false, false; ns.Speak.Sync() end,
    PLAYER_ENTERING_WORLD = function()
      duel, aliveTarget, inFight, lowWarned = nil, nil, false, false
      for n, f in pairs(foes) do if ns.Now() - f.at > 600 then foes[n] = nil end end
      ev.fighting = ns.Ask(UnitAffectingCombat, "player") or false
    end,
  }
  for e in pairs(on) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", function(_, e, ...) on[e](...) end)
  local tick = 0
  ev:SetScript("OnUpdate", function(_, dt)
    if not ev.fighting then return end
    tick = tick + dt
    if tick < 0.5 then return end
    tick = 0
    T.CombatTick()
  end)
  if hooksecurefunc then
    -- one emote can pass through both, so a second within a moment is the same one
    local at = -1
    local function hook(token) if ns.Now() - at > 0.2 then at = ns.Now(); T.OnMyEmote(token) end end
    if DoEmote then hooksecurefunc("DoEmote", hook) end
    if C_ChatInfo and C_ChatInfo.PerformEmote then hooksecurefunc(C_ChatInfo, "PerformEmote", hook) end
  end
end
