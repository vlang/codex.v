module codex_install_context

import codex_utils_absolute_path
import codex_utils_home_dir
import os
import semver
import serde_json
import std_fs
import std_path
import sync

const bin_dirname = 'bin'
const code_mode_host_executable_name = $if windows { 'codex-code-mode-host.exe' } $else { 'codex-code-mode-host' }
const package_metadata_filename = 'codex-package.json'
const path_dirname = 'codex-path'
const releases_dirname = 'releases'
const resources_dirname = 'codex-resources'
const standalone_packages_dirname = 'standalone'
const zsh_dirname = 'zsh'

// Rust's OnceLock returns a shared static reference. The mutex protects lazy
// initialization, and heap owners keep previously returned fixture views valid.
@[heap]
struct CurrentInstallContext {
mut:
	mutex &sync.Mutex     = sync.new_mutex()
	value &InstallContext = unsafe { nil }
}

const current_install_context = &CurrentInstallContext{}

pub enum StandalonePlatform {
	unix
	windows
}

pub struct CodexPackageLayout {
pub:
	// The package root that contains the metadata file and layout directories.
	package_dir codex_utils_absolute_path.AbsolutePathBuf
	// Directory containing the Codex entrypoint executable.
	bin_dir codex_utils_absolute_path.AbsolutePathBuf
	// Directory containing managed helper binaries and data files, when present.
	resources_dir ?codex_utils_absolute_path.AbsolutePathBuf
	// Folder that should be prepended to the PATH, when present.
	path_dir ?codex_utils_absolute_path.AbsolutePathBuf
}

// Version metadata recorded in a bundled Codex runtime package.
pub struct CodexPackageManifest {
pub:
	version semver.Version
}

@[heap]
pub struct InstallContext {
pub:
	method         InstallMethod = Other{}
	package_layout ?CodexPackageLayout
}

pub type InstallMethod = Brew | Bun | Npm | Other | Pnpm | Standalone | VitePlus

pub struct Standalone {
pub:
	// The managed standalone release directory. Legacy installs use paths
	// such as
	// `~/.codex/packages/standalone/releases/0.111.0-x86_64-unknown-linux-musl`.
	// Package-layout installs use the package root that contains `bin/`,
	// `codex-resources/`, and `codex-path/`.
	release_dir codex_utils_absolute_path.AbsolutePathBuf
	// The bundled resource directory for managed dependencies.
	resources_dir ?codex_utils_absolute_path.AbsolutePathBuf
	// The platform of the standalone release, either `Unix` or `Windows`.
	platform StandalonePlatform
}

// A Codex binary launched through the npm-managed `codex.js` shim.
pub struct Npm {}

// A Codex binary launched through the bun-managed `codex.js` shim.
pub struct Bun {}

// A Codex binary launched through the pnpm-managed `codex.js` shim.
pub struct Pnpm {}

// A Codex binary launched through the Vite+-managed `codex.js` shim.
pub struct VitePlus {}

// A Codex binary that appears to come from a Homebrew install prefix.
pub struct Brew {}

// Any other execution environment.
//
// This commonly covers `cargo run`, app-bundled Codex binaries, custom
// internal launchers, and tests that execute Codex from an arbitrary path.
pub struct Other {}

// Path is an allocation-free borrowed view, so ?Path preserves Option<&Path>
// without consuming its owner's bytes. A package layout owns paths instead;
// this explicit borrowed wrapper avoids V's resource-bearing optional references.
struct BorrowedPackageLayout {
	has_value bool
	value     &CodexPackageLayout = unsafe { nil }
}

pub fn InstallContext.from_exe(is_macos bool, current_exe ?std_path.Path, method_override ?InstallMethod) InstallContext {
	if codex_home := codex_utils_home_dir.find_codex_home() {
		return InstallContext.from_exe_with_codex_home(is_macos, current_exe, method_override,
			codex_home.as_path())
	}
	return InstallContext.from_exe_with_codex_home(is_macos, current_exe, method_override, none)
}

fn InstallContext.from_exe_with_codex_home(is_macos bool, current_exe ?std_path.Path, method_override ?InstallMethod, codex_home ?std_path.Path) InstallContext {
	mut package_layout := CodexPackageLayout{}
	mut has_package_layout := false
	if exe_path := current_exe {
		if layout := CodexPackageLayout.from_exe(&exe_path) {
			package_layout = layout
			has_package_layout = true
		}
	}
	method := if method := method_override {
		method
	} else if exe_path := current_exe {
		install_method_from_exe(&exe_path, codex_home, BorrowedPackageLayout{
			has_value: has_package_layout
			value:     &package_layout
		}, is_macos)
	} else {
		InstallMethod(Other{})
	}
	return InstallContext{
		method:         method
		package_layout: if has_package_layout { package_layout } else { none }
	}
}

pub fn InstallContext.current() &InstallContext {
	mut cache := unsafe { current_install_context }
	cache.mutex.lock()
	defer { cache.mutex.unlock() }
	if cache.value == unsafe { nil } {
		method_override := if os.getenv_opt('CODEX_MANAGED_BY_VITE_PLUS') != none {
			?InstallMethod(VitePlus{})
		} else if os.getenv_opt('CODEX_MANAGED_BY_PNPM') != none {
			?InstallMethod(Pnpm{})
		} else if os.getenv_opt('CODEX_MANAGED_BY_NPM') != none {
			?InstallMethod(Npm{})
		} else if os.getenv_opt('CODEX_MANAGED_BY_BUN') != none {
			?InstallMethod(Bun{})
		} else {
			none
		}
		is_macos := $if macos { true } $else { false }
		context := if exe := current_exe_path() {
			InstallContext.from_exe(is_macos, exe.as_path(), method_override)
		} else {
			InstallContext.from_exe(is_macos, none, method_override)
		}
		cache.value = &InstallContext{
			method:         context.method
			package_layout: context.package_layout
		}
	}
	return cache.value
}

// Read the manifest for the package that contains the current executable.
pub fn (context &InstallContext) package_manifest() ?CodexPackageManifest {
	package_layout := context.package_layout or { return none }
	manifest_path := package_layout.package_dir.join(&package_metadata_filename)
	manifest_view := manifest_path.as_path()
	manifest := std_fs.read_to_string(&manifest_view) or { return none }
	return CodexPackageManifest.deserialize_json(&manifest) or { none }
}

pub fn (context &InstallContext) rg_command() std_path.PathBuf {
	if package_layout := context.package_layout {
		if path_dir := package_layout.path_dir {
			command := default_rg_command()
			command_view := command.as_path()
			command_bytes := command_view.to_path_buf()
			bundled_rg := path_dir.join(&command_bytes)
			if bundled_rg.is_file() {
				return bundled_rg.into_path_buf()
			}
		}
	}
	method := &context.method
	match method {
		Standalone {
			command := default_rg_command()
			command_view := command.as_path()
			command_bytes := command_view.to_path_buf()
			if bundled_rg := standalone_bundled_resource(&method, &command_bytes) {
				return bundled_rg.into_path_buf()
			}
		}
		Npm, Bun, Pnpm, VitePlus, Brew, Other {}
	}
	return default_rg_command()
}

pub fn (context &InstallContext) code_mode_host_program() std_path.PathBuf {
	// prefer the one packed under codex-resources
	name := std_path.Path.new(&code_mode_host_executable_name)
	if resource := context.bundled_resource(&name) {
		return resource.into_path_buf()
	}
	if exe := current_exe_path() {
		return context.code_mode_host_program_from_exe(exe.as_path())
	}
	return context.code_mode_host_program_from_exe(none)
}

fn (context &InstallContext) code_mode_host_program_from_exe(current_exe ?std_path.Path) std_path.PathBuf {
	executable_dir := if package_layout := context.package_layout {
		?codex_utils_absolute_path.AbsolutePathBuf(package_layout.bin_dir.clone())
	} else {
		method := &context.method
		if method is Standalone {
			?codex_utils_absolute_path.AbsolutePathBuf(method.release_dir.clone())
		} else if exe_path := current_exe {
			if parent := exe_path.parent() {
				canonical_absolute_path(&parent)
			} else {
				none
			}
		} else {
			none
		}
	}
	if directory := executable_dir {
		executable := directory.join(&code_mode_host_executable_name)
		if executable.is_file() {
			return executable.into_path_buf()
		}
	}
	if exe_path := current_exe {
		if parent := exe_path.parent() {
			return std_path.PathBuf.from(parent.join(&code_mode_host_executable_name))
		}
	}
	return std_path.PathBuf.from(code_mode_host_executable_name)
}

pub fn (context &InstallContext) bundled_resource(file_name &std_path.Path) ?codex_utils_absolute_path.AbsolutePathBuf {
	// AbsolutePathBuf's current AsRef<Path> adapter accepts borrowed path bytes.
	file_bytes := file_name.to_path_buf()
	if package_layout := context.package_layout {
		if resources_dir := package_layout.resources_dir {
			resource := resources_dir.join(&file_bytes)
			if resource.is_file() { return resource }
		}
	}
	method := &context.method
	match method {
		Standalone {
			return standalone_bundled_resource(&method, &file_bytes)
		}
		Npm, Bun, Pnpm, VitePlus, Brew, Other {}
	}
	return none
}

// Borrow the payload explicitly: V's sum-type smartcast currently loses the
// borrowed-optional field metadata when unwrapping through a local enum view.
fn standalone_bundled_resource(standalone &Standalone, file_name &string) ?codex_utils_absolute_path.AbsolutePathBuf {
	if resources_dir := standalone.resources_dir {
		resource := resources_dir.join(file_name)
		if resource.is_file() { return resource }
	}
	return none
}

pub fn (context &InstallContext) bundled_zsh_path() ?codex_utils_absolute_path.AbsolutePathBuf {
	$if windows {
		return none
	} $else {
		path := zsh_resource_path()
		view := path.as_path()
		return context.bundled_resource(&view)
	}
}

pub fn (context &InstallContext) bundled_zsh_bin_dir() ?codex_utils_absolute_path.AbsolutePathBuf {
	path := context.bundled_zsh_path()?
	return path.parent()
}

fn CodexPackageLayout.from_exe(exe_path &std_path.Path) ?CodexPackageLayout {
	canonical_exe := canonical_absolute_path(exe_path)?
	exe_dir := canonical_exe.parent()?
	name := exe_dir.file_name() or { return none }
	match name {
		bin_dirname { return CodexPackageLayout.from_package_bin_dir(exe_dir) }
		resources_dirname {
			package_dir := exe_dir.parent()?
			return CodexPackageLayout.from_package_bin_dir(package_dir.join(&bin_dirname))
		}
		'MacOS' {
			// A provisioned CLI keeps helpers and metadata in the outer
			// package. current_exe points inside the bundle, not at bin/codex.
			contents := exe_dir.parent()?
			bundle := contents.parent()?
			if contents.file_name()? != 'Contents' || bundle.file_name()? != 'CodexCLI.app' {
				return none
			}
			package_dir := bundle.parent()?
			return CodexPackageLayout.from_package_bin_dir(package_dir.join(&bin_dirname))
		}
		else { return none }
	}
}

fn CodexPackageLayout.from_package_bin_dir(bin_dir codex_utils_absolute_path.AbsolutePathBuf) ?CodexPackageLayout {
	if !bin_dir.is_dir() { return none }
	package_dir := bin_dir.parent()?
	metadata := package_dir.join(&package_metadata_filename)
	if !metadata.is_file() { return none }
	return CodexPackageLayout{
		resources_dir: existing_dir(package_dir.join(&resources_dirname))
		path_dir:      existing_dir(package_dir.join(&path_dirname))
		package_dir:   package_dir
		bin_dir:       bin_dir
	}
}

fn install_method_from_exe(exe_path &std_path.Path, codex_home ?std_path.Path, package_layout BorrowedPackageLayout, is_macos bool) InstallMethod {
	if method := standalone_install_method(exe_path, codex_home, package_layout) { return method }
	brew_prefix := '/opt/homebrew'
	local_prefix := '/usr/local'
	brew_path := std_path.Path.new(&brew_prefix)
	local_path := std_path.Path.new(&local_prefix)
	if is_macos && (exe_path.starts_with(&brew_path) || exe_path.starts_with(&local_path)) {
		return Brew{}
	}
	return Other{}
}

fn standalone_install_method(exe_path &std_path.Path, codex_home ?std_path.Path, package_layout BorrowedPackageLayout) ?InstallMethod {
	home := codex_home?
	canonical_codex_home := canonical_absolute_path(&home)?
	release_dir := if package_layout.has_value {
		package_layout.value.package_dir.clone()
	} else {
		canonical_exe := canonical_absolute_path(exe_path)?
		canonical_exe.parent()?
	}
	packages_name := 'packages'
	packages := canonical_codex_home.join(&packages_name)
	standalone := packages.join(&standalone_packages_dirname)
	releases_root := standalone.join(&releases_dirname)
	releases_view := releases_root.as_path()
	if !release_dir.starts_with(&releases_view) { return none }
	resources_dir := release_dir.join(&resources_dirname)
	return InstallMethod(Standalone{
		release_dir:   release_dir
		resources_dir: if resources_dir.is_dir() { resources_dir } else { none }
		platform:      standalone_platform()
	})
}

fn canonical_absolute_path(path &std_path.Path) ?codex_utils_absolute_path.AbsolutePathBuf {
	path_buf := std_path.PathBuf.from(path.to_path_buf())
	canonical_path := path_buf.canonicalize() or { return none }
	canonical_view := canonical_path.as_path()
	canonical_bytes := canonical_view.to_path_buf()
	return codex_utils_absolute_path.from_absolute_path(&canonical_bytes) or { none }
}

fn standalone_platform() StandalonePlatform {
	$if windows {
		return .windows
	} $else {
		return .unix
	}
}

fn existing_dir(path codex_utils_absolute_path.AbsolutePathBuf) ?codex_utils_absolute_path.AbsolutePathBuf {
	return if path.is_dir() { path } else { none }
}

fn default_rg_command() std_path.PathBuf {
	$if windows {
		return std_path.PathBuf.from('rg.exe')
	} $else {
		return std_path.PathBuf.from('rg')
	}
}

fn zsh_resource_path() std_path.PathBuf {
	return std_path.PathBuf.from(os.join_path(zsh_dirname, bin_dirname, 'zsh'))
}

// This is the source's derived Deserialize implementation. Preserve both serde
// struct representations, unknown fields, and rejection of duplicate/missing fields.
pub fn CodexPackageManifest.deserialize_json(text &string) !CodexPackageManifest {
	fields := ['version']
	input := serde_json.deserialize_struct(text, &fields)!
	if input.is_sequence {
		if input.sequence.len != 1 { return error('expected one element for CodexPackageManifest') }
		version_text := input.sequence[0].string_owned()!
		return CodexPackageManifest{ version: semver.Version.parse(&version_text)! }
	}
	mut version := ?semver.Version(none)
	for field in input.fields {
		if version != none { return error('duplicate field `version`') }
		version_text := field.value.string_owned()!
		version = semver.Version.parse(&version_text)!
	}
	return CodexPackageManifest{ version: version or { return error('missing field `version`') } }
}

// These owned copies implement the source's derived Clone traits. Equality
// and Debug formatting use V's corresponding structural implementations.
pub fn (layout &CodexPackageLayout) clone() CodexPackageLayout {
	return CodexPackageLayout{
		package_dir:   layout.package_dir.clone()
		bin_dir:       layout.bin_dir.clone()
		resources_dir: if directory := layout.resources_dir { directory.clone() } else { none }
		path_dir:      if directory := layout.path_dir { directory.clone() } else { none }
	}
}

pub fn (manifest &CodexPackageManifest) clone() CodexPackageManifest {
	return CodexPackageManifest{ version: manifest.version.clone() }
}

pub fn (context &InstallContext) clone() InstallContext {
	return InstallContext{
		method:         context.method.clone()
		package_layout: if layout := context.package_layout { layout.clone() } else { none }
	}
}

pub fn (method &InstallMethod) clone() InstallMethod {
	return match method {
		Standalone {
			Standalone{
				release_dir:   method.release_dir.clone()
				resources_dir: if directory := method.resources_dir {
					directory.clone()
				} else {
					none
				}
				platform:      method.platform
			}
		}
		Npm { Npm{} }
		Bun { Bun{} }
		Pnpm { Pnpm{} }
		VitePlus { VitePlus{} }
		Brew { Brew{} }
		Other { Other{} }
	}
}

$if test {
	// Preserve the existing typed fixture override; no production call depends on it.
	pub fn InstallContext.set_current_fixture(context InstallContext) {
		mut cache := unsafe { current_install_context }
		cache.mutex.lock()
		defer { cache.mutex.unlock() }
		cache.value = &InstallContext{ method: context.method, package_layout: context.package_layout }
	}
}
