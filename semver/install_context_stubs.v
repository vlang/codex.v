module semver

// STUB: semver::Version's public owned representation for installation manifests.
// Keep Rust's u64 components and identifier strings; V's standard semver module
// uses signed int components and a less strict parser, so it is not equivalent.
pub struct Version {
pub:
	major u64
	minor u64
	patch u64
	pre   string
	build string
}

// STUB: semver::Version::new constructs a release without prerelease/build labels.
pub fn Version.new(major u64, minor u64, patch u64) Version {
	return Version{ major: major, minor: minor, patch: patch }
}

// STUB: semver::Version's derived Clone owns both identifier strings.
pub fn (version &Version) clone() Version {
	return Version{
		major: version.major
		minor: version.minor
		patch: version.patch
		pre:   version.pre.clone()
		build: version.build.clone()
	}
}

// STUB: semver::Version::parse's strict SemVer 2.0 grammar used by serde Deserialize.
// Other semver crate operations, including version requirements, are not exposed here.
pub fn Version.parse(text &string) !Version {
	major, major_end := parse_component(text, 0)!
	mut index := major_end
	if index >= text.len || (*text)[index] != `.` {
		return error('expected dot after major version')
	}
	index++
	minor, minor_end := parse_component(text, index)!
	index = minor_end
	if index >= text.len || (*text)[index] != `.` {
		return error('expected dot after minor version')
	}
	index++
	patch, patch_end := parse_component(text, index)!
	index = patch_end
	mut pre := ''
	mut build := ''
	if index < text.len && (*text)[index] == `-` {
		index++
		start := index
		for index < text.len && (*text)[index] != `+` { index++ }
		pre = (*text)[start..index].clone()
		validate_identifiers(&pre, true)!
	}
	if index < text.len && (*text)[index] == `+` {
		index++
		build = (*text)[index..].clone()
		index = text.len
		validate_identifiers(&build, false)!
	}
	if index != text.len { return error('unexpected character in version') }
	return Version{ major: major, minor: minor, patch: patch, pre: pre, build: build }
}

// STUB: the semver parser rejects empty, leading-zero, and overflowing u64 components.
fn parse_component(text &string, start int) !(u64, int) {
	mut index := start
	mut value := u64(0)
	for index < text.len && (*text)[index] >= `0` && (*text)[index] <= `9` {
		digit := u64((*text)[index] - `0`)
		if value > (u64(18446744073709551615) - digit) / 10 {
			return error('version component exceeds u64')
		}
		value = value * 10 + digit
		index++
	}
	if index == start { return error('empty version component') }
	if index - start > 1 && (*text)[start] == `0` {
		return error('leading zero in version component')
	}
	return value, index
}

// STUB: semver identifier validation distinguishes numeric prerelease labels from build metadata.
fn validate_identifiers(text &string, prerelease bool) ! {
	mut start := 0
	mut numeric := true
	for index in 0 .. text.len + 1 {
		if index == text.len || (*text)[index] == `.` {
			if index == start { return error('empty version identifier') }
			if prerelease && numeric && index - start > 1 && (*text)[start] == `0` {
				return error('leading zero in prerelease identifier')
			}
			start = index + 1
			numeric = true
			continue
		}
		byte := (*text)[index]
		if byte >= `0` && byte <= `9` { continue }
		numeric = false
		if !(byte >= `a` && byte <= `z`) && !(byte >= `A` && byte <= `Z`) && byte != `-` {
			return error('invalid version identifier')
		}
	}
}
