class_name TutorialData
extends RefCounted

## All tutorial chapters and their dialogue lines.
##
## Each chapter is shown once (progress is saved). A chapter is a list of steps:
##   "text"    : what the guide says (required)
##   "target"  : key of the UI element to spotlight (see Main.get_tutorial_target_rect)
##   "tab"     : bottom-nav tab to open before the step ("battle", "upgrade", "rebirth", "settings")
##   "expand"  : true = pull the menu sheet up, false = collapse it
##   "portrait": optional path to a different character image for this step (e.g. an expression)
##
## The guide is Coco (assets/coco.png). PORTRAIT_REGION crops the full-body art to head-and-torso
## for the dialog; set it to Rect2() to show the whole image.

const GUIDE_NAME: String = "COCO"
const PORTRAIT_PATH: String = "res://assets/coco.png"
const PORTRAIT_REGION := Rect2(0, 0, 746, 900)  # pixels in coco.png (746x1448): hat to hips

## Chapters are queued in the order their trigger fires; only one is shown at a time.
const CHAPTERS: Dictionary = {
	# ── First launch ────────────────────────────────────────────────
	"intro": [
		{"text": "Hi, Pilot! I'm Coco, your flight navigator. Let me show you around before the swarm arrives!", "tab": "battle", "expand": false},
		{"text": "This is your ship. Hold and drag anywhere in the battle area to move it left and right. It fires automatically.", "target": "player"},
		{"text": "Enemies fly down from the top. Don't let them cross this red defense line, or the stage restarts!", "target": "defense_line"},
		{"text": "Defeat enough enemies to fill this bar and you'll advance to the next stage. Every 10th stage is a BOSS!", "target": "stage_progress"},
		{"text": "Tired of aiming? Turn on AUTO and your ship will track enemies for you.", "target": "auto_button"},
		{"text": "Defeated enemies drop Gold. Diamonds are rarer and buy special upgrades.", "target": "currency"},
		{"text": "Use these buttons to replay earlier stages. Farming a cleared stage is a safe way to earn Gold.", "target": "stage_nav"},
		{"text": "Your ship's current stats are shown here. Let's make them bigger!", "target": "stats"},
		{"text": "Open the UPGRADE tab to spend your Gold. I'll explain the rest when you get there. Good luck, Pilot!", "target": "nav_upgrade"},
	],

	# ── First visit to each tab ─────────────────────────────────────
	"upgrade_tab": [
		{"text": "Welcome to the hangar! Every Gold you earn can be spent here.", "tab": "upgrade", "expand": true},
		{"text": "Choose how many levels to buy per tap: 1x, 10x, 100x, or MAX for everything you can afford.", "target": "upgrade_buy_qty", "tab": "upgrade", "expand": true},
		{"text": "Filter upgrades by type: Combat for damage, Utility for gold and speed, Special for unique bullet powers.", "target": "upgrade_categories", "tab": "upgrade", "expand": true},
		{"text": "Tap the button on a card to level it up. It turns green once you can afford it. Bullet Damage is a great first pick!", "target": "upgrade_first_card", "tab": "upgrade", "expand": true},
		{"text": "Drag this handle down whenever you want to see the battlefield again.", "target": "drag_handle", "tab": "upgrade", "expand": true},
	],
	"rebirth_tab": [
		{"text": "This is the Rebirth chamber. It's locked until you collect enough Gold.", "tab": "rebirth", "expand": true},
		{"text": "This bar shows how close you are. Once it's full, you can Rebirth!", "target": "rebirth_banner", "tab": "rebirth", "expand": true},
		{"text": "Rebirthing resets your stage, Gold and normal upgrades, but grants Rebirth Points (RP) that are kept forever.", "target": "rebirth_button", "tab": "rebirth", "expand": true},
		{"text": "RP buys these permanent upgrades. They make every future run faster!", "target": "rebirth_list", "tab": "rebirth", "expand": true},
	],

	# ── Gameplay moments ────────────────────────────────────────────
	"ultimate_ready": [
		{"text": "Your Ultimate is fully charged! It fills up a little with every shot you fire.", "target": "ultimate", "tab": "battle", "expand": false},
		{"text": "Tap it to unleash a giant Ray Beam that melts everything in its path. Save it for tough waves or bosses!", "target": "ultimate", "tab": "battle", "expand": false},
	],
	"first_bubble": [
		{"text": "Look, a Buff Bubble! Tap it before it floats away.", "target": "bubble"},
		{"text": "Bubbles grant a temporary boost: double damage, double gold, double diamonds, or guaranteed crits.", "target": "bubble"},
	],
	"first_breach": [
		{"text": "Oops, an enemy slipped past the defense line, so the stage restarted. Don't worry, you keep all your Gold!", "target": "defense_line"},
		{"text": "If a stage feels too hard, farm an earlier one for Gold and buy upgrades first.", "target": "stage_nav", "tab": "battle", "expand": false},
	],
	"first_boss": [
		{"text": "Warning! A BOSS has appeared. Bosses are much tougher but drop huge rewards.", "target": "boss_hud"},
		{"text": "Watch its health bar here. This is the perfect moment to use your Ultimate!", "target": "boss_hud"},
	],
	"offline": [
		{"text": "Welcome back! Your ship kept farming while you were away.", "target": "offline_popup"},
		{"text": "Tap CLAIM to collect it. Offline earnings are capped at 24 hours, and the 'Starlight Harvest' rebirth upgrade increases them.", "target": "offline_popup"},
	],

	# ── Unlocks ─────────────────────────────────────────────────────
	"rebirth_ready": [
		{"text": "Amazing, Pilot! You've gathered enough Gold to Rebirth!", "target": "nav_rebirth"},
		{"text": "Rebirth now to earn Rebirth Points, or keep going to earn even more RP. Bigger runs mean bigger rewards!", "target": "rebirth_button", "tab": "rebirth", "expand": true},
	],
	"first_rebirth": [
		{"text": "Your first Rebirth! Stages and normal upgrades were reset, but your RP stays with you forever.", "target": "rebirth_banner", "tab": "rebirth", "expand": true},
		{"text": "Spend RP on permanent upgrades. Cosmic Power and Midas Blessing are great starters.", "target": "rebirth_list", "tab": "rebirth", "expand": true},
		{"text": "Tip: turn on AUTO REBIRTH here in Settings and your ship will rebirth automatically whenever it can.", "target": "auto_rebirth", "tab": "settings", "expand": true},
	],
	"speed_up_unlocked": [
		{"text": "Second Rebirth complete! You've unlocked SPEED UP.", "target": "speed_button", "tab": "battle", "expand": false},
		{"text": "On stages you cleared in a previous run, tap SPEED to play at 3x speed and race back to where you left off.", "target": "speed_button", "tab": "battle", "expand": false},
	],
	"bullet_effects_unlocked": [
		{"text": "Five Rebirths! Your bullets can now carry elemental effects.", "target": "rebirth_list", "tab": "rebirth", "expand": true},
		{"text": "Frigid slows enemies, Fractal deals bonus damage based on current HP, and Fracture instantly destroys weakened enemies. Find them in the Rebirth list!", "target": "rebirth_list", "tab": "rebirth", "expand": true},
	],
}

static func has_chapter(id: String) -> bool:
	return CHAPTERS.has(id)

static func get_steps(id: String) -> Array:
	return CHAPTERS.get(id, [])
