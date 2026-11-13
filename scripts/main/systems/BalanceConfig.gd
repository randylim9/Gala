class_name BalanceConfig
extends RefCounted

## Central balance configuration for Infinite Bullet Ascension.
## Tuned for a "power surge" feel: OP early in each rebirth, tightening
## over ~50 stages, with enough breathing room to never feel like a wall.

# --- Player Combat Defaults ---
const BASE_PLAYER_DAMAGE: float = 10.0
const BASE_ATTACK_SPEED: float = 2.5 # shots per second
const MAX_ATTACK_SPEED: float = 22.0 # Hard cap for shots per second
const ATTACK_SPEED_EXCESS_CONVERSION_RATIO: float = 0.01 # 1:100 ratio: 100% excess attack speed = 1% ultimate charge multiplier
const BASE_PROJECTILE_COUNT: int = 1
const BASE_PROJECTILE_SPEED: float = 1200.0
const BASE_PLAYER_SPEED: float = 650.0
const BASE_CRIT_CHANCE: float = 0.05 # 5%
const BASE_CRIT_MULTIPLIER: float = 1.75 # 175% (was 150%) – crits feel impactful

# --- Enemy Scaling ---
# Growth reduced from 1.20 → 1.155: enemies are still threatening but the
# OP zone lasts ~15 stages instead of ~5, and the wall arrives at ~55–65
# instead of ~35–40.
const BASE_ENEMY_HEALTH: float = 25.0
const ENEMY_HEALTH_GROWTH: float = 1.155 # was 1.20
const BASE_ENEMY_SPEED: float = 175.0
const BASE_ENEMY_GOLD: float = 5.0
const ENEMY_GOLD_GROWTH: float = 1.18   # unchanged — gold keeps pace with HP
const BASE_DIAMOND_DROP_CHANCE: float = 0.04 # 4% (was 3%) – diamonds flow a bit easier

# --- Boss Configuration ---
# Health multiplier reduced (15 → 10): bosses are dangerous but never a 10-minute slog
const BOSS_HEALTH_MULTIPLIER: float = 10.0   # was 15.0
const BOSS_GOLD_MULTIPLIER: float = 30.0     # was 25.0 – reward for boss skill shot
const BOSS_DIAMOND_DROP_CHANCE: float = 0.65 # was 0.50 – bosses reliably give diamonds
const BOSS_DIAMOND_AMOUNT: int = 6           # was 5
const BOSS_STAGE_INTERVAL: int = 10

# --- Stage Settings ---
# Enemy count ramps from 10 at stage 1 to 100 at stage 30+, giving new players
# a gentle on-ramp before the full battlefield density kicks in.
# Individual HP and gold are scaled down so that at max count (100):
#   total HP   = 3× what the original 10 enemies gave  →  per-enemy HP   × 0.30
#   total gold = 3× what the original 10 enemies gave  →  per-enemy gold × 0.30
const MIN_ENEMIES_PER_STAGE: int = 10   # stage 1
const MAX_ENEMIES_PER_STAGE: int = 100  # stage 30+
const ENEMY_RAMP_STAGES: int = 30       # number of stages over which count scales up
const SPAWN_WINDOW_SECONDS: float = 13.0  # total time to spawn all enemies (constant)
const ENEMY_HEALTH_STAGE_SCALE: float = 0.30   # per-enemy HP   relative to old single-enemy HP
const ENEMY_GOLD_STAGE_SCALE: float = 0.30     # per-enemy gold relative to old single-enemy gold

## Returns how many enemies spawn on a given stage.
## Linearly interpolates from MIN to MAX over ENEMY_RAMP_STAGES, then stays at MAX.
static func get_enemies_for_stage(stage: int) -> int:
	var t: float = clampf(float(stage - 1) / float(ENEMY_RAMP_STAGES - 1), 0.0, 1.0)
	return roundi(lerpf(float(MIN_ENEMIES_PER_STAGE), float(MAX_ENEMIES_PER_STAGE), t))

## Returns the spawn interval (seconds between enemies) for a given stage,
## keeping the total spawn window constant at SPAWN_WINDOW_SECONDS.
static func get_spawn_interval(stage: int) -> float:
	return SPAWN_WINDOW_SECONDS / float(get_enemies_for_stage(stage))

# --- Rebirth Settings ---
# Requirement growth reduced 10× → 7×:
#   Rebirth 0: 1 M  (unchanged)
#   Rebirth 1: 7 M  (was 10 M)
#   Rebirth 2: 49 M (was 100 M)
#   Rebirth 3: 343 M (was 1 B)  ← the previous wall
# This gives 2-4 extra stages of breathing room per cycle.
const BASE_REBIRTH_GOLD_REQUIREMENT: float = 1000000.0 # 1 Million Gold
const REBIRTH_REQUIREMENT_GROWTH: float = 7.0           # was 10.0
const REBIRTH_POINT_BASE: float = 1.0

# --- Offline Earnings ---
const OFFLINE_DURATION_CAP_SECONDS: float = 86400.0 # 24 hours
const OFFLINE_EFFICIENCY: float = 0.85 # 85% of active farming rate

# --- Super Critical Permanent Upgrade ---
const SUPER_CRIT_BASE_COST: float = 15.0
const SUPER_CRIT_COST_MULT: float = 1.45
const SUPER_CRIT_CHANCE_PER_LEVEL: float = 0.01 # 1% chance per level
const SUPER_CRIT_MAX_CHANCE: float = 0.25      # 25% max chance
const SUPER_CRIT_MAX_LEVEL: int = 25
const SUPER_CRIT_DAMAGE_MULTIPLIER: float = 2.0 # Multiplies already-calculated critical damage by 2x

# --- Modular Ultimate Ability System ---
const ULTIMATE_SHOTS_REQUIRED: int = 100         # 100 valid player shots for 100% charge
const RAY_BEAM_DURATION: float = 10.0           # 10 seconds duration
const RAY_BEAM_TICK_INTERVAL: float = 0.1       # Damage tick every 0.1 seconds
const RAY_BEAM_DAMAGE_MULT: float = 10.0        # Each tick deals 10x Player DPS
const RAY_BEAM_WIDTH_RATIO: float = 0.25        # 25% of viewport width
const ULTIMATE_BUTTON_DIAMETER_RATIO: float = 0.135 # ~146px circle: comfortable thumb target without crowding the currency row

# --- Bullet Special Effects Balance ---
# Unlocks at 5 completed rebirths. Permanent across all subsequent rebirths.
const BULLET_EFFECTS_MIN_REBIRTHS: int = 5

# 1. Frigid: Freeze for 3s, then permanent slow up to 67% (cap at lvl 23)
const FRIGID_BASE_COST: float = 10.0
const FRIGID_COST_MULT: float = 1.75
const FRIGID_MAX_LEVEL: int = 23
const FRIGID_FREEZE_DURATION: float = 3.0
const FRIGID_SLOW_PER_LEVEL: float = 0.03
const FRIGID_MAX_SLOW: float = 0.67

# 2. Fractal: Bonus damage = % of Enemy Current HP up to 2.0% (cap at lvl 20)
const FRACTAL_BASE_COST: float = 15.0
const FRACTAL_COST_MULT: float = 1.85
const FRACTAL_MAX_LEVEL: int = 20
const FRACTAL_PERCENT_PER_LEVEL: float = 0.001 # 0.1%
const FRACTAL_MAX_PERCENT: float = 0.02       # 2.0%
const FRACTAL_BOSS_RATIO: float = 0.25        # Bosses take 1/4 of Fractal damage

# 3. Fracture: Instant execution if Current HP <= % of Max HP up to 20% (cap at lvl 10)
const FRACTURE_BASE_COST: float = 20.0
const FRACTURE_COST_MULT: float = 2.1
const FRACTURE_MAX_LEVEL: int = 10
const FRACTURE_THRESHOLD_PER_LEVEL: float = 0.02 # 2%
const FRACTURE_MAX_THRESHOLD: float = 0.20       # 20%

## Helper formula for Frigid slow percentage
static func calculate_frigid_slow(level: int) -> float:
	if level <= 0:
		return 0.0
	return minf(float(level) * FRIGID_SLOW_PER_LEVEL, FRIGID_MAX_SLOW)

## Helper formula for Fractal bonus damage percentage of current HP
static func calculate_fractal_percentage(level: int) -> float:
	if level <= 0:
		return 0.0
	return minf(float(level) * FRACTAL_PERCENT_PER_LEVEL, FRACTAL_MAX_PERCENT)

## Helper formula for Fracture execution threshold percentage of max HP
static func calculate_fracture_threshold(level: int) -> float:
	if level <= 0:
		return 0.0
	return minf(float(level) * FRACTURE_THRESHOLD_PER_LEVEL, FRACTURE_MAX_THRESHOLD)

# Helper calculation methods using BigNumber
static func get_enemy_health(stage: int, is_boss: bool = false) -> BigNumber:
	var base_health := BigNumber.from_float(BASE_ENEMY_HEALTH * ENEMY_HEALTH_STAGE_SCALE)
	var growth := BigNumber.from_float(ENEMY_HEALTH_GROWTH).pow_int(maxi(0, stage - 1))
	var health := base_health.mul(growth)
	if is_boss:
		# Boss uses full (unscaled) health × multiplier — it's a solo enemy
		health = BigNumber.from_float(BASE_ENEMY_HEALTH).mul(growth).mul_float(BOSS_HEALTH_MULTIPLIER)
	return health

static func get_enemy_gold(stage: int, is_boss: bool = false) -> BigNumber:
	var base_gold := BigNumber.from_float(BASE_ENEMY_GOLD * ENEMY_GOLD_STAGE_SCALE)
	var growth := BigNumber.from_float(ENEMY_GOLD_GROWTH).pow_int(maxi(0, stage - 1))
	var gold := base_gold.mul(growth)
	if is_boss:
		# Boss uses full (unscaled) gold × multiplier
		gold = BigNumber.from_float(BASE_ENEMY_GOLD).mul(growth).mul_float(BOSS_GOLD_MULTIPLIER)
	return gold

static func get_rebirth_gold_requirement(rebirth_count: int) -> BigNumber:
	var base_req := BigNumber.from_float(BASE_REBIRTH_GOLD_REQUIREMENT)
	var growth := BigNumber.from_float(REBIRTH_REQUIREMENT_GROWTH).pow_int(rebirth_count)
	return base_req.mul(growth)

static func calculate_rebirth_points(gold: BigNumber) -> BigNumber:
	# Formula: floor( (gold / 1,000,000) ^ 0.55 )
	# Exponent raised from 0.5 → 0.55: reward scales slightly faster at high gold,
	# so late-game players accumulate RP quicker and spend more on perms.
	var base_req := BigNumber.from_float(BASE_REBIRTH_GOLD_REQUIREMENT)
	if gold.is_less_than(base_req):
		return BigNumber.zero()
	var ratio := gold.div(base_req)
	var points := ratio.pow_float(0.55)
	return points.clamp_zero()
