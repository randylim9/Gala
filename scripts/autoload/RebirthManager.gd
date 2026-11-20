extends Node

## Handles prestige / rebirth calculations, permanent progression resets, and permanent rebirth upgrades.

signal rebirth_performed(new_rebirth_count: int, points_earned: BigNumber)
signal permanent_upgrade_purchased(id: String, new_level: int)

var rebirth_count: int = 0
var auto_rebirth_cooldown: float = 0.0

func _process(delta: float) -> void:
	if auto_rebirth_cooldown > 0.0:
		auto_rebirth_cooldown -= delta
		return

	if GameManager.auto_rebirth_enabled:
		if can_rebirth() and not StageManager.is_stage_restarting:
			auto_rebirth_cooldown = 2.5
			perform_rebirth()

var permanent_upgrades: Dictionary = {
	"perm_damage": 0,
	"perm_gold": 0,
	"perm_speed": 0,
	"super_crit": 0,
	"perm_boss_damage": 0,
	"perm_offline": 0,
	"frigid": 0,
	"fractal": 0,
	"fracture": 0
}

var permanent_configs: Dictionary = {
	"perm_damage": {
		"name": "Cosmic Power",
		"icon": "attack",
		"desc": "+40% Player Damage per level",
		"base_cost": 1.0,
		"cost_mult": 1.85,
		"max_level": -1
	},
	"perm_gold": {
		"name": "Midas Blessing",
		"icon": "gold",
		"desc": "+30% Gold Gain per level",
		"base_cost": 1.0,
		"cost_mult": 1.85,
		"max_level": -1
	},
	"perm_speed": {
		"name": "Hyper Velocity",
		"icon": "attack_speed",
		"desc": "+25% Attack Speed per level",
		"base_cost": 2.0,
		"cost_mult": 2.0,
		"max_level": 40
	},
	"super_crit": {
		"name": "Super Critical",
		"icon": "crit_damage",
		"desc": "+1% Super Crit Chance (x2 Crit Dmg)",
		"base_cost": 2.0,
		"cost_mult": 1.45,
		"max_level": BalanceConfig.SUPER_CRIT_MAX_LEVEL
	},
	"perm_boss_damage": {
		"name": "Titan Vanquisher",
		"icon": "boss_damage",
		"desc": "+40% Damage vs Bosses per level",
		"base_cost": 2.0,
		"cost_mult": 2.2,
		"max_level": -1
	},
	"perm_offline": {
		"name": "Starlight Harvest",
		"icon": "offline_income",
		"desc": "+25% Offline Earnings per level",
		"base_cost": 1.0,
		"cost_mult": 1.85,
		"max_level": -1
	}
}

var bullet_effect_configs: Dictionary = {
	"frigid": {
		"name": "Frigid",
		"icon": "freeze",
		"desc": "Freeze enemies for 3 seconds and permanently reduce their movement speed. Each level increases the slow effect, up to 67%.",
		"base_cost": BalanceConfig.FRIGID_BASE_COST,
		"cost_mult": BalanceConfig.FRIGID_COST_MULT,
		"max_level": BalanceConfig.FRIGID_MAX_LEVEL,
		"is_bullet_effect": true
	},
	"fractal": {
		"name": "Fractal",
		"icon": "fractal",
		"desc": "Each bullet hit deals additional damage based on the enemy's current HP (bosses take 1/4 damage). Damage scales with level, up to 2% of current HP per hit.",
		"base_cost": BalanceConfig.FRACTAL_BASE_COST,
		"cost_mult": BalanceConfig.FRACTAL_COST_MULT,
		"max_level": BalanceConfig.FRACTAL_MAX_LEVEL,
		"is_bullet_effect": true
	},
	"fracture": {
		"name": "Fracture",
		"icon": "crit_damage",
		"desc": "Execute enemies when their remaining HP falls within the execution threshold. The threshold increases with level, up to 20% of maximum HP.",
		"base_cost": BalanceConfig.FRACTURE_BASE_COST,
		"cost_mult": BalanceConfig.FRACTURE_COST_MULT,
		"max_level": BalanceConfig.FRACTURE_MAX_LEVEL,
		"is_bullet_effect": true
	}
}

func get_rebirth_gold_requirement() -> BigNumber:
	return BalanceConfig.get_rebirth_gold_requirement(rebirth_count)

func can_rebirth() -> bool:
	var req := get_rebirth_gold_requirement()
	return CurrencyManager.can_afford_gold(req)

func calculate_pending_points() -> BigNumber:
	var pts := BalanceConfig.calculate_rebirth_points(CurrencyManager.gold)
	if pts.is_zero() and can_rebirth():
		pts = BigNumber.from_float(1.0)
	return pts

func get_rebirth_progress_ratio() -> float:
	var req := get_rebirth_gold_requirement()
	var cur := CurrencyManager.gold
	if req.is_zero():
		return 1.0
	if cur.is_zero():
		return 0.0

	var exp_diff: int = req.exponent - cur.exponent
	if exp_diff > 3:
		return 0.0
	if exp_diff < 0:
		return 1.0

	var ratio: float = (cur.mantissa / pow(10.0, exp_diff)) / req.mantissa
	return clampf(ratio, 0.0, 1.0)

func perform_rebirth() -> bool:
	if not can_rebirth():
		return false

	var points := calculate_pending_points()
	if points.is_zero():
		points = BigNumber.from_float(1.0)

	# Grant permanent currency
	CurrencyManager.add_rebirth_points(points)
	rebirth_count += 1

	# Reset temporary progressions
	CurrencyManager.reset_for_rebirth()
	UpgradeManager.reset_for_rebirth()
	StageManager.reset_for_rebirth()

	rebirth_performed.emit(rebirth_count, points)
	AudioManager.play_sfx("rebirth")
	return true

# --- Permanent Upgrades ---

func get_perm_config(id: String) -> Dictionary:
	if permanent_configs.has(id):
		return permanent_configs[id]
	if bullet_effect_configs.has(id):
		return bullet_effect_configs[id]
	return {}

func get_perm_level(id: String) -> int:
	if id == "perm_crit":
		return permanent_upgrades.get("super_crit", 0)
	return permanent_upgrades.get(id, 0)

func get_perm_cost(id: String) -> BigNumber:
	var cfg := get_perm_config(id)
	if cfg.is_empty():
		return BigNumber.zero()
	var lvl: int = get_perm_level(id)
	var base := BigNumber.from_float(cfg["base_cost"])
	var mult := BigNumber.from_float(cfg["cost_mult"]).pow_int(lvl)
	return base.mul(mult)

func buy_permanent_upgrade(id: String) -> bool:
	var cfg := get_perm_config(id)
	if cfg.is_empty():
		return false

	# Enforce 5 completed rebirths requirement for Bullet Special Effects
	if cfg.get("is_bullet_effect", false):
		if not is_bullet_effects_unlocked():
			return false

	var cur_lvl: int = get_perm_level(id)
	var max_lvl: int = cfg.get("max_level", -1)
	if max_lvl > 0 and cur_lvl >= max_lvl:
		return false

	var cost := get_perm_cost(id)
	if not CurrencyManager.spend_rebirth_points(cost):
		return false

	permanent_upgrades[id] = cur_lvl + 1
	permanent_upgrade_purchased.emit(id, permanent_upgrades[id])
	UpgradeManager.stats_updated.emit()
	AudioManager.play_sfx("upgrade")
	return true

func get_perm_total_cost(id: String, level: int) -> BigNumber:
	if level <= 0:
		return BigNumber.zero()
	var cfg := get_perm_config(id)
	if cfg.is_empty():
		return BigNumber.zero()
	var base_cost: float = cfg.get("base_cost", 1.0)
	var r: float = cfg.get("cost_mult", 1.0)
	var total := BigNumber.zero()
	for i in range(level):
		var cost := BigNumber.from_float(base_cost).mul(BigNumber.from_float(r).pow_int(i))
		total = total.add(cost)
	return total

func refund_all_permanent_upgrades() -> BigNumber:
	var refunded_rp := BigNumber.zero()
	for id in permanent_upgrades.keys():
		var lvl: int = permanent_upgrades[id]
		if lvl > 0:
			var cost := get_perm_total_cost(id, lvl)
			refunded_rp = refunded_rp.add(cost)
			permanent_upgrades[id] = 0
			permanent_upgrade_purchased.emit(id, 0)

	if refunded_rp.is_greater_than(BigNumber.zero()):
		CurrencyManager.add_rebirth_points(refunded_rp)

	UpgradeManager.stats_updated.emit()
	return refunded_rp

# --- Bullet Special Effects Logic & Formulas ---

func is_bullet_effects_unlocked() -> bool:
	return rebirth_count >= BalanceConfig.BULLET_EFFECTS_MIN_REBIRTHS

func get_frigid_level() -> int:
	return get_perm_level("frigid")

func get_frigid_slow_percentage() -> float:
	if not is_bullet_effects_unlocked():
		return 0.0
	return BalanceConfig.calculate_frigid_slow(get_frigid_level())

func get_fractal_level() -> int:
	return get_perm_level("fractal")

func get_fractal_percentage() -> float:
	if not is_bullet_effects_unlocked():
		return 0.0
	return BalanceConfig.calculate_fractal_percentage(get_fractal_level())

func get_fracture_level() -> int:
	return get_perm_level("fracture")

func get_fracture_threshold() -> float:
	if not is_bullet_effects_unlocked():
		return 0.0
	return BalanceConfig.calculate_fracture_threshold(get_fracture_level())

# --- Permanent Multipliers ---

func get_perm_damage_multiplier() -> float:
	return 1.0 + float(get_perm_level("perm_damage")) * 0.40

func get_perm_gold_multiplier() -> float:
	return 1.0 + float(get_perm_level("perm_gold")) * 0.30

func get_perm_attack_speed_multiplier() -> float:
	return 1.0 + float(get_perm_level("perm_speed")) * 0.25

func get_super_crit_chance() -> float:
	var lvl := get_perm_level("super_crit")
	return minf(BalanceConfig.SUPER_CRIT_MAX_CHANCE, float(lvl) * BalanceConfig.SUPER_CRIT_CHANCE_PER_LEVEL)

func get_perm_crit_bonus() -> float:
	return 0.0

func get_perm_boss_multiplier() -> float:
	return 1.0 + float(get_perm_level("perm_boss_damage")) * 0.40

func get_perm_offline_multiplier() -> float:
	return 1.0 + float(get_perm_level("perm_offline")) * 0.25
