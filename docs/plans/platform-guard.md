# Platform guard: one copy, in build-tools, that build-tools takes too

**Status: Proposed (2026-12-09).**

Closes [build-tools#2](https://github.com/tomlin256/build-tools/issues/2).

Roadmap design 1 of [plan shared-build-tooling](shared-build-tooling.md)
([build-tools#1](https://github.com/tomlin256/build-tools/issues/1)): the guard that keeps one build tree per OS and
architecture, run before `project()`, and `check_platform`, `check_tree_name` and `check_presets` move here; build-tools'
own root and presets take them; flywheel-dag and cryptocogs take them from v0.4.0. It starts when
[plan sanitizer-flags](sanitizer-flags.md) is done: the preset check calls the sanitizer module ([plan
repo-file-checks](repo-file-checks.md), D1).

## Goal

Done means:

1. `modules/build_tools_platform.cmake`, `checks/check_presets.cmake` and `checks/check_tree_name.cmake` are here, with
   tests of accept and reject cases, and pass on the Mac, in `ubuntu-dev` and in CI. A hand-made change to a scratch copy
   of each that drops a rule fails its test.
2. build-tools' root runs the guard before `project()`, and its presets pass `check_presets`.
3. v0.4.0 is released.
4. flywheel-dag and cryptocogs take v0.4.0: neither holds a platform module or one of the three checks, every tree
   already on disk keeps its record, and no preset name, tree name or CI leg changes.

## Context — measured 2026-12-09

Read-only, at flywheel-dag `60b6d71` and cryptocogs `471c189`, CMake 4.4.5; normalised code lines as in plan
repo-file-checks:

| File | flywheel-dag | cryptocogs | Shared |
|---|---:|---:|---:|
| module | 44 | 54 | 22 |
| `check_platform` | 146 | 100 | 25 |
| `check_tree_name` | 134 | 122 | 20 |
| `check_presets` | 373 | 288 | 76 |

- **The module** is two pure functions in both: one spells the host's platform (`macos`/`linux`, `arm64`/`x86_64`), one
  returns the problem with a tree name, the first of three: a name that claims a platform must claim this host's; a name
  whose kind is `asan` or `tsan` must be configured for that mode; a tree that recorded another platform is refused,
  whatever its name. The root calls them before `project()` and records the platform in a cache entry of its own
  (`FLYWHEEL_DAG_TREE_PLATFORM`, `CRYPTOCOGS_TREE_PLATFORM`). Over 7,920 combinations of name, host, record and mode
  the two accept and refuse the same names. Their texts differ: flywheel-dag quotes the mode, and its tests need the
  quotes; cryptocogs reads the claimed platform after the kind, and suggests a name of the tree's own kind where
  flywheel-dag suggests `relwithdebinfo`.
- **`check_platform`** is a table over the two functions in both (72 cases and 66); flywheel-dag's checks each refusal's
  exact phrase, cryptocogs' a word of it, and each table has rows the other lacks.
- **`check_tree_name`** configures the project's real root, offline, into named trees (14 cases each). flywheel-dag's
  works out the host itself, takes the generator, checks the record after every accepted tree, and checks that every
  refused tree stopped before `project()`; cryptocogs' asks the module under test, uses the default generator, and checks
  fewer of each.
- **`check_presets`** holds the same seven rules in both (version; the hidden `base`; one hidden host preset per host;
  one hidden kind preset per kind, whose mode it checks with the sanitizer module; the visible configure presets exactly
  the kind and host pairs; a build and a test preset for each; and what `--list-presets` lists). The two files take
  incompatible shapes for the build and test presets: flywheel-dag's give each host one hidden build and one hidden test
  preset that carries the condition and the test settings; cryptocogs' give every pair its own. Each check fails the
  other project's file. flywheel-dag's adds an eighth rule: its README names only visible configure presets and never
  builds in `build` itself, which cryptocogs' README does on purpose. Neither has a reject case.
- **build-tools' own presets** pass neither project's check: they have no host or kind presets.
- **Rules that neither check holds:** cryptocogs' `CLAUDE.md` says that `test_presets` holds that a kind preset sets
  nothing but the build type and the mode; neither does.

## Decisions

### D1. The module: cryptocogs' rules, flywheel-dag's texts, and the root's block

`modules/build_tools_platform.cmake` defines, and does nothing when included:

- `build_tools_get_platform(<out> <system-name> <machine>)`;
- `build_tools_check_tree_name(<out> <name> <platform> <recorded> [SANITIZE <mode> SANITIZE_OPTION <name>])`: the three
  rules, cryptocogs' reading of the claimed platform and its suggested name, flywheel-dag's quoted mode, no project's
  name in a message;
- `build_tools_guard_tree(RECORD <cache-entry> [SANITIZE <mode> SANITIZE_OPTION <name>])`: the root's block, before
  `project()` (the host from `cmake_host_system_information`, the name from `CMAKE_BINARY_DIR`, a refusal as a fatal
  error, then the record).

`RECORD` is the caller's, so every tree on disk keeps its record. Without `SANITIZE_OPTION`, as in build-tools, a name
whose kind is `asan` or `tsan` is refused, because the project has no such mode; otherwise a root that left the mode out
would lose the second rule without a word.

### D2. The presets' shape: flywheel-dag's

- **(a) flywheel-dag's (recommended):** one place for each host's condition and for the test settings. cryptocogs'
  `buildPresets` and `testPresets` are rewritten, and build-tools' presets gain host and kind presets; every name stays.
- **(b) cryptocogs':** every pair carries its condition and settings; flywheel-dag's file and build-tools' are rewritten.
- **(c) both,** by resolving `inherits` and checking effective values: no shape is held, and the check doubles.

### D3. `checks/check_presets.cmake`

`-DSOURCE_DIR=<dir> -DHOST_SYSTEM_NAME=<name> -DKINDS=<kind>:<build-type>[:<mode>];... [-DSANITIZE_OPTION=<name>]
[-DDOCS=<path>;...]`: flywheel-dag's rules with cryptocogs' integer version and its parser of `--list-presets`, the hosts
spelled by the module, a kind's mode checked with the copy's sanitizer module, and the rule that a kind preset sets the
build type and the mode and nothing else. The README rule applies to the files of `DOCS`: flywheel-dag and build-tools
pass `README.md`, cryptocogs nothing.

### D4. `checks/check_tree_name.cmake`, with the project's configure arguments

`-DSOURCE_DIR=<dir> -DSCRATCH_DIR=<dir> -DGENERATOR=<name> -DRECORD=<cache-entry> -DKIND=<kind>
[-DSANITIZE_OPTION=<name>] [-DCONFIGURE_ARGS=<arg>;...]`: flywheel-dag's cases and assertions, its own reading of the
host, and a stub parent that adds the root below a tree that claims another platform. That `project()` ran is read from
the cache's `CMAKE_PROJECT_NAME`, which needs no language. The project passes what its root needs to configure offline:
its options and its `FETCHCONTENT_SOURCE_DIR_<NAME>` entries.

- **(a) Shared, with `CONFIGURE_ARGS` (recommended):** the cases are the design's and the same in both projects; what
  differs is the arguments.
- **(b) Kept in each project,** as D4 of plan shared-build-tooling keeps the checks that configure a project's root.

## Steps

Each step ends in a checkpoint commit, `(plan platform-guard, step N)`, after a configure, a build and a full ctest on
the Mac, and is pushed; the run in `ubuntu-dev` follows the push, and CI is read when it finishes.

### Step 1 — the module

- `modules/build_tools_platform.cmake` (D1).
- `tests/check_platform.cmake` (`test_platform`): both tables, flywheel-dag's exact phrases, with an option name of its
  own; the rows only one project has; `RECORD` missing; an `asan` name with no `SANITIZE_OPTION`; the platform spelled
  from each of six hosts.
- **Done:** passes on the Mac and in `ubuntu-dev`; a scratch copy that drops the record rule, that ignores the mode, or
  that accepts an `asan` name with no option, fails it.

### Step 2 — `check_presets`

- `checks/check_presets.cmake` (D3) and `tests/check_presets_fixtures.cmake`, over files it writes: a file of each
  project's kinds that passes, and one refusal for each rule, the hand-made changes recorded in both projects' plans
  among them: version 2 and `"3"`, `base` with another `binaryDir`, a host preset missing and one with another
  condition, a kind preset that sets a third variable or another mode, a visible preset with its own `binaryDir`, its
  own `cacheVariables` or another parent, a missing pair, a build or test preset missing, a test preset other than
  `base` that sets `execution`, a README that names a hidden preset or builds in `build`; a kind with a mode and no
  `SANITIZE_OPTION`.
- **Done:** as Step 1; a scratch copy without the kind-preset rule, or without the README rule, fails the fixtures.

### Step 3 — `check_tree_name`

- `checks/check_tree_name.cmake` (D4) and `tests/check_tree_name_fixtures.cmake`, which runs it over stub roots it
  writes with no language: one that keeps every rule passes; one whose guard comes after `project()`, one that writes no
  record, one that does not pass the mode, one that guards below the top level, and one with no guard each fail it,
  naming the case.
- **Done:** as Step 1; a scratch copy that does not check that a refusal stopped before `project()`, or that skips the
  subproject, fails the fixtures.

### Step 4 — build-tools takes the guard

- The root includes `modules/build_tools_platform.cmake` and calls `build_tools_guard_tree(RECORD
  BUILD_TOOLS_TREE_PLATFORM)` before it reads `VERSION`, at the top level only.
- `CMakePresets.json` takes D2's shape: a hidden `debug` kind preset with the build type, hidden host presets in the
  three sections, the visible presets inheriting them; every name, tree and CI leg stays.
- `test_presets` (`KINDS=debug:Debug`, `DOCS=README.md`) and `test_tree_name` (`KIND=debug`,
  `CONFIGURE_ARGS=-DBUILD_TESTING=OFF`) run over build-tools.
- **Done:** as Step 1; `cmake --list-presets=all` and `ctest --preset <name> -N` list the same before and after, on the
  Mac and in `ubuntu-dev`; a configure of `build/debug-linux-arm64` on the Mac is refused before `project()`.

### Step 5 — v0.4.0

- The README lists the module and the two checks; the release's notes say what a project changes at the pin move.
- **Done:** `gh release list` shows v0.4.0 as Latest, and the CI run dispatched on the tag is read when it finishes.

### Step 6 — flywheel-dag takes v0.4.0

An issue in flywheel-dag first, linking this plan, and a short plan there that names this one.

- The root includes the copy's module at the top level and calls `build_tools_guard_tree(RECORD
  FLYWHEEL_DAG_TREE_PLATFORM SANITIZE "${FLYWHEEL_DAG_SANITIZE}" SANITIZE_OPTION FLYWHEEL_DAG_SANITIZE)`.
  `test_presets` and `test_tree_name` run the copy's checks with its kinds, `DOCS=README.md` and its configure arguments;
  its module, `check_platform`, `check_presets`, `check_tree_name` and `test_platform_name` go. `test_ci_paths` gains
  `README.md` in `READS` only if no script still names it. The comments and documents that name the old files follow.
- **Done:** every tree on disk configures again with its record; the full build and ctest pass on the Mac and, in
  `ubuntu-dev`, in every configuration its workflows build.

### Step 7 — cryptocogs takes v0.4.0

An issue in cryptocogs first, linking this plan, and a short plan there that names this one.

- As Step 6, with `RECORD CRYPTOCOGS_TREE_PLATFORM` and no `DOCS`, and `CMakePresets.json` takes D2's shape, every name
  kept. Its `CLAUDE.md` says what `test_presets` holds, within its budget.
- **Done:** as Step 6, and `cmake --list-presets=all` and `ctest --preset <name> -N` list the same before and after, on
  the Mac and in `ubuntu-dev`.

### Step 8 — the docs

- build-tools#2 is closed with a comment that names the release and the two projects' commits.

## Self-review

Risks:

- **A tree loses its record** and is taken for a first configure, so that a tree of the other platform whose name claims
  nothing is accepted once. `RECORD` keeps each project's entry; each take configures every tree on disk again.
- **A presets rewrite changes what a preset does.** Names, conditions and test settings must come out the same; the
  listings before and after are compared.
- **The guard's messages are matched by the projects' tests.** The quoted mode stays; no test matches a prefix or the
  suggested name.
- **The copy is needed before `project()`.** A checkout without `cmake/shared/VERSION` stops at the first line of the
  configure, where today it stops at the target options; `vendor.cmake` refuses a copy that git would take in part.
- **The README rule reads a file through a parameter,** which `test_ci_paths` cannot see; flywheel-dag's `README.md` is
  read by name by the floor check, and build-tools' too.

Assumptions:

- `CMAKE_HOST_SYSTEM_NAME`, `cmake_host_system_information(QUERY OS_PLATFORM)`, the cache and
  `cmake_parse_arguments(PARSE_ARGV)` work before `project()`, with an empty `SANITIZE` kept as a value under the 4.0
  policies (tried on CMake 4.4.5). `CMAKE_HOST_SYSTEM_PROCESSOR` does not, and is not used.
- The output of `--list-presets` keeps its format; the check fails, naming the line it reads, if it does not.

What could go wrong:

- The fixtures of `check_tree_name` configure about eighty stub trees; with no language each takes well under a second.
  If the test nears its 120 s timeout, the fixtures split into two tests.

## Outcome

(filled in as the steps land)
