module serde_json

import math
import strconv

// src/value/mod.rs::Value: Null, Bool, String, Number, Array, and Object.
// The private discriminant represents the source payload enum in V.
enum Kind {
	null_value
	boolean
	string_value
	number
	array
	object
}

// Represents any valid JSON value. The tag selects one owned payload:
// boolean/number/string text, array children, or parallel object keys/children.
// Number text is the source arbitrary_precision String representation. Object
// entries retain insertion order with preserve_order and replace duplicate keys.
// Default is Null, matching src/value/mod.rs::Default.
pub struct Value {
mut:
	kind     Kind
	text     string
	children []Value
	keys     []string
}

// src/de.rs::Deserializer over StrRead/SliceRead. V stores its borrowed
// input and cursor together; depth is 128 minus remaining_depth. The content
// flag selects Serde ContentVisitor instead of serde_json ValueVisitor; the
// slice flag delays UTF-8 validation until SliceRead finishes a string.
struct Parser {
	text        &string
	content     bool
	slice_input bool
mut:
	position int
	depth    int
}

// src/de.rs::parse_whitespace consumes only JSON's four whitespace bytes.
fn (mut parser Parser) skip_space() {
	for parser.position < parser.text.len && (*parser.text)[parser.position] in [` `, `\t`, `\r`,
		`\n`] {
		parser.position++
	}
}

// STUB: serde_json parser's byte consumption with end-of-input error.
fn (mut parser Parser) take() !u8 {
	if parser.position >= parser.text.len {
		return error('unexpected end of input')
	}
	value := (*parser.text)[parser.position]
	parser.position++
	return value
}

// src/de.rs::f64_from_parts for the default typed-number parser, with the
// source binary64 POW10 table. arbitrary_precision affects deserialize_any,
// while typed numeric visitors still use this bounded parser.
fn f64_from_parts(positive bool, significand u64, decimal_exponent i64) !f64 {
	mut value := f64(significand)
	mut exponent := decimal_exponent
	for {
		absolute := if exponent < 0 { -exponent } else { exponent }
		if absolute < powers_of_ten.len {
			power := powers_of_ten[int(absolute)]
			if exponent >= 0 {
				value *= power
				if math.is_inf(value, 0) {
					return error('number out of range')
				}
			} else {
				value /= power
			}
			break
		}
		if value == 0 {
			break
		}
		if exponent >= 0 {
			return error('number out of range')
		}
		value /= 1e308
		exponent += 308
	}
	return if positive { value } else { -value }
}

// STUB: serde_json's shortest-roundtrip finite f64 rendering uses V's Ryū implementation,
// with the same decimal/scientific cutoffs as its float serializer.
fn format_float(value f64) string {
	if value == 0 {
		return if value.str().starts_with('-') { '-0.0' } else { '0.0' }
	}
	scientific := strconv.ftoa_64(value)
	parts := scientific.split('e')
	if parts.len != 2 {
		return scientific
	}
	exponent := int(backend_banners_parse_decimal_i64(&parts[1], true) or { 0 })
	negative := parts[0].starts_with('-')
	coefficient := if negative { parts[0][1..] } else { parts[0] }
	digits := coefficient.replace('.', '')
	sign := if negative { '-' } else { '' }
	if exponent >= -5 && exponent < 16 {
		point := exponent + 1
		if point <= 0 {
			return sign + '0.' + '0'.repeat(-point) + digits
		}
		if point >= digits.len {
			return sign + digits + '0'.repeat(point - digits.len) + '.0'
		}
		return sign + digits[..point] + '.' + digits[point..]
	}
	return sign + coefficient + 'e' + if exponent >= 0 { '+${exponent}' } else { '${exponent}' }
}

// src/de.rs::POW10: powers of ten, indexed 0 through 308.
const powers_of_ten = [f64(1e000), 1e001, 1e002, 1e003, 1e004, 1e005, 1e006, 1e007, 1e008, 1e009,
	1e010, 1e011, 1e012, 1e013, 1e014, 1e015, 1e016, 1e017, 1e018, 1e019, 1e020, 1e021, 1e022,
	1e023, 1e024, 1e025, 1e026, 1e027, 1e028, 1e029, 1e030, 1e031, 1e032, 1e033, 1e034, 1e035,
	1e036, 1e037, 1e038, 1e039, 1e040, 1e041, 1e042, 1e043, 1e044, 1e045, 1e046, 1e047, 1e048,
	1e049, 1e050, 1e051, 1e052, 1e053, 1e054, 1e055, 1e056, 1e057, 1e058, 1e059, 1e060, 1e061,
	1e062, 1e063, 1e064, 1e065, 1e066, 1e067, 1e068, 1e069, 1e070, 1e071, 1e072, 1e073, 1e074,
	1e075, 1e076, 1e077, 1e078, 1e079, 1e080, 1e081, 1e082, 1e083, 1e084, 1e085, 1e086, 1e087,
	1e088, 1e089, 1e090, 1e091, 1e092, 1e093, 1e094, 1e095, 1e096, 1e097, 1e098, 1e099, 1e100,
	1e101, 1e102, 1e103, 1e104, 1e105, 1e106, 1e107, 1e108, 1e109, 1e110, 1e111, 1e112, 1e113,
	1e114, 1e115, 1e116, 1e117, 1e118, 1e119, 1e120, 1e121, 1e122, 1e123, 1e124, 1e125, 1e126,
	1e127, 1e128, 1e129, 1e130, 1e131, 1e132, 1e133, 1e134, 1e135, 1e136, 1e137, 1e138, 1e139,
	1e140, 1e141, 1e142, 1e143, 1e144, 1e145, 1e146, 1e147, 1e148, 1e149, 1e150, 1e151, 1e152,
	1e153, 1e154, 1e155, 1e156, 1e157, 1e158, 1e159, 1e160, 1e161, 1e162, 1e163, 1e164, 1e165,
	1e166, 1e167, 1e168, 1e169, 1e170, 1e171, 1e172, 1e173, 1e174, 1e175, 1e176, 1e177, 1e178,
	1e179, 1e180, 1e181, 1e182, 1e183, 1e184, 1e185, 1e186, 1e187, 1e188, 1e189, 1e190, 1e191,
	1e192, 1e193, 1e194, 1e195, 1e196, 1e197, 1e198, 1e199, 1e200, 1e201, 1e202, 1e203, 1e204,
	1e205, 1e206, 1e207, 1e208, 1e209, 1e210, 1e211, 1e212, 1e213, 1e214, 1e215, 1e216, 1e217,
	1e218, 1e219, 1e220, 1e221, 1e222, 1e223, 1e224, 1e225, 1e226, 1e227, 1e228, 1e229, 1e230,
	1e231, 1e232, 1e233, 1e234, 1e235, 1e236, 1e237, 1e238, 1e239, 1e240, 1e241, 1e242, 1e243,
	1e244, 1e245, 1e246, 1e247, 1e248, 1e249, 1e250, 1e251, 1e252, 1e253, 1e254, 1e255, 1e256,
	1e257, 1e258, 1e259, 1e260, 1e261, 1e262, 1e263, 1e264, 1e265, 1e266, 1e267, 1e268, 1e269,
	1e270, 1e271, 1e272, 1e273, 1e274, 1e275, 1e276, 1e277, 1e278, 1e279, 1e280, 1e281, 1e282,
	1e283, 1e284, 1e285, 1e286, 1e287, 1e288, 1e289, 1e290, 1e291, 1e292, 1e293, 1e294, 1e295,
	1e296, 1e297, 1e298, 1e299, 1e300, 1e301, 1e302, 1e303, 1e304, 1e305, 1e306, 1e307, 1e308]
