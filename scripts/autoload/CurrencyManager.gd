extends Node

## Manages all currencies: Gold, Diamonds, and Rebirth Points.

signal gold_changed(amount: BigNumber)
signal diamonds_changed(amount: BigNumber)
signal rebirth_points_changed(amount: BigNumber)
signal currency_rewarded(type: String, amount: BigNumber, screen_pos: Vector2)

var gold: BigNumber = BigNumber.zero()
var diamonds: BigNumber = BigNumber.zero()
var rebirth_points: BigNumber = BigNumber.zero()

func _ready() -> void:
	if gold == null:
		gold = BigNumber.zero()
	if diamonds == null:
		diamonds = BigNumber.zero()
	if rebirth_points == null:
		rebirth_points = BigNumber.zero()

# --- Gold ---
func add_gold(amount: BigNumber, screen_pos: Vector2 = Vector2.ZERO) -> void:
	if amount == null or amount.is_zero() or amount.is_negative():
		return
	gold = gold.add(amount)
	gold_changed.emit(gold)
	if screen_pos != Vector2.ZERO:
		currency_rewarded.emit("gold", amount, screen_pos)

func can_afford_gold(amount: BigNumber) -> bool:
	if amount == null or amount.is_zero():
		return true
	return gold.is_greater_equal(amount)

func spend_gold(amount: BigNumber) -> bool:
	if not can_afford_gold(amount):
		return false
	gold = gold.sub(amount).clamp_zero()
	gold_changed.emit(gold)
	return true

# --- Diamonds ---
func add_diamonds(amount: BigNumber, screen_pos: Vector2 = Vector2.ZERO) -> void:
	if amount == null or amount.is_zero() or amount.is_negative():
		return
	diamonds = diamonds.add(amount)
	diamonds_changed.emit(diamonds)
	if screen_pos != Vector2.ZERO:
		currency_rewarded.emit("diamond", amount, screen_pos)

func can_afford_diamonds(amount: BigNumber) -> bool:
	if amount == null or amount.is_zero():
		return true
	return diamonds.is_greater_equal(amount)

func spend_diamonds(amount: BigNumber) -> bool:
	if not can_afford_diamonds(amount):
		return false
	diamonds = diamonds.sub(amount).clamp_zero()
	diamonds_changed.emit(diamonds)
	return true

# --- Rebirth Points ---
func add_rebirth_points(amount: BigNumber) -> void:
	if amount == null or amount.is_zero() or amount.is_negative():
		return
	rebirth_points = rebirth_points.add(amount)
	rebirth_points_changed.emit(rebirth_points)

func can_afford_rebirth_points(amount: BigNumber) -> bool:
	if amount == null or amount.is_zero():
		return true
	return rebirth_points.is_greater_equal(amount)

func spend_rebirth_points(amount: BigNumber) -> bool:
	if not can_afford_rebirth_points(amount):
		return false
	rebirth_points = rebirth_points.sub(amount).clamp_zero()
	rebirth_points_changed.emit(rebirth_points)
	return true

# --- Rebirth Reset ---
func reset_for_rebirth() -> void:
	gold = BigNumber.zero()
	diamonds = BigNumber.zero()
	gold_changed.emit(gold)
	diamonds_changed.emit(diamonds)
