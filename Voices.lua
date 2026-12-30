-- Parley: the battle cries were written for Gorm. On any character who isn't a dwarf, the lines only he
-- could say are traded for ones that fit. Anything you've rewritten yourself is left alone.
local ADDON, ns = ...
ns.VOICE = {
  -- any fight
  ["I have been hit harder by doors!"] = "I have been hit harder by drill sergeants!",
  ["My beard has seen worse than you!"] = "My washing day has been worse than you!",
  ["You have picked the wrong dwarf!"] = "You have picked the wrong knight!",
  ["That's how it's done in Anvilmar!"] = "That's how it's done in the Order!",
  ["Anvilmar remembers how to fight!"] = "Stormwind remembers how to fight!",
  ["Khaz'goroth guide the hammer!"] = "Light guide the blow!",
  ["Stone does not bend!"] = "Faith does not bend!",
  ["I am older than this road and harder!"] = "I have walked harder roads than this!",
  ["Older than you think, and quicker!"] = "Stronger than you think, and quicker!",
  ["Do not let the grey fool you!"] = "Do not let the prayers fool you!",
  ["Grey in the beard, iron in the arm!"] = "Grace in the heart, iron in the arm!",
  ["I was fighting before you were born!"] = "I was trained for the likes of you!",
  ["Three wars, and I'm still here!"] = "Many have tried, and I'm still here!",
  ["My knees will hear about this tomorrow!"] = "My shoulder will hear about this tomorrow!",
  ["Mind the beard!"] = "Mind the hair!",
  ["Leave the beard out of this!"] = "Leave the hair out of this!",
  ["Steady, old dwarf, steady!"] = "Steady, girl, steady!",
  -- the Horde
  ["I fought your kind in three wars!"] = "I have faced your kind before!",
  ["I was at this before your warchief was born!"] = "Your warchief would have told you to turn back!",
  ["Tell your chieftain a dwarf said no!"] = "Tell your chieftain a knight said no!",
  -- demons
  ["Your fire is nothing to the forge!"] = "Your fire is nothing to the dawn!",
  ["You call that fire? I was raised by a forge!"] = "You call that fire? I carry the sun's own!",
  ["Hotter things than you have singed this beard!"] = "Hotter things than you have singed this cloak!",
  -- beasts
  ["Dwarf is tough eating!"] = "Plate is tough eating!",
  ["I have seen bigger in Dun Morogh!"] = "I have seen bigger in Elwynn!",
  ["The wolves of Dun Morogh would laugh at you!"] = "The wolves of Elwynn would laugh at you!",
  ["Bite the shield, not the dwarf!"] = "Bite the shield, not the knight!",
  -- Scarlets
  ["Too short for your crusade, am I?"] = "Too gentle for your crusade, am I?",
  ["Yes, a dwarf! The Light has no trouble with it!"] = "I wore no red to find the Light!",
  ["Titan-made and Light-kindled, and you call me unclean?"] = "The Light answers me, and you call me unclean?",
  ["The Light found me in the snow! It never asked my blood!"] = "The Light found me on the road! It never asked for blood!",
  ["I carve names in stone! I'd rather not carve yours!"] = "I pray for names on stones! I'd rather not pray for yours!",
  ["They call me the Wordsmith! Mind the books!"] = "I mean to borrow some of these! Mind the books!",
  ["Is this what you train for? Old dwarves?"] = "Is this what you train for? One knight?",
  ["I've stood at hotter forges than this!"] = "I've stood on hotter fields than this!",
  ["Ironforge would melt this lot down for ploughs!"] = "Westfall would melt this lot down for ploughs!",
  ["I am High Clerist of Mara's Order, and I call this heresy!"] = "I am a daughter of Mara's Order, and I call this heresy!",
  -- dragonkin, elementals, giants
  ["Fire? I am a dwarf!"] = "Fire? I brought a shield!",
  ["Old one, I have beard enough to match you!"] = "Old one, I have faith enough to match you!",
  ["Stone knows its own!"] = "The Light goes deeper than stone!",
  ["I was carved from better rock!"] = "I stand on better rock!",
  ["I have quarried harder than you!"] = "I have marched over harder than you!",
  ["The mountain does not mind the wind!"] = "The chapel does not mind the wind!",
  ["I only need to reach the knees!"] = "I only need the knees!",
  ["Pick on someone my size!"] = "Pick on someone your size!",
  ["A dwarf has felled taller!"] = "Faith has felled taller!",
  -- badly hurt
  ["Get up, old dwarf!"] = "Get up, girl! Get up!",
  ["Tell Anvilmar I held!"] = "Tell the Order I held!",
}
local HERS = {
  ["A knight keeps his word!"] = "A knight keeps her word!",
  ["A knight keeps his ground!"] = "A knight keeps her ground!",
}
local HIS = {
  ["I am a daughter of Mara's Order, and I call this heresy!"] = "I am a son of Mara's Order, and I call this heresy!",
  ["Steady, girl, steady!"] = "Steady, lad, steady!",
  ["Get up, girl! Get up!"] = "Get up, lad! Get up!",
}

function ns.IsDwarf()
  local ok, _, file = pcall(UnitRace, "player")
  return ok and not ns.IsSecret(file) and file == "Dwarf"
end

-- Once, at login, before any cry is read.
function ns.FitVoice()
  if ns.IsDwarf() then return end
  local more = ns.Ask(UnitSex, "player") == 3 and HERS or HIS
  for _, g in ipairs(ns.BARKS) do
    g.text = g.text:gsub("[^\n]+", function(l) l = ns.VOICE[l] or l; return more[l] or l end)
  end
end
