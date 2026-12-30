-- Parley: battle cries. In a fight, now and then, one of your own key presses also says a line in plain
-- Common, chosen to suit what you're fighting. Nothing is ever pressed for you.
local ADDON, ns = ...
local C = {}
ns.Cries = C
local CHANCE = 0.15     -- once the wait is over, how often a key press brings a cry
local REMEMBER = 120    -- lines before one may come round again
local nextAt, unheard, quiet = 0, 0, false

C.GROUP = {}
for _, g in ipairs(ns.BARKS) do C.GROUP[g.key] = g end

function C.Text(key) return ns.db.cries[key] or C.GROUP[key].text end
function C.SetText(key, text)
  -- kept only when it differs, so untouched groups can still grow with the addon
  ns.db.cries[key] = text ~= C.GROUP[key].text and text or nil
  C.cache = nil
end
function C.Lines(key)
  C.cache = C.cache or {}
  local t = C.cache[key]
  if not t then
    t = {}
    for l in C.Text(key):gmatch("[^\r\n]+") do l = l:gsub("^%s+", ""):gsub("%s+$", ""); if l ~= "" then t[#t + 1] = l end end
    C.cache[key] = t
  end
  return t
end
function C.Count() local n = 0; for _, g in ipairs(ns.BARKS) do n = n + #C.Lines(g.key) end return n end

local KIND = { Undead = "undead", Demon = "demon", Beast = "beast", Humanoid = "humanoid", Dragonkin = "dragon",
  Elemental = "elemental", Giant = "giant", Mechanical = "mechanical" }
function C.Foe()
  if not ns.Ask(UnitExists, "target") or not ns.Ask(UnitCanAttack, "player", "target") then return nil end
  if ns.Ask(UnitIsPlayer, "target") then return ns.Triggers.FoeOf("target") and "horde" or nil end
  return KIND[ns.Ask(UnitCreatureType, "target") or ""]
end

----------------------------------------------------------------------
-- The Scarlet Monastery. All four wings are one map to the game, so the room's name tells them apart.
----------------------------------------------------------------------
local MONASTERY = 189
local WING = {
  ["Chamber of Atonement"] = "sm_graveyard", ["Forlorn Cloister"] = "sm_graveyard", ["Honor's Tomb"] = "sm_graveyard",
  ["Huntsman's Cloister"] = "sm_library", ["Gallery of Treasures"] = "sm_library", ["Athenaeum"] = "sm_library",
  ["Training Grounds"] = "sm_armory", ["Footman's Armory"] = "sm_armory", ["Crusader's Armory"] = "sm_armory", ["Hall of Champions"] = "sm_armory",
  ["Chapel Gardens"] = "sm_cathedral", ["Crusader's Chapel"] = "sm_cathedral",
}
local DOOR = { ["Grand Vestibule"] = true, ["Whispering Gardens"] = true, ["Terrace of Repose"] = true }
local wing -- the last one I knew I was in; a loading screen forgets it

local function room(fn) local s = ns.Ask(fn); return type(s) == "string" and (s:gsub("^The ", "")) or "" end

-- "in" or "door" (just outside the wings) or nil, then which wing, when that's known.
function C.Monastery()
  local sub, mini = room(GetSubZoneText), room(GetMinimapZoneText)
  local inside = ns.Ask(IsInInstance)
  local name, id
  if GetInstanceInfo then
    local ok, n, _, _, _, _, _, _, i = pcall(GetInstanceInfo)
    if ok then name, id = not ns.IsSecret(n) and n or nil, not ns.IsSecret(i) and i or nil end
  end
  name = type(name) == "string" and name or ""
  local zone = room(GetRealZoneText)
  if not inside then
    wing = nil
    return (DOOR[sub] or DOOR[mini] or zone:find("Scarlet Monastery", 1, true)) and "door" or nil
  end
  if id ~= MONASTERY and not name:find("Scarlet Monastery", 1, true) and not zone:find("Scarlet Monastery", 1, true) then wing = nil; return nil end
  local now = WING[sub] or WING[mini]
  if not now then
    for _, w in ipairs({ "Graveyard", "Library", "Armory", "Cathedral" }) do
      if name:find(w, 1, true) or zone:find(w, 1, true) then now = "sm_" .. w:lower() end
    end
  end
  wing = now or wing
  return "in", wing
end

-- The group for this foe in this place, and the wing's own group beside it.
-- Inside the Monastery everyone is a Scarlet unless I can see otherwise.
function C.Suited()
  local foe = C.Foe()
  local place, w = C.Monastery()
  if place == "in" and (foe == nil or foe == "humanoid") then return "scarlet", w end
  if foe == "humanoid" then
    local n = ns.Ask(UnitName, "target")
    if place == "door" or (type(n) == "string" and n:find("^Scarlet ")) then return "scarlet" end
  end
  return foe
end

function C.Where()
  local foe, w = C.Suited()
  local t = { C.GROUP.any.name }
  if foe then t[#t + 1] = C.GROUP[foe].name end
  if w then t[#t + 1] = C.GROUP[w].name end
  return "Cries that suit this place and foe: " .. table.concat(t, "; ") .. "."
end

local rooms = CreateFrame("Frame")
rooms:RegisterEvent("PLAYER_ENTERING_WORLD")
for _, e in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" }) do rooms:RegisterEvent(e) end
rooms:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_ENTERING_WORLD" then wing = nil end
  C.Monastery()
end)

local recent = {}
local function from(key)
  local lines, fresh = C.Lines(key), {}
  if #lines == 0 then return nil end
  for _, l in ipairs(lines) do if not recent[l] then fresh[#fresh + 1] = l end end
  if #fresh == 0 then
    for _, l in ipairs(lines) do recent[l] = nil end
    fresh = lines
  end
  return fresh[math.random(#fresh)]
end

-- Badly hurt speaks first; otherwise half the time to the foe in front of me, half the time to anyone.
-- Scarlets hear about it four times in five, and more often than not about the very room they're standing in.
function C.Pick()
  local line
  if ns.Triggers.NearDeath() and math.random() < 0.7 then line = from("low") end
  local foe, w = C.Suited()
  if not line and foe and math.random() < (foe == "scarlet" and 0.8 or 0.5) then
    line = w and math.random() < 0.6 and from(w) or from(foe) or (w and from(w))
  end
  line = line or from("any") or (foe and from(foe))
  if not line then return nil end
  for l, n in pairs(recent) do recent[l] = n < REMEMBER and n + 1 or nil end
  recent[line] = 1
  return (line:gsub("{name}", function() return ns.Short(ns.UnitName("target")) or "you" end))
end

local function voice() return ns.db.cry.yell and "YELL" or "SAY" end
local function rest(first)
  local w = math.max(10, tonumber(ns.db.cry.wait) or 45)
  nextAt = ns.Now() + (first and 2 + math.random() * 10 or w * (0.8 + math.random() * 0.6))
end

function C.Ready() return ns.db and ns.db.cry.on and not quiet and ns.Triggers.Fighting() or false end
function C.Begin() if nextAt < ns.Now() + 2 then rest(true) end end

function C.OnKey()
  if not C.Ready() or ns.Now() < nextAt or math.random() > CHANCE then return end
  if ns.Speak.Blocked(true) then return end
  local line = C.Pick()
  if line and ns.Speak.Cry(line, voice()) then rest() end
end

-- By my own button or key, fight or no fight.
function C.Now(key)
  local why = ns.Speak.Blocked(true)
  if why then return ns.Print(why) end
  local line
  if key then line = from(key) else line = C.Pick() end
  if not line then return ns.Print("There are no battle cries there to give.") end
  if ns.Speak.Cry(line, voice()) then rest() end
end

function C.Heard() unheard = 0 end
function C.Unheard()
  unheard = unheard + 1
  if unheard >= 3 and not quiet then
    quiet = true
    ns.Speak.Sync()
    ns.Print("Your last three battle cries were never heard, so the game may be stopping them. They'll rest until you log in again.")
  end
end
