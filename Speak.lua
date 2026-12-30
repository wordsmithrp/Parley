-- Parley: getting words out. Out in the world the game lets an addon /say only on your own key press or
-- click, so what you type goes at once, and what a trigger wants said waits for your next key.
local ADDON, ns = ...
local Speak = {}
ns.Speak = Speak

local PAUSE = 1.5    -- seconds between lines
local PATIENCE = 15  -- a trigger's line is stale after this
local queue, awaiting, last = {}, {}, -10
Speak.queue, Speak.awaiting = queue, awaiting
Speak.log = {}

function Speak.Note(text, r, g, b)
  local e = { text = text, r = r or 1, g = g or 1, b = b or 1 }
  Speak.log[#Speak.log + 1] = e
  while #Speak.log > 200 do table.remove(Speak.log, 1) end
  if ns.Box then ns.Box.Add(e) end
end

local function silenced()
  if not ns.db.silence then return false end
  local S = _G.Shieldshard
  if not (S and S.Vows and S.Vows.Active and S.Data and S.Data.Ready) then return false end
  local ok, key = pcall(function() return S.Data.Ready() and S.Vows.Active("silence") end)
  return ok and key and true or false
end

-- Why I can't speak just now, or nil.
-- `plain`: a battle cry in ordinary Common, which is as welcome in a dungeon as on the road.
function Speak.Blocked(plain)
  if not plain and ns.Ask(UnitFactionGroup, "player") == "Horde" then return "Parley speaks from the Alliance side only." end
  local okI, inside, kind = pcall(IsInInstance)
  if okI and not ns.IsSecret(inside) and inside and not (plain and (kind == "party" or kind == "raid")) then return "Parley works out in the world. In battlegrounds and dungeons the game stops addons speaking for you." end
  if ns.Ask(UnitIsDeadOrGhost, "player") then return "The dead don't speak." end
  if silenced() then return "You hold the Vow of Silence. Saying this aloud would break it." end
end

local function prune()
  local t = ns.Now()
  for i = #queue, 1, -1 do if t >= queue[i].till then table.remove(queue, i) end end
  for i = #awaiting, 1, -1 do
    local a = awaiting[i]
    if t - a.at > 4 then
      table.remove(awaiting, i)
      if a.cry then ns.Cries.Unheard() else
      Speak.Note("Not heard: \"" .. a.read .. "\". The game may have stopped it.", 1, 0.45, 0.35) end
    end
  end
end

local keys
local function sync()
  if keys then keys:SetShown(keys.ready and (#queue > 0 or ns.Cries.Ready()) or false) end
  if ns.Box then ns.Box.Waiting(queue[1], #queue) end
end

Speak.Sync = sync

function Speak.Clear() for i = #queue, 1, -1 do queue[i] = nil end sync() end

local function push(parts, channel, rank, patience)
  for _, p in ipairs(parts) do
    queue[#queue + 1] = { send = p.send, read = p.read, channel = channel, rank = rank, till = ns.Now() + patience }
  end
end

-- Say the next waiting part. Only ever called from a key press or click.
function Speak.Press()
  prune()
  local it = queue[1]
  if not it then sync(); return false end
  if ns.Now() - last < PAUSE then return false end
  local why = Speak.Blocked()
  if why then Speak.Clear(); return false, why end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  table.remove(queue, 1)
  last = ns.Now()
  awaiting[#awaiting + 1] = { send = it.send, read = it.read, channel = it.channel, at = last }
  sync()
  send((it.send:gsub("|", "||")), it.channel, ns.Tongue.LANGUAGE)
  return true
end

-- A battle cry, at once and in plain Common. Key press or click only.
function Speak.Cry(text, channel)
  if #queue > 0 or ns.Now() - last < PAUSE or Speak.Blocked(true) then return false end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  text = text:sub(1, 250)
  last = ns.Now()
  awaiting[#awaiting + 1] = { send = text, read = text, channel = channel, at = last, cry = true }
  send((text:gsub("|", "||")), channel, ns.Ask(UnitFactionGroup, "player") == "Horde" and 1 or ns.Tongue.LANGUAGE)
  return true
end

-- Words of my own, from the box, a button or a slash command.
function Speak.Say(text, channel)
  local why = Speak.Blocked()
  if why then ns.Print(why); return false end
  local parts = ns.Tongue.Encode(text)
  if #parts == 0 then ns.Print("There are no letters in that to send."); return false end
  -- what I say outranks what a trigger was waiting to say
  for i = #queue, 1, -1 do if queue[i].rank < 100 then table.remove(queue, i) end end
  push(parts, channel or "SAY", 100, 60)
  Speak.Press()
  sync()
  return true
end

-- A trigger's line, to wait for the next key. False if something better is already waiting.
function Speak.Offer(text, channel, rank)
  prune()
  if queue[1] and queue[1].rank >= rank then return false end
  local parts = ns.Tongue.Encode(text)
  if #parts == 0 then return false end
  for i = #queue, 1, -1 do queue[i] = nil end
  push(parts, channel, rank, PATIENCE)
  sync()
  return true
end

----------------------------------------------------------------------
-- Hearing: my own words back in plain letters, and whatever the Horde says nearby
----------------------------------------------------------------------
local seen, seenCount = {}, 0 -- [chat line id] = my words

local function mine(author, guid)
  if type(guid) == "string" and not ns.IsSecret(guid) then return guid == ns.Ask(UnitGUID, "player") end
  return ns.Same(author, ns.UnitName("player"))
end

-- Which of my waiting lines is this? Another translator may have rewritten it already, so if only one is out, it's that.
local function claim(text, line)
  if line and seen[line] then return seen[line] end
  local hit
  for i, a in ipairs(awaiting) do if a.send == text or a.send:gsub("|", "||") == text then hit = i; break end end
  if not hit and #awaiting == 1 and text:find("[FT]", 1, true) then hit = 1 end
  if not hit then return nil end
  local a = table.remove(awaiting, hit)
  if a.cry then ns.Cries.Heard(); return nil end
  if line then
    if seenCount > 200 then seen, seenCount = {}, 0 end
    seen[line] = a.read; seenCount = seenCount + 1
  end
  Speak.Note((a.channel == "YELL" and "You yell: " or "You: ") .. a.read, 0.91, 0.82, 0.48)
  return a.read
end

local function filter(_, _, text, author, ...)
  if ns.IsSecret(text) or type(text) ~= "string" or ns.IsSecret(author) then return end
  local line, guid = select(9, ...), select(10, ...)
  if ns.IsSecret(line) then line = nil end
  if mine(author, guid) then
    local read = claim(text, line)
    if read then return false, "|cffe8d27a[to the Horde]|r " .. read, author, ... end
    return
  end
  local ally = ns.Tongue.ReadAlly(text)
  if ally then return false, "|cffe8d27a[to the Horde]|r " .. ally, author, ... end
  local plain = ns.Tongue.Decode(text)
  if plain then return false, "|cffe8d27a[Horde]|r " .. plain, author, ... end
end

local ALLIED_TONGUE = { Common = true, Darnassian = true, Dwarvish = true, Dwarven = true, Gnomish = true, Draenei = true }
local function heard(event, text, author, tongue, line, guid)
  -- the game is hiding chat just now: no telling whether my words came back, so don't wait on them
  if ns.IsSecret(text) then for i = #awaiting, 1, -1 do awaiting[i] = nil end return end
  if type(text) ~= "string" or ns.IsSecret(author) then return end
  if ns.IsSecret(line) then line = nil end
  if mine(author, guid) then claim(text, line); return end
  local ally = ns.Tongue.ReadAlly(text)
  if ally then return Speak.Note((ns.Name(author) or "Someone") .. ", to the Horde: " .. ally, 0.55, 0.75, 1) end
  local who = ns.FromGUID(guid)
  local horde = who and who.horde
  if horde == nil then horde = type(tongue) == "string" and not ns.IsSecret(tongue) and tongue ~= "" and not ALLIED_TONGUE[tongue] end
  local plain = ns.Tongue.Decode(text)
  if not horde and not plain then return end
  local name = who and who.name or ns.Name(author) or "Someone"
  local verb = event == "CHAT_MSG_YELL" and " yells" or ""
  if plain then Speak.Note(name .. verb .. ": " .. plain, 1, 0.55, 0.45)
  else Speak.Note(name .. verb .. ", in " .. ((type(tongue) == "string" and not ns.IsSecret(tongue) and tongue ~= "") and tongue or "their own tongue") .. ": " .. text, 0.6, 0.6, 0.6) end
end
Speak._Filter, Speak._Heard = filter, heard

----------------------------------------------------------------------
-- The next key. It is only watched, never swallowed: the key still does what it always does.
----------------------------------------------------------------------
local QUIET = { ENTER = 1, NUMPADENTER = 1, ESCAPE = 1, LSHIFT = 1, RSHIFT = 1, LCTRL = 1, RCTRL = 1, LALT = 1, RALT = 1, ["/"] = 1, SLASH = 1, PRINTSCREEN = 1 }

local function boundToParley(key)
  if not GetBindingAction then return false end
  local mod = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "")
  local act = ns.Ask(GetBindingAction, mod .. key, true)
  return type(act) == "string" and act:find("^PARLEY") ~= nil
end

local function prepare()
  if keys.ready or (InCombatLockdown and InCombatLockdown()) then return end
  if not (keys.SetPropagateKeyboardInput and keys.EnableKeyboard) then return end
  keys:SetSize(1, 1)
  keys:SetPoint("CENTER")
  keys:SetFrameStrata("DIALOG")
  keys:SetPropagateKeyboardInput(true)
  keys:EnableKeyboard(true)
  keys.ready = true
  sync()
end

function Speak.Start()
  keys = CreateFrame("Frame", "ParleyKeys", UIParent)
  keys:Hide()
  Speak.keys = keys
  keys:SetScript("OnKeyDown", function(_, key)
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return end
    if QUIET[key] or boundToParley(key) then return end
    if #queue > 0 then Speak.Press() else ns.Cries.OnKey() end
  end)

  local ev = CreateFrame("Frame")
  Speak.events = ev
  for _, e in ipairs({ "CHAT_MSG_SAY", "CHAT_MSG_YELL", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_DEAD" }) do ev:RegisterEvent(e) end
  ev:SetScript("OnEvent", function(_, event, ...)
    if event == "CHAT_MSG_SAY" or event == "CHAT_MSG_YELL" then
      local text, author, tongue = ...
      heard(event, text, author, tongue, (select(11, ...)), (select(12, ...)))
    elseif event == "PLAYER_REGEN_ENABLED" then prepare()
    else Speak.Clear(); prepare() end
  end)
  -- stale lines, and words that never came back
  local tick = 0
  ev:SetScript("OnUpdate", function(_, dt)
    tick = tick + dt
    if tick < 0.5 then return end
    tick = 0
    if #queue == 0 and #awaiting == 0 then return end
    local n = #queue
    prune()
    if #queue ~= n then sync() end
  end)

  local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
  if add then add("CHAT_MSG_SAY", filter); add("CHAT_MSG_YELL", filter) end
  prepare()
end
