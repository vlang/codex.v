module semver

fn test_install_manifest_semver_preserves_unsigned_components_and_labels() {
	mut source := '18446744073709551615.4294967296.3-alpha.1+build.001'
	$if ownership ? {
		source = source.to_owned()
	}
	for _ in 0 .. 2 {
		assert Version.parse(&source)! == Version{
			major: u64(18446744073709551615)
			minor: u64(4294967296)
			patch: 3
			pre:   'alpha.1'
			build: 'build.001'
		}
	}
	assert source.ends_with('alpha.1+build.001')
}

fn test_install_manifest_semver_rejects_non_semver_versions() {
	for source in ['', '1', '1.2', '01.2.3', '1.02.3', '1.2.03', '1.2.3.4', '1.2.3-', '1.2.3+',
		'1.2.3-01', '1.2.3-alpha..1', '1.2.3+build..1', '1.2.3+build+more', '1.2.3-alpha_1', '1.2.3-α',
		' 1.2.3', '1.2.3 ', '18446744073709551616.0.0'] {
		if version := Version.parse(&source) {
			assert false, 'accepted invalid version ${source}: ${version}'
		}
	}
}
