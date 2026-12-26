extends RefCounted
## Names and flavour adapted from the RPG Resource Repository by Kirk Wiebe (PhD20.com),
## CC BY 4.0. Game mechanics are reinterpreted for real-time combat.

const STAGES = [
	{"name": "Forest of the Ancients", "goal": 25, "bg": Color("1d3327"), "deco": Color("2c4d37"),
		"foes": ["blob", "blob", "bat"], "every": 1.15, "cap": 12,
		"line": "The canopy hides fantastic places. It also hides teeth."},
	{"name": "Razavel Dungeons", "goal": 45, "bg": Color("2a2a38"), "deco": Color("3a3a4e"),
		"foes": ["bandit", "bandit", "bat", "archer"], "every": 1.0, "cap": 12,
		"line": "Vel Raza's bandits still collect a toll. So will you."},
	{"name": "Dredmor Ruins", "goal": 60, "bg": Color("33202a"), "deco": Color("4a2c38"),
		"foes": ["imp", "imp", "knight", "bandit"], "every": 1.2, "cap": 10,
		"line": "The air smells of fire and brimstone."},
	{"name": "Dungeon of Dastur", "goal": 0, "bg": Color("2b1f3a"), "deco": Color("402d57"),
		"foes": [], "every": 99.0, "cap": 0,
		"line": "The cult prayed for a monster. Something fluffy answered."},
]

const FOES = {
	"blob": {"hp": 24.0, "speed": 70.0, "dmg": 8.0, "r": 18.0, "coins": 1, "col": Color("79c267"), "ai": "chase"},
	"bat": {"hp": 14.0, "speed": 135.0, "dmg": 6.0, "r": 13.0, "coins": 1, "col": Color("9a7fd1"), "ai": "flutter"},
	"bandit": {"hp": 42.0, "speed": 95.0, "dmg": 10.0, "r": 18.0, "coins": 2, "col": Color("b5394a"), "ai": "chase"},
	"archer": {"hp": 30.0, "speed": 80.0, "dmg": 9.0, "r": 17.0, "coins": 3, "col": Color("5fa8a0"), "ai": "shoot"},
	"imp": {"hp": 46.0, "speed": 90.0, "dmg": 9.0, "r": 16.0, "coins": 3, "col": Color("e0563f"), "ai": "shoot"},
	"knight": {"hp": 110.0, "speed": 62.0, "dmg": 15.0, "r": 23.0, "coins": 5, "col": Color("7d8398"), "ai": "charge"},
}

const WEAPONS = {
	"sword": {"name": "Rusty Shortsword", "dmg": 12.0, "cd": 0.42, "range": 82.0, "arc": 1.2, "knock": 170.0,
		"col": Color("c9cdd8"), "perk": "Pointy at one end.", "drop": false},
	"malice": {"name": "Malice", "dmg": 34.0, "cd": 0.78, "range": 96.0, "arc": 1.9, "knock": 420.0,
		"col": Color("6d5a8c"), "perk": "Obsidian mace. Huge swings.\nPROFANE: foes arrive faster.", "drop": true},
	"torment": {"name": "Torment", "dmg": 13.0, "cd": 0.2, "range": 74.0, "arc": 0.9, "knock": 60.0,
		"col": Color("e8e2c8"), "perk": "A blur of a dagger.\nBLINDED TO GOLD: you cannot see coins.", "drop": true},
	"tireless": {"name": "Tireless Blade", "dmg": 17.0, "cd": 0.38, "range": 92.0, "arc": 1.3, "knock": 180.0,
		"col": Color("e2a84f"), "perk": "Dash almost without rest.\nSwapping it out costs 4 HP per stored dash (max 6).", "drop": true},
	"once": {"name": "Once Upon a Time", "dmg": 20.0, "cd": 0.44, "range": 108.0, "arc": 1.4, "knock": 200.0,
		"col": Color("8fd8ff"), "perk": "A king's broken longsword.\nEXPLODING: 35% to roll damage again. No cap.", "drop": true},
}

const RARITY = [
	{"name": "Common", "mult": 1.0, "col": Color("d5d5de")},
	{"name": "Rare", "mult": 1.25, "col": Color("6db4ff")},
	{"name": "Legendary", "mult": 1.6, "col": Color("ffb43d")},
]

const TRINKETS = {
	"foot": {"name": "Rabbit's Foot", "perk": "+12% chance to crit for double."},
	"rocks": {"name": "Two Magnetic Rocks", "perk": "+60% pickup range."},
	"crown": {"name": "Tiny Golden Crown", "perk": "+30% chance of a bonus coin."},
	"lava": {"name": "Jar of Glowing Lava", "perk": "Your hits set foes on fire."},
	"steel": {"name": "Tiny Steel Sword", "perk": "+18% damage."},
	"star": {"name": "Tiny Star Charms", "perk": "+10% movement speed."},
	"tooth": {"name": "An Animal Tooth", "perk": "Heal 1 HP per kill, or per 8 hits on a boss."},
	"hand": {"name": "Metal Skeleton Hand", "perk": "+15% weapon reach."},
	"hat": {"name": "Tiny Wizard's Hat", "perk": "Fires a magic bolt every 1.6 seconds."},
}
