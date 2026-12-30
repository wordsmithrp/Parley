-- Parley: the tongue. Common sent one odd character at a time comes out on the Horde side as single letters.
-- Letter tables: 1 from PVPTaunt (its notes say checked on Forever), 2 from FactionTranslator. Written as byte codes.
local ADDON, ns = ...
local Tongue = {}
ns.Tongue = Tongue
Tongue.LANGUAGE = 7 -- Common

Tongue.TABLES = {
  { name = "PVPTaunt", gap = "\095", swap = { J = "G", Z = "S" }, letters = {
    A = "\052", -- 4 
    B = "\228\184\131", -- 七 
    C = "\194\162", -- ¢ 
    D = "\240\159\164\173", -- 🤭 
    E = "\048", -- 0 
    F = "\226\182\142", -- ⶎ 
    G = "\240\159\181\144", -- 🵐 
    H = "\229\133\173", -- 六 
    I = "\054", -- 6 
    K = "\195\141", -- Í 
    L = "\195\132", -- Ä 
    M = "\197\160", -- Š 
    N = "\226\130\172", -- € 
    O = "\240\157\159\152", -- 𝟘 
    P = "\195\158", -- Þ 
    Q = "\240\157\159\152\092", -- 𝟘\ 
    R = "\225\188\142", -- Ἆ 
    S = "\195\129", -- Á 
    T = "\195\135", -- Ç 
    U = "\051", -- 3 
    V = "\225\191\129", -- ῁ 
    W = "\226\128\161", -- ‡ 
    X = "\195\151", -- × 
    Y = "\194\165", -- ¥ 
  } },
  { name = "FactionTranslator", gap = "\195\160", swap = { C = "K", J = "G", P = "B", Q = "K", X = "KS", Z = "S" }, letters = {
    A = "\226\130\172", -- € 
    B = "\225\191\129", -- ῁ 
    D = "\240\159\181\144", -- 🵐 
    E = "\052", -- 4 
    F = "\225\188\142", -- Ἆ 
    G = "\240\159\159\176", -- 🟰 
    H = "\224\188\171", -- ༫ 
    I = "\048", -- 0 
    K = "\197\160", -- Š 
    L = "\226\182\142", -- ⶎ 
    M = "\195\132", -- Ä 
    N = "\240\159\164\173", -- 🤭 
    O = "\054", -- 6 
    R = "\226\128\161", -- ‡ 
    S = "\196\158", -- Ğ 
    T = "\240\159\187\130", -- 🻂 
    U = "\242\167\143\173", -- 򧏭 
    V = "\208\129", -- Ё 
    W = "\225\188\168", -- Ἠ 
    Y = "\051", -- 3 
  } },
}

local MAX = 255
local FOLD = {
  ["á"]="a",["à"]="a",["ä"]="a",["â"]="a",["é"]="e",["è"]="e",["ë"]="e",["ê"]="e",["í"]="i",["ï"]="i",["î"]="i",
  ["ó"]="o",["ò"]="o",["ö"]="o",["ô"]="o",["ú"]="u",["ù"]="u",["ü"]="u",["û"]="u",["ñ"]="n",["ç"]="c",
  ["’"]="",["‘"]="",["—"]=" ",["–"]=" ",["…"]=" ",
}
local ONES = { [0]="zero","one","two","three","four","five","six","seven","eight","nine","ten","eleven","twelve","thirteen",
  "fourteen","fifteen","sixteen","seventeen","eighteen","nineteen" }
local TENS = { [2]="twenty",[3]="thirty",[4]="forty",[5]="fifty",[6]="sixty",[7]="seventy",[8]="eighty",[9]="ninety" }

-- Digits stand for letters in the trick, so numbers go out as words.
local function number(s)
  local n = tonumber(s)
  if #s <= 2 and n < 20 then return " " .. ONES[n] .. " " end
  if #s == 2 then return " " .. TENS[math.floor(n / 10)] .. (n % 10 > 0 and " " .. ONES[n % 10] or "") .. " " end
  return " " .. s:gsub("%d", function(d) return ONES[tonumber(d)] .. " " end)
end

function Tongue.Table()
  return Tongue.TABLES[ns.db and ns.db.table or 1] or Tongue.TABLES[1]
end

-- Only letters and spaces survive; the rest can't be carried.
function Tongue.Clean(text)
  text = tostring(text or "")
  for k, v in pairs(FOLD) do text = text:gsub(k, v) end
  text = text:gsub("'", ""):gsub("%d+", number):gsub("[^%a]", " ")
  return (text:upper():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- One word: the characters to send, and the letters the Horde will read.
local function word(w, tab)
  local out, read = {}, {}
  for ch in w:gmatch("%a") do
    for c in (tab.swap[ch] or ch):gmatch("%a") do
      if tab.letters[c] then out[#out + 1] = tab.letters[c]; read[#read + 1] = c end
    end
  end
  return out, table.concat(read)
end

-- text -> parts, each { send = what goes to the game, read = what the Horde reads }, none over the chat limit.
function Tongue.Encode(text)
  local tab, parts = Tongue.Table(), {}
  local send, read = "", ""
  local function flush()
    if send ~= "" then parts[#parts + 1] = { send = send, read = read } end
    send, read = "", ""
  end
  for w in Tongue.Clean(text):gmatch("%S+") do
    local toks, seen = word(w, tab)
    local piece = table.concat(toks, " ")
    if #piece > MAX then -- one enormous word: cut it
      flush()
      for i, t in ipairs(toks) do
        if #send + #t + 1 > MAX then flush() end
        send = send == "" and t or send .. " " .. t
        read = read .. seen:sub(i, i)
      end
    elseif piece ~= "" then
      local gap = " " .. tab.gap .. " "
      if send ~= "" and #send + #gap + #piece > MAX then flush() end
      send = send == "" and piece or send .. gap .. piece
      read = read == "" and seen or read .. " " .. seen
    end
  end
  flush()
  return parts
end

-- A Horde player using the same trick arrives as "H E L L O _ T H E R E". Join it up; nil if it's ordinary speech.
local LOOKS = { ["¢"]="C",["|="]="F",["||="]="F",["\\/"]="V",["\\/\\/"]="W",["£"]="E",["$"]="S",["×"]="X",["¥"]="Y",["Þ"]="P",["C\\"]="Q",["O\\"]="Q" }
function Tongue.Decode(text)
  local out, single, all = {}, 0, 0
  for tok in tostring(text):gmatch("%S+") do
    all = all + 1
    if tok == "_" or tok:match("^[a-z]$") then out[#out + 1] = " "; single = single + 1
    elseif LOOKS[tok] then out[#out + 1] = LOOKS[tok]; single = single + 1
    elseif tok:match("^%u%u?%u?$") then out[#out + 1] = tok; if #tok == 1 then single = single + 1 end
    else out[#out + 1] = " " .. tok .. " " end
  end
  if all < 3 or single / all < 0.7 then return nil end
  local s = table.concat(out):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  return s:sub(1, 1) .. s:sub(2):lower()
end

-- An Alliance speaker near me using the trick arrives as raw characters. Read them back with whichever table
-- fits best; nil if it's ordinary speech. Works for anyone sending with either table, Parley or not.
local back
function Tongue.ReadAlly(text)
  if not back then
    back = {}
    for i, tab in ipairs(Tongue.TABLES) do
      back[i] = { [tab.gap] = " " }
      for k, v in pairs(tab.letters) do back[i][v] = k end
    end
  end
  local toks, odd = {}, false
  for tok in tostring(text):gsub("||", "|"):gmatch("%S+") do
    toks[#toks + 1] = tok
    if tok:byte(1) > 127 then odd = true end
  end
  if #toks < 2 or not odd then return nil end
  local best, hits = nil, 0
  for i, map in ipairs(back) do
    local n = 0
    for _, tok in ipairs(toks) do if map[tok] then n = n + 1 end end
    if n > hits then best, hits = i, n end
  end
  if not best or hits / #toks < 0.9 then return nil end
  local out = {}
  for i, tok in ipairs(toks) do out[i] = back[best][tok] or "" end
  local s = table.concat(out)
  return s:sub(1, 1) .. s:sub(2):lower()
end
