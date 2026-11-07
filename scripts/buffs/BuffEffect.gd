class_name BuffEffect
extends RefCounted

## Modular representation of an individual buff's behavior and modifiers.

var buff_id: String = ""

func _init(p_buff_id: String = "") -> void:
	buff_id = p_buff_id

func get_id() -> String:
	return buff_id

func get_data() -> Dictionary:
	return BuffData.get_buff_def(buff_id)

func is_eligible() -> bool:
	if buff_id == BuffData.BUFF_GUARANTEED_SUPER_CRIT:
		return BuffEffect.check_super_crit_eligibility()
	return true

func modify_final_damage(damage: BigNumber) -> BigNumber:
	if buff_id == BuffData.BUFF_DAMAGE_2X:
		return damage.mul_float(2.0)
	return damage

func modify_gold_reward(gold: BigNumber) -> BigNumber:
	if buff_id == BuffData.BUFF_GOLD_2X:
		return gold.mul_float(2.0)
	return gold

func modify_diamond_amount(diamonds: int) -> int:
	if buff_id == BuffData.BUFF_DIAMOND_2X:
		return diamonds * 2
	return diamonds

static func check_super_crit_eligibility() -> bool:
	# Condition 1: Player's permanent Critical Chance upgrade has reached its maximum level
	var crit_cfg: Dictionary = UpgradeManager.upgrade_configs.get("crit_chance", {})
	var crit_max_level: int = crit_cfg.get("max_level", 45)
	var crit_level: int = UpgradeManager.get_level("crit_chance")
	var is_crit_maxed: bool = (crit_max_level > 0 and crit_level >= crit_max_level)

	# Condition 2: Player has purchased at least one level of permanent Super Critical upgrade
	var super_crit_level: int = 0
	if is_instance_valid(RebirthManager):
		super_crit_level = RebirthManager.get_perm_level("super_crit")
	var has_super_crit: bool = (super_crit_level >= 1)

	return is_crit_maxed and has_super_crit
