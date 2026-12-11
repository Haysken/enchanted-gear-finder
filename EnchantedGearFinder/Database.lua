local _, ns = ...

local Compat = ns.Compat
local Database = {}
ns.Database = Database

local DB_VERSION = 2

-- Complete verified Classic + WoW Forever (1.60.1) permanent enchant catalog
-- (enchantId -> display text, recipe name, and slot hint).
-- Live tooltip scanning enriches localized wording and automatically learns any
-- newly introduced WoW Forever custom enchants at runtime.
local BUILTIN_ENCHANTS = {
    -- Armor Kits, Scopes, Chains, Spikes & Utility
    [15]   = { name = "Stamina +1 and Armor +8", recipe = "Light Armor Kit", slotHint = "Chest/Hands/Legs/Feet" },
    [24]   = { name = "Intellect +2", recipe = "Enchant Chest - Minor Intellect", slotHint = "Chest" },
    [30]   = { name = "Scope (+1 Damage)", recipe = "Crude Scope", slotHint = "Ranged" },
    [32]   = { name = "Scope (+2 Damage)", recipe = "Standard Scope", slotHint = "Ranged" },
    [33]   = { name = "Scope (+3 Damage)", recipe = "Accurate Scope", slotHint = "Ranged" },
    [34]   = { name = "Counterweight +3% Attack Speed", recipe = "Weapon Counterweight", slotHint = "2H Weapon" },
    [36]   = { name = "Enchant: Fiery Blaze", recipe = "Enchant: Fiery Blaze", slotHint = "Weapon" },
    [37]   = { name = "Weapon Chain - Immune Disarm", recipe = "Weapon Chain", slotHint = "Weapon" },
    [41]   = { name = "Stamina +2", recipe = "Enchant Bracer/Chest - Inferior Stamina", slotHint = "Chest/Wrist" },
    [43]   = { name = "Iron Spike (8-12)", recipe = "Iron Shield Spike", slotHint = "Shield" },
    [44]   = { name = "Minor Absorption", recipe = "Enchant Chest - Minor Absorption", slotHint = "Chest" },
    [63]   = { name = "Lesser Absorption", recipe = "Enchant Chest - Lesser Absorption", slotHint = "Chest" },
    [65]   = { name = "+2 All Resistances", recipe = "Enchant Cloak - Minor Resistance", slotHint = "Back" },
    [66]   = { name = "Stamina +3", recipe = "Enchant Bracer/Boots/Shield - Minor Stamina", slotHint = "Wrist/Feet/Shield" },
    [241]  = { name = "Weapon Damage +2", recipe = "Enchant Weapon - Lesser Striking", slotHint = "Weapon" },
    [242]  = { name = "Stamina +3", recipe = "Enchant Chest - Lesser Stamina", slotHint = "Chest" },
    [243]  = { name = "Spirit +3", recipe = "Enchant Bracer - Minor Spirit", slotHint = "Wrist" },
    [246]  = { name = "Intellect +3", recipe = "Enchant Chest/Bracer - Lesser Intellect", slotHint = "Chest/Wrist" },
    [247]  = { name = "Agility +3", recipe = "Enchant Bracer/Boots/Cloak - Minor Agility", slotHint = "Back/Feet/Wrist" },
    [248]  = { name = "Strength +3", recipe = "Enchant Bracer - Minor Strength", slotHint = "Wrist" },
    [249]  = { name = "Beastslaying +2", recipe = "Enchant Weapon - Minor Beastslayer", slotHint = "Weapon" },
    [250]  = { name = "Weapon Damage +1", recipe = "Enchant Weapon - Minor Striking", slotHint = "Weapon" },
    [254]  = { name = "Stamina +4", recipe = "Enchant Chest/Bracer/Boots - Stamina", slotHint = "Chest/Wrist/Feet" },
    [255]  = { name = "Spirit +3", recipe = "Enchant Shield - Lesser Spirit", slotHint = "Shield" },
    [256]  = { name = "+10 Fire Resistance", recipe = "Enchant Cloak - Lesser Fire Resistance", slotHint = "Back" },
    [463]  = { name = "Mithril Spike (16-20)", recipe = "Mithril Shield Spike", slotHint = "Shield" },
    [464]  = { name = "Mithril Spurs", recipe = "Mithril Spurs", slotHint = "Feet" },
    [663]  = { name = "Scope (+5 Damage)", recipe = "Deadly Scope", slotHint = "Ranged" },
    [664]  = { name = "Scope (+7 Damage)", recipe = "Sniper Scope", slotHint = "Ranged" },
    [723]  = { name = "Intellect +5", recipe = "Enchant 2H Weapon - Lesser Intellect", slotHint = "2H Weapon" },
    [744]  = { name = "Armor +20", recipe = "Enchant Cloak - Lesser Protection", slotHint = "Back" },
    [783]  = { name = "Armor +10", recipe = "Enchant Cloak - Minor Protection", slotHint = "Back" },
    [803]  = { name = "Fiery Weapon", recipe = "Enchant Weapon - Fiery Weapon", slotHint = "Weapon" },
    [804]  = { name = "+10 Shadow Resistance", recipe = "Enchant Cloak - Lesser Shadow Resistance", slotHint = "Back" },
    [805]  = { name = "Weapon Damage +4", recipe = "Enchant Weapon - Greater Striking / 2H Minor Impact", slotHint = "Weapon" },
    [823]  = { name = "Strength +4", recipe = "Enchant Bracer - Lesser Strength", slotHint = "Wrist" },
    [843]  = { name = "Intellect +4", recipe = "Enchant Chest - Intellect", slotHint = "Chest" },
    [844]  = { name = "Mining +2", recipe = "Enchant Gloves - Mining", slotHint = "Hands" },
    [845]  = { name = "Herbalism +2", recipe = "Enchant Gloves - Herbalism", slotHint = "Hands" },
    [846]  = { name = "Fishing +2", recipe = "Enchant Gloves - Fishing", slotHint = "Hands" },
    [847]  = { name = "All Stats +1", recipe = "Enchant Chest - Minor Stats", slotHint = "Chest" },
    [848]  = { name = "Armor +30", recipe = "Enchant Cloak/Shield - Defense", slotHint = "Back/Shield" },
    [849]  = { name = "Agility +3", recipe = "Enchant Cloak - Lesser Agility", slotHint = "Back" },
    [850]  = { name = "Stamina +6", recipe = "Enchant Chest - Greater Stamina", slotHint = "Chest" },
    [851]  = { name = "Spirit +5", recipe = "Enchant Bracer/Boots/Shield - Spirit", slotHint = "Wrist/Feet/Shield" },
    [852]  = { name = "Stamina +5", recipe = "Enchant Bracer/Boots/Shield - Stamina", slotHint = "Wrist/Feet/Shield" },
    [853]  = { name = "Beastslaying +6", recipe = "Enchant Weapon - Lesser Beastslayer", slotHint = "Weapon" },
    [854]  = { name = "Elemental Slayer +6", recipe = "Enchant Weapon - Lesser Elemental Slayer", slotHint = "Weapon" },
    [856]  = { name = "Strength +5", recipe = "Enchant Bracer/Necklace - Strength", slotHint = "Wrist/Neck" },
    [857]  = { name = "Intellect +6", recipe = "Enchant Chest - Greater Intellect", slotHint = "Chest" },
    [863]  = { name = "Blocking +2%", recipe = "Enchant Shield - Lesser Block", slotHint = "Shield" },
    [865]  = { name = "Skinning +5", recipe = "Enchant Gloves - Skinning", slotHint = "Hands" },
    [866]  = { name = "All Stats +2", recipe = "Enchant Chest - Lesser Stats", slotHint = "Chest" },
    [884]  = { name = "Armor +60", recipe = "Enchant Cloak - Greater Defense", slotHint = "Back" },
    [903]  = { name = "+3 All Resistances", recipe = "Enchant Cloak - Resistance", slotHint = "Back" },
    [904]  = { name = "Agility +5", recipe = "Enchant Bracer/Boots/Necklace - Agility", slotHint = "Wrist/Feet/Neck" },
    [905]  = { name = "Intellect +5", recipe = "Enchant Bracer - Intellect", slotHint = "Wrist" },
    [906]  = { name = "Mining +5", recipe = "Enchant Gloves - Advanced Mining", slotHint = "Hands" },
    [907]  = { name = "Spirit +7", recipe = "Enchant Bracer/Shield - Greater Spirit", slotHint = "Wrist/Shield" },
    [908]  = { name = "Stamina +8", recipe = "Enchant Chest - Superior Stamina", slotHint = "Chest" },
    [909]  = { name = "Herbalism +5", recipe = "Enchant Gloves - Advanced Herbalism", slotHint = "Hands" },
    [911]  = { name = "Minor Speed Increase", recipe = "Enchant Boots - Minor Speed", slotHint = "Feet" },
    [912]  = { name = "Demonslaying", recipe = "Enchant Weapon - Demonslaying", slotHint = "Weapon" },
    [913]  = { name = "Intellect +8", recipe = "Enchant Chest - Superior Intellect", slotHint = "Chest" },
    [923]  = { name = "Defense +7", recipe = "Enchant Bracer - Deflection", slotHint = "Wrist" },
    [924]  = { name = "Defense +3", recipe = "Enchant Bracer - Minor Deflect", slotHint = "Wrist" },
    [925]  = { name = "Defense +5", recipe = "Enchant Bracer/Necklace - Deflection", slotHint = "Wrist/Neck" },
    [926]  = { name = "+8 Frost Resistance", recipe = "Enchant Shield - Frost Resistance", slotHint = "Shield" },
    [927]  = { name = "Strength +7", recipe = "Enchant Gloves/Bracer - Strength", slotHint = "Hands/Wrist" },
    [928]  = { name = "All Stats +3", recipe = "Enchant Chest - Stats", slotHint = "Chest" },
    [929]  = { name = "Stamina +7", recipe = "Enchant Bracer/Boots/Shield - Greater Stamina", slotHint = "Wrist/Feet/Shield" },
    [930]  = { name = "Minor Mount Speed Increase", recipe = "Enchant Gloves - Riding Skill", slotHint = "Hands" },
    [931]  = { name = "Haste +1%", recipe = "Enchant Gloves - Minor Haste", slotHint = "Hands" },
    [943]  = { name = "Weapon Damage +3", recipe = "Enchant Weapon - Striking", slotHint = "Weapon" },
    [963]  = { name = "Weapon Damage +7", recipe = "Enchant 2H Weapon - Greater Impact", slotHint = "2H Weapon" },

    -- Librams / Arcanums & Thorium Spike
    [1483] = { name = "Mana +150", recipe = "Libram of Rumination", slotHint = "Head/Legs" },
    [1503] = { name = "HP +100", recipe = "Libram of Constitution", slotHint = "Head/Legs" },
    [1504] = { name = "Armor +125", recipe = "Libram of Tenacity", slotHint = "Head/Legs" },
    [1505] = { name = "+20 Fire Resistance", recipe = "Libram of Resilience", slotHint = "Head/Legs" },
    [1506] = { name = "Strength +8", recipe = "Libram of Voracity (Strength)", slotHint = "Head/Legs" },
    [1507] = { name = "Stamina +8", recipe = "Libram of Voracity (Stamina)", slotHint = "Head/Legs" },
    [1508] = { name = "Agility +8", recipe = "Libram of Voracity (Agility)", slotHint = "Head/Legs" },
    [1509] = { name = "Intellect +8", recipe = "Libram of Voracity (Intellect)", slotHint = "Head/Legs" },
    [1510] = { name = "Spirit +8", recipe = "Libram of Voracity (Spirit)", slotHint = "Head/Legs" },
    [1704] = { name = "Thorium Spike (20-30)", recipe = "Thorium Shield Spike", slotHint = "Shield" },

    -- Classic High-Level Enchants
    [1883] = { name = "Intellect +7", recipe = "Enchant Bracer - Greater Intellect", slotHint = "Wrist" },
    [1884] = { name = "Spirit +9", recipe = "Enchant Bracer - Superior Spirit", slotHint = "Wrist" },
    [1885] = { name = "Strength +9", recipe = "Enchant Bracer - Superior Strength", slotHint = "Wrist" },
    [1886] = { name = "Stamina +9", recipe = "Enchant Bracer/Shield - Superior Stamina", slotHint = "Wrist/Shield" },
    [1887] = { name = "Agility +7", recipe = "Enchant Gloves/Boots/Bracer - Greater Agility", slotHint = "Hands/Feet/Wrist" },
    [1888] = { name = "+5 All Resistances", recipe = "Enchant Cloak - Greater Resistance", slotHint = "Back" },
    [1889] = { name = "Armor +70", recipe = "Enchant Cloak - Superior Defense", slotHint = "Back" },
    [1890] = { name = "Spirit +9", recipe = "Enchant Shield - Superior Spirit", slotHint = "Shield" },
    [1891] = { name = "All Stats +4", recipe = "Enchant Chest - Greater Stats", slotHint = "Chest" },
    [1892] = { name = "+10 Stamina", recipe = "Enchant Chest - Major Stamina", slotHint = "Chest" },
    [1893] = { name = "Intellect +10", recipe = "Enchant Chest - Major Intellect", slotHint = "Chest" },
    [1894] = { name = "Icy Weapon", recipe = "Enchant Weapon - Icy Chill", slotHint = "Weapon" },
    [1896] = { name = "Weapon Damage +9", recipe = "Enchant 2H Weapon - Superior Impact", slotHint = "2H Weapon" },
    [1897] = { name = "Weapon Damage +5", recipe = "Enchant Weapon - Superior Striking", slotHint = "Weapon" },
    [1898] = { name = "Lifestealing", recipe = "Enchant Weapon - Lifestealing", slotHint = "Weapon" },
    [1899] = { name = "Unholy Weapon", recipe = "Enchant Weapon - Unholy Weapon", slotHint = "Weapon" },
    [1900] = { name = "Crusader", recipe = "Enchant Weapon - Crusader", slotHint = "Weapon" },
    [1901] = { name = "Intellect +9", recipe = "Enchant Bracer - Superior Intellect", slotHint = "Wrist" },
    [1903] = { name = "Spirit +9", recipe = "Enchant 2H Weapon - Major Spirit", slotHint = "2H Weapon" },
    [1904] = { name = "Intellect +9", recipe = "Enchant 2H Weapon - Major Intellect", slotHint = "2H Weapon" },

    -- Classic Reputation, Dire Maul, Argent Dawn & Raid Enchants
    [2443] = { name = "Frost Spell Damage +15", recipe = "Enchant Weapon - Winter's Might", slotHint = "Weapon" },
    [2463] = { name = "+12 Fire Resistance", recipe = "Enchant Cloak - Fire Resistance", slotHint = "Back" },
    [2483] = { name = "+5 Fire Resistance", recipe = "Flame Mantle of the Dawn", slotHint = "Shoulder" },
    [2484] = { name = "+5 Frost Resistance", recipe = "Frost Mantle of the Dawn", slotHint = "Shoulder" },
    [2485] = { name = "+5 Arcane Resistance", recipe = "Arcane Mantle of the Dawn", slotHint = "Shoulder" },
    [2486] = { name = "+5 Nature Resistance", recipe = "Nature Mantle of the Dawn", slotHint = "Shoulder" },
    [2487] = { name = "+5 Shadow Resistance", recipe = "Shadow Mantle of the Dawn", slotHint = "Shoulder" },
    [2488] = { name = "+5 All Resistances", recipe = "Chromatic Mantle of the Dawn", slotHint = "Shoulder" },
    [2503] = { name = "Defense +3", recipe = "Enchant Bracer - Superior Defense", slotHint = "Wrist" },
    [2504] = { name = "+30 Spell Power", recipe = "Enchant Weapon - Spell Power", slotHint = "Weapon" },
    [2505] = { name = "+55 Healing Spells", recipe = "Enchant Weapon - Healing Power", slotHint = "Weapon" },
    [2523] = { name = "Biznicks 247x128 Accurascope", recipe = "Biznicks 247x128 Accurascope", slotHint = "Ranged" },
    [2543] = { name = "Attack Speed +1%", recipe = "Arcanum of Rapidity", slotHint = "Head/Legs" },
    [2544] = { name = "Healing and Spell Damage +8", recipe = "Arcanum of Focus", slotHint = "Head/Legs" },
    [2545] = { name = "Dodge +1%", recipe = "Arcanum of Protection", slotHint = "Head/Legs" },
    [2563] = { name = "Strength +15", recipe = "Enchant Weapon/Gloves - Strength", slotHint = "Weapon/Hands" },
    [2564] = { name = "Agility +15", recipe = "Enchant Weapon - Agility", slotHint = "Weapon" },
    [2565] = { name = "Mana Regen 4 per 5 sec.", recipe = "Enchant Bracer - Mana Regeneration", slotHint = "Wrist" },
    [2566] = { name = "Healing Spells +24", recipe = "Enchant Bracer - Healing Power", slotHint = "Wrist" },
    [2567] = { name = "Spirit +22", recipe = "Enchant Weapon - Mighty Spirit", slotHint = "Weapon" },
    [2568] = { name = "Intellect +22", recipe = "Enchant Weapon - Mighty Intellect", slotHint = "Weapon" },
    [2613] = { name = "Threat +2%", recipe = "Enchant Gloves - Threat", slotHint = "Hands" },
    [2614] = { name = "Shadow Damage +20", recipe = "Enchant Gloves - Shadow Power", slotHint = "Hands" },
    [2615] = { name = "Frost Damage +20", recipe = "Enchant Gloves - Frost Power", slotHint = "Hands" },
    [2616] = { name = "Fire Damage +20", recipe = "Enchant Gloves - Fire Power", slotHint = "Hands" },
    [2617] = { name = "Healing Spells +30", recipe = "Enchant Gloves - Healing Power", slotHint = "Hands" },
    [2618] = { name = "Agility +15", recipe = "Enchant 2H Weapon - Lesser Agility", slotHint = "2H Weapon" },
    [2619] = { name = "+15 Fire Resistance", recipe = "Enchant Cloak - Greater Fire Resistance", slotHint = "Back" },
    [2620] = { name = "+15 Nature Resistance", recipe = "Enchant Cloak - Greater Nature Resistance", slotHint = "Back" },
    [2621] = { name = "Subtlety (2% Reduced Threat)", recipe = "Enchant Cloak - Subtlety", slotHint = "Back" },
    [2622] = { name = "Dodge +1%", recipe = "Enchant Cloak - Dodge", slotHint = "Back" },
    [2646] = { name = "Agility +25", recipe = "Enchant 2H Weapon - Agility", slotHint = "2H Weapon" },

    -- WoW Forever Custom & Expanded Enchants (1.60.1)
    [7210] = { name = "Dismantle", recipe = "Enchant Weapon - Dismantle", slotHint = "Weapon" },
    [7223] = { name = "Retricutioner", recipe = "Enchant Chest - Retricutioner", slotHint = "Chest" },
    [7603] = { name = "Law of Nature", recipe = "Enchant Shield - Law of Nature", slotHint = "Shield" },
    [7646] = { name = "Holy Damage +20", recipe = "Enchant Gloves - Holy Power", slotHint = "Hands" },
    [7647] = { name = "Arcane Damage +20", recipe = "Enchant Gloves - Arcane Power", slotHint = "Hands" },
    [7656] = { name = "+9 Agility", recipe = "Enchant Bracer - Superior Agility", slotHint = "Wrist" },
    [7659] = { name = "+9 Intellect", recipe = "Enchant Off-Hand - Superior Intellect", slotHint = "Off-Hand" },
    [7660] = { name = "+12 Spirit", recipe = "Enchant Off-Hand - Excellent Spirit", slotHint = "Off-Hand" },
    [7661] = { name = "+6 Intellect and +5 Spirit", recipe = "Enchant Off-Hand - Wisdom", slotHint = "Off-Hand" },
    [7662] = { name = "+65 Spell Power", recipe = "Enchant 2H Weapon - Spellblasting", slotHint = "2H Weapon" },
    [7663] = { name = "+12 Stamina", recipe = "Enchant Shield - Excellent Stamina", slotHint = "Shield" },
    [7664] = { name = "+1% Critical Strike Chance", recipe = "Enchant Shield - Critical Strike", slotHint = "Shield" },
    [7665] = { name = "+16 Spell Power", recipe = "Enchant Bracer - Greater Spellpower", slotHint = "Wrist" },
    [7667] = { name = "+5 Agility", recipe = "Enchant Cloak - Agility", slotHint = "Back" },
    [8203] = { name = "Spirit +4", recipe = "Enchant Bracer/Boots - Lesser Spirit", slotHint = "Wrist/Feet" },
    [8204] = { name = "Agility +4", recipe = "Enchant Bracer/Boots - Lesser Agility", slotHint = "Wrist/Feet" },
    [8205] = { name = "Weapon Damage +6", recipe = "Enchant 2H Weapon - Impact", slotHint = "2H Weapon" },
    [8206] = { name = "Agility +10", recipe = "Enchant Gloves - Greater Agility", slotHint = "Hands" },
    [8207] = { name = "Strength +10", recipe = "Enchant Gloves - Greater Strength", slotHint = "Hands" },
    [8208] = { name = "Healing Spells +8, Damage Spells +3", recipe = "Enchant Bracer - Minor Healing Power", slotHint = "Wrist" },
    [8209] = { name = "Healing Spells +16, Damage Spells +6", recipe = "Enchant Bracer - Lesser Healing Power", slotHint = "Wrist" },
    [8210] = { name = "Skinning +10", recipe = "Enchant Gloves - Advanced Skinning", slotHint = "Hands" },
    [8211] = { name = "Spell Power +55", recipe = "Enchant 2H Weapon - Mighty Spell Power", slotHint = "2H Weapon" },
    [8212] = { name = "Healing Spells +100, Damage Spells +34", recipe = "Enchant 2H Weapon - Mighty Healing Power", slotHint = "2H Weapon" },
    [8213] = { name = "Nature Damage +20", recipe = "Enchant Gloves - Natural Power", slotHint = "Hands" },
    [8214] = { name = "Defense +9", recipe = "Enchant Bracer - Superior Deflection", slotHint = "Wrist" },
    [8215] = { name = "Strength +25", recipe = "Enchant 2H Weapon - Strength", slotHint = "2H Weapon" },
    [8216] = { name = "Insight", recipe = "Enchant Weapon - Insight", slotHint = "Weapon" },
    [8217] = { name = "Revelation", recipe = "Enchant Weapon - Revelation", slotHint = "Weapon" },
    [8218] = { name = "+6 Spell Power", recipe = "Enchant Necklace - Spell Power", slotHint = "Neck" },
    [8219] = { name = "Healing Spells +11, Damage Spells +4", recipe = "Enchant Necklace - Healing Power", slotHint = "Neck" },
    [8220] = { name = "Absorption", recipe = "Enchant Chest - Absorption", slotHint = "Chest" },
    [8481] = { name = "Stamina +2 and Armor +16", recipe = "Medium Armor Kit", slotHint = "Chest/Hands/Legs/Feet" },
    [8482] = { name = "Spell Power +2 and Armor +16", recipe = "Mystic Medium Armor Kit", slotHint = "Chest/Hands/Legs/Feet" },
    [8483] = { name = "Attack Power +4 and Armor +16", recipe = "Forceful Medium Armor Kit", slotHint = "Chest/Hands/Legs/Feet" },
    [8484] = { name = "Stamina +3 and Armor +24", recipe = "Heavy Armor Kit", slotHint = "Chest/Hands/Legs/Feet" },
    [8485] = { name = "Spell Power +4 and Armor +24", recipe = "Mystic Heavy Armor Kit", slotHint = "Chest/Hands/Legs/Feet" },
    [8486] = { name = "Attack Power +6 and Armor +24", recipe = "Forceful Heavy Armor Kit", slotHint = "Chest/Hands/Legs/Feet" },
    [8487] = { name = "Stamina +4 and Armor +32", recipe = "Thick Armor Kit", slotHint = "Chest/Hands/Legs/Feet" },
    [8488] = { name = "Attack Power +8 and Armor +32", recipe = "Forceful Thick Armor Kit", slotHint = "Chest/Hands/Legs/Feet" },
    [8489] = { name = "Spell Power +5 and Armor +32", recipe = "Mystic Thick Armor Kit", slotHint = "Chest/Hands/Legs/Feet" },
    [8490] = { name = "Stamina +5 and Armor +40", recipe = "Rugged Armor Kit", slotHint = "Chest/Hands/Legs/Feet" },
    [8491] = { name = "Attack Power +10 and Armor +40", recipe = "Forceful Rugged Armor Kit", slotHint = "Chest/Hands/Legs/Feet" },
    [8492] = { name = "Spell Power +6 and Armor +40", recipe = "Mystic Rugged Armor Kit", slotHint = "Chest/Hands/Legs/Feet" },
    [8695] = { name = "Lotus Claw", recipe = "Enchant Gloves - Lotus Claw", slotHint = "Hands" },
    [8721] = { name = "Recovery", recipe = "Enchant Weapon - Recovery", slotHint = "Weapon" },
    [8726] = { name = "Luminarian's Binding", recipe = "Arcanum of Binding", slotHint = "Weapon" },
    [8734] = { name = "Intellect +3", recipe = "Enchant Bracer - Lesser Intellect", slotHint = "Wrist" },
    [8737] = { name = "Speed Increase", recipe = "Enchant Boots - Speed", slotHint = "Feet" },
}

local DEFAULT_SETTINGS = {
    theme = "classic",
    scanMode = "turbo",
    soundOnFinish = true,
    soundOnTargetMatch = false,
    onlyBuyout = false,
    minQuality = 0,
    minLevel = 0,
    maxLevel = 60,
    maxBuyoutGold = 0,
    sortColumn = "buyout",
    sortAscending = true,
    autoLearnEnchants = true,
    autoCaptureReplicate = true,
    lastReplicateAt = 0,
    debug = false,
}

Database.BUILTIN_ENCHANTS = BUILTIN_ENCHANTS
Database.DEFAULT_SETTINGS = DEFAULT_SETTINGS

local function normalizeEnchantId(enchantId)
    local id = Compat.SafeNumber(tonumber(enchantId))
    if not id then
        return nil
    end
    id = math.floor(id)
    if id <= 0 then
        return nil
    end
    return id
end

local function sanitizeLearnedTable(tbl)
    if type(tbl) ~= "table" then
        return {}
    end
    local clean = {}
    for rawKey, entry in pairs(tbl) do
        local id = normalizeEnchantId(rawKey)
        if id and type(entry) == "table" then
            local name = Compat.CleanText(entry.name)
            if name ~= "" then
                clean[id] = {
                    name = name,
                    firstSeen = Compat.SafeNumber(entry.firstSeen) or Compat.Now(),
                    lastSeen = Compat.SafeNumber(entry.lastSeen) or Compat.Now(),
                    seenCount = math.max(1, math.floor(Compat.SafeNumber(entry.seenCount) or 1)),
                    source = Compat.SafeString(entry.source) or "tooltip",
                    locale = Compat.SafeString(entry.locale) or Compat.GetLocale(),
                }
            end
        end
    end
    return clean
end

local function sanitizeFavoritesTable(tbl)
    if type(tbl) ~= "table" then
        return {}
    end
    local clean = {}
    for rawKey, enabled in pairs(tbl) do
        local id = normalizeEnchantId(rawKey)
        if id and enabled == true then
            clean[id] = true
        end
    end
    return clean
end

local function sanitizePresets(tbl)
    if type(tbl) ~= "table" then
        return {}
    end
    local clean = {}
    for name, preset in pairs(tbl) do
        local cleanName = Compat.CleanText(name)
        if cleanName ~= "" and type(preset) == "table" then
            clean[cleanName] = preset
        end
    end
    return clean
end

function Database:Init()
    if type(EnchantedGearFinderDB) ~= "table" then
        EnchantedGearFinderDB = {}
    end
    local db = EnchantedGearFinderDB

    db.version = DB_VERSION

    if type(db.settings) ~= "table" then
        db.settings = {}
    end
    for key, defaultValue in pairs(DEFAULT_SETTINGS) do
        if type(db.settings[key]) ~= type(defaultValue) then
            db.settings[key] = defaultValue
        end
    end

    db.learnedEnchants = sanitizeLearnedTable(db.learnedEnchants)
    db.favoriteEnchants = sanitizeFavoritesTable(db.favoriteEnchants)
    db.presets = sanitizePresets(db.presets)

    if type(db.ui) ~= "table" then
        db.ui = {}
    end
    if type(db.lastSnapshot) ~= "table" then
        db.lastSnapshot = nil
    end

    self.db = db
    self.sessionNew = {}
    return db
end

function Database:EnsureInit()
    if not self.db then
        self:Init()
    end
    return self.db
end

function Database:GetSetting(key)
    local db = self:EnsureInit()
    local val = db.settings[key]
    if val == nil then
        return DEFAULT_SETTINGS[key]
    end
    return val
end

function Database:SetSetting(key, value)
    local db = self:EnsureInit()
    local defaultValue = DEFAULT_SETTINGS[key]
    if defaultValue ~= nil and type(value) ~= type(defaultValue) then
        return false
    end
    db.settings[key] = value
    return true
end

function Database:GetBuiltinEnchant(enchantId)
    local id = normalizeEnchantId(enchantId)
    if not id then
        return nil
    end
    return BUILTIN_ENCHANTS[id]
end

function Database:GetLearnedEnchant(enchantId)
    local db = self:EnsureInit()
    local id = normalizeEnchantId(enchantId)
    if not id then
        return nil
    end
    return db.learnedEnchants[id]
end

function Database:IsSessionNew(enchantId)
    local id = normalizeEnchantId(enchantId)
    return id ~= nil and self.sessionNew and self.sessionNew[id] == true or false
end

function Database:IsFavoriteEnchant(enchantId)
    local db = self:EnsureInit()
    local id = normalizeEnchantId(enchantId)
    return id ~= nil and db.favoriteEnchants[id] == true or false
end

function Database:ToggleFavoriteEnchant(enchantId)
    local db = self:EnsureInit()
    local id = normalizeEnchantId(enchantId)
    if not id then
        return false
    end
    if db.favoriteEnchants[id] then
        db.favoriteEnchants[id] = nil
        return false
    end
    db.favoriteEnchants[id] = true
    return true
end

function Database:RecordLearnedEnchant(enchantId, rawName, source)
    local db = self:EnsureInit()
    local id = normalizeEnchantId(enchantId)
    local name = Compat.CleanText(rawName)
    if not id or name == "" then
        return nil, false
    end

    local now = Compat.Now()
    local existing = db.learnedEnchants[id]
    local isBuiltin = BUILTIN_ENCHANTS[id] ~= nil
    local wasNewlyDiscovered = false

    if existing then
        existing.name = name
        existing.lastSeen = now
        existing.seenCount = (Compat.SafeNumber(existing.seenCount) or 0) + 1
        existing.locale = Compat.GetLocale()
        if source then
            existing.source = source
        end
        return existing, false
    end

    local entry = {
        name = name,
        firstSeen = now,
        lastSeen = now,
        seenCount = 1,
        source = source or "tooltip",
        locale = Compat.GetLocale(),
    }
    db.learnedEnchants[id] = entry

    if not isBuiltin then
        self.sessionNew[id] = true
        wasNewlyDiscovered = true
    end

    return entry, wasNewlyDiscovered
end

function Database:GetEnchantInfo(enchantId)
    local id = normalizeEnchantId(enchantId)
    if not id then
        return nil
    end
    local builtin = self:GetBuiltinEnchant(id)
    local learned = self:GetLearnedEnchant(id)
    if not builtin and not learned then
        return nil
    end

    local displayName = (learned and learned.name) or (builtin and builtin.name)
    return {
        id = id,
        name = displayName,
        builtinName = builtin and builtin.name or nil,
        recipeName = builtin and builtin.recipe or nil,
        learnedName = learned and learned.name or nil,
        slotHint = builtin and builtin.slotHint or nil,
        isBuiltin = builtin ~= nil,
        isLearned = learned ~= nil,
        isCustom = (learned ~= nil) and (builtin == nil),
        isNew = self:IsSessionNew(id),
        isFavorite = self:IsFavoriteEnchant(id),
        seenCount = learned and learned.seenCount or 0,
    }
end

function Database:GetAllEnchants()
    local db = self:EnsureInit()
    local seen = {}
    local list = {}

    for id in pairs(BUILTIN_ENCHANTS) do
        seen[id] = true
        list[#list + 1] = self:GetEnchantInfo(id)
    end
    for id in pairs(db.learnedEnchants) do
        if not seen[id] then
            seen[id] = true
            list[#list + 1] = self:GetEnchantInfo(id)
        end
    end

    table.sort(list, function(a, b)
        if a.isFavorite ~= b.isFavorite then
            return a.isFavorite == true
        end
        if a.isNew ~= b.isNew then
            return a.isNew == true
        end
        local an, bn = a.name:lower(), b.name:lower()
        if an ~= bn then
            return an < bn
        end
        return a.id < b.id
    end)

    return list
end

function Database:GetCatalogStats()
    local db = self:EnsureInit()
    local builtinCount = 0
    local learnedCount = 0
    local customLearnedCount = 0
    local sessionNewCount = 0
    local favoriteCount = 0
    local presetCount = 0

    for _ in pairs(BUILTIN_ENCHANTS) do
        builtinCount = builtinCount + 1
    end
    for id in pairs(db.learnedEnchants) do
        learnedCount = learnedCount + 1
        if not BUILTIN_ENCHANTS[id] then
            customLearnedCount = customLearnedCount + 1
        end
    end
    for _ in pairs(self.sessionNew or {}) do
        sessionNewCount = sessionNewCount + 1
    end
    for _ in pairs(db.favoriteEnchants) do
        favoriteCount = favoriteCount + 1
    end
    for _ in pairs(db.presets) do
        presetCount = presetCount + 1
    end

    return {
        builtinCount = builtinCount,
        learnedCount = learnedCount,
        customLearnedCount = customLearnedCount,
        totalUniqueCount = builtinCount + customLearnedCount,
        sessionNewCount = sessionNewCount,
        favoriteCount = favoriteCount,
        presetCount = presetCount,
    }
end

function Database:SavePreset(name, filters)
    local db = self:EnsureInit()
    local cleanName = Compat.CleanText(name)
    if cleanName == "" or type(filters) ~= "table" then
        return false
    end

    local enchantIds = {}
    if type(filters.enchantIds) == "table" then
        for rawId, enabled in pairs(filters.enchantIds) do
            local id = normalizeEnchantId(rawId)
            if id and enabled then
                enchantIds[id] = true
            end
        end
    end

    db.presets[cleanName] = {
        name = cleanName,
        savedAt = Compat.Now(),
        anyEnchant = filters.anyEnchant == true,
        enchantIds = enchantIds,
        textQuery = Compat.CleanText(filters.textQuery or ""),
        classFilter = filters.classFilter,
        subClassFilter = filters.subClassFilter,
        slotFilter = filters.slotFilter,
        minLevel = Compat.SafeNumber(filters.minLevel) or 0,
        maxLevel = Compat.SafeNumber(filters.maxLevel) or 60,
        minQuality = Compat.SafeNumber(filters.minQuality) or 0,
        maxBuyoutGold = Compat.SafeNumber(filters.maxBuyoutGold) or 0,
        onlyBuyout = filters.onlyBuyout == true,
    }
    return true
end

function Database:DeletePreset(name)
    local db = self:EnsureInit()
    local cleanName = Compat.CleanText(name)
    if cleanName == "" or not db.presets[cleanName] then
        return false
    end
    db.presets[cleanName] = nil
    return true
end

function Database:GetPreset(name)
    local db = self:EnsureInit()
    local cleanName = Compat.CleanText(name)
    return db.presets[cleanName]
end

function Database:GetPresets()
    local db = self:EnsureInit()
    local list = {}
    for _, preset in pairs(db.presets) do
        list[#list + 1] = preset
    end
    table.sort(list, function(a, b)
        return (a.name or ""):lower() < (b.name or ""):lower()
    end)
    return list
end

function Database:ResetLearnedCache()
    local db = self:EnsureInit()
    db.learnedEnchants = {}
    self.sessionNew = {}
end

function Database:ResetUI()
    local db = self:EnsureInit()
    db.ui = {}
end

local MAX_SAVED_SNAPSHOT_ROWS = 1500

function Database:SaveSnapshot(rows, totalAuctions, timestamp)
    local db = self:EnsureInit()
    if type(rows) ~= "table" then
        return false
    end
    local compact = {}
    local limit = math.min(#rows, MAX_SAVED_SNAPSHOT_ROWS)
    for i = 1, limit do
        local r = rows[i]
        if type(r) == "table" and r.itemID and r.enchantId then
            compact[#compact + 1] = {
                itemID = r.itemID,
                itemSuffix = (r.itemKey and r.itemKey.itemSuffix) or 0,
                itemLink = r.itemLink,
                itemName = r.itemName,
                icon = r.icon,
                quality = r.quality,
                reqLevel = r.reqLevel,
                classID = r.classID,
                subClassID = r.subClassID,
                subTypeName = r.subTypeName,
                equipLoc = r.equipLoc,
                slotLabel = r.slotLabel,
                enchantId = r.enchantId,
                enchantName = r.enchantName,
                enchantBuiltinName = r.enchantBuiltinName,
                enchantRecipeName = r.enchantRecipeName,
                enchantSource = r.enchantSource,
                bidAmount = r.bidAmount,
                minBid = r.minBid,
                buyoutAmount = r.buyoutAmount,
                hasBuyout = r.hasBuyout == true,
                timeLeft = r.timeLeft,
                containsOwnerItem = r.containsOwnerItem == true,
            }
        end
    end
    db.lastSnapshot = {
        savedAt = Compat.SafeNumber(timestamp) or Compat.Now(),
        totalAuctions = Compat.SafeNumber(totalAuctions) or 0,
        rows = compact,
    }
    return true
end

function Database:GetLastSnapshot()
    local db = self:EnsureInit()
    if type(db.lastSnapshot) ~= "table" or type(db.lastSnapshot.rows) ~= "table" then
        return nil
    end
    return db.lastSnapshot
end

function Database:ClearSnapshot()
    local db = self:EnsureInit()
    db.lastSnapshot = nil
end
