# Translation validation

This file records validation of the current shell-environment/input-request/parsed-command
continuation and earlier translation batches. Source coverage and remaining
runtime boundaries are documented in [PORTING_STATUS.md](PORTING_STATUS.md) and
[TRANSLATION_SOURCE_MAP.json](TRANSLATION_SOURCE_MAP.json). Results below are local
unless explicitly identified as a GitHub Actions result.

## Shell environment, input requests, and parsed commands continuation

This continuation starts from the PR #6 squash merge,
`bb23137b6dfa81e84aa4cbb96d62c4385b6a0f58`. PR #6 was merged only after its exact
head `b2445f7abad17d60e52ee24a3907d43912a7d04a` passed the
[Build workflow](https://github.com/vlang/codex.v/actions/runs/46400003773).
Codex remains pinned at `8e694e955ae02ca737230a5468c55d5847074072`. Local
validation uses unmodified V `0.5.2`, commit
`da44f8514f2b787d88c9b6b569e21eae933c3b24`, on Linux x86-64. The compiler was
rebuilt from that exact checkout and its source tree remains clean. No compiler
or ownership-checker suppression is used.

The three complete Codex runtime owners are `protocol/src/shell_environment.rs`,
`request_user_input.rs`, and `parse_command.rs`: 456 runtime source lines plus
156 companion-test lines. All six original Codex tests are retained; two are
Windows-only. Source owners without original tests receive V representation and
ownership checks, explicitly distinguished from upstream tests. Selected source
dependency operations come from Rust 1.95, Serde 1.0.228, serde_json 1.0.149, and
wildmatch 2.6.1 at the commits in the source map.

The shell tests include the source's actual child-process scrubber, inheritance
and override policy, and Windows startup-variable behavior. Additional checks
cover lazy rejection of non-Unicode environments, Unix native byte preservation,
Windows WTF-8/lone-surrogate conversion, repeated borrowed access, and consumed
owners. Wildmatch retains all 17 original test functions and 93 parameter cases,
including its 1,000-pattern randomized test. Request/command tests preserve
legacy missing/null blocking behavior, all payload variants, wire defaults,
duplicate and missing fields, numeric boundaries, sequence/map decoding, and
nested owner reuse.

The native process tests launch actual children and retain original Rust output
and environment fixtures. Additional pipe-capacity tests drain independent stdout
and stderr streams and close piped stdin, checking the behavior needed by the
shell scrubber. Native errors retain raw codes, ErrorKind, messages, and distinct
Debug representations. Path tests encode 30 Unix component cases, 57 Windows
component cases, and 21 equality cases. The Unicode Debug table audit covers all
1,112,064 valid scalars with zero mismatches; the shared lowercase table retains
all 1,488 mappings.

| Verified gate | Result |
| --- | --- |
| Format all 68 changed V files, repository `v fmt -verify .`, and diff whitespace | Passed |
| Plain `v .`, immediately repeated after the ABI corrections | Passed twice |
| Root executable `--help` and `--version` | Passed |
| Final complete repository `v test .` with `VJOBS=2` | 263 passed, 3 native Windows entries skipped, 266 total |
| Root `v -ownership` with default GC | Passed, including a fresh final build |
| Direct CLI, status, and input ownership entries | Compiled and executed; runtime logs empty; CLI refreshed after ABI corrections |
| Current protocol owners and selected native/dependency entries | Normal and direct ownership/no-GC checks passed |
| Exact expanded Linux foundation workflow with GC disabled | All 152 entries compiled and executed; no runtime memory diagnostics |
| Windows filesystem, environment, quoting, and native-process ownership type checks | Passed |
| Native Windows process header and fixtures | Real COFF compilation and PE32+ linking passed; Windows execution is a hosted CI gate |

The initial repository run had 260 passing entries, two failures, and two
platform skips (264 total). One failure identified three new modules missing
from the root import inventory: `std_char`, `std_env`, and `wildmatch`. The other
was an old Windows-console fixture expecting `Other` for an unknown native error
code. The complete pinned Rust decoder returns `Uncategorized`; the assertion
now checks that exact source classification. Both integration corrections
preserve the source behavior and are included in the final gates.

Ownership analysis also exposed implementation mistakes during development.
The translated environment insertion now binds its new entry before moving it
into the owned array. Explicit cleanup retains the source's consumed constructor
argument, argument-vector, exhausted environment iterator, captured map, rejected
replacement key, and native transport-temporary destruction. Generated C was
inspected to verify these boundaries and avoid double-cleaning elements already
freed by array deletion. Native buffers always use their allocating C allocator.
No check is disabled to accommodate these changes.

The final Windows ABI review also found a signed-width mismatch: this compiler's
V `int` is platform-sized, while the native C output slots are 32-bit. The
comparison result and native error/flag outputs now use explicit `i32` storage
and widen only by value. This preserves negative Windows comparison results and
complete raw OS codes. The affected native and root checks were refreshed after
that correction; unrelated test results remain recorded with their original run.

The expanded Linux foundation gate compiles each selected test entry with
`-ownership -d ownership -gc none -skip-running`, executes the resulting binary,
and checks both exit status and runtime memory diagnostics. Original native
Windows test entries are excluded from this Linux-only executable loop by their
`*_windows_test.v` suffix and are covered by the native Windows job. The whole
root no-GC configuration is not claimed; it remains separate from the passing
root default-GC ownership build and direct no-GC foundation entries.

The two original Windows quoting tests and portable path fixtures execute on
Linux. Three additional original native Windows process tests preserve the
32 Unicode environment-key case pairs, actual executable resolver including a
broken symlink, and overlapped-pipe fallback. They receive ownership type checks
and are retained for native Windows execution. The source suspended-thread test
requires unselected creation-flags/spawn/kill APIs and is outside this surface.
The native Windows C header, including those fixtures, additionally
cross-compiles against actual Windows headers and links to a real PE32+ image
importing `kernel32.dll` and `ntdll.dll`, with no substitute OS implementations.
The local full generated V-to-Windows-C build is not claimed: the available
TinyCC SDK lacks `synchapi.h`. Native Windows CI uses the installed GCC toolchain. These checks do not execute Windows syscalls.
The workflow adds native macOS and Windows jobs for `std_ffi`, `std_env`,
`std_io`, `std_path`, `std_process`, `wildmatch`, and the shell-environment module.
Their hosted CI results must be read from the current pull request; they are not
presented as local native execution. Other platform branches remain explicit
scope boundaries in the source map.

Relative to PR #6, the V-source marker audit removes 64 existing `STUB` markers and adds
none: 2,726 markers in 343 V files become 2,662 in 333 V files. The three completed
Codex owners, native environment/string/process modules, and wildcard owner
contain no markers. Existing incomplete standard-library and application
surfaces remain identified. The selected source surfaces are translated; this
is not a claim that the full interactive application is implemented.

## MCP, dynamic tools, realtime, and memory citations continuation

This continuation starts from the PR #5 squash merge,
`59328a6f94ea19098850ad0ee5a89ad7f9519fbf`. Validation uses unmodified V `0.5.2`,
commit `da44f8514f2b787d88c9b6b569e21eae933c3b24`, on Linux x86-64. The compiler
source diff is empty, and the no-GC runner also verified that the compiler binary
did not change during its checks. Codex remains pinned at
`8e694e955ae02ca737230a5468c55d5847074072`.

The four completed Codex runtime source owners contain 805 Rust source lines:
`protocol/src/mcp.rs`, `dynamic_tools.rs`, `realtime.rs`, and
`memory_citation.rs`. All three original tests are in `mcp.rs` and retain their
source inputs and assertions, including the namespace cases, extension list,
and resource-size boundaries. The other three source files contain no tests;
their added codec, derive, and ownership tests are explicitly V mapping checks.
The parent protocol test retains the complete original legacy-tool fixture at
the translated `dynamic_tools` field-decoder boundary. It does not claim to test
the unfinished parent SessionMeta decoder.

Required dependency surfaces are translated from serde_json 1.0.149
(`4f6dbfac79647d032b0997b5ab73022340c6dab7`), Serde 1.0.228
(`a866b336f14aa57a07f0d0be9f8762746e64ecb4`), and selected Rust 1.95 standard-library
operations (`59807616e1fa2540724bfbac14d7976d7e4a3860`). The source map records the
specific declarations, comments, tests, fixtures, hashes, and remaining boundaries.
The JSON translation uses the pinned workspace's combined `arbitrary_precision`,
`raw_value`, and `preserve_order` features. These are translated source fixtures
and source-derived V assertions; a Rust compiler was not available for differential
execution of the original Rust tests.

Coverage includes the original Value/Number indexing and conversion cases,
numeric grammar and range errors, recursion limits, private Number/RawValue
representations, Content visitor classification, duplicate map entries, ignored
values, UTF-8 and surrogate handling, and exact error categories and positions.
The encoder tests retain 46 compact and 45 pretty source cases and the complete
byte escape table. Ownership checks exercise consuming arrays/maps and repeated
borrowed calls with heap-owned inputs. Source-required caller migrations also
exercise JWT expiration, response metadata, function output, user-input ranges,
backend banners, IDE positions, diff models, text formatting, and token usage.

| Verified gate | Result |
| --- | --- |
| Formatting all 81 changed V files, repository `v fmt -verify .`, and diff whitespace | Passed |
| Plain `v .`, immediately repeated | Passed twice |
| Root executable `--help` and `--version` | Passed |
| Final complete repository `v test .` with `VJOBS=2` | 243 passed, 1 Windows-only entry skipped, 244 total |
| Root `v -ownership` with default GC | Passed |
| Direct CLI, status, and input ownership entries | Compiled and executed; runtime logs empty |
| Four new protocol modules and selected dependency/caller entries | Normal, ownership, and no-GC ownership checks passed |
| Exact expanded foundation workflow with GC disabled | All 127 entries compiled and executed; no runtime memory diagnostics |
| Windows filesystem adapter ownership type check | Passed |

The initial complete repository run had 235 passing entries, eight failures, and
one Windows-only skip. The eight failures were in login validation, memory
citations, function-output codecs, user input, backend banners, diff models, IDE
context, and token usage. Comparing those expectations and adapters with the
pinned Rust source resolved each failure. All affected entries passed their
targeted reruns before the final complete run reported 243 passes and one skip.
Assertions were retained or strengthened with exact source diagnostics.

In particular, direct typed JWT integers reject `-0`, while source `from_value`
callers observe already-normalized integer zero. Buffered Content retains numeric
signedness and arbitrary-precision map representations. Surrogate and UTF-8
failures now assert the translated reader's exact messages and positions instead
of the old broad or positionless expectations. Raw-field adapter position
rebasing remains a separately documented limitation.

The expanded no-GC gate uses exactly
`-ownership -d ownership -gc none -skip-running`, then executes each test binary
and scans its runtime log as well as its exit status. Its report retains 129
attempts for 127 entries: the thread-ID entry passed after correcting its exact
UTF-8 column expectation, and the response-usage entry was rerun after final
formatting. A final freshness check confirmed the same 127 workflow entries and
no source-entry or implementation changes after each entry's successful check.
One successful login entry emits its expected application output; no runtime
memory diagnostics were present. All temporary executables were removed.

Ownership validation exposed two real mapping defects. Normal-build JSON Clone
now clones every owned object key rather than shallow-cloning the string array.
Backend-banner parsing now retains the shared borrow of Rust's `Option::filter`
predicate before returning the original owned value. The existing repeated-parse
heap-owner regression passes with GC disabled. Neither fix suppresses a checker
or alters the compiler. Completed generated module caches were removed between
jobs solely to recover disk space; validation logs and source were retained.

The whole-root no-GC configuration was not rerun for this continuation. The
previous batch's externally terminated attempt remains recorded below. It is
separate from this batch's passing default-GC root ownership build and 127 direct
no-GC foundation entries.

The marker audit against the base merge decreases existing `STUB` markers from
2,797 in 353 V files to 2,726 in 343 V files: 71 removed, zero added. Each removal
belongs to implemented or source-audited and validated behavior. All four newly
completed protocol modules have zero markers. Marker counts are not a runtime
completion percentage: the repository still contains unfinished source owners,
and the generic JSON, schema/TypeScript, and full interactive-runtime boundaries
remain explicit in the source map and porting status.

## UUID, protocol data, and shell lexer continuation

The compiler is unmodified V `0.5.2`, commit
`da44f8514f2b787d88c9b6b569e21eae933c3b24`. Codex source remains pinned at
`8e694e955ae02ca737230a5468c55d5847074072`. UUID is translated from 1.20.0
(`c3346ddf2a78ecadefbadaa83d22e263342745ca`) and shlex from 1.3.0
(`4a0724b0b62ef715467875b040a890ce75a8a829`). Native execution is on Linux x86-64.

The seven complete Codex runtime source files retain all 12 original tests.
The selected UUID dependency owners retain 82 active upstream tests, plus nine
focused representation/ownership regressions. This includes all 25 original
invalid-parse fixtures and the four undersized-buffer panic tests. The five
upstream lexer test functions retain 20 string vectors, 21 byte vectors, both
line-number tests, and invalid UTF-8 byte behavior.

Additional concrete codec and ownership tests cover account variants/defaults,
plan unknown/duplicate/missing fields, all user-input payloads, raw invalid UTF-8,
UUID alias formatting and borrowed Display suffixes, heap-owner reuse, and the
source clone boundaries in inter-agent model input. The user-input owner has
12 tests; its checked range shifts and both paste branches are also exercised by
the three-function prompt integration entry. These are V representation checks,
not invented upstream tests.

The local repository run exercised 226 test entries: 220 initially passed and
one Windows-only test was skipped. Five migration failures were then corrected
and all five entries passed direct reruns. The corrections register the new
modules in the root import inventory, pass named strings to borrowed parameters,
use UUID Display instead of the removed string field, and assert the original
uuid parser diagnostic instead of the old placeholder message. Existing test
assertions retain their behavior; error checks now compare the exact source
diagnostic. The final user-input UTF-8 fix also passed its normal and both
ownership executions.

| Verified gate | Result |
| --- | --- |
| Repository formatting and diff whitespace | Passed |
| Plain `v .`, immediately repeated | Passed |
| Help/version execution | Passed |
| Root `v -ownership` build | Passed |
| Thread/session/response IDs, root aliases, CLI helpers: direct ownership and no-GC ownership | 20 executions passed |
| UUID: normal, direct ownership, and no-GC ownership | 8 entries in each mode; all direct runtime logs empty |
| Account, user-input, plan, lexer, and migrated prompt/model-input caller ownership checks | Passed |
| Windows filesystem and UUID ownership type checks | Passed |
| Exact current foundation workflow, with GC disabled | All 101 entries passed; zero runtime memory diagnostics |

The exact 101-entry CI foundation loop passed locally with
`-ownership -d ownership -gc none`. Its first run passed 100 entries and found
one ownership-checker failure in the existing agent-path test. Rewriting its
two optional bindings as explicit if-let branches retained all seven assertions,
including inspection of the original owner after two borrowed calls. The exact
entry then compiled and ran successfully. The final report preserves both
attempts and confirms that this was the only V/C source change during the gate.
Each executable is checked for runtime memory diagnostics as well as exit status. The workflow also verifies the
root build twice, all repository tests, and the existing root/CLI/status/input
ownership checks.

An extra whole-program `-ownership -d ownership -gc none` build did not
complete. The isolated retry was externally terminated with SIGKILL after
412.76 seconds, at peak RSS 1,883,012 KiB (about 1.80 GiB), without a compiler
error. This is consistent with a resource limit but does not prove its cause.
That extra root configuration is not a passing validation result; it is separate
from the successful plain root build, default-GC ownership build, and all 101
direct no-GC foundation entries. No compiler, cache-lock, source-exclusion, or
checker-suppression workaround was applied.

The default executable name follows the checkout directory: the local
`codex-next` worktree emits `codex-next`, while the standard `codex.v` checkout
emits `codex.v`. Both plain root build invocations use `v .` without compiler
patches or source exclusions. Temporary executable outputs are removed after
validation.

## Earlier TUI translation batch

That batch translated these Rust TUI files, including all declarations,
comments, and the four original tests in the included test modules:

| Rust source | V module | Executable tests |
| --- | --- | ---: |
| `tui/src/shimmer.rs` | `codex_tui/shimmer` | 7 |
| `tui/src/approval_events.rs` | `codex_tui/approval_events` | 16 |
| `tui/src/backend_banners.rs` | `codex_tui/backend_banners` | 12 |
| `tui/src/session_start.rs` | `codex_tui/session_start` | 9 |

## Compiler setup

Validation uses V `e690943e7191bb2309a418245bdbf9003031fc1d` with its matching
compiler sources and standard library. The installed compiler reports that version,
but the active V source checkout has advanced. Its ownership compiler rejects
string reuse inside `json2`, `time`, and `toml`. An isolated, unmodified checkout of
the installed version permits full ownership checking without suppressing library
diagnostics. A negative test confirms that consuming a heap-owned string and then
using its owner fails ownership analysis.

To reproduce the isolated setup with the installed V binary:

```sh
PORT_V_SRC=/Users/alex/code/v
PORT_V_PIN=$(mktemp -d /tmp/codex-v-validation.XXXXXX)
git -C "$PORT_V_SRC" archive e690943e7191bb2309a418245bdbf9003031fc1d | tar -x -C "$PORT_V_PIN"
cp "$PORT_V_SRC/v" "$PORT_V_PIN/v"
mkdir -p "$PORT_V_PIN/thirdparty/tcc/lib"
cp "$PORT_V_SRC/thirdparty/tcc/lib/libgc.a" "$PORT_V_PIN/thirdparty/tcc/lib/libgc.a"
export VEXE="$PORT_V_PIN/v"
```

The copied GC library is a build artifact needed by the formatter and test runner.
Ownership entries use `-gc none` because the existing TOML boundary combines raw
allocation with frees that are incompatible with the GC allocator. No compiler or
standard-library source is patched. The unused legacy `json2/count.v` generic helper
is excluded because this compiler cannot check its unspecialized `val.variants`;
the JSON parsing and encoding exercised by the tests remain included.

Run normal module tests and compile each test entry in both ownership modes:

```sh
for PORT_MODULE in shimmer approval_events backend_banners session_start; do
    VJOBS=1 "$VEXE" -new-compiler -cc clang -exclude @vlib/json2/count.v test "codex_tui/$PORT_MODULE"
    PORT_ENTRY="codex_tui/$PORT_MODULE/${PORT_MODULE}_test.v"
    PORT_OUTPUT=$(mktemp /tmp/codex-v-ownership.XXXXXX)
    "$VEXE" -new-compiler -cc clang -exclude @vlib/json2/count.v -gc none -ownership -skip-running -o "$PORT_OUTPUT" "$PORT_ENTRY"
    "$PORT_OUTPUT"
    "$VEXE" -new-compiler -cc clang -exclude @vlib/json2/count.v -gc none -ownership -d ownership -skip-running -o "$PORT_OUTPUT" "$PORT_ENTRY"
    "$PORT_OUTPUT"
    rm -f "$PORT_OUTPUT"
done
"$VEXE" fmt -verify .
```

Assertions remain enabled. Each ownership executable runs the complete target test
file, including focused heap-owner reuse tests. Temporary validation outputs are
removed after the checks.

## Translation boundaries

Shimmer returns owned rune strings from borrowed input and uses a mutex for Rust's
lazy process-wide `OnceLock`. Float remainder uses `fmod`, and padded positions use
widened signed arithmetic. Terminal color detection remains an explicit dependency
stub; deterministic rendering tests cover both RGB and fallback styling.

Approval events use tagged owned options and borrowed views for resource-bearing
optional payloads. Clone implementations copy string buffers at Rust's clone
boundaries. The existing buffered JSON dependency can report malformed JSON syntax
before an earlier typed-field error. Its untranslated absolute-path base guard is
also explicitly marked at the dependency boundary. Owned optional temporaries use
explicit presence flags and concrete backing constructors while keeping the public
aliases. Visitor guards avoid early `continue` paths that can prematurely drop
retained accumulators in this compiler's ownership code generation.

Banner parsing preserves Rust's UTF-8 byte limits, whitespace, line, and control
character rules. A borrowed decimal decoder preserves integer ranges and float
exponents while avoiding the older standard parser's string-alias cleanup under
ownership. Its render dependency implements the original tests' ordered
`view_usage` label projection; other actions fail explicitly pending translation.

Session startup retains confirmation, unarchive, retry-by-ID, cancellation, and
error ordering. Async APIs use synchronous typed boundaries. The original integration
tests create and move real local rollout files through a transport fixture; native
app-server networking, SQLite, and history hydration remain untranslated. Fixture
error observations use immutable borrowed receivers so repeat calls retain their
configured failures in ownership builds.
