class_name BuffData
extends RefCounted

## Metadata and configuration for the Random Buff Bubble System.

const BUFF_DAMAGE_2X: String = "damage_2x"
const BUFF_GOLD_2X: String = "gold_2x"
const BUFF_DIAMOND_2X: String = "diamond_2x"
const BUFF_GUARANTEED_CRIT: String = "guaranteed_crit"
const BUFF_GUARANTEED_SUPER_CRIT: String = "guaranteed_super_crit"

const DEFAULT_SPAWN_INTERVAL: float = 300.0 # 5 minutes of active gameplay
const DEFAULT_BUBBLE_LIFETIME: float = 10.0 # 10 seconds before expiration
const DEFAULT_BUFF_DURATION: float = 60.0   # 60 seconds buff duration
const DEFAULT_FALL_SPEED: float = 75.0      # Pixels per second falling

const BUFF_DEFINITIONS: Dictionary = {
	BUFF_DAMAGE_2X: {
		"id": BUFF_DAMAGE_2X,
		"name": "2x Damage",
		"icon": "attack",
		"color": Color(1.0, 0.25, 0.25), # Red
		"duration": DEFAULT_BUFF_DURATION,
		"description": "Multiplies final damage by 2x for 60 seconds."
	},
	BUFF_GOLD_2X: {
		"id": BUFF_GOLD_2X,
		"name": "2x Gold",
		"icon": "gold",
		"color": Color(1.0, 0.84, 0.0), # Gold
		"duration": DEFAULT_BUFF_DURATION,
		"description": "Doubles all gold rewards from defeated enemies and bosses for 60 seconds."
	},
	BUFF_DIAMOND_2X: {
		"id": BUFF_DIAMOND_2X,
		"name": "2x Diamond",
		"icon": "diamond",
		"color": Color(0.2, 0.65, 1.0), # Blue
		"duration": DEFAULT_BUFF_DURATION,
		"description": "Doubles the quantity of diamonds received from successful drops for 60 seconds."
	},
	BUFF_GUARANTEED_CRIT: {
		"id": BUFF_GUARANTEED_CRIT,
		"name": "Guaranteed Critical",
		"icon": "crit_chance",
		"color": Color(1.0, 1.0, 1.0), # White
		"duration": DEFAULT_BUFF_DURATION,
		"description": "Guarantees critical hits on all eligible attacks for 60 seconds."
	},
	BUFF_GUARANTEED_SUPER_CRIT: {
		"id": BUFF_GUARANTEED_SUPER_CRIT,
		"name": "Guaranteed Super Critical",
		"icon": "super_crit_damage",
		"color": Color(1.0, 1.0, 1.0), # White
		"duration": DEFAULT_BUFF_DURATION,
		"description": "Guarantees Super Critical hits on all eligible attacks for 60 seconds."
	}
}

static func get_buff_def(id: String) -> Dictionary:
	return BUFF_DEFINITIONS.get(id, {})

static func get_all_buff_defs() -> Dictionary:
	return BUFF_DEFINITIONS

static func get_bubble_border_color(id: String) -> Color:
	match id:
		BUFF_DAMAGE_2X:
			return Color(1.0, 0.25, 0.25) # Red
		BUFF_GOLD_2X:
			return Color(1.0, 0.84, 0.0)  # Gold
		BUFF_DIAMOND_2X:
			return Color(0.2, 0.65, 1.0)  # Blue
		BUFF_GUARANTEED_CRIT:
			return Color(1.0, 1.0, 1.0)   # White
		BUFF_GUARANTEED_SUPER_CRIT:
			return Color(1.0, 1.0, 1.0)   # White
		_:
			return Color(1.0, 1.0, 1.0)

static func get_bubble_text(id: String) -> String:
	match id:
		BUFF_DAMAGE_2X:
			return "Dmg"
		BUFF_GOLD_2X:
			return "Gold"
		BUFF_DIAMOND_2X:
			return "Dia"
		BUFF_GUARANTEED_CRIT:
			return "Crit"
		BUFF_GUARANTEED_SUPER_CRIT:
			return "S.Crit"
		_:
			return "Buff"
