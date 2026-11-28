module codex_install_context

import codex_utils_absolute_path
import io.util
import os
import semver
import std_path

const test_resource_name = 'codex-test-helper'

fn executable_name_for_test() string {
	$if windows {
		return 'codex.exe'
	} $else {
		return 'codex'
	}
}

fn canonical_path_for_test(path &string) codex_utils_absolute_path.AbsolutePathBuf {
	view := std_path.Path.new(path)
	return canonical_absolute_path(&view) or { panic('expected canonical path: ${path}') }
}

fn command_bytes_for_test(command std_path.PathBuf) string {
	view := command.as_path()
	return view.to_path_buf()
}

fn test_code_mode_host_program_prefers_package_resource_over_legacy_binary() ! {
	package_dir := util.temp_dir(pattern: 'codex-install-')!
	defer { os.rmdir_all(package_dir) or {} }
	bin_dir := os.join_path(package_dir, bin_dirname)
	resources_dir := os.join_path(package_dir, resources_dirname)
	os.mkdir_all(bin_dir)!
	os.mkdir_all(resources_dir)!
	os.write_file(os.join_path(package_dir, package_metadata_filename), '{}')!
	exe_path := os.join_path(bin_dir, executable_name_for_test())
	resource_host := os.join_path(resources_dir, code_mode_host_executable_name)
	os.write_file(exe_path, '')!
	os.write_file(os.join_path(bin_dir, code_mode_host_executable_name), 'legacy host')!
	os.write_file(resource_host, 'managed host')!
	context := InstallContext.from_exe( /*is_macos*/
	false,
		/*current_exe*/
		std_path.Path.new(&exe_path), /*method_override*/
		none)
	assert context.code_mode_host_program() == canonical_path_for_test(&resource_host).into_path_buf()
}

fn test_code_mode_host_program_uses_package_resource_without_legacy_binary() ! {
	package_dir := util.temp_dir(pattern: 'codex-install-')!
	defer { os.rmdir_all(package_dir) or {} }
	bin_dir := os.join_path(package_dir, bin_dirname)
	resources_dir := os.join_path(package_dir, resources_dirname)
	os.mkdir_all(bin_dir)!
	os.mkdir_all(resources_dir)!
	os.write_file(os.join_path(package_dir, package_metadata_filename), '{}')!
	exe_path := os.join_path(bin_dir, executable_name_for_test())
	resource_host := os.join_path(resources_dir, code_mode_host_executable_name)
	os.write_file(exe_path, '')!
	os.write_file(resource_host, 'managed host')!
	context := InstallContext.from_exe( /*is_macos*/
	false,
		/*current_exe*/
		std_path.Path.new(&exe_path), /*method_override*/
		none)
	assert context.code_mode_host_program() == canonical_path_for_test(&resource_host).into_path_buf()
}

fn test_code_mode_host_program_ignores_resource_directory_and_uses_legacy_binary() ! {
	package_dir := util.temp_dir(pattern: 'codex-install-')!
	defer { os.rmdir_all(package_dir) or {} }
	bin_dir := os.join_path(package_dir, bin_dirname)
	resources_dir := os.join_path(package_dir, resources_dirname)
	os.mkdir_all(bin_dir)!
	os.mkdir_all(os.join_path(resources_dir, code_mode_host_executable_name))!
	os.write_file(os.join_path(package_dir, package_metadata_filename), '{}')!
	exe_path := os.join_path(bin_dir, executable_name_for_test())
	legacy_host := os.join_path(bin_dir, code_mode_host_executable_name)
	os.write_file(exe_path, '')!
	os.write_file(legacy_host, 'legacy host')!
	context := InstallContext.from_exe( /*is_macos*/
	false,
		/*current_exe*/
		std_path.Path.new(&exe_path), /*method_override*/
		none)
	assert context.code_mode_host_program() == canonical_path_for_test(&legacy_host).into_path_buf()
}

fn test_detects_standalone_install_from_release_layout() ! {
	codex_home := util.temp_dir(pattern: 'codex-install-')!
	defer { os.rmdir_all(codex_home) or {} }
	release_dir := os.join_path(codex_home, 'packages/standalone/releases/1.2.3-x86_64-unknown-linux-musl')
	resources_dir := os.join_path(release_dir, resources_dirname)
	os.mkdir_all(resources_dir)!
	exe_path := os.join_path(release_dir, executable_name_for_test())
	os.write_file(exe_path, '')!
	os.write_file(os.join_path(release_dir, code_mode_host_executable_name), '')!
	os.write_file(os.join_path(resources_dir, code_mode_host_executable_name), 'managed host')!
	os.write_file(os.join_path(resources_dir, command_bytes_for_test(default_rg_command())), '')!
	os.write_file(os.join_path(resources_dir, test_resource_name), '')!
	canonical_release_dir := canonical_path_for_test(&release_dir)
	canonical_resources_dir := canonical_path_for_test(&resources_dir)
	context := InstallContext.from_exe_with_codex_home( /*is_macos*/
	false,
		/*current_exe*/
		std_path.Path.new(&exe_path), /*method_override*/
		none,
		/*codex_home*/
		std_path.Path.new(&codex_home))
	assert context == InstallContext{
		method:         Standalone{
			release_dir:   canonical_release_dir.clone()
			resources_dir: canonical_resources_dir.clone()
			platform:      standalone_platform()
		}
		package_layout: none
	}
	assert context.code_mode_host_program_from_exe(std_path.Path.new(&exe_path)) == canonical_release_dir.join(&code_mode_host_executable_name).into_path_buf()
	assert context.code_mode_host_program() == canonical_resources_dir.join(&code_mode_host_executable_name).into_path_buf()
	resource_name := std_path.Path.new(&test_resource_name)
	assert context.bundled_resource(&resource_name) == ?codex_utils_absolute_path.AbsolutePathBuf(canonical_resources_dir.join(&test_resource_name))
}

fn test_standalone_rg_falls_back_when_resources_are_missing() ! {
	codex_home := util.temp_dir(pattern: 'codex-install-')!
	defer { os.rmdir_all(codex_home) or {} }
	release_dir := os.join_path(codex_home, 'packages/standalone/releases/1.2.3-x86_64-unknown-linux-musl')
	os.mkdir_all(release_dir)!
	exe_path := os.join_path(release_dir, executable_name_for_test())
	os.write_file(exe_path, '')!
	context := InstallContext.from_exe_with_codex_home( /*is_macos*/
	false,
		/*current_exe*/
		std_path.Path.new(&exe_path), /*method_override*/
		none,
		/*codex_home*/
		std_path.Path.new(&codex_home))
	assert context.rg_command() == default_rg_command()
}

fn test_detects_package_layout_independently_from_install_method() ! {
	package_dir := util.temp_dir(pattern: 'codex-install-')!
	defer { os.rmdir_all(package_dir) or {} }
	bin_dir := os.join_path(package_dir, bin_dirname)
	resources_dir := os.join_path(package_dir, resources_dirname)
	path_dir := os.join_path(package_dir, path_dirname)
	os.mkdir_all(bin_dir)!
	os.mkdir_all(resources_dir)!
	os.mkdir_all(path_dir)!
	os.write_file(os.join_path(package_dir, package_metadata_filename), '{
  "layoutVersion": 1,
  "version": "1.2.3",
  "target": "x86_64-unknown-linux-musl",
  "variant": "codex",
  "entrypoint": "bin/codex",
  "resourcesDir": "codex-resources",
  "pathDir": "codex-path"
}
')!
	exe_path := os.join_path(bin_dir, executable_name_for_test())
	os.write_file(exe_path, '')!
	os.write_file(os.join_path(bin_dir, code_mode_host_executable_name), '')!
	os.write_file(os.join_path(resources_dir, test_resource_name), '')!
	os.write_file(os.join_path(path_dir, command_bytes_for_test(default_rg_command())), '')!
	$if !windows {
		zsh_path := os.join_path(resources_dir, command_bytes_for_test(zsh_resource_path()))
		os.mkdir_all(os.dir(zsh_path))!
		os.write_file(zsh_path, '')!
	}
	canonical_package_dir := canonical_path_for_test(&package_dir)
	canonical_bin_dir := canonical_path_for_test(&bin_dir)
	canonical_resources_dir := canonical_path_for_test(&resources_dir)
	canonical_path_dir := canonical_path_for_test(&path_dir)
	package_layout := CodexPackageLayout{
		package_dir:   canonical_package_dir
		bin_dir:       canonical_bin_dir.clone()
		resources_dir: canonical_resources_dir.clone()
		path_dir:      canonical_path_dir.clone()
	}
	context := InstallContext.from_exe_with_codex_home( /*is_macos*/
	false,
		/*current_exe*/
		std_path.Path.new(&exe_path), /*method_override*/
		none, /*codex_home*/
		none)
	assert context == InstallContext{ method: Other{}, package_layout: package_layout }
	assert context.package_manifest() == ?CodexPackageManifest(CodexPackageManifest{
		version: semver.Version.new(1, 2, 3)
	})
	assert context.code_mode_host_program_from_exe(std_path.Path.new(&exe_path)) == canonical_bin_dir.join(&code_mode_host_executable_name).into_path_buf()
	assert context.code_mode_host_program() == canonical_bin_dir.join(&code_mode_host_executable_name).into_path_buf()
	rg_name := command_bytes_for_test(default_rg_command())
	assert context.rg_command() == canonical_path_dir.join(&rg_name).into_path_buf()
	resource_name := std_path.Path.new(&test_resource_name)
	assert context.bundled_resource(&resource_name) == ?codex_utils_absolute_path.AbsolutePathBuf(canonical_resources_dir.join(&test_resource_name))
	$if windows {
		assert context.bundled_zsh_path() == none
		assert context.bundled_zsh_bin_dir() == none
	} $else {
		zsh_path := command_bytes_for_test(zsh_resource_path())
		assert context.bundled_zsh_path() == ?codex_utils_absolute_path.AbsolutePathBuf(canonical_resources_dir.join(&zsh_path))
		assert context.bundled_zsh_bin_dir() == ?codex_utils_absolute_path.AbsolutePathBuf(canonical_resources_dir.join(&zsh_dirname).join(&bin_dirname))
	}
}

fn test_code_mode_host_program_accepts_symlinks_to_files() ! {
	$if !windows {
		package_dir := util.temp_dir(pattern: 'codex-install-')!
		defer { os.rmdir_all(package_dir) or {} }
		bin_dir := os.join_path(package_dir, bin_dirname)
		os.mkdir_all(bin_dir)!
		os.write_file(os.join_path(package_dir, package_metadata_filename), '{}')!
		exe_path := os.join_path(bin_dir, 'codex')
		executable_target := os.join_path(package_dir, 'host-target')
		executable_path := os.join_path(bin_dir, code_mode_host_executable_name)
		os.write_file(exe_path, '')!
		os.write_file(executable_target, '')!
		os.symlink(executable_target, executable_path)!
		canonical_bin_dir := canonical_path_for_test(&bin_dir)
		context := InstallContext.from_exe( /*is_macos*/
		false,
			/*current_exe*/
			std_path.Path.new(&exe_path), /*method_override*/
			none)
		assert context.code_mode_host_program_from_exe(std_path.Path.new(&exe_path)) == canonical_bin_dir.join(&code_mode_host_executable_name).into_path_buf()
	}
}

fn test_standalone_package_layout_keeps_standalone_install_method() ! {
	codex_home := util.temp_dir(pattern: 'codex-install-')!
	defer { os.rmdir_all(codex_home) or {} }
	package_dir := os.join_path(codex_home, 'packages/standalone/releases/1.2.3-x86_64-unknown-linux-musl')
	bin_dir := os.join_path(package_dir, bin_dirname)
	resources_dir := os.join_path(package_dir, resources_dirname)
	path_dir := os.join_path(package_dir, path_dirname)
	os.mkdir_all(bin_dir)!
	os.mkdir_all(resources_dir)!
	os.mkdir_all(path_dir)!
	os.write_file(os.join_path(package_dir, package_metadata_filename), '{}')!
	exe_path := os.join_path(bin_dir, executable_name_for_test())
	os.write_file(exe_path, '')!
	os.write_file(os.join_path(resources_dir, test_resource_name), '')!
	os.write_file(os.join_path(path_dir, command_bytes_for_test(default_rg_command())), '')!
	canonical_package_dir := canonical_path_for_test(&package_dir)
	canonical_bin_dir := canonical_path_for_test(&bin_dir)
	canonical_resources_dir := canonical_path_for_test(&resources_dir)
	canonical_path_dir := canonical_path_for_test(&path_dir)
	context := InstallContext.from_exe_with_codex_home( /*is_macos*/
	false,
		/*current_exe*/
		std_path.Path.new(&exe_path), /*method_override*/
		none,
		/*codex_home*/
		std_path.Path.new(&codex_home))
	assert context == InstallContext{
		method:         Standalone{
			release_dir:   canonical_package_dir.clone()
			resources_dir: canonical_resources_dir.clone()
			platform:      standalone_platform()
		}
		package_layout: CodexPackageLayout{
			package_dir:   canonical_package_dir
			bin_dir:       canonical_bin_dir
			resources_dir: canonical_resources_dir.clone()
			path_dir:      canonical_path_dir.clone()
		}
	}
	rg_name := command_bytes_for_test(default_rg_command())
	assert context.rg_command() == canonical_path_dir.join(&rg_name).into_path_buf()
	resource_name := std_path.Path.new(&test_resource_name)
	assert context.bundled_resource(&resource_name) == ?codex_utils_absolute_path.AbsolutePathBuf(canonical_resources_dir.join(&test_resource_name))
}

fn test_npm_managed_package_keeps_package_layout() ! {
	package_dir := util.temp_dir(pattern: 'codex-install-')!
	defer { os.rmdir_all(package_dir) or {} }
	bin_dir := os.join_path(package_dir, bin_dirname)
	path_dir := os.join_path(package_dir, path_dirname)
	os.mkdir_all(bin_dir)!
	os.mkdir_all(path_dir)!
	os.write_file(os.join_path(package_dir, package_metadata_filename), '{}')!
	exe_path := os.join_path(bin_dir, executable_name_for_test())
	os.write_file(exe_path, '')!
	os.write_file(os.join_path(path_dir, command_bytes_for_test(default_rg_command())), '')!
	canonical_path_dir := canonical_path_for_test(&path_dir)
	context := InstallContext.from_exe( /*is_macos*/
	false,
		/*current_exe*/
		std_path.Path.new(&exe_path), /*method_override*/
		InstallMethod(Npm{}))
	assert context.method == InstallMethod(Npm{})
	assert context.package_layout != none
	rg_name := command_bytes_for_test(default_rg_command())
	assert context.rg_command() == canonical_path_dir.join(&rg_name).into_path_buf()
}

fn test_standalone_package_rg_falls_back_when_codex_path_is_missing() ! {
	package_dir := util.temp_dir(pattern: 'codex-install-')!
	defer { os.rmdir_all(package_dir) or {} }
	bin_dir := os.join_path(package_dir, bin_dirname)
	os.mkdir_all(bin_dir)!
	os.write_file(os.join_path(package_dir, package_metadata_filename), '{}')!
	exe_path := os.join_path(bin_dir, executable_name_for_test())
	os.write_file(exe_path, '')!
	context := InstallContext.from_exe_with_codex_home( /*is_macos*/
	false,
		/*current_exe*/
		std_path.Path.new(&exe_path), /*method_override*/
		none, /*codex_home*/
		none)
	assert context.rg_command() == default_rg_command()
}

fn test_bundled_file_lookups_ignore_directories() ! {
	package_dir := util.temp_dir(pattern: 'codex-install-')!
	defer { os.rmdir_all(package_dir) or {} }
	bin_dir := os.join_path(package_dir, bin_dirname)
	resources_dir := os.join_path(package_dir, resources_dirname)
	path_dir := os.join_path(package_dir, path_dirname)
	os.mkdir_all(bin_dir)!
	os.mkdir_all(os.join_path(bin_dir, code_mode_host_executable_name))!
	os.mkdir_all(os.join_path(resources_dir, test_resource_name))!
	os.mkdir_all(os.join_path(path_dir, command_bytes_for_test(default_rg_command())))!
	os.write_file(os.join_path(package_dir, package_metadata_filename), '{}')!
	exe_path := os.join_path(bin_dir, executable_name_for_test())
	os.write_file(exe_path, '')!
	fallback_exe_path := os.join_path(package_dir, 'fallback-codex')
	os.write_file(fallback_exe_path, '')!
	context := InstallContext.from_exe_with_codex_home( /*is_macos*/
	false,
		/*current_exe*/
		std_path.Path.new(&exe_path), /*method_override*/
		none, /*codex_home*/
		none)
	assert context.code_mode_host_program_from_exe(std_path.Path.new(&fallback_exe_path)) == std_path.PathBuf.from(os.join_path(package_dir, code_mode_host_executable_name))
	assert context.rg_command() == default_rg_command()
	resource_name := std_path.Path.new(&test_resource_name)
	assert context.bundled_resource(&resource_name) == none
}

fn test_code_mode_host_program_is_next_to_the_executable_even_when_missing() {
	context := InstallContext{ method: Other{}, package_layout: none }
	exe_path := '/opt/codex/bin/codex'
	assert context.code_mode_host_program_from_exe(std_path.Path.new(&exe_path)) == std_path.PathBuf.from(os.join_path('/opt/codex/bin', code_mode_host_executable_name))
}

fn test_code_mode_host_program_falls_back_to_its_name_when_executable_is_unknown() {
	context := InstallContext{ method: Other{}, package_layout: none }
	assert context.code_mode_host_program_from_exe( /*current_exe*/
	none) == std_path.PathBuf.from(code_mode_host_executable_name)
}

fn test_package_manager_method_overrides_take_precedence() {
	exe_path := '/tmp/codex'
	vite_plus_context := InstallContext.from_exe( /*is_macos*/
	false,
		/*current_exe*/
		std_path.Path.new(&exe_path), /*method_override*/
		InstallMethod(VitePlus{}))
	assert vite_plus_context == InstallContext{ method: VitePlus{}, package_layout: none }
	pnpm_context := InstallContext.from_exe( /*is_macos*/
	false,
		/*current_exe*/
		std_path.Path.new(&exe_path), /*method_override*/
		InstallMethod(Pnpm{}))
	assert pnpm_context == InstallContext{ method: Pnpm{}, package_layout: none }
	npm_context := InstallContext.from_exe( /*is_macos*/
	false,
		/*current_exe*/
		std_path.Path.new(&exe_path), /*method_override*/
		InstallMethod(Npm{}))
	assert npm_context == InstallContext{ method: Npm{}, package_layout: none }
	bun_context := InstallContext.from_exe( /*is_macos*/
	false,
		/*current_exe*/
		std_path.Path.new(&exe_path), /*method_override*/
		InstallMethod(Bun{}))
	assert bun_context == InstallContext{ method: Bun{}, package_layout: none }
}

fn test_brew_is_detected_on_macos_prefixes() {
	exe_path := '/opt/homebrew/bin/codex'
	context := InstallContext.from_exe_with_codex_home( /*is_macos*/
	true,
		/*current_exe*/
		std_path.Path.new(&exe_path), /*method_override*/
		none, /*codex_home*/
		none)
	assert context == InstallContext{ method: Brew{}, package_layout: none }
}

fn test_borrowed_install_queries_retain_owned_paths() ! {
	mut package_dir := util.temp_dir(pattern: 'codex-install-owned-')!
	$if ownership ? {
		package_dir = package_dir.to_owned()
	}
	defer { os.rmdir_all(package_dir) or {} }
	bin_dir := os.join_path(package_dir, bin_dirname)
	resources_dir := os.join_path(package_dir, resources_dirname)
	os.mkdir_all(bin_dir)!
	os.mkdir_all(resources_dir)!
	os.write_file(os.join_path(package_dir, package_metadata_filename), '{"version":"1.2.3"}')!
	mut exe_path := os.join_path(bin_dir, executable_name_for_test())
	mut resource_name := test_resource_name.clone()
	$if ownership ? {
		exe_path = exe_path.to_owned()
		resource_name = resource_name.to_owned()
	}
	// V's file-writing API consumes the path; keep the test's owned input for reuse.
	os.write_file(exe_path.clone(), '')!
	os.write_file(os.join_path(resources_dir, resource_name), '')!
	exe_view := std_path.Path.new(&exe_path)
	resource_view := std_path.Path.new(&resource_name)
	for _ in 0 .. 2 {
		context := InstallContext.from_exe_with_codex_home(false, exe_view, none, none)
		for _ in 0 .. 2 {
			assert context.package_manifest() == ?CodexPackageManifest(CodexPackageManifest{ version: semver.Version.new(1, 2, 3) })
			assert context.rg_command() == default_rg_command()
			resource := context.bundled_resource(&resource_view) or { panic('missing owned resource') }
			assert resource.path.ends_with(test_resource_name)
			assert context.bundled_zsh_path() == none
			assert context.bundled_zsh_bin_dir() == none
			assert context.code_mode_host_program_from_exe(exe_view) == std_path.PathBuf.from(os.join_path(bin_dir, code_mode_host_executable_name))
		}
		assert context.package_layout != none
	}
	assert exe_path == os.join_path(bin_dir, executable_name_for_test())
	assert resource_name == test_resource_name
	assert os.is_dir(package_dir)
}

fn test_manifest_deserialization_rejects_malformed_or_missing_versions() {
	for text in ['{}', '{"version":null}', '{"version":42}', '{"version":"1.2"}',
		'{"version":"1.2.3","version":"1.2.3"}', '[]', '["1.2.3","2.0.0"]'] {
		if manifest := CodexPackageManifest.deserialize_json(&text) {
			assert false, 'accepted invalid manifest ${text}: ${manifest}'
		}
	}
	for text in ['{"version":"1.2.3","unknown":{"nested":[true,null]}}', '["1.2.3"]'] {
		assert CodexPackageManifest.deserialize_json(&text)! == CodexPackageManifest{
			version: semver.Version.new(1, 2, 3)
		}
	}
}
