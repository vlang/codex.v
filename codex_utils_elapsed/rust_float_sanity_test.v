module codex_utils_elapsed

import math

// Source test helpers from coretests/tests/num/flt2dec/mod.rs. Rust's callback
// is instantiated with the translated exact Dragon formatter. The fixed arrays
// retain the same initialized prefix/capacity distinction as the source slices.
fn decode_float_finite(value f64) FloatDecoded {
	_, decoded := float_decode(value)
	assert decoded.kind == .finite
	return decoded.finite
}

fn assert_exact_digits(decoded &FloatDecoded, capacity int, limit i16, expected &[1024]u8, expected_len int, expected_exp i16) {
	mut buf := [1024]u8{init: `_`}
	len, exponent := float_format_exact(decoded, mut buf, capacity, limit)
	assert len == expected_len
	assert exponent == expected_exp
	for i in 0 .. len {
		assert buf[i] == expected[i]
	}
}

fn check_float_exact(value f64, expected &string, expected_exp i16) {
	// Use a large enough buffer.
	mut expected_buf := [1024]u8{init: `_`}
	decoded := decode_float_finite(value)
	cut := expected.index(' ')
	end := cut or { expected.len - 1 }
	// Check significant digits.
	for i in 1 .. end {
		for j in 0 .. i { expected_buf[j] = (*expected)[j] }
		mut rounded_exp := expected_exp
		if (*expected)[i] >= `5` {
			// Check rounding-to-even: do not round ...x5000... (infinite
			// zeroes) to ...(x+1) when x is even.
			if !(i + 1 < expected.len && (*expected)[i - 1] & 1 == 0
				&& (*expected)[i] == `5` && (*expected)[i + 1] == ` `) {
				// An overflow means all nines rounded up. Keep exactly i
				// digits (100..00), and ignore round_up's extra digit,
				// since its caller is responsible for length adjustment.
				if _ := float_round_up(mut expected_buf, i) { rounded_exp++ }
			}
		}
		assert_exact_digits(&decoded, i, i16(-32768), &expected_buf, i, rounded_exp)
		assert_exact_digits(&decoded, 1024, rounded_exp - i16(i), &expected_buf, i, rounded_exp)
	}

	// Check exact rounding for zero- and negative-width cases.
	mut start := 0
	if (*expected)[0] > `5` {
		expected_buf[0] = `1`
		assert_exact_digits(&decoded, 1024, expected_exp, &expected_buf, 1, expected_exp + 1)
		start = 1
	}
	// Preserve the source's start..-10 range, which is empty for either start.
	end_width := -10
	for i in start .. end_width {
		assert_exact_digits(&decoded, 1024, expected_exp - i16(i), &expected_buf, 0, expected_exp)
	}

	// Check infinite zero digits.
	if cutoff := cut {
		for i in cutoff .. expected.len - 1 {
			for j in 0 .. cutoff { expected_buf[j] = (*expected)[j] }
			for j in cutoff .. i { expected_buf[j] = `0` }
			assert_exact_digits(&decoded, i, i16(-32768), &expected_buf, i, expected_exp)
			assert_exact_digits(&decoded, 1024, expected_exp - i16(i), &expected_buf, i, expected_exp)
		}
	}
}

fn check_float_exact_one(x i64, exponent int, expected &string, expected_exp i16) {
	// Use a large enough buffer. TestableFloat::ldexpi multiplies by exp2.
	mut expected_buf := [1024]u8{init: `_`}
	for i in 0 .. expected.len { expected_buf[i] = (*expected)[i] }
	value := f64(x) * math.exp2(f64(exponent))
	decoded := decode_float_finite(value)
	assert_exact_digits(&decoded, expected.len, i16(-32768), &expected_buf, expected.len, expected_exp)
	assert_exact_digits(&decoded, 1024, expected_exp - i16(expected.len), &expected_buf, expected.len, expected_exp)
}

// In the source comments, three numbers are spaced one ULP apart, and the
// second is formatted. Some cases derive from [1]: Vern Paxson, A Program
// for Testing IEEE Decimal-Binary Conversion, testbase-report.ps.Z, also at
// https://www.icir.org/vern/papers/testbase-report.pdf.
// Rust 1.95.0 f64_exact_sanity_test, same pinned source as rust_float_fixed_test.v.
fn test_f64_exact_sanity() {
	expected_0 := '1000000000000000055511151231257827021181'
	check_float_exact(0.1, &expected_0, i16(0))
	expected_1 := '4500000000000000111022302462515654042363'
	check_float_exact(0.45, &expected_1, i16(0))
	expected_2 := '5                                       '
	check_float_exact(0.5, &expected_2, i16(0))
	expected_3 := '9499999999999999555910790149937383830547'
	check_float_exact(0.95, &expected_3, i16(0))
	expected_4 := '1                                       '
	check_float_exact(100.0, &expected_4, i16(3))
	expected_5 := '9995000000000000000000000000000000000000'
	check_float_exact(999.5, &expected_5, i16(3))
	expected_6 := '3333333333333333148296162562473909929394'
	check_float_exact(1.0 / 3.0, &expected_6, i16(0))
	expected_7 := '3141592000000000162174274009885266423225'
	check_float_exact(3.141592, &expected_7, i16(1))
	expected_8 := '3141592                                 '
	check_float_exact(3.141592e17, &expected_8, i16(18))
	expected_9 := '99999999999999991611392                 '
	check_float_exact(1.0e23, &expected_9, i16(23))
	expected_10 := '1797693134862315708145274237317043567980'
	check_float_exact(math.f64_from_bits(u64(0x7fefffffffffffff)), &expected_10, i16(309))
	expected_11 := '2225073858507201383090232717332404064219'
	check_float_exact(math.f64_from_bits(u64(0x0010000000000000)), &expected_11, i16(-307))
	expected_12 := '4940656458412465441765687928682213723650598026143247644255856825006755072702087518652998363616359923797965646954457177309266567103559397963987747960107818781263007131903114045278458171678489821036887186360569987307230500063874091535649843873124733972731696151400317153853980741262385655911710266585566867681870395603106249319452715914924553293054565444011274801297099995419319894090804165633245247571478690147267801593552386115501348035264934720193790268107107491703332226844753335720832431936092382893458368060106011506169809753078342277318329247904982524730776375927247874656084778203734469699533647017972677717585125660551199131504891101451037862738167250955837389733598993664809941164205702637090279242767544565229087538682506419718265533447265625         '
	check_float_exact(math.f64_from_bits(u64(1)), &expected_12, i16(-323))
	// [1], Table 3: Stress Inputs for Converting 53-bit Binary to Decimal, < 1/2 ULP.
	expected_13 := '9'
	check_float_exact_one(i64(8511030020275656), -342, &expected_13, i16(-87))
	expected_14 := '46'
	check_float_exact_one(i64(5201988407066741), -824, &expected_14, i16(-232))
	expected_15 := '141'
	check_float_exact_one(i64(6406892948269899), 237, &expected_15, i16(88))
	expected_16 := '3981'
	check_float_exact_one(i64(8431154198732492), 72, &expected_16, i16(38))
	expected_17 := '41040'
	check_float_exact_one(i64(6475049196144587), 99, &expected_17, i16(46))
	expected_18 := '292084'
	check_float_exact_one(i64(8274307542972842), 726, &expected_18, i16(235))
	expected_19 := '2891946'
	check_float_exact_one(i64(5381065484265332), -456, &expected_19, i16(-121))
	expected_20 := '43787718'
	check_float_exact_one(i64(6761728585499734), -1057, &expected_20, i16(-302))
	expected_21 := '122770163'
	check_float_exact_one(i64(7976538478610756), 376, &expected_21, i16(130))
	expected_22 := '1841552452'
	check_float_exact_one(i64(5982403858958067), 377, &expected_22, i16(130))
	expected_23 := '54835744350'
	check_float_exact_one(i64(5536995190630837), 93, &expected_23, i16(44))
	expected_24 := '389190181146'
	check_float_exact_one(i64(7225450889282194), 710, &expected_24, i16(230))
	expected_25 := '1945950905732'
	check_float_exact_one(i64(7225450889282194), 709, &expected_25, i16(230))
	expected_26 := '14460958381605'
	check_float_exact_one(i64(8703372741147379), 117, &expected_26, i16(52))
	expected_27 := '417367747458531'
	check_float_exact_one(i64(8944262675275217), -1001, &expected_27, i16(-285))
	expected_28 := '1107950772878888'
	check_float_exact_one(i64(7459803696087692), -707, &expected_28, i16(-196))
	expected_29 := '12345501366327440'
	check_float_exact_one(i64(6080469016670379), -381, &expected_29, i16(-98))
	expected_30 := '925031711960365024'
	check_float_exact_one(i64(8385515147034757), 721, &expected_30, i16(233))
	expected_31 := '4198047150284889840'
	check_float_exact_one(i64(7514216811389786), -828, &expected_31, i16(-233))
	expected_32 := '11716315319786511046'
	check_float_exact_one(i64(8397297803260511), -345, &expected_32, i16(-87))
	expected_33 := '432810072844612493629'
	check_float_exact_one(i64(6733459239310543), 202, &expected_33, i16(77))
	expected_34 := '3317710118160031081518'
	check_float_exact_one(i64(8091450587292794), -473, &expected_34, i16(-126))
	// [1], Table 4: Stress Inputs for Converting 53-bit Binary to Decimal, > 1/2 ULP.
	expected_35 := '3'
	check_float_exact_one(i64(6567258882077402), 952, &expected_35, i16(303))
	expected_36 := '76'
	check_float_exact_one(i64(6712731423444934), 535, &expected_36, i16(177))
	expected_37 := '378'
	check_float_exact_one(i64(6712731423444934), 534, &expected_37, i16(177))
	expected_38 := '4350'
	check_float_exact_one(i64(5298405411573037), -957, &expected_38, i16(-272))
	expected_39 := '23037'
	check_float_exact_one(i64(5137311167659507), -144, &expected_39, i16(-27))
	expected_40 := '126301'
	check_float_exact_one(i64(6722280709661868), 363, &expected_40, i16(126))
	expected_41 := '7142211'
	check_float_exact_one(i64(5344436398034927), -169, &expected_41, i16(-35))
	expected_42 := '13934574'
	check_float_exact_one(i64(8369123604277281), -853, &expected_42, i16(-240))
	expected_43 := '141463449'
	check_float_exact_one(i64(8995822108487663), -780, &expected_43, i16(-218))
	expected_44 := '4539277920'
	check_float_exact_one(i64(8942832835564782), -383, &expected_44, i16(-99))
	expected_45 := '22696389598'
	check_float_exact_one(i64(8942832835564782), -384, &expected_45, i16(-99))
	expected_46 := '113481947988'
	check_float_exact_one(i64(8942832835564782), -385, &expected_46, i16(-99))
	expected_47 := '7700366561890'
	check_float_exact_one(i64(6965949469487146), -249, &expected_47, i16(-59))
	expected_48 := '38501832809448'
	check_float_exact_one(i64(6965949469487146), -250, &expected_48, i16(-59))
	expected_49 := '192509164047238'
	check_float_exact_one(i64(6965949469487146), -251, &expected_49, i16(-59))
	expected_50 := '6898586531774201'
	check_float_exact_one(i64(7487252720986826), 548, &expected_50, i16(181))
	expected_51 := '13076622631878654'
	check_float_exact_one(i64(5592117679628511), 164, &expected_51, i16(66))
	expected_52 := '136052020756121240'
	check_float_exact_one(i64(8887055249355788), 665, &expected_52, i16(217))
	expected_53 := '3592810217475959676'
	check_float_exact_one(i64(6994187472632449), 690, &expected_53, i16(224))
	expected_54 := '89125197712484551899'
	check_float_exact_one(i64(8797576579012143), 588, &expected_54, i16(193))
	expected_55 := '558769757362301140950'
	check_float_exact_one(i64(7363326733505337), 272, &expected_55, i16(98))
	expected_56 := '1176257830728540379990'
	check_float_exact_one(i64(8549497411294502), -448, &expected_56, i16(-118))
}
