// Ensure a provisioned CLI still discovers its outer package and install method.
module codex_install_context

import io.util
import os
import std_path

fn test_bundle_executable_preserves_package_layout_and_install_method() ! {
	home := util.temp_dir(pattern: 'codex-install-bundle-')!
	defer { os.rmdir_all(home) or {} }
	package_path := os.join_path(home, 'packages/standalone/releases/test')
	executable := os.join_path(package_path, 'CodexCLI.app/Contents/MacOS/codex')
	os.mkdir_all(os.dir(executable))!
	os.write_file(executable, '')!
	for directory in [bin_dirname, resources_dirname, path_dirname] {
		os.mkdir_all(os.join_path(package_path, directory))!
	}
	os.write_file(os.join_path(package_path, package_metadata_filename), '{"version":"1.2.3"}')!
	package_view := std_path.Path.new(&package_path)
	package := canonical_absolute_path(&package_view) or { panic('expected canonical package') }
	bin_dir := package.join(&bin_dirname)
	resources_dir := package.join(&resources_dirname)
	path_dir := package.join(&path_dirname)
	context := InstallContext.from_exe_with_codex_home( /*is_macos*/
	true,
		/*current_exe*/
		std_path.Path.new(&executable), /*method_override*/
		none,
		/*codex_home*/
		std_path.Path.new(&home))
	assert context == InstallContext{
		method:         Standalone{
			release_dir:   package.clone()
			resources_dir: resources_dir.clone()
			platform:      standalone_platform()
		}
		package_layout: CodexPackageLayout{
			package_dir:   package
			bin_dir:       bin_dir
			resources_dir: resources_dir
			path_dir:      path_dir
		}
	}
}
