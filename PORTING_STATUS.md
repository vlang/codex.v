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

## Runtime foundations translated in PR #1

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

## Streaming, output truncation, and templates

This continuation uses the same pinned Codex Rust snapshot. Runtime changes are
translations of the listed source declarations and algorithms, including their
original branches, comments, and tests.

| Rust source, relative to `codex-rs/` | V owner | Original tests retained |
| --- | --- | ---: |
| `utils/stream-parser/src/{lib.rs,assistant_text.rs,citation.rs,inline_hidden_tag.rs,proposed_plan.rs,stream_text.rs,tagged_line_parser.rs,utf8_stream.rs}` | `codex_utils_stream_parser` | 27 |
| `utils/output-truncation/src/{lib.rs,truncate_tests.rs}` | `codex_utils_output_truncation` | 19 |
| `utils/template/src/lib.rs` | `codex_utils_template` | 14 |
| `protocol/src/models.rs`: output content/body/payload types and implementations, image-detail declaration/default, and their six direct output tests | `codex_protocol.models` | 6 |
| `protocol/src/dynamic_tools.rs::DynamicToolCallOutputContentItem` and its derived runtime operations | `codex_protocol.dynamic_tools` | 0 |

The three complete utility crates cover 11 source files and 2,550 Rust lines.
The protocol work translates the named declarations needed by output truncation;
it does not complete either protocol source file. There are 66 original source
tests in this continuation, with additional checks for V ownership and explicit
serde-derived behavior.

The streaming parsers preserve incremental visible text, hidden citation and
inline-tag extraction, complete-line proposed-plan recognition, partial delimiter
buffering, EOF behavior, and complete-chunk rollback on invalid UTF-8. The output
utilities preserve byte/token budgets, omitted-item markers, audio cost callbacks,
success metadata, and media order. The template parser retains delimiter escapes,
Unicode byte offsets, sorted placeholder validation, and source error variants.

Required language and dependency mappings are explicit:

- Rust payload enums use typed discriminants and payload fields; borrowed optional
  output views retain a reference to their original owner.
- Rust's associated parser payload type is a V generic parameter. Rust's borrowed
  iterator results use owned V results only where the language cannot express the
  source lifetime. Consuming iterators and `mem::take` retain their move boundaries.
- Template set/map membership uses V maps, with sorted keys preserving the Rust
  `BTreeSet`/`BTreeMap` iteration and error-selection order.
- UTF-8 validation and non-dropping `mem::take` are translated from Rust 1.95.0,
  matching the source workspace's toolchain. Their upstream commit is
  `59807616e1fa2540724bfbac14d7976d7e4a3860`; the relevant functions come from
  `library/core/src/str/{validations.rs,error.rs}` and `library/core/src/mem/mod.rs`.
  The validator selects the source's existing bytewise fallback. The Rust MIT
  license is included as `codex_utils_stream_parser/LICENSE-RUST-MIT`.
- Output serializers and decoders explicitly implement the source serde attributes.
  Their visitor behavior follows the pinned Serde 1.0.228 and Serde JSON 1.0.149
  sources, including nested duplicate-map rejection, optional image-detail
  defaults, and the distinction between direct and buffered enum identifiers.
  The existing shared JSON parser's diagnostic limitations listed below still apply.

This continuation adds no new dependency stubs or command-line behavior. The root
import inventory includes the new modules, and the existing CI ownership loop
includes their test entries.

## CLI hints, tool names, elapsed time, and authentication helpers

After PR #2 was squash-merged as `6dcda2f`, the next translation continues from
the same pinned Codex snapshot. The following eight complete Rust files total
455 lines, including 19 original tests.

| Rust source, relative to `codex-rs/` | V owner | Original tests retained |
| --- | --- | ---: |
| `utils/cli/src/format_env_display.rs` | `codex_utils_cli` | 4 |
| `utils/cli/src/resume_command.rs` | `codex_utils_cli` | 7 |
| `utils/elapsed/src/lib.rs` | `codex_utils_elapsed` | 4 |
| `protocol/src/tool_name.rs` | `codex_protocol.tool_name` | 0 |
| `login/src/auth/{access_token.rs,access_token_tests.rs}` | `codex_login.auth` | 1 |
| `login/src/auth/util.rs` | `codex_login.auth` | 2 |
| `http-client/src/chatgpt_hosts.rs` | `codex_http_client` | 1 |

The selected `shell-command/src/parse_command.rs::shlex_join` wrapper is also
translated. The rest of that command parser remains outside this batch.

The CLI helpers retain sorted environment keys, masked values, source ordering
for inherited variables, resume-target selection, shell quoting, and leading-dash
handling. Tool names preserve the split namespace, consuming default-namespace
operation, concatenated display, tuple comparison order, and Serde field rules.
Authentication helpers retain the literal `at-` classification and borrowed
token payload, nested error-message extraction, and raw/empty response fallbacks.
The HTTP host helper uses the exact source allowlist and suffix comparisons.

Two standard/dependency operations require direct upstream translations:

- Shell quoting comes from `shlex` 1.3.0, commit
  `4a0724b0b62ef715467875b040a890ce75a8a829`, using the quoting declarations in
  `src/lib.rs` and `src/bytes.rs`. The translation includes the configurable
  quoter, error type, strategy selection, quote/join entry points, original
  quoting tests, fixture, warnings, and licenses. It replaces the older narrow
  quoter adapter. The lexer was unchanged in that batch and is completed in the UUID/protocol
  continuation below.
- Exact fixed decimal formatting comes from Rust 1.95.0, commit
  `59807616e1fa2540724bfbac14d7976d7e4a3860`. V's usual fixed formatter rounds
  halfway values differently, so elapsed-time formatting uses Rust's Dragon
  exact-formatting path, its fixed-array integer operations, float decoding,
  decimal scaling, rounding, and output assembly. The upstream MIT license is
  included. The source duration's full-width millisecond cast is preserved.
  Dragon's exact algorithm is invoked directly; the Grisu optimization and
  shortest/exponential formatting are not part of this dependency translation.

V mappings keep borrowed names, environment maps, and token payloads tied to
their owners. At that stage, a borrowed thread-ID view preserved Rust's Copy behavior over
the former string representation; the UUID continuation below replaces it with
the inline Copy owner. V's map key collection
temporarily owns keys where Rust collects borrowed key/value pairs; sorting
and displayed output remain the same. ToolName's derived Hash and Debug operations
retain their source dispatch through caller-supplied generic hashers/formatters;
the runtime JSON
codec is concrete and preserves duplicate fields, null/absent namespaces, and
object/sequence decoding. These mappings do not provide the repository's missing
general trait, schema, or TypeScript generators. The error-message helper reuses
the existing JSON parser and tracing subscriber boundaries described below.

This batch adds no dependency stubs or new root command-line behavior. Its
modules are included in the root build and its test entries in ownership CI.

The dependency tests retain five original shlex quoting tests with all 25
fixture cases, and four Rust standard-library test groups. Those groups include
133 fixed-format assertions, all 13 base and 44 stress cases from exact-float
sanity tests, Big32x40 bit lengths, and powers of ten. Together with the 19 Codex
tests, this is 28 original test functions/groups. Seventeen additional checks
exercise the explicit V ownership and representation mappings.

## Login redirects, agent paths, metadata, and JSON-to-TOML conversion

After PR #3 was squash-merged as `3336378`, this continuation translates six
complete files from the same pinned Codex snapshot: 649 Rust lines, including
all 15 original tests. The `DEFAULT_ISSUER` constant needed by the login file is
also translated from `login/src/server.rs`; the server itself is not completed.

| Rust source, relative to `codex-rs/` | V owner | Original tests retained |
| --- | --- | ---: |
| `login/src/{success_page.rs,success_page_tests.rs}` | `codex_login` | 4 |
| `protocol/src/agent_path.rs` | `codex_protocol.agent_path`, re-exported as `codex_protocol.AgentPath` | 5 |
| `protocol/src/response_usage.rs` | `codex_protocol.response_usage`, re-exported as `codex_protocol.ResponseUsageMetadata` | 0 |
| `utils/redacted-string/src/lib.rs` | `codex_utils_redacted_string` | 0 |
| `utils/json-to-toml/src/lib.rs` | `codex_utils_json_to_toml` | 6 |

Login redirects retain local versus hosted selection, onboarding/organization
setup fallback, issuer-specific platform URLs, optional streamlined-login
parameters, JWT claim extraction, and diagnostic branches. Hosted redirects
replace the existing query and retain the fragment. Local redirect parameters
use the source's percent encoding; hosted query pairs use the separate form
encoding rules. JWT payload bytes receive the UTF-8 validation required by
Serde JSON's `from_slice` boundary.

Agent paths now enforce the full `/root` hierarchy, reserved names, allowed
characters, relative resolution, and the special `/morpheus` path. The owned
string is private to its source module. Constructors, conversions, comparisons,
hash/debug dispatch, and string serialization are explicit. Existing protocol
callers use the translated constructor/clone operations, and the inter-agent
message encoder now emits string paths. Invalid paths in state-db session
sources follow the source's `Unknown` deserialization fallback.
The public V alias forwards Display explicitly to preserve plain paths in
existing message envelopes instead of V's default alias-type wrapper.
The selected `protocol.rs::SessionSource::get_agent_path` method now retains its
source variant match and clones the optional path at the owned-return boundary.

Response usage preserves its two optional fields, including the distinction
between absent metadata and a present JSON null value in memory. Its concrete
codec follows Serde's map/sequence, duplicate-field, default, and recursion-depth
rules. Redacted strings preserve owned conversion and mutable dereference,
transparent string serialization, and `<redacted>` debug output, including V's
nested debug formatting. Schema and TypeScript annotations are recorded beside
the declarations; their generator runtimes remain untranslated.

The JSON-to-TOML converter consumes every JSON variant and preserves the source
integer/float/string fallback order. V's `toml.Any` supplies the native TOML
representation. The pinned workspace enables `preserve_order` for both JSON and
TOML, so object conversion retains insertion order. Owned array elements and
map values move into their converted representation through consuming iterators.
V's native map insertion copies string keys into its own storage; that allocation
is a representation adaptation to Rust's consumed table keys.

Required dependency translations and language mappings are scoped explicitly:

- URL clone/query access, query parsing/serialization, and opaque-path space
  cleanup follow `url` 2.5.8, `form_urlencoded` 1.2.2, and `percent-encoding`
  2.3.2 from rust-url commit `d6ea13c5f8e7e6e627f6390161b3e185bda5e5ce`.
  `urlencoding::encode` follows version 2.1.3, whose crate checksum is
  `daf8dba3b7eb870caf1ddeed7bc9d2a049f3cfdfae7cb521b087cc33ae4c49da`.
  These operations reuse the existing component-based URL representation;
  they do not replace its remaining parser boundaries.
- Serde-derived operations follow Serde 1.0.228. Consuming JSON variants, Number
  accessors/conversions, and map iteration follow Serde JSON 1.0.149. At the end
  of this earlier batch, the shared parser still normalized bounded numbers,
  rejected `1e1000`, and treated textual `-0` as floating negative zero despite
  the workspace's `arbitrary_precision` feature. The converter's Number fallback
  was complete, but its shared parsing dependency was not. The MCP/dynamic-tool
  continuation below replaces that parsing surface with the enabled source
  behavior, including arbitrary-precision values and integer zero for `-0`.
- Decimal-to-f64 conversion maps Rust's numeric parser to the native C conversion
  primitive for JSON-number strings, with complete-consumption and finite-result
  checks. It assumes the runtime's unchanged C numeric locale and nearest-even
  rounding environment; this repository does not change either. The source's
  hidden unchecked Number constructor retains its JSON-number precondition.
- The three new wrapper codecs expose error-capable `deserialize_json` methods.
  Their `to_json` adapters preserve encoding inside existing V parent structs.
  V's generic `ValueDecoder` cannot return validation errors, so it is not used
  as a substitute for these typed decoders. General derived parent decoding
  remains a separate dependency boundary.

This batch adds no dependency stubs or root command-line behavior. New modules
are included in the root build. Original source tests and focused checks of
the V ownership, codec, iterator, and numeric mappings are registered in CI.

## UUID-backed identifiers, account/input payloads, plans, and shell lexing

PR #4 was squash-merged as `38d5b1a` after its GitHub workflow passed every
step, including the 77-entry ownership suite with GC disabled. That final check
also exposed and fixed an older duplicate cleanup of a trimmed path component
in absolute-path conversion. The source home-expansion decisions and all existing
test assertions were retained; keeping the native join at function scope avoids
the V compiler's duplicate branch-return cleanup.

This continuation translates the following complete runtime source owners from
the same pinned Codex snapshot. These seven files total 782 Rust lines and contain
12 original tests, all retained with their original assertions.

| Rust source, relative to `codex-rs/` | V owner | Original tests retained |
| --- | --- | ---: |
| `protocol/src/thread_id.rs` | `codex_protocol.thread_id` | 1 |
| `protocol/src/session_id.rs` | `codex_protocol.session_id` | 2 |
| `protocol/src/{response_item_id.rs,response_item_id_tests.rs}` | `codex_protocol.response_item_id` | 5 |
| `protocol/src/account.rs` | `codex_protocol.account` | 4 |
| `protocol/src/user_input.rs` | `codex_protocol.user_input` | 0 |
| `protocol/src/plan_tool.rs` | `codex_protocol.plan_tool` | 0 |

### Identifier representation and generation

Thread and session identifiers now contain an inline 16-byte UUID, preserving
Rust's Copy semantics, canonical formatting, validation, equality, and raw-byte
Hash delegation. Thread/session conversions copy the UUID directly. Newly
created identifiers use the source UUIDv7 implementation. Response-item IDs
retain their owned string, explicit prefix and Display suffix constructors,
permissive server/legacy-string conversion, transparent JSON representation,
ordering, and caller-delegated Hash/Debug operations.

The required UUID dependency comes from `uuid` 1.20.0, the version in the pinned
Cargo.lock, at commit `c3346ddf2a78ecadefbadaa83d22e263342745ca`.
The translated surface includes core UUID bytes/conversions and version/variant
inspection, parsing and typed diagnostics, formatting, builders, timestamps,
UUIDv4, UUIDv7, and the shared UUIDv7 counter context. The original 42-bit counter,
41-bit random reseeding, submillisecond precision, clock-rollback handling, and
counter-overflow transition remain in V. The native adapter supplies only shared
storage and a mutex; V's cryptographic OS-random primitive supplies entropy.
Other UUID generation versions and optional integration crates are outside this
selected dependency surface. UUID's MIT/Apache licenses and copyright file are
included beside the translation.

Rust `u128` maps to V's inline `math.unsigned.Uint128`. Aliases explicitly forward
Display, because V otherwise prints an alias wrapper. Generic suffix formatting
recursively borrows and dereferences pointers before dispatching Display, rather
than formatting a pointer address. Concrete JSON decoders validate the UTF-8
invariant of Rust String before parsing UUID text. Their nested encoding hooks
retain string wire values.

The original UUID HashSet test uses a test-local adapter because V cannot use
UUID structs as native map keys. The adapter records the actual translated Hash
operation's 16 bytes and uses those bytes as the native map key; the original
insert/contains assertions are preserved. This does not add a production set or
replace UUID hashing with a new algorithm.

Existing app-server, state, rollout, and TUI callers now use Copy IDs, checked
parsing, or Display at their existing string boundaries. The CLI resume helper
uses `?ThreadId` directly and no longer needs the former string-owner wrapper.
`ThreadManager::reserve_thread_id` delegates to its source-shaped injected
UUID generator instead of fabricating `reserved-N` values; the manager's other
runtime boundaries remain unfinished. The selected
`InterAgentCommunication::to_model_input_item` conversion preserves the source's
clone boundaries for its currently represented fields when constructing owned
model input. The existing metadata owner still lacks several upstream fields
and remains explicitly incomplete.

### Protocol payloads and source-derived runtime operations

Account data retains all 17 plan variants, the Free default, explicit wire
aliases and unknown-plan fallback, all three provider-account variants,
classification helpers, authentication-plan conversions, and explicit
Clone/Eq/Debug/Serde behavior. Its four original tests retain all 40 assertions.

User input retains seven payload variants, text-element byte ranges, optional
placeholder lookup, range mapping, and the source's string/path ownership. The
codec preserves the `type` tag, variant/field names, defaults, duplicates, required
fields, and map/sequence behavior. V's json2 adds an unwanted `_type` tag to a
naked sum type, so a concrete wrapper contains the typed payload and delegates to
the translated codec. The wrapper consumes the payload without copying its
owned fields. Borrowed placeholder views retain the original owner, and TUI
callers retain Rust's checked unsigned range shifts and `as_deref` borrowing.

Plan-tool data retains all three statuses, item fields, optional explanation,
required plan, source field order, and `deny_unknown_fields`. Missing explanation
and explicit null both decode as absent, while serialization emits null because
the source does not skip that field. Map/sequence visitors, duplicate/required
field errors, Clone, and caller-delegated Debug follow the source derives.

These source files' JsonSchema and TypeScript declaration metadata is documented
beside their declarations. This runtime translation does not implement the
repository's missing general schema or TypeScript generators.

### Shell lexer

The remaining lexer is translated from `shlex` 1.3.0 at commit
`4a0724b0b62ef715467875b040a890ce75a8a829`, completing the lexer alongside the
already translated quoting surface. The translation retains whitespace and
comment skipping, single/double quotes, escapes, line continuations, line numbers,
error flags, empty words, and partial-token/error behavior. All 20 string fixture
vectors, 21 byte fixture vectors, both line-number tests, and the invalid-UTF-8
byte test are retained. Focused tests also verify borrowing and mutable wrapper
field forwarding. V's byte-to-string result allocation is documented where Rust
reuses its word buffer.

### Remaining boundaries

No new stubs are added. `AGENTS.md` now explicitly requires translating dependency
behavior before removing a stub marker, and prohibits introducing replacement
placeholders. Existing stub labels are removed only where their missing runtime
behavior is implemented and tested. The source audit counts 2,797 existing
`STUB` markers across 353 V files, down
from 2,830 markers across 362 files in merged commit `38d5b1a`. All 33 removed
markers have corresponding implementation changes, and no V file gains a marker.
These counts describe labels, not completed runtime behavior. Many older runtime
owners remain unfinished; the repository is not yet stub-free.

The private `SessionConfiguredEvent` wire adapter now parses its identifier
strings before permission fallback, matching the source UUID validation and
legacy session-to-thread fallback. Its generic parent decoder still depends on
untranslated approval-policy, path, and permission codecs; the complete upstream
legacy event fixture is not yet an end-to-end supported decoder. Existing
SessionMetaLine flattening and other generic parent decoding also remain separate
work. The concrete identifier, account, user-input, and plan codecs do not make
those parent codecs complete. Shared raw JSON parsing retains the diagnostic
limitations described below.

### Validation of this continuation

Plain `v .` builds, an immediate rebuild, help/version execution, the default-GC
root ownership build, and repository formatting pass with the unmodified pinned
compiler. All 225 Linux test entries passed across the full run and focused
reruns of the corrected migration failures; the one Windows-only entry is
skipped on Linux. The exact 101-entry foundation loop passes with
`-ownership -d ownership -gc none`, including all new owners and the migrated
prompt and model-input caller checks. Runtime diagnostic scans are clean.
Windows filesystem and UUID ownership type checks also pass.

The extra whole-program no-GC ownership attempt was terminated externally
without a compiler error. Its isolated retry used about 1.80 GiB peak RSS before
SIGKILL, so that complete-root configuration is not established as passing in
this environment. The successful plain root/default-GC ownership builds and
101 individually compiled no-GC entries are separate verified gates. See
[TRANSLATION_VALIDATION.md](TRANSLATION_VALIDATION.md) for the exact distinction,
source-test inventory, and retained failure/retry history.

## MCP, dynamic tools, realtime items, and memory citations

PR #5 was squash-merged as
[`59328a6f94ea19098850ad0ee5a89ad7f9519fbf`](https://github.com/vlang/codex.v/commit/59328a6f94ea19098850ad0ee5a89ad7f9519fbf).
This continuation completes the concrete runtime translation of four more
source owners from the same pinned Codex snapshot. Their declarations,
functions, source comments, and applicable runtime derives are accounted for in
[TRANSLATION_SOURCE_MAP.json](TRANSLATION_SOURCE_MAP.json).

| Rust source, relative to `codex-rs/` | V owner | Source lines | Original tests |
| --- | --- | ---: | ---: |
| `protocol/src/mcp.rs` | `codex_protocol.mcp` | 551 | 3 |
| `protocol/src/dynamic_tools.rs` | `codex_protocol.dynamic_tools` | 175 | 0 |
| `protocol/src/realtime.rs` | `codex_protocol.realtime` | 59 | 0 |
| `protocol/src/memory_citation.rs` | `codex_protocol.memory_citation` | 20 | 0 |

Together these files contain 805 Rust source lines and three original tests.
The three MCP tests retain their source inputs and assertions; the other owners
receive focused codec and ownership checks because their source files have no
tests. None of these four V modules contains a `STUB` marker. That is a scoped
completion claim; the surrounding protocol, session runtime, and dependency
ecosystems still have unfinished owners.

### Protocol behavior

MCP now retains the source connection states, extension identifiers and
client-only extension filtering, resource provenance, server metadata, request
IDs, tools, resources, resource contents, templates, and call results. Explicit
namespaces take precedence over legacy flat tool names when recognizing Node
REPL-backed tools. The wire adapters preserve field aliases, defaults, omitted
optionals, and text-first untagged resource-content decoding. Resource-size
conversion follows the source's checked signed/unsigned fallback and returns
absence for unrepresentable numbers instead of narrowing them.

Dynamic tools now retain canonical function/namespace declarations and legacy
session metadata conversion. Normalization rejects mixed canonical and legacy
formats, honors explicit `deferLoading` before the legacy `exposeToContext`
fallback, and groups functions by namespace in first-occurrence order. Requests,
responses, all three output-content variants, and the optional field decoder
retain the source field names and default/omission rules. Consuming adapters
move their existing JSON trees into the target fields.

Realtime items retain their flattened, snake-case tagged content, transcript
roles, session outcomes, and presentation variants, including the complete
`u32` visualization index. Memory citations retain their camel-case fields,
ordered entry/rollout arrays, required-field rules, and complete `u32` line
ranges. Runtime Clone, equality, Debug, Hash, and Default operations are provided
only where the respective source declarations derive or implement them.

### Shared JSON semantics required by these owners

The selected shared JSON operations follow `serde_json` 1.0.149 at
[`4f6dbfac79647d032b0997b5ab73022340c6dab7`](https://github.com/serde-rs/json/commit/4f6dbfac79647d032b0997b5ab73022340c6dab7),
with Serde 1.0.228 visitor and derive behavior. The pinned Codex
`exec-server-protocol` enables `arbitrary_precision` and `raw_value`, and `tui`
enables `preserve_order`. The translation uses that combined feature selection.

The Value parser preserves arbitrary-precision number text and insertion order.
Duplicate object keys replace their value at the original position. It retains
the source's integer classification of `-0`, exponent normalization, Unicode
escape/surrogate handling, syntax/EOF categories, and byte-based line/column
calculations. Explicit-depth Value entry points retain the caller's remaining
recursion budget. Required direct integer visitors keep their separate
bounded-number path and typed Data errors; they do not inherit Value's acceptance
of integer `-0`.

Serde's buffered Content visitor has a separate role. It retains ordered duplicate
map entries and the numeric visitor's signed/unsigned classification. With
arbitrary precision, decimal, exponent, or out-of-range integer tokens reach
Content as a private Number map, rather than a floating value. Value recognizes
the source's first-key private Number/RawValue representations; Content treats
those keys as ordinary map entries. These differences matter for untagged and
internally tagged protocol enums, so the two visitors are not interchangeable.

Ignored values use the source's explicit frame stack and JSON number grammar.
They do not convert arbitrary exponents to finite floats, materialize ignored
strings, or apply Value's recursive-container limit. Ignored Unicode escapes
still require valid escape syntax but do not require surrogate pairing.

The compact and pretty Value encoders now use one byte-vector writer, preserving
the source Serializer/Compound entry order and PrettyFormatter state transitions,
including nested empty containers. Strings and object keys share the source
escape table and byte writer. Arbitrary-precision number payloads are emitted
without another numeric conversion. Selected Value/Number constructors,
accessors, indexing, mutable views, map insertion/extension, recursive Clone,
equality, and consuming variants follow the same source representation and
ownership boundaries.

### Ownership and required caller migrations

The owned-array iterator follows the selected Rust 1.95 surface at
[`59807616e1fa2540724bfbac14d7976d7e4a3860`](https://github.com/rust-lang/rust/commit/59807616e1fa2540724bfbac14d7976d7e4a3860):
`Vec::into_iter`, `IntoIter::next`, `as_slice`, and destruction of the remaining
owned range. Replacing reversal-plus-pop with V's `pop_left` preserves both yield
order and forward destruction order after partial consumption. The iterator
retains its original allocation and transfers each yielded element without a
clone. JSON map iteration applies the same advancing-range mapping.

Callers also migrate to the source visitor they actually require. Response-usage
metadata uses Value parsing, so large exponents remain JSON numbers. User-input
byte ranges preserve the distinction between direct integer decoding and the
buffered tagged-enum path. TUI JSON-compaction expectations now retain arbitrary
precision and canonicalize integer `-0` to `0`. The SessionMeta legacy-tool test
uses its complete source fixture at the explicit `dynamic_tools` field boundary,
propagates decoding errors, and checks the canonical alias encoding; it does not
claim to complete the parent SessionMeta deserializer.

### Remaining boundaries

This selected dependency work does not implement the complete Serde trait,
custom-serializer, I/O-writer, schema, or TypeScript-generator ecosystems.
`serde_json.to_value[T]` still serializes and reparses non-Value inputs; that
generic branch retains its `STUB` marker. Generic parent/session decoding and
the existing protocol/schema/TypeScript generators remain unfinished.

The raw-field adapter still validates complete syntax before visiting typed
fields. A later syntax error can therefore precede an earlier field-type or
duplicate-field error. Rebasing all nested field positions into the outer input
is also unfinished. The new Value and typed-number parser diagnostics do not
remove those separate adapter limitations.

The existing `format_float` mapping uses V's Ryū formatter where the pinned
serde_json source uses `zmij`; this continuation does not translate that numeric
formatter. Number's decimal-to-f64 accessor maps to C `strtod` with
complete-consumption and finite-result checks, assuming the unchanged C numeric
locale and nearest-even rounding environment. Ordinary V GC does not provide
Rust's deterministic custom Drop timing; the owned-array destruction mapping
applies to ownership builds. V also copies the completed encoder byte vector
when creating its owned string, where Rust consumes that vector directly.

The source map records source coverage and the selected dependency boundaries.
Final validation passes both consecutive root builds, help/version execution,
the default-GC root ownership build, all 243 runnable repository test entries
(one Windows-only entry is skipped), and all 127 direct no-GC foundation entries.
See [TRANSLATION_VALIDATION.md](TRANSLATION_VALIDATION.md) for the gate details and
retained failure/retry history.

Relative to the PR #5 merge, the marker audit decreases existing `STUB` markers
from 2,797 in 353 V files to 2,726 in 343 V files: 71 removed and zero added.
The four completed protocol modules have none. The remaining markers are still
unfinished work; the repository is not yet a complete interactive Rust port.

The shared JSON change also exposed old caller assumptions. JWT expiration now
uses its direct typed i64 visitor, preserving rejection of `-0`; backend banners
and IDE positions retain the source `from_value` acceptance of already-normalized
integer zero. Function-output identifiers retain signed versus unsigned buffered
numbers, and diff-model fields accept ignored arbitrary-precision maps. Exact
Unicode diagnostics replace broad or positionless expectations.

Ownership tests caught two additional source-mapping gaps. JSON Clone now clones
each object key string explicitly in normal builds. Backend-banner parsing
retains the shared borrow of Rust's `Option::filter` predicate before returning
the original owned result, preserving owners when GC is disabled.

## Shell environments, user-input requests, and parsed commands

This continuation starts from the PR #6 squash merge,
`bb23137b6dfa81e84aa4cbb96d62c4385b6a0f58`. It keeps the same Codex and V pins.
The selected Codex runtime owners and their companion tests were read and
inventoried before translation. Their declarations, comments, source branches,
errors, and original tests are retained.

| Rust source, relative to `codex-rs/` | V owner | Runtime source lines | Original tests retained |
| --- | --- | ---: | ---: |
| `protocol/src/shell_environment.rs` and `shell_environment_tests.rs` | `codex_protocol.shell_environment` | 322 | 5, including 2 Windows-only tests |
| `protocol/src/request_user_input.rs` and `request_user_input_tests.rs` | `codex_protocol.request_user_input` | 103 | 1 |
| `protocol/src/parse_command.rs` | `codex_protocol.parse_command` | 31 | 0 |

The three runtime owners contain 456 Rust lines. Their companion tests add 156
lines, for 612 source lines and six original Codex tests in this continuation.
Source-derived codec and ownership checks are additional V mapping tests; they
are not counted as upstream tests. Each of the three completed V modules has
zero stub markers.

### Shell policy and actual child environments

The shell environment translation preserves all six launch-context variable
names, case-insensitive non-inheritable classification, and the command scrubber.
The policy pipeline retains the source order: choose None/Core/All inheritance,
apply default and custom exclusions, add explicit overrides, apply include-only
filters, insert the optional thread ID, and finally remove launch-context values.
It keeps lazy native-to-Unicode conversion, so a non-Unicode variable excluded by
a non-inheriting policy is not decoded prematurely. Windows core-variable names,
case-insensitive replacement, and the missing `PATHEXT` workaround follow the
original platform branches.

The scrubber reads inherited and explicitly configured command entries through
their translated APIs, snapshots names before mutation, and applies real command
environment removals. The original child-process test launches an actual child
and examines its environment. It is not backed by fabricated command output.

The required `ShellEnvironmentPolicyInherit`, `EnvironmentVariablePattern`, and
`ShellEnvironmentPolicy` declarations, defaults, clone/equality operations are
translated from `protocol/src/config_types.rs`. Other declarations and generated
schema/TypeScript support in that source file remain outside this selected
surface. Wildcard matching is translated from the active `wildmatch` 2.6.1 source
at `ca6568be7e9cf5b4487bae0ca5c8068bf27e6c38`, with its license, documentation,
17 original test functions, 93 parameter cases, and original 1,000-pattern random
test. The existing Unicode lowercase table is shared through `std_char`; its
1,488 mappings and scalar expansions retain the pinned Rust behavior.

### Input and command protocol values

All six request-user-input structures and the private compatibility wire
structure now have their source runtime operations. A legacy event with missing
or null `isBlocking` decodes as true. The direct JSON and consuming Value paths
preserve their distinct numeric rules, sequence/map forms, defaults, optional
omissions, duplicate handling, and required-field order. Deep clone, equality,
and debug formatting retain owned nested strings, options, arrays, and maps.

Parsed commands retain all four typed payload variants, their exact wire fields,
internal tag, null options, buffered decoding, and clone/equality/debug behavior.
The Rust owner defines this result enum; it does not contain a command-parser
algorithm. Native `PathBuf` data is retained, and serialization of a path that
cannot be represented as Unicode follows the selected Serde error path.

### Required native and standard-library dependencies

These owners required completing selected operations from the pinned Rust 1.95
standard library (`59807616e1fa2540724bfbac14d7976d7e4a3860`). The exact sources
and declarations are listed in [TRANSLATION_SOURCE_MAP.json](TRANSLATION_SOURCE_MAP.json).
This work implements the required dependency surfaces, not the entire standard
library crates.

- `std_env` and `std_ffi` preserve Unix native bytes and Windows WTF-8, including
  lone UTF-16 surrogates. Environment enumeration, lazy Unicode rejection,
  `current_exe`, wide conversion, debug formatting, and the selected source tests
  use actual platform APIs. Native C allocations are copied into V-owned storage
  and released with their matching allocator. Unix process spawning and
  environment access share the source's environment lock.
- `std_process` now implements the selected Command construction, arguments,
  environment setting/removal/clearing, borrowed environment iteration, stdio
  selection, output collection, and exit status operations. Unix uses the source
  `posix_spawnp`/fork/exec paths, CLOEXEC error protocol, signal defaults, poll-based
  two-stream draining, and `waitpid`. Windows translates executable lookup,
  argument quoting, environment block ordering, `CreateProcessW`, overlapped
  native pipes, output collection, and waiting. Separate raw OS codes and typed
  source error tags preserve the original error categories. C headers implement
  the source's native calls and handle ownership; they do not substitute a new
  application execution algorithm.
- `std_io.Error` retains the complete source ErrorKind names and native code
  classification, plus the selected native, custom-string, simple-kind, and
  constant-message representations. OS diagnostics use real `strerror_r` or
  `FormatMessageW`, with the source Unicode rules and Display/Debug formatting.
  Unrelated Cursor operations and arbitrary boxed error/downcast support remain
  outside this surface.
- Native PathBuf construction, clone, borrowed views, path components, Windows
  prefix parsing, equality, and selected JSON conversion now follow their Rust
  owners. The source fixtures cover 30 Unix component cases, 57 Windows component
  cases, and 21 equality cases. The existing Debug escape table was audited
  against every Unicode scalar: all 1,112,064 valid scalar values agree, without
  changing the table or algorithm.

V representation adaptations remain explicit. A sorted owned array implements
CommandEnv's BTreeMap operations and retains the first Windows key spelling on
replacement. Optional borrows use pointer/presence descriptors. The native byte
vectors become byte-preserving V strings at the ownership boundary. Explicit
`drop_owned` calls preserve consumed arguments, rejected replacement keys, and
transport temporaries where the pinned ownership compiler does not synthesize
Rust's lexical destruction. Normal V GC still does not promise deterministic
Rust Drop, and passing no-GC checks is not a repository-wide leak-freedom claim.

The V-source marker audit against PR #6 removes 64 existing markers and adds none:
2,726 markers in 343 V files become 2,662 in 333 V files. Existing markers in
unrelated portions of `std_io`, `std_path`, and the wider application remain
unfinished work. The new native-process implementation has no stub branch.
Executable validation, platform limits, and CI results are recorded separately
in [TRANSLATION_VALIDATION.md](TRANSLATION_VALIDATION.md).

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
- The selected native OsString/PathBuf/process surfaces now retain Windows
  WTF-8, including non-Unicode native strings. Older filesystem adapters still
  have their separately recorded Unicode boundaries. A V cross-platform type
  check does not compile native C headers or execute platform syscalls; native
  platform results are identified explicitly in the validation record.
- Existing dependency placeholders retain `// STUB:` comments naming their
  owners and remaining surface. New translations must implement required
  dependencies without introducing additional placeholders. Counts of markers
  are an audit aid, not a percentage of completed runtime behavior.
- The HTTP header adapter retains its existing single-value-per-name
  representation. Production tracing subscriber routing, additional derived
  serializers, and live HTTP/WebSocket transport remain outside the completed
  request-preparation source file.
- The existing raw-field JSON adapter validates complete syntax before visiting
  typed fields. It can therefore report a later syntax error before an earlier
  field-type or duplicate-field error. Streaming visitation and complete nested
  position rebasing remain separate work. The selected Value and direct numeric
  parsers now retain source error categories and position calculations; those
  improvements do not complete the raw-field adapter's diagnostic behavior.
- JSON writer interruption retries require a typed `std_io.Error` with the
  `interrupted` kind. A writer that erases OS provenance into a generic V error
  must translate that error at its boundary; an arbitrary numeric code is not
  treated as proof of an interrupted I/O operation.

## CLI, protocol, and authentication helper validation

Results for this continuation on Linux x86-64 with the unmodified pinned V
compiler:

| Gate | Result |
| --- | --- |
| Plain `v .`, followed by a second `v .` | Passed |
| Help/version execution | Passed |
| Full `v test .` | 189 test entries passed; 1 Windows-only entry skipped; 190 total |
| Root `-ownership`, and `-ownership -d ownership -gc none` builds | Passed |
| New direct test entries with `-ownership -d ownership -gc none` | All 16 passed with no runtime memory diagnostics |
| Source-test inventory | 19 Codex tests, 5 shlex tests, and 4 Rust standard-library groups retained; 17 additional ownership/representation checks |
| Repository formatting and diff whitespace checks | Passed |

The 16 entries comprise 3 CLI entries, 5 elapsed/decimal-formatter entries,
2 tool-name entries, 3 authentication-helper entries, 1 HTTP-host entry, and
2 quoting entries. Tests include reusable heap-owned arguments, typed error
handling, all ASCII quote-mask bits, invalid UTF-8 byte quoting, namespace
serialization/ordering, full-width duration casts, and exact decimal rounding.

## Streaming, output, and template validation

Results for this continuation on Linux x86-64 with the pinned V compiler:

| Gate | Result |
| --- | --- |
| Plain `v .`, followed by a second `v .` | Passed |
| Help/version execution | Passed |
| Full `v test .` | 173 test entries passed; 1 Windows-only entry skipped; 174 total |
| Root `-ownership`, and `-ownership -d ownership -gc none` builds | Passed |
| New direct test entries with `-ownership -d ownership -gc none` | All 14 passed with no runtime memory diagnostics |
| Source-test inventory | All 66 original tests retained; 17 additional ownership/serde mapping checks |
| Repository formatting and diff whitespace checks | Passed |

The 14 new entries comprise 7 stream-parser entries, 2 output-truncation entries,
2 template entries, and 3 protocol-output entries. Runtime checks include repeated
calls with heap-owned borrowed inputs, retained extracted values, mutable output
views, non-defaultable generic tags, and source serde edge cases. A writable
`TMPDIR` is required when the execution environment restricts its default temporary
directory; tests materialize the panic fixture there and remove it afterward.

## Foundation validation

Results recorded for the foundation changes squash-merged as `7329f3e`, on Linux
with the pinned V compiler:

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
