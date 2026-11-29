# Translation validation

This file records validation of the current UUID/protocol continuation and an
earlier TUI translation batch. Source coverage and remaining runtime boundaries
are documented in [PORTING_STATUS.md](PORTING_STATUS.md).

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
