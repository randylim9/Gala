extends Node

## Manages standard combat & utility upgrades and their active stat bonuses.

signal upgrade_purchased(upgrade_id: String, new_level: int)
signal stats_updated()

# Upgrade definitions and current levels
var upgrade_levels: Dictionary = {
	"damage": 0,
	"attack_speed": 0,
	"projectile_count": 0,
	"crit_chance": 0,
	"crit_damage": 0,
	"player_speed": 0,
	"gold_gain": 0,
	"diamond_chance": 0
}

# Config dictionary for base cost, multipliers, and stat formulas
var upgrade_configs: Dictionary = {
	"damage": {
		"name": "Bullet Damage",
		"base_cost": 10.0,
		"cost_mult": 1.15,
		"currency": "gold",
		"max_level": -1
	},
	"attack_speed": {
		"name": "Attack Speed",
		"base_cost": 25.0,
		"cost_mult": 1.25,
		"currency": "gold",
		"max_level": 100
	},
	"projectile_count": {
		"name": "Extra Bullets",
		"base_cost": 250.0,
		"cost_mult": 2.50,
		"currency": "gold",
		"max_level": 7
	},
	"crit_chance": {
		"name": "Critical Chance",
		"base_cost": 100.0,
		"cost_mult": 1.30,
		"currency": "gold",
		"max_level": 50
	},
	"crit_damage": {
		"name": "Critical Multiplier",
		"base_cost": 150.0,
		"cost_mult": 1.25,
		"currency": "gold",
		"max_level": -1
	},
	"player_speed": {
		"name": "Ship Agility",
		"base_cost": 50.0,
		"cost_mult": 1.20,
		"currency": "gold",
		"max_level": 50
	},
	"gold_gain": {
		"name": "Gold Multiplier",
		"base_cost": 75.0,
		"cost_mult": 1.22,
		"currency": "gold",
		"max_level": -1
	},
	"diamond_chance": {
		"name": "Diamond Seeker",
		"base_cost": 500.0,
		"cost_mult": 1.50,
		"currency": "gold",
		"max_level": 20
	}
}

func get_level(id: String) -> int:
	return upgrade_levels.get(id, 0)

# Cost formula: base_cost * (cost_mult ^ level)
func get_single_cost(id: String, level: int) -> BigNumber:
	var cfg = upgrade_configs.get(id, {})
	if cfg.is_empty():
		return BigNumber.zero()
	var base := BigNumber.from_float(cfg["base_cost"])
	var mult := BigNumber.from_float(cfg["cost_mult"]).pow_int(level)
	return base.mul(mult)

# Formula for geometric series sum: base * (r^L) * (r^count - 1) / (r - 1)
func get_total_cost(id: String, start_level: int, count: int) -> BigNumber:
	if count <= 0:
		return BigNumber.zero()
	var cfg = upgrade_configs.get(id, {})
	var r: float = cfg["cost_mult"]
	if abs(r - 1.0) < 0.0001:
		return get_single_cost(id, start_level).mul_float(float(count))

	var base_cost_at_level := get_single_cost(id, start_level)
	var r_pow_n := BigNumber.from_float(r).pow_int(count)
	var numerator := r_pow_n.sub(BigNumber.one())
	var factor := numerator.div_float(r - 1.0)
	return base_cost_at_level.mul(factor)

# Calculates the maximum affordable levels using logarithmic calculation
func calculate_max_affordable(id: String, current_currency: BigNumber) -> int:
	var cfg = upgrade_configs.get(id, {})
	if cfg.is_empty():
		return 0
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

	# Safety check against floating inaccuracies: verify and step down/up if needed
	while n_approx > 0 and get_total_cost(id, cur_lvl, n_approx).is_greater_than(current_currency):
		n_approx -= 1

	return n_approx

func buy_upgrade(id: String, count: int) -> bool:
	if count <= 0:
		return false
	var cur_lvl := get_level(id)
	var max_lvl: int = upgrade_configs[id]["max_level"]
	if max_lvl > 0 and cur_lvl >= max_lvl:
		return false
	if max_lvl > 0 and cur_lvl + count > max_lvl:
		count = max_lvl - cur_lvl

	var total_cost := get_total_cost(id, cur_lvl, count)
	if not CurrencyManager.spend_gold(total_cost):
		return false

	upgrade_levels[id] = cur_lvl + count
	upgrade_purchased.emit(id, upgrade_levels[id])
	stats_updated.emit()
	return true

# --- Stat Multiplier Getters ---

func get_player_damage() -> BigNumber:
	var base := BigNumber.from_float(BalanceConfig.BASE_PLAYER_DAMAGE)
	var lvl := get_level("damage")
	# +15% damage per level
	var bonus_mult := 1.0 + (lvl * 0.15)
	return base.mul_float(bonus_mult)

func get_attack_speed() -> float:
	var base := BalanceConfig.BASE_ATTACK_SPEED
	var lvl := get_level("attack_speed")
	# +5% attack speed per level, capped at reasonable rate (e.g. 15 shots/sec)
	return minf(15.0, base * (1.0 + lvl * 0.05))

func get_projectile_count() -> int:
	var base := BalanceConfig.BASE_PROJECTILE_COUNT
	return base + get_level("projectile_count")

func get_player_speed() -> float:
	var base := BalanceConfig.BASE_PLAYER_SPEED
	return base * (1.0 + get_level("player_speed") * 0.05)

func get_crit_chance() -> float:
	var base := BalanceConfig.BASE_CRIT_CHANCE
	return minf(0.85, base + get_level("crit_chance") * 0.015)

func get_crit_multiplier() -> float:
	var base := BalanceConfig.BASE_CRIT_MULTIPLIER
	return base + get_level("crit_damage") * 0.10

func get_gold_multiplier() -> float:
	return 1.0 + get_level("gold_gain") * 0.10

func get_diamond_chance() -> float:
	var base := BalanceConfig.BASE_DIAMOND_DROP_CHANCE
	return minf(0.25, base + get_level("diamond_chance") * 0.005)

func reset_for_rebirth() -> void:
	for key in upgrade_levels.keys():
		upgrade_levels[key] = 0
	stats_updated.emit()
