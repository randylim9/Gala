class_name BigNumber
extends RefCounted

## Mantissa-exponent representation for infinitely scalable incremental numbers:
## value = mantissa * 10^exponent
## Normalized so 1.0 <= abs(mantissa) < 10.0 for nonzero numbers.

var mantissa: float = 0.0
var exponent: int = 0

const SUFFIXES: Array[String] = [
	"", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No",
	"Dc", "Ud", "Dd", "Td", "Qad", "Qid", "Sxd", "Spd", "Ocd", "Nod", "Vg"
]

func _init(p_mantissa: float = 0.0, p_exponent: int = 0) -> void:
	mantissa = p_mantissa
	exponent = p_exponent
	normalize()

func normalize() -> void:
	if is_nan(mantissa) or is_inf(mantissa):
		mantissa = 0.0
		exponent = 0
		return

	if mantissa == 0.0:
		exponent = 0
		return

	var abs_m: float = abs(mantissa)

	if abs_m < 1e-9 or exponent <= -7:
		mantissa = 0.0
		exponent = 0
		return

	# Fast step using log10 if far from [1.0, 10.0)
	if abs_m >= 10.0 or abs_m < 1.0:
		var exp_shift: int = int(floor(log(abs_m) / log(10.0)))
		mantissa /= pow(10.0, exp_shift)
		exponent += exp_shift

	# Fine adjustment for floating-point inaccuracies
	while abs(mantissa) >= 10.0:
		mantissa /= 10.0
		exponent += 1

	while abs(mantissa) < 1.0 and mantissa != 0.0:
		mantissa *= 10.0
		exponent -= 1

	# Round very tiny mantissa or negative exponent differences near 0
	if abs(mantissa) < 1e-9 or exponent <= -7:
		mantissa = 0.0
		exponent = 0

static func create(p_mantissa: float = 0.0, p_exponent: int = 0) -> BigNumber:
	return BigNumber.new(p_mantissa, p_exponent)

static func from_float(val: float) -> BigNumber:
	return BigNumber.new(val, 0)

static func from_int(val: int) -> BigNumber:
	return BigNumber.new(float(val), 0)

static func zero() -> BigNumber:
	return BigNumber.new(0.0, 0)

static func one() -> BigNumber:
	return BigNumber.new(1.0, 0)

func copy() -> BigNumber:
	var bn := BigNumber.new()
	bn.mantissa = mantissa
	bn.exponent = exponent
	return bn

func is_zero() -> bool:
	return mantissa == 0.0

func is_negative() -> bool:
	return mantissa < 0.0

func clamp_zero() -> BigNumber:
	if mantissa < 0.0:
		return BigNumber.zero()
	return copy()

# --- Comparisons ---

func is_equal(other: BigNumber) -> bool:
	if is_zero() and other.is_zero():
		return true
	if exponent != other.exponent:
		return false
	return is_equal_approx(mantissa, other.mantissa)

func is_greater_than(other: BigNumber) -> bool:
	if is_zero():
		return other.mantissa < 0.0
	if other.is_zero():
		return mantissa > 0.0

	var sign_self: float = sign(mantissa)
	var sign_other: float = sign(other.mantissa)
	if sign_self != sign_other:
		return sign_self > sign_other

	if exponent != other.exponent:
		return (exponent > other.exponent) if sign_self > 0.0 else (exponent < other.exponent)
	return mantissa > other.mantissa

func is_greater_equal(other: BigNumber) -> bool:
	return is_greater_than(other) or is_equal(other)

func is_less_than(other: BigNumber) -> bool:
	return not is_greater_equal(other)

func is_less_equal(other: BigNumber) -> bool:
	return not is_greater_than(other)

# --- Arithmetic Operations ---

func add(other: BigNumber) -> BigNumber:
	if other.is_zero():
		return copy()
	if is_zero():
		return other.copy()

	var exp_diff: int = exponent - other.exponent
	# If difference is larger than double precision (~15 digits), smaller number is negligible
	if exp_diff > 16:
		return copy()
	if exp_diff < -16:
		return other.copy()

	var new_mantissa: float
	var new_exponent: int
	if exp_diff >= 0:
		new_mantissa = mantissa + other.mantissa / pow(10.0, exp_diff)
		new_exponent = exponent
	else:
		new_mantissa = mantissa / pow(10.0, -exp_diff) + other.mantissa
		new_exponent = other.exponent

	return BigNumber.new(new_mantissa, new_exponent)

func sub(other: BigNumber) -> BigNumber:
	if other.is_zero():
		return copy()
	if is_zero():
		return BigNumber.new(-other.mantissa, other.exponent)

	var exp_diff: int = exponent - other.exponent
	if exp_diff > 16:
		return copy()
	if exp_diff < -16:
		return BigNumber.new(-other.mantissa, other.exponent)

	var new_mantissa: float
	var new_exponent: int
	if exp_diff >= 0:
		new_mantissa = mantissa - other.mantissa / pow(10.0, exp_diff)
		new_exponent = exponent
	else:
		new_mantissa = mantissa / pow(10.0, -exp_diff) - other.mantissa
		new_exponent = other.exponent

	return BigNumber.new(new_mantissa, new_exponent)

func subtract(other: BigNumber) -> BigNumber:
	return sub(other)

func mul(other: BigNumber) -> BigNumber:
	if is_zero() or other.is_zero():
		return BigNumber.zero()
	return BigNumber.new(mantissa * other.mantissa, exponent + other.exponent)

func multiply(other: BigNumber) -> BigNumber:
	return mul(other)

func mul_float(factor: float) -> BigNumber:
	if factor == 0.0 or is_zero():
		return BigNumber.zero()
	return BigNumber.new(mantissa * factor, exponent)

func multiply_float(factor: float) -> BigNumber:
	return mul_float(factor)

func div(other: BigNumber) -> BigNumber:
	if other.is_zero():
		push_error("BigNumber division by zero!")
		return BigNumber.zero()
	if is_zero():
		return BigNumber.zero()
	return BigNumber.new(mantissa / other.mantissa, exponent - other.exponent)

func div_float(divisor: float) -> BigNumber:
	if divisor == 0.0:
		push_error("BigNumber division by zero float!")
		return BigNumber.zero()
	if is_zero():
		return BigNumber.zero()
	return BigNumber.new(mantissa / divisor, exponent)

func pow_int(power: int) -> BigNumber:
	if power == 0:
		return BigNumber.one()
	if power == 1 or is_zero():
		return copy()
	if power < 0:
		var pos_pow := pow_int(-power)
		return BigNumber.one().div(pos_pow)

	var result := BigNumber.one()
	var base_val := copy()
	var p := power
	while p > 0:
		if p % 2 == 1:
			result = result.mul(base_val)
		base_val = base_val.mul(base_val)
		p /= 2
	return result

func pow_float(power: float) -> BigNumber:
	if power == 0.0:
		return BigNumber.one()
	if power == 1.0 or is_zero():
		return copy()
	if mantissa < 0.0:
		push_error("BigNumber pow_float on negative number is not supported.")
		return BigNumber.zero()

	# value = 10^(power * (log10(mantissa) + exponent))
	var log_val: float = (log(mantissa) / log(10.0)) + float(exponent)
	var new_log: float = log_val * power
	var new_exp: int = int(floor(new_log))
	var frac: float = new_log - float(new_exp)
	var new_m: float = pow(10.0, frac)
	return BigNumber.new(new_m, new_exp)

# Convert to standard float if safe (or clamp at float limits)
func to_float() -> float:
	if exponent > 308:
		return INF if mantissa > 0.0 else -INF
	if exponent < -308:
		return 0.0
	return mantissa * pow(10.0, exponent)

# --- Formatting ---

func to_formatted_string() -> String:
	if is_zero() or is_negative():
		return "0"

	var abs_exp := exponent
	if abs_exp < 3:
		var val := to_float()
		if val < 0.05:
			return "0"
		if abs(val - round(val)) < 0.001:
			return str(int(round(val)))
		return "%.1f" % val

	# Standard suffix range (K through Vg, up to 10^65)
	var suffix_idx: int = exponent / 3
	if suffix_idx < SUFFIXES.size() and exponent < 15:
		var rem := exponent % 3
		var display_m: float = mantissa * pow(10.0, rem)
		return "%.2f%s" % [display_m, SUFFIXES[suffix_idx]]

	# For 1e15 and above, use scientific notation (e.g. 1.25e15, 8.75e100)
	return "%.2fe%d" % [mantissa, exponent]

func _to_string() -> String:
	return to_formatted_string()

# --- Serialization ---

func to_dict() -> Dictionary:
	return {
		"m": mantissa,
		"e": exponent
	}

static func from_dict(data: Dictionary) -> BigNumber:
	if not data.has("m") or not data.has("e"):
		return BigNumber.zero()
	return BigNumber.new(float(data["m"]), int(data["e"]))
