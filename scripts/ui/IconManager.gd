class_name IconManager
extends RefCounted

## Central asset icon manager for sci-fi UI textures.
## Replaces device-incompatible emoji characters with crisp, glow-styled RGBA icons.

const ICON_DIR: String = "res://assets/icons/"

const ICON_MAP: Dictionary = {
	# Currencies
	"gold": "gold.png",
	"diamond": "diamond.png",
	"rebirth_point": "rebirth_point.png",
	"rp": "rebirth_point.png",

	# Navigation
	"nav_battle": "nav_battle.png",
	"nav_upgrade": "nav_upgrade.png",
	"nav_rebirth": "nav_rebirth.png",
	"nav_settings": "nav_settings.png",

	# Stats & Combat
	"attack": "attack.png",
	"bullet_damage": "attack.png",
	"damage": "attack.png",
	"attack_speed": "attack_speed.png",
	"fire_rate": "attack_speed.png",
	"bullet_speed": "bullet_speed.png",
	"crit_chance": "crit_chance.png",
	"crit_damage": "crit_damage.png",
	"move_speed": "move_speed.png",
	"speed": "move_speed.png",
	"boss_damage": "boss_damage.png",
	"offline_income": "offline_income.png",
	"super_crit_chance": "super_crit_chance.png",
	"super_crit_damage": "super_crit_damage.png",
	"ultimate": "ultimate.png",

	# Special Bullet Effects
	"freeze": "freeze.png",
	"frigid": "freeze.png",
	"fractal": "fractal.png",
	"fracture": "fracture.png",

	# General UI
	"lock": "lock.png",

	# Legacy Emoji Mappings (backwards compatibility)
	"⚔": "attack.png",
	"⚔️": "attack.png",
	"🟡": "gold.png",
	"💎": "diamond.png",
	"🟣": "rebirth_point.png",
	"⚡": "attack_speed.png",
	"🚀": "bullet_speed.png",
	"🎯": "crit_chance.png",
	"💥": "crit_damage.png",
	"🏃": "move_speed.png",
	"👑": "boss_damage.png",
	"🔮": "super_crit_chance.png",
	"💣": "super_crit_damage.png",
	"⏳": "offline_income.png",
	"❄️": "freeze.png",
	"❄": "freeze.png",
	"💠": "fractal.png",
	"✨": "ultimate.png",
	"🔒": "lock.png",
	"🔫": "attack.png",
	"⚙": "nav_settings.png",
	"⚙️": "nav_settings.png",
	"🔄": "nav_rebirth.png"
}

static var _cache: Dictionary = {}

static func get_icon(key: String) -> Texture2D:
	var clean_key := key.strip_edges().to_lower()
	if not ICON_MAP.has(clean_key):
		# Fallback to key itself if direct match
		if not ICON_MAP.has(key):
			clean_key = "attack"
		else:
			clean_key = key

	var filename: String = ICON_MAP.get(clean_key, "attack.png")
	if _cache.has(filename):
		return _cache[filename]

	var full_path := ICON_DIR + filename
	if ResourceLoader.exists(full_path):
		var tex: Texture2D = load(full_path)
		if tex:
			_cache[filename] = tex
			return tex

	return null

static func create_icon_rect(key: String, size: Vector2 = Vector2(40, 40)) -> TextureRect:
	var rect := TextureRect.new()
	rect.custom_minimum_size = size
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_PASS
	var tex := get_icon(key)
	if tex:
		rect.texture = tex
	return rect
