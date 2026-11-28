# Porting status

The repository builds from its root with `v .`. It remains a partial port of
Codex: the executable currently supports `--help` and `--version`, and reports an
explicit error for requests that require the untranslated interactive runtime.

## Source and compiler

All translations below use the same Rust source snapshot as the rest of this
repository:

- `openai/codex` commit `8e694e955ae02ca737230a5468c55d5847074072`.
- Rust workspace: `codex-rs/` at that commit.
- Validation compiler: unmodified V `0.5.2`, commit
  `da44f8514f2b787d88c9b6b569e21eae933c3b24`.
- Runtime validation platform: Linux x86-64.

The pinned Rust workspace contains 151 Cargo packages and 3,840 Rust files,
including tests. Successful compilation of the currently translated modules is
not evidence that all of that workspace has been implemented.

## Runtime foundations translated in this batch

The complete listed source files were read and inventoried before translation.
Their runtime declarations, branches, comments, and original tests are retained;
additional tests exercise V ownership boundaries and native filesystem behavior.

| Rust source, relative to `codex-rs/` | V owner | Original tests retained |
| --- | --- | ---: |
| `utils/string/src/{lib.rs,json.rs,truncate.rs,truncate/tests.rs}` | `codex_utils_string` | 18 |
| `utils/home-dir/src/lib.rs` | `codex_utils_home_dir` | 4 |
| `utils/absolute-path/src/{lib.rs,absolutize.rs}` | `codex_utils_absolute_path` | 33 |
| `utils/path-utils/src/{lib.rs,env.rs,system_commands.rs,path_utils_tests.rs,system_commands_tests.rs}` | `codex_utils_path` | 10 |
| `install-context/src/{lib.rs,bundle_tests.rs}` | `codex_install_context` | 16 |
| `http-client/src/request.rs` | `codex_http_client` | 3 |
| `protocol/src/auth.rs` | `codex_protocol.auth` | 1 |
| `login/src/{token_data.rs,token_data_tests.rs,pkce.rs,callback_params.rs,callback_params_tests.rs}` | `codex_login` and `codex_login.token_data` | 17 |

These files total 4,259 source lines, including the 102 original tests. The batch
also audits the existing terminal-detection implementation against its complete
source and adapts its concurrent cache test to compile under ownership checking.

### String and JSON handling

String utilities now implement UTF-8 boundary truncation, middle truncation with
the source's character/token markers, saturating token estimates, metric-tag
sanitization, UUID extraction, and Markdown location-suffix parsing. The token
estimate result retains Rust's unsigned range; protocol truncation policies now
preserve that range when converting budgets.

ASCII JSON serialization retains custom serializers and their errors, emits
lowercase UTF-16 escapes and surrogate pairs, and handles short writes,
interruptions, and write failures. It uses the existing typed serde adapter;
serialization of a new Rust-derived type still requires its translated
`serialize_json` implementation.

### Paths, home directories, and atomic writes

Absolute paths now support checked and relative-resolving constructors, lexical
normalization, home expansion, ancestor operations, contextual deserialization,
and strict native canonicalization. Home discovery validates nonempty Unicode
`CODEX_HOME` overrides and preserves the source's fallback behavior when the
override is absent, empty, or not valid Unicode.

Path utilities implement WSL normalization, native workdir simplification,
component-based comparison, symlink-chain resolution with cycle detection, and
atomic replacement through an exclusive temporary file in the destination
directory. Installed-helper discovery uses the source's trusted OS and package
manager directories and validates symlink targets and executable permissions.

Completing the path constructors exposed an existing adapter that had relied on
the old stub's stricter behavior. Approval permission conversions now call
`from_absolute_path_checked`, matching the Rust `LegacyAppPathString`
conversion. Existing tests verify rejection of relative permission paths and
preservation of foreign Windows path strings.

### Installation and HTTP request preparation

Installation detection now evaluates standalone manifests and npm, bun, pnpm,
Homebrew, package, and environment layouts, discovers bundled helpers/resources,
and caches the process context safely. SemVer validation preserves the Rust
parser's unsigned component ranges and syntax.

HTTP request preparation now implements JSON and raw bodies, header updates,
level-3 zstd compression, preparation without mutating the request, and reuse of
compressed bytes across retries. The byte adapter uses real immutable shared
storage with reference counting. Compression uses V's bundled native zstd
implementation. These changes implement request construction and preparation;
live transport is still a separate dependency boundary.

### Authentication data and login helpers

Protocol authentication modes, plan names and aliases, account classifications,
and refresh-failure types now match their source definitions. Plan parsing
preserves the distinction between case-insensitive raw-value normalization and
case-sensitive serde decoding, including unknown plan names.

Login helpers decode JWT claim payloads, preserve token serialization, extract
expiration and account membership, generate PKCE verifier/challenge pairs, and
validate callback state. The URL-safe base64 decoder enforces the source's
no-padding and trailing-bit rules. Parsing claims does not verify a JWT signature;
that is also the contract of the corresponding Rust helpers.

## V adaptations and dependency boundaries

- Rust borrowed string/path slices return owned V values where V cannot express
  their lifetime. These copies are documented at the relevant return boundary.
  Borrowed resource parameters remain references and are tested with reusable
  heap-owned inputs.
- Resource-bearing Rust optional borrows use narrow borrowed views or explicit
  tagged representations where V cannot safely express `&Option<T>`.
  Result-plus-Option return values use named wrappers to preserve both success
  states and the error state.
- V has no general lexical `Drop` in its ordinary GC build.
  `AbsolutePathBufGuard` callers must use `defer { guard.close() }`; the ownership
  drop hook also closes it, and closing twice is safe. Temporary-file callers
  likewise use explicit deferred cleanup.
- Rust schema/TypeScript derives and generic trait ecosystems are not generated
  by V. Runtime codecs, clone/equality operations, and source-used APIs are
  implemented explicitly. This is not a claim that the repository's missing
  schema or TypeScript generators have been translated.
- Native Windows path adapters currently accept UTF-8 strings. They do not model
  every non-Unicode Windows `OsString` value. Windows/macOS V type checks do not
  compile the native C headers or execute platform syscalls; those platforms
  still require native build and runtime validation.
- Dependency adapters retain `// STUB:` comments naming their owners and
  remaining surface. A stub count is not a progress percentage: replacing a
  target module can introduce several smaller, typed dependency adapters.
- The HTTP header adapter retains its existing single-value-per-name
  representation. Production tracing subscriber routing, additional derived
  serializers, and live HTTP/WebSocket transport remain outside the completed
  request-preparation source file.
- The existing buffered JSON adapter validates complete syntax before visiting
  typed fields. It can therefore report a later syntax error before an earlier
  field-type or duplicate-field error, and its diagnostics do not reproduce all
  serde line/column details. The translated codecs preserve the JSON error
  category; replacing that shared parser remains separate work.
- JSON writer interruption retries require a typed `std_io.Error` with the
  `interrupted` kind. A writer that erases OS provenance into a generic V error
  must translate that error at its boundary; an arbitrary numeric code is not
  treated as proof of an interrupted I/O operation.

## Validation

Results for this batch on Linux with the pinned V compiler:

| Gate | Result |
| --- | --- |
| Plain `v .`, followed by a second `v .` | Passed |
| `v test .` | 159 test entries passed; the Windows-only filesystem entry was skipped |
| Root `-ownership`, and `-ownership -d ownership -gc none` builds | Passed |
| Direct CLI, thread-usage, and terminal-input ownership tests | All 3 entries passed |
| Direct foundation tests with `-ownership -d ownership -gc none` | All 33 entries passed with no runtime memory diagnostics |
| HTTP request AddressSanitizer memory-access checks | Passed; GC and leak detection disabled |
| Repository formatting and diff whitespace checks | Passed |

The workflow in `.github/workflows/build.yml` is the reproducible gate. It checks
formatting, builds twice with plain `v .`, exercises help/version output, runs
every translated test entry, builds the root with ownership checking, and
compiles/runs the new foundation tests directly with ownership and GC disabled.

```sh
v fmt -verify .
v .
v .
./codex.v --help
./codex.v --version
v test .
v -ownership -o /tmp/codex-ownership .
v -ownership -d ownership -gc none -skip-running \
  -o /tmp/request-tests codex_http_client/request_test.v
/tmp/request-tests
```

Run the formatter before producing the default `codex.v` executable, or remove
that generated binary first. V's formatter treats a file with that extension as
source even when it is an executable. A custom output name avoids this problem.

Ownership validation includes execution and inspection of diagnostics, not only
the compiler exit status. The HTTP request tests also run under AddressSanitizer
with GC disabled and leak detection disabled, checking memory access errors.
Windows/macOS branches receive V type checks where supported;
native compilation and executable platform tests in this batch run on Linux.

The entire repository is not yet ownership-clean under every test entry. Some
older translation boundaries still have independent ownership issues. Likewise,
this compiler's `-prod` mode promotes existing `usize`/`isize` deprecations across
older modules to errors. The normal build and the explicitly checked ownership
entries are the supported validation gates for this batch.

## Remaining runtime work

The following are substantial untranslated execution boundaries, not switches
that can be enabled by the root entry point:

| Area | Remaining behavior |
| --- | --- |
| Core session runtime | Real thread creation/resume/fork, turn submission, model execution, and orchestration behind the existing core interfaces. |
| Authentication | Persistent credential stores and keyrings, policy selection, refresh, browser/device login, and authenticated request setup. |
| HTTP and WebSockets | Live route/proxy/TLS/custom-CA/cookie handling, network request execution, and streaming connections. |
| App server | Native transports and embedded runtime integration; current executable tests use typed transport fixtures. |
| Persistence | SQLite-backed state/history, rollout hydration, and their async runtime integration. |
| Interactive TUI | The live terminal event loop and its integration with actual sessions and terminal I/O. |
| Generated APIs | Complete serde/schema/TypeScript generation and remaining source types beyond the currently translated modules. |

The existing CLI deliberately reports these unavailable runtime operations.
Passing the compile and test gates above does not make it a functioning
interactive Codex client.
