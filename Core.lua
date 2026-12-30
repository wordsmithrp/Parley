-- Parley: names, settings, the lines you start with, slash commands.
local ADDON, ns = ...
_G.Parley = ns -- so Shieldshard could take this in one day

function ns.IsSecret(v) return issecretvalue and issecretvalue(v) or false end
function ns.Now() return GetTime() end
function ns.Print(t) DEFAULT_CHAT_FRAME:AddMessage("|cffe8d27aParley:|r " .. tostring(t)) end

-- Read something the game may refuse or hide. nil when it does.
function ns.Ask(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, v = pcall(fn, ...)
  if not ok or ns.IsSecret(v) then return nil end
  return v
end

-- Forever names are "First Surname", sometimes joined by a dash, sometimes with a realm after.
function ns.Name(n)
  if type(n) ~= "string" or ns.IsSecret(n) then return nil end
  n = n:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  if n:find(" ", 1, true) then n = n:gsub("%-[^%s%-]+$", "") end
  n = n:gsub("%-", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  if n == "" then return nil end
  return n
end
function ns.Short(n) return n and n:match("^(%S+)") or nil end
function ns.UnitName(unit) return ns.Name(ns.Ask(GetUnitName, unit, false) or ns.Ask(UnitName, unit)) end
-- Chat lines sometimes give only the first name.
function ns.Same(a, b)
  a, b = ns.Name(a), ns.Name(b)
  if not a or not b then return false end
  a, b = a:lower(), b:lower()
  if a == b then return true end
  if not a:find(" ", 1, true) then return ns.Short(b) == a end
  if not b:find(" ", 1, true) then return ns.Short(a) == b end
  return false
end

local HORDE = { Orc = true, Troll = true, Tauren = true, Scourge = true, Undead = true, Forsaken = true, BloodElf = true, Goblin = true }
local ALLIANCE = { Human = true, Dwarf = true, NightElf = true, Gnome = true, Draenei = true }

-- A player's GUID -> name, race, class, and whether they're Horde (nil when the game won't say).
function ns.FromGUID(guid)
  if type(guid) ~= "string" or ns.IsSecret(guid) or not guid:find("^Player%-") or not GetPlayerInfoByGUID then return nil end
  local ok, class, _, race, raceFile, _, name = pcall(GetPlayerInfoByGUID, guid)
  if not ok or ns.IsSecret(name) or ns.IsSecret(raceFile) or type(name) ~= "string" then return nil end
  local horde
  if HORDE[raceFile] then horde = true elseif ALLIANCE[raceFile] then horde = false end
  return { name = ns.Name(name), race = not ns.IsSecret(race) and race or nil, class = not ns.IsSecret(class) and class or nil, horde = horde }
end

----------------------------------------------------------------------
-- What you start with. Every one can be rewritten, retimed or thrown out in the window.
----------------------------------------------------------------------
local function starters()
  return {
    { name = "Well met",     trigger = "button", lines = "WELL MET {name}\nHAIL AND WELL MET" },
    { name = "Yield",        trigger = "button", lines = "YIELD AND YOU WILL LIVE\nLAY DOWN YOUR ARMS" },
    { name = "Turn back",    trigger = "button", lines = "TURN BACK. THIS ROAD IS HELD" },
    { name = "Go in peace",  trigger = "button", lines = "GO IN PEACE {name}\nTHE ROAD HOME IS OPEN" },
    { name = "Truce",        trigger = "button", lines = "TRUCE. I MEAN NO HARM" },
    { name = "Face me",      trigger = "button", lines = "FACE ME IN FAIR COMBAT", yell = true },
    { name = "Foe slain",    trigger = "kill", cooldown = 60, on = true, lines = "WELL FOUGHT {name}\nREST NOW. THE ROAD IS HELD\nTHE LIGHT RECEIVE YOU" },
    { name = "Foe yields",   trigger = "foeemote", param = "kneel, surrender", cooldown = 20, on = true, lines = "RISE. YOU ARE SPARED\nMERCY IS GIVEN {name}" },
    { name = "Foe greets",   trigger = "foeemote", param = "salute, bow, wave", cooldown = 60, on = true, lines = "WELL MET {name}\nHONOR TO YOU {race}" },
    { name = "Near death",   trigger = "lowhealth", cooldown = 120, on = true, lines = "THE LIGHT IS WITH ME\nI GIVE NO GROUND" },
    { name = "Set upon",     trigger = "attacked", cooldown = 120, lines = "SO BE IT\nYOU CHOSE THIS {name}" },
    { name = "I point",      trigger = "myemote", param = "point", cooldown = 10, on = true, lines = "YOU THERE. STAND AND SPEAK" },
    { name = "Duel begins",  trigger = "duelstart", cooldown = 10, on = true, lines = "FIGHT WELL {name}" },
    { name = "Duel won",     trigger = "duelwon", cooldown = 10, on = true, lines = "WELL FOUGHT {name}" },
    { name = "Duel lost",    trigger = "duellost", cooldown = 10, on = true, lines = "THE DAY IS YOURS {name}" },
  }
end
ns.Starters = starters

function ns.InitDB()
  ParleyCharDB = type(ParleyCharDB) == "table" and ParleyCharDB or {}
  local db = ParleyCharDB
  ns.db = db
  if type(db.entries) ~= "table" then db.entries = starters() end
  if db.triggers == nil then db.triggers = true end
  if db.big == nil then db.big = false end
  if not db.barSet then -- the first four line buttons start on the small bar
    db.barSet = true
    local n = 0
    for _, e in ipairs(db.entries) do if e.trigger == "button" and n < 4 then e.bar = true; n = n + 1 end end
  end
  db.cry = type(db.cry) == "table" and db.cry or { on = true, wait = 45 }
  db.cries = type(db.cries) == "table" and db.cries or {} -- [group] = my own wording of it
  if db.silence == nil then db.silence = true end
  db.table = ns.Tongue.TABLES[db.table or 1] and db.table or 1
end

local HELP = {
  "/parley - open or close the Horde chat box",
  "/parley <words> - say it to the Horde. /pyell <words> yells it",
  "/parley lines - your lines and triggers",
  "/parley cries - your battle cries",
  "/blessings - what you say when you cast a blessing",
  "/parley triggers - turn every trigger on or off",
  "/parley where - which battle cries suit this place and this foe",
  "/parley test - say the alphabet, to check what the Horde reads",
  "/parley table - switch to the other letter table",
}
SLASH_PARLEY1, SLASH_PARLEY2 = "/parley", "/horde"
SlashCmdList.PARLEY = function(msg)
  msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local c = msg:lower()
  if c == "" then Parley_Toggle()
  elseif c == "help" then for _, l in ipairs(HELP) do ns.Print(l) end
  elseif c == "lines" then ns.Editor.Toggle()
  elseif c == "where" then ns.Print(ns.Cries.Where())
  elseif c == "cries" then ns.CriesEditor.Toggle()
  elseif c == "blessings" then ns.BlessingsEditor.Toggle()
  elseif c == "triggers" then
    ns.db.triggers = not ns.db.triggers
    ns.Print("Triggers are " .. (ns.db.triggers and "on." or "off."))
    ns.Refresh()
  elseif c == "test" then
    ns.Print("Ask a Horde player what they read. It should be A B C D E F G and so on, in order. If it's scrambled, type /parley table and test again.")
    ns.Speak.Say("A B C D E F G H I K L M N O P Q R S T U V W X Y", "SAY")
  elseif c == "table" then
    ns.db.table = ns.db.table % #ns.Tongue.TABLES + 1
    ns.Print("Letter table: " .. ns.Tongue.Table().name .. ".")
    ns.Refresh()
  else ns.Speak.Say(msg, "SAY") end
end
SLASH_PARLEYYELL1 = "/pyell"
SLASH_PARLEYBLESSINGS1 = "/blessings"
SlashCmdList.PARLEYBLESSINGS = function() ns.BlessingsEditor.Toggle() end
SlashCmdList.PARLEYYELL = function(msg) ns.Speak.Say(msg, "YELL") end

BINDING_HEADER_PARLEY = "Parley"
BINDING_NAME_PARLEY_BOX = "Open or close the Horde box"
BINDING_NAME_PARLEY_TYPE = "Type to the Horde"
BINDING_NAME_PARLEY_NEXT = "Say the waiting line"
BINDING_NAME_PARLEY_CRY = "Give a battle cry"
for i = 1, 6 do _G["BINDING_NAME_PARLEY_LINE" .. i] = "Line button " .. i end
function Parley_Toggle() ns.Box.Toggle() end
function Parley_Type() ns.Box.Type() end
function Parley_Next() ns.Speak.Press() end
function Parley_Cry() ns.Cries.Now() end
function Parley_Line(i)
  local e = ns.Triggers.Buttons()[i]
  if e then ns.Triggers.SayEntry(e) else ns.Print("You have no line button " .. i .. ".") end
end

function ns.Refresh()
  if ns.Box then ns.Box.Refresh() end
  if ns.Editor then ns.Editor.Refresh() end
  if ns.CriesEditor then ns.CriesEditor.Refresh() end
  if ns.Speak then ns.Speak.Sync() end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
  ns.FitVoice()
  ns.InitDB()
  -- the blessings are written in her voice, so they start switched off on a dwarf
  ns.db.blessings = type(ns.db.blessings) == "table" and ns.db.blessings or {}
  ns.Blessings.Start(ns.db.blessings, not ns.IsDwarf())
  ns.Speak.Start()
  ns.Triggers.Start()
  if ns.db.boxOpen ~= false then ns.Box.Toggle() end
end)
