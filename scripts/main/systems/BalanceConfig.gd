class_name BalanceConfig
extends RefCounted

## Central balance configuration for Infinite Bullet Ascension.

# --- Player Combat Defaults ---
const BASE_PLAYER_DAMAGE: float = 10.0
const BASE_ATTACK_SPEED: float = 2.5 # shots per second
const BASE_PROJECTILE_COUNT: int = 1
const BASE_PROJECTILE_SPEED: float = 1200.0
const BASE_PLAYER_SPEED: float = 650.0
const BASE_CRIT_CHANCE: float = 0.05 # 5%
const BASE_CRIT_MULTIPLIER: float = 1.5 # 150%

# --- Enemy Scaling ---
const BASE_ENEMY_HEALTH: float = 25.0
const ENEMY_HEALTH_GROWTH: float = 1.20 # 20% health increase per stage
const BASE_ENEMY_SPEED: float = 175.0
const BASE_ENEMY_GOLD: float = 5.0
const ENEMY_GOLD_GROWTH: float = 1.18 # 18% gold increase per stage
const BASE_DIAMOND_DROP_CHANCE: float = 0.03 # 3%
const DIAMOND_DROP_AMOUNT: int = 1

# --- Boss Configuration ---
const BOSS_HEALTH_MULTIPLIER: float = 15.0
const BOSS_GOLD_MULTIPLIER: float = 25.0
const BOSS_DIAMOND_DROP_CHANCE: float = 0.50 # 50%
const BOSS_DIAMOND_AMOUNT: int = 5
const BOSS_STAGE_INTERVAL: int = 10

# --- Stage Settings ---
const BASE_ENEMIES_PER_STAGE: int = 10

# --- Rebirth Settings ---
const BASE_REBIRTH_GOLD_REQUIREMENT: float = 1000000.0 # 1 Million Gold
const REBIRTH_REQUIREMENT_GROWTH: float = 10.0 # Requirement multiplies by 10 each rebirth
const REBIRTH_POINT_BASE: float = 1.0

# --- Offline Earnings ---
const OFFLINE_DURATION_CAP_SECONDS: float = 86400.0 # 24 hours
const OFFLINE_EFFICIENCY: float = 0.85 # 85% of active farming rate

# Helper calculation methods using BigNumber
static func get_enemy_health(stage: int, is_boss: bool = false) -> BigNumber:
	var base_health := BigNumber.from_float(BASE_ENEMY_HEALTH)
	var growth := BigNumber.from_float(ENEMY_HEALTH_GROWTH).pow_int(maxi(0, stage - 1))
	var health := base_health.mul(growth)
	if is_boss:
		health = health.mul_float(BOSS_HEALTH_MULTIPLIER)
	return health

static func get_enemy_gold(stage: int, is_boss: bool = false) -> BigNumber:
	var base_gold := BigNumber.from_float(BASE_ENEMY_GOLD)
	var growth := BigNumber.from_float(ENEMY_GOLD_GROWTH).pow_int(maxi(0, stage - 1))
	var gold := base_gold.mul(growth)
	if is_boss:
		gold = gold.mul_float(BOSS_GOLD_MULTIPLIER)
	return gold

static func get_rebirth_gold_requirement(rebirth_count: int) -> BigNumber:
	var base_req := BigNumber.from_float(BASE_REBIRTH_GOLD_REQUIREMENT)
	var growth := BigNumber.from_float(REBIRTH_REQUIREMENT_GROWTH).pow_int(rebirth_count)
	return base_req.mul(growth)

static func calculate_rebirth_points(gold: BigNumber) -> BigNumber:
	# Formula: floor( (gold / 1,000,000) ^ 0.5 )
	var base_req := BigNumber.from_float(BASE_REBIRTH_GOLD_REQUIREMENT)
	if gold.is_less_than(base_req):
		return BigNumber.zero()
	var ratio := gold.div(base_req)
	var points := ratio.pow_float(0.5)
	return points.clamp_zero()
