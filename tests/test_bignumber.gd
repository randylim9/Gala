extends SceneTree

const BigNumber = preload("res://scripts/systems/BigNumber.gd")

func _init() -> void:
	print("--- Running BigNumber Tests ---")
	test_basic_creation()
	test_arithmetic()
	test_comparisons()
	test_powers()
	test_formatting()
	test_serialization()
	print("--- All BigNumber Tests Passed! ---")
	quit(0)

func assert_true(cond: bool, msg: String) -> void:
	if not cond:
		push_error("Assertion failed: " + msg)
		quit(1)

func test_basic_creation() -> void:
	var n1 := BigNumber.from_float(1500.0)
	assert_true(is_equal_approx(n1.mantissa, 1.5) and n1.exponent == 3, "1500 should be 1.5e3")

	var n2 := BigNumber.from_float(0.0)
	assert_true(n2.is_zero() and n2.exponent == 0, "Zero should have exponent 0")

	var n3 := BigNumber.create(10.0, 5)
	assert_true(is_equal_approx(n3.mantissa, 1.0) and n3.exponent == 6, "10.0e5 normalizes to 1.0e6")

func test_arithmetic() -> void:
	var a := BigNumber.create(1.5, 3) # 1500
	var b := BigNumber.create(5.0, 2) # 500
	var sum := a.add(b) # 2000 -> 2.0e3
	assert_true(is_equal_approx(sum.mantissa, 2.0) and sum.exponent == 3, "1500 + 500 = 2000")

	var diff := a.sub(b) # 1000 -> 1.0e3
	assert_true(is_equal_approx(diff.mantissa, 1.0) and diff.exponent == 3, "1500 - 500 = 1000")

	var prod := a.mul(b) # 1500 * 500 = 750,000 -> 7.5e5
	assert_true(is_equal_approx(prod.mantissa, 7.5) and prod.exponent == 5, "1500 * 500 = 7.5e5")

	var quot := a.div(b) # 1500 / 500 = 3 -> 3.0e0
	assert_true(is_equal_approx(quot.mantissa, 3.0) and quot.exponent == 0, "1500 / 500 = 3.0")

	# Test very large arithmetic
	var huge1 := BigNumber.create(2.5, 50)
	var huge2 := BigNumber.create(4.0, 50)
	var huge_sum := huge1.add(huge2)
	assert_true(is_equal_approx(huge_sum.mantissa, 6.5) and huge_sum.exponent == 50, "huge sum")

	var huge_prod := huge1.mul(huge2) # 2.5 * 4 = 10 -> 1.0e101
	assert_true(is_equal_approx(huge_prod.mantissa, 1.0) and huge_prod.exponent == 101, "huge prod")

func test_comparisons() -> void:
	var a := BigNumber.create(1.5, 10)
	var b := BigNumber.create(2.0, 10)
	var c := BigNumber.create(9.0, 9)

	assert_true(b.is_greater_than(a), "2.0e10 > 1.5e10")
	assert_true(a.is_greater_than(c), "1.5e10 > 9.0e9")
	assert_true(c.is_less_than(a), "9.0e9 < 1.5e10")
	assert_true(a.is_equal(BigNumber.create(1.5, 10)), "equality test")

func test_powers() -> void:
	var base := BigNumber.from_float(2.0)
	var p10 := base.pow_int(10) # 1024 -> 1.024e3
	assert_true(is_equal_approx(p10.mantissa, 1.024) and p10.exponent == 3, "2^10 = 1024")

	var p_float := BigNumber.from_float(10.0).pow_float(2.5) # 10^2.5 = ~316.2277
	assert_true(is_equal_approx(p_float.to_float(), 316.2277), "10^2.5 approx 316.2277")

func test_formatting() -> void:
	assert_true(BigNumber.from_float(950.0).to_formatted_string() == "950", "format 950")
	assert_true(BigNumber.from_float(1250.0).to_formatted_string() == "1.25K", "format 1.25K")
	assert_true(BigNumber.create(3.4, 6).to_formatted_string() == "3.40M", "format 3.40M")
	assert_true(BigNumber.create(7.2, 9).to_formatted_string() == "7.20B", "format 7.20B")
	assert_true(BigNumber.create(4.6, 12).to_formatted_string() == "4.60T", "format 4.60T")
	assert_true(BigNumber.create(1.25, 15).to_formatted_string() == "1.25e15", "format 1.25e15")
	assert_true(BigNumber.create(8.75, 100).to_formatted_string() == "8.75e100", "format 8.75e100")

func test_serialization() -> void:
	var original := BigNumber.create(3.14159, 42)
	var dict := original.to_dict()
	var restored := BigNumber.from_dict(dict)
	assert_true(original.is_equal(restored), "serialization matches")
