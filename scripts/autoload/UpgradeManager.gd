extends Node

## Manages standard combat, utility, and special diamond upgrades.

signal upgrade_purchased(upgrade_id: String, new_level: int)
signal stats_updated()
signal buy_multiplier_changed(multiplier_mode: String)

var current_buy_mode: String = "1x" # "1x", "10x", "100x", "MAX"

# Upgrade definitions and current levels
var upgrade_levels: Dictionary = {
	# Combat (Gold)
	"damage": 0,
	"attack_speed": 0,
	"projectile_count": 0,
	"crit_chance": 0,
	"crit_damage": 0,
	# Utility (Gold)
	"player_speed": 0,
	"gold_gain": 0,
	"diamond_chance": 0,
	# Special (Diamonds)
	"boss_slayer": 0,
	"piercing_shot": 0,
	"explosive_rounds": 0,
	"heat_seeking": 0
}

# Config dictionary for base cost, multipliers, currencies, and caps
var upgrade_configs: Dictionary = {
	# --- Combat Upgrades ---
	"damage": {
		"name": "Bullet Damage",
		"category": "combat",
		"icon": "attack",
		"desc": "+22% Damage per level",     # was +15%
		"base_cost": 10.0,
		"cost_mult": 1.15,
		"currency": "gold",
		"max_level": -1
	},
	"attack_speed": {
		"name": "Attack Speed",
		"category": "combat",
		"icon": "attack_speed",
		"desc": "+7% Firing frequency per level (Excess converts to Ult Charge)",
		"base_cost": 25.0,
		"cost_mult": 1.15,
		"currency": "gold",
		"max_level": -1       # Uncapped: excess converts to ultimate charge multiplier
	},
	"projectile_count": {
		"name": "Extra Bullets",
		"category": "combat",
		"icon": "bullet_speed",
		"desc": "+1 Extra bullet per level",
		"base_cost": 200.0,   # was 250 – slightly easier to unlock first extra bullet
		"cost_mult": 2.20,    # was 2.50 – softer scaling so 3-4 bullets aren't exclusive
		"currency": "gold",
		"max_level": 7
	},
	"crit_chance": {
		"name": "Critical Chance",
		"category": "combat",
		"icon": "crit_chance",
		"desc": "+2% Crit chance per level",  # was +1.5%
		"base_cost": 100.0,
		"cost_mult": 1.22,    # was 1.25
		"currency": "gold",
		"max_level": 45       # was 50 – hits cap around same gold spend
	},
	"crit_damage": {
		"name": "Critical Multiplier",
		"category": "combat",
		"icon": "crit_damage",
		"desc": "+12% Critical damage per level", # was +10%
		"base_cost": 150.0,
		"cost_mult": 1.22,    # was 1.25
		"currency": "gold",
		"max_level": -1
	},

	# --- Utility Upgrades ---
	"player_speed": {
		"name": "Ship Agility",
		"category": "utility",
		"icon": "move_speed",
		"desc": "+5% Movement speed per level",
		"base_cost": 50.0,
		"cost_mult": 1.18,    # was 1.20
		"currency": "gold",
		"max_level": 50
	},
	"gold_gain": {
		"name": "Gold Multiplier",
		"category": "utility",
		"icon": "gold",
		"desc": "+20% Enemy gold drops per level", # was +10% — key change
		"base_cost": 75.0,
		"cost_mult": 1.22,    # was 1.20 – slightly steeper to compensate 2× power
		"currency": "gold",
		"max_level": -1
	},
	"diamond_chance": {
		"name": "Diamond Seeker",
		"category": "utility",
		"icon": "diamond",
		"desc": "+0.8% Diamond drop rate per level", # was +0.5%
		"base_cost": 400.0,   # was 500 – a bit more accessible
		"cost_mult": 1.15,
		"currency": "gold",
		"max_level": 20
	},

	# --- Special Upgrades (Diamonds) ---
	"boss_slayer": {
		"name": "Boss Slayer",
		"category": "special",
		"icon": "boss_damage",
		"desc": "+30% Extra damage vs Bosses",  # was +25%
		"base_cost": 8.0,     # was 10
		"cost_mult": 1.45,    # was 1.50
		"currency": "diamond",
		"max_level": 20
	},
	"piercing_shot": {
		"name": "Plasma Piercing",
		"category": "special",
		"icon": "super_crit_chance",
		"desc": "Bullets pierce +1 additional enemy",
		"base_cost": 20.0,    # was 25
		"cost_mult": 1.45,
		"currency": "diamond",
		"max_level": 5
	},
	"explosive_rounds": {
		"name": "Explosive Ammo",
		"category": "special",
		"icon": "super_crit_damage",
		"desc": "Bullets detonate on hit for 40% splash damage", # was 35%
		"base_cost": 40.0,    # was 50
		"cost_mult": 1.45,
		"currency": "diamond",
		"max_level": 5
	},
	"heat_seeking": {
		"name": "Heat-Seeking Ammo",
		"category": "special",
		"icon": "crit_chance",
		"desc": "Bullets slightly steer toward the nearest enemy",
		"base_cost": 5.0,
		"cost_mult": 1.45,
		"currency": "diamond",
		"max_level": 5
	}
}

func get_level(id: String) -> int:
	return upgrade_levels.get(id, 0)

func set_buy_mode(mode: String) -> void:
	if current_buy_mode == mode:
		return
	current_buy_mode = mode
	buy_multiplier_changed.emit(current_buy_mode)

func get_currency_for_upgrade(id: String) -> BigNumber:
	var cfg: Dictionary = upgrade_configs.get(id, {})
	var curr_type: String = cfg.get("currency", "gold")
	return CurrencyManager.diamonds if curr_type == "diamond" else CurrencyManager.gold

# Cost formula: base_cost * (cost_mult ^ level)
func get_single_cost(id: String, level: int) -> BigNumber:
	var cfg: Dictionary = upgrade_configs.get(id, {})
	if cfg.is_empty():
		return BigNumber.zero()
	var base := BigNumber.from_float(cfg["base_cost"])
	var mult := BigNumber.from_float(cfg["cost_mult"]).pow_int(level)
	return base.mul(mult)

# Formula for geometric series sum: base * (r^L) * (r^count - 1) / (r - 1)
func get_total_cost(id: String, start_level: int, count: int) -> BigNumber:
	if count <= 0:
		return BigNumber.zero()
	var cfg: Dictionary = upgrade_configs.get(id, {})
	var r: float = cfg["cost_mult"]
	if abs(r - 1.0) < 0.0001:
		return get_single_cost(id, start_level).mul_float(float(count))

	var base_cost_at_level := get_single_cost(id, start_level)
	var r_pow_n := BigNumber.from_float(r).pow_int(count)
	var numerator := r_pow_n.sub(BigNumber.one())
	var factor := numerator.div_float(r - 1.0)
	return base_cost_at_level.mul(factor)

# Calculates the maximum affordable levels using logarithmic calculation
func calculate_max_affordable(id: String, current_currency: BigNumber = null) -> int:
	var cfg: Dictionary = upgrade_configs.get(id, {})
	if cfg.is_empty():
		return 0

	if current_currency == null:
		current_currency = get_currency_for_upgrade(id)

	var cur_lvl: int = get_level(id)
	var max_lvl: int = cfg["max_level"]
	if max_lvl > 0 and cur_lvl >= max_lvl:
		return 0

	var cost_first := get_single_cost(id, cur_lvl)
	if current_currency.is_less_than(cost_first):
		return 0

	var r: float = cfg["cost_mult"]
	# Total = cost_first * (r^n - 1) / (r - 1) <= currency
	# r^n <= (currency * (r - 1) / cost_first) + 1
	var ratio := current_currency.mul_float(r - 1.0).div(cost_first)
	var term := ratio.add(BigNumber.one())

	# n <= log(term) / log(r)
	var log_term: float = (log(term.mantissa) / log(10.0)) + float(term.exponent)
	var log_r: float = log(r) / log(10.0)
	var n_approx: int = int(floor(log_term / log_r))
	if n_approx <= 0:
		n_approx = 1

	if max_lvl > 0:
		n_approx = mini(n_approx, max_lvl - cur_lvl)

	# Verify boundary condition and step down if needed
	while n_approx > 0 and get_total_cost(id, cur_lvl, n_approx).is_greater_than(current_currency):
		n_approx -= 1

	return n_approx

# Resolves desired purchase count based on current buy mode (1x, 10x, 100x, MAX)
func resolve_purchase_count(id: String) -> int:
	var cfg: Dictionary = upgrade_configs.get(id, {})
	if cfg.is_empty():
		return 0

	var cur_lvl: int = get_level(id)
	var max_lvl: int = cfg["max_level"]
	var remaining: int = 999999 if max_lvl <= 0 else (max_lvl - cur_lvl)
	if remaining <= 0:
		return 0

	match current_buy_mode:
		"1x":
			return mini(1, remaining)
		"10x":
			return mini(10, remaining)
		"100x":
			return mini(100, remaining)
		"MAX":
			return calculate_max_affordable(id)
		_:
			return 1

func buy_upgrade(id: String, count: int = -1) -> bool:
	if count < 0:
		count = resolve_purchase_count(id)

	if count <= 0:
		return false

	var cfg: Dictionary = upgrade_configs.get(id, {})
	if cfg.is_empty():
		return false

	var cur_lvl: int = get_level(id)
	var max_lvl: int = cfg["max_level"]
	if max_lvl > 0 and cur_lvl >= max_lvl:
		return false
	if max_lvl > 0 and cur_lvl + count > max_lvl:
		count = max_lvl - cur_lvl

	var total_cost := get_total_cost(id, cur_lvl, count)
	var is_diamond: bool = (cfg.get("currency", "gold") == "diamond")

	if is_diamond:
		if not CurrencyManager.spend_diamonds(total_cost):
			return false
	else:
		if not CurrencyManager.spend_gold(total_cost):
			return false

	upgrade_levels[id] = cur_lvl + count
	upgrade_purchased.emit(id, upgrade_levels[id])
	stats_updated.emit()
	AudioManager.play_sfx("buy")
	return true

# --- Stat Multiplier Getters ---

func get_player_damage() -> BigNumber:
	var base := BigNumber.from_float(BalanceConfig.BASE_PLAYER_DAMAGE)
	var lvl := get_level("damage")
	var bonus_mult := 1.0 + (lvl * 0.22)   # was 0.15 — each level hits 47% harder over time
	var dmg := base.mul_float(bonus_mult)
	if Engine.has_singleton("RebirthManager") or is_instance_valid(RebirthManager):
		dmg = dmg.mul_float(RebirthManager.get_perm_damage_multiplier())
	return dmg

func get_raw_attack_speed() -> float:
	var base := BalanceConfig.BASE_ATTACK_SPEED
	var lvl := get_level("attack_speed")
	var spd: float = base * (1.0 + lvl * 0.07)
	if is_instance_valid(RebirthManager):
		spd *= RebirthManager.get_perm_attack_speed_multiplier()
	return spd

func get_attack_speed() -> float:
	return minf(BalanceConfig.MAX_ATTACK_SPEED, get_raw_attack_speed())

func is_attack_speed_capped() -> bool:
	return get_raw_attack_speed() >= BalanceConfig.MAX_ATTACK_SPEED

func get_excess_attack_speed_percentage() -> float:
	var raw := get_raw_attack_speed()
	var cap := BalanceConfig.MAX_ATTACK_SPEED
	if raw <= cap:
		return 0.0
	# Excess attack speed relative to base attack speed as a percentage (100% = +2.5 shots/s above cap)
	return ((raw - cap) / BalanceConfig.BASE_ATTACK_SPEED) * 100.0

func get_ultimate_charge_multiplier() -> float:
	var excess_pct := get_excess_attack_speed_percentage()
	if excess_pct <= 0.0:
		return 1.0
	# 1:100 ratio: 100% excess attack speed gives 1% (0.01) ultimate charge multiplier
	return 1.0 + (excess_pct / 100.0) * BalanceConfig.ATTACK_SPEED_EXCESS_CONVERSION_RATIO

func get_projectile_count() -> int:
	var base := BalanceConfig.BASE_PROJECTILE_COUNT
	return base + get_level("projectile_count")

func get_player_speed() -> float:
	var base := BalanceConfig.BASE_PLAYER_SPEED
	return base * (1.0 + get_level("player_speed") * 0.05)

func get_crit_chance() -> float:
	var base := BalanceConfig.BASE_CRIT_CHANCE
	var chance: float = base + get_level("crit_chance") * 0.02
	return minf(0.95, chance)

func get_super_crit_chance() -> float:
	if is_instance_valid(RebirthManager):
		return RebirthManager.get_super_crit_chance()
	return 0.0

func calculate_player_dps() -> BigNumber:
	var base_dmg := get_player_damage()
	var attack_spd := get_attack_speed()
	var proj_count := float(get_projectile_count())
	var crit_ch := get_crit_chance()
	var crit_mult := get_crit_multiplier()
	var super_crit_ch := get_super_crit_chance()

	var effective_crit_mult: float = (1.0 - super_crit_ch) * crit_mult + super_crit_ch * (crit_mult * BalanceConfig.SUPER_CRIT_DAMAGE_MULTIPLIER)
	var avg_hit_mult: float = (1.0 - crit_ch) * 1.0 + crit_ch * effective_crit_mult
	var sustained_dps := base_dmg.mul_float(avg_hit_mult * attack_spd * proj_count)
	if Engine.has_singleton("BuffManager") or is_instance_valid(BuffManager):
		if BuffManager.is_buff_active(BuffData.BUFF_DAMAGE_2X):
			sustained_dps = sustained_dps.mul_float(2.0)
	return sustained_dps

func get_crit_multiplier() -> float:
	var base := BalanceConfig.BASE_CRIT_MULTIPLIER
	return base + get_level("crit_damage") * 0.12   # was 0.10

func get_gold_multiplier() -> float:
	var mult: float = 1.0 + get_level("gold_gain") * 0.20   # was 0.10
	if is_instance_valid(RebirthManager):
		mult *= RebirthManager.get_perm_gold_multiplier()
	return mult

func get_diamond_chance() -> float:
	var base := BalanceConfig.BASE_DIAMOND_DROP_CHANCE
	return minf(0.35, base + get_level("diamond_chance") * 0.008)  # was 0.005, cap raised 25%→35%

func get_boss_damage_multiplier() -> float:
	var mult: float = 1.0 + get_level("boss_slayer") * 0.30   # was 0.25
	if is_instance_valid(RebirthManager):
		mult *= RebirthManager.get_perm_boss_multiplier()
	return mult

func get_pierce_count() -> int:
	return get_level("piercing_shot")

func get_explosive_level() -> int:
	return get_level("explosive_rounds")

func get_homing_strength() -> float:
	var lvl := get_level("heat_seeking")
	if lvl <= 0:
		return 0.0
	# Steering rate in radians per second: 1.8 rad/s at lvl 1, up to 4.6 rad/s at lvl 5
	return 1.8 + float(lvl - 1) * 0.7

# --- Bullet Special Effects Delegation ---

func get_frigid_level() -> int:
	if is_instance_valid(RebirthManager):
		return RebirthManager.get_frigid_level()
	return 0

func get_frigid_slow_percentage() -> float:
	if is_instance_valid(RebirthManager):
		return RebirthManager.get_frigid_slow_percentage()
	return 0.0

func get_fractal_level() -> int:
	if is_instance_valid(RebirthManager):
		return RebirthManager.get_fractal_level()
	return 0

func get_fractal_percentage() -> float:
	if is_instance_valid(RebirthManager):
		return RebirthManager.get_fractal_percentage()
	return 0.0

func get_fracture_level() -> int:
	if is_instance_valid(RebirthManager):
		return RebirthManager.get_fracture_level()
	return 0

func get_fracture_threshold() -> float:
	if is_instance_valid(RebirthManager):
		return RebirthManager.get_fracture_threshold()
	return 0.0

func reset_for_rebirth() -> void:
	for key in upgrade_levels.keys():
		upgrade_levels[key] = 0
	stats_updated.emit()

func refund_all_upgrades() -> Dictionary:
	var refunded_gold := BigNumber.zero()
	var refunded_diamonds := BigNumber.zero()

	for id in upgrade_levels.keys():
		var lvl: int = upgrade_levels[id]
		if lvl > 0:
			var cost := get_total_cost(id, 0, lvl)
			var cfg: Dictionary = upgrade_configs.get(id, {})
			if cfg.get("currency", "gold") == "diamond":
				refunded_diamonds = refunded_diamonds.add(cost)
			else:
				refunded_gold = refunded_gold.add(cost)
			upgrade_levels[id] = 0
			upgrade_purchased.emit(id, 0)

	if refunded_gold.is_greater_than(BigNumber.zero()):
		CurrencyManager.add_gold(refunded_gold)
	if refunded_diamonds.is_greater_than(BigNumber.zero()):
		CurrencyManager.add_diamonds(refunded_diamonds)

	stats_updated.emit()
	return {
		"gold": refunded_gold,
		"diamonds": refunded_diamonds
	}
