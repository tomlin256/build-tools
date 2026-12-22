# Warning flags: one copy, in build-tools

**Status: Done (2026-12-14).** Approved on 2026-12-09.

Closes [build-tools#4](https://github.com/tomlin256/build-tools/issues/4).

Roadmap design 3 of [plan shared-build-tooling](shared-build-tooling.md)
([build-tools#1](https://github.com/tomlin256/build-tools/issues/1)): the warning flags, the scan that holds them in a
tree, and the rule that no workflow turns them off move here, and flywheel-dag and cryptocogs take them from v0.5.0. It
starts when [plan platform-guard](platform-guard.md) is done ([plan repo-file-checks](repo-file-checks.md), D1).

## Goal

Done means:

1. `modules/build_tools_warnings.cmake`, `checks/check_warning_flags.cmake` and `checks/check_workflow_options.cmake` are
   here, with tests of accept and reject cases, and pass on the Mac, in `ubuntu-dev` and in CI. A hand-made change to a
   scratch copy of each that drops a rule fails its test.
2. v0.5.0 is released.
3. flywheel-dag and cryptocogs take v0.5.0: neither makes its warning flags itself or scans a tree for them with a script
   of its own, and the `compile_commands.json` of every tree on the Mac has the same arguments as before.

## Context — measured 2026-12-09

Read-only, at flywheel-dag `60b6d71` and cryptocogs `471c189`, CMake 4.4.5.

- **The flags are the same in both,** in the same order: `-Wall -Wextra -Wpedantic -Werror=deprecated-declarations`, then
  `-Werror` when the project's option is on (`FLYWHEEL_DAG_WARNINGS_AS_ERRORS`, `CRYPTOCOGS_WARNINGS_AS_ERRORS`, on by
  default; no preset or workflow sets either). flywheel-dag makes them in a block of its root, for compiler ids that
  match `GNU|Clang` anywhere, and prints a line when the option is off; cryptocogs in a function of
  `cmake/cryptocogs_warnings.cmake`, for exactly `GNU`, `Clang` and `AppleClang`, called at every level and empty below
  the top. Both give them with `build_tools_add_target_options(IN ...)` after the sanitizer's options: flywheel-dag to
  `tests examples benchmarks`, cryptocogs to `src tests tests/benchmarks`. In both projects' Mac trees every own unit
  carries all five.
- **`check_warning_flags` is two checks under one name.** flywheel-dag's scans the running tree's
  `compile_commands.json`: its own units, those under the checkout and not under the tree, must carry the flags, and the
  dependencies' units must carry neither `-Wpedantic` nor `-Werror`; it counts a dependency in another tree's `_deps`
  below the checkout as its own, and fails such a tree. cryptocogs' is a table of 186 cases over its function and reads
  no tree (normalised code lines: 71 and 55, 9 shared).
- **`check_warning_option`** configures the project's own root, offline, with the option's default and its other value
  and as a parent's subproject, and scans each tree's database (308 and 303 lines, 133 shared). The scans differ: which
  units are the project's (named directories against the checkout less `_deps`), the dependency markers
  (`-Werror` is one in flywheel-dag's and not in cryptocogs', whose benchmark dependency carries it), and the parent rule
  (cryptocogs': no unit carries any of the five). Only flywheel-dag's checks the status line, a parent with the option on
  and that no workflow names the option.
- **A rule nothing holds:** cryptocogs' `CLAUDE.md` says that `test_warning_option` fails if a workflow passes the option;
  no check of cryptocogs reads its workflows.
- **Below the top level** cryptocogs' warning list is empty, so including its module only at the top level changes
  nothing a parent sees; no test of cryptocogs would notice if it stayed below.

## Decisions

### D1. The flags are build-tools'

The list is the same in both projects and is the design; the mechanism without it is ten lines.
`build_tools_get_warning_flags(<out> <compiler-id> <as-errors>)`, in `modules/build_tools_warnings.cmake`, gives the four
flags to exactly `GNU`, `Clang` and `AppleClang`, then `-Werror` when `<as-errors>` is true, and nothing to any other id.
It has no top-level argument: by D3 of plan shared-build-tooling a project includes and calls it at the top level only.
flywheel-dag keeps its line for an option that is off.

### D2. `checks/check_warning_flags.cmake`: one tree's database

- **Project tree:** `-DBINARY_DIR=<tree> -DSOURCE_DIR=<checkout> -DCOMPILER_ID=<id> -DWARNINGS_AS_ERRORS=<bool>
  -DDIRECTORIES=<dir>;... -DMIN_UNITS=<n>`. A unit is the project's when its real path is below `SOURCE_DIR`, not below
  `BINARY_DIR` and not below any `_deps` directory. Each of the project's units carries every flag, and `-Werror` exactly
  when the option is on; each directory of `DIRECTORIES` holds one of them; at least one unit is a dependency's, and none
  carries `-Wpedantic` or `-Werror=deprecated-declarations`.
- **Parent tree:** `-DBINARY_DIR=<tree> -DCOMPILER_ID=<id> -DPARENT_UNIT=<file> -DMIN_UNITS=<n>`: no unit carries any of
  the five flags, and `PARENT_UNIT` is a unit.
- It takes the flags from the module of its own copy, and refuses a `COMPILER_ID` that gets none, so that a project
  registers it only where it holds something. It reads a unit's arguments as a shell would split them.

`-Werror` is no dependency marker: a dependency can set it itself, as cryptocogs' benchmark dependency does.

### D3. `checks/check_workflow_options.cmake`

`-DSOURCE_DIR=<dir> -DOPTIONS=<name>;...`: no line of `.github/workflows/*.yml` or `*.yaml`, comments aside, names an
option of `OPTIONS`, and there is a workflow to read. flywheel-dag's rule, moved out of its `check_warning_option`;
cryptocogs gains it, which makes its `CLAUDE.md` true.

### D4. What stays in each project

The option and its default, flywheel-dag's status line, the `build_tools_add_target_options` calls and their
directories, the `add_test` lines, flywheel-dag's consumer project, and `check_warning_option`, which configures the
project's root and runs the copy's scan over each tree it makes; its cache, status line and parent cases stay the
project's.

### D5. cryptocogs includes the module at the top level only

Its include moves into the root's top-level branch, the list empty below it. A new case of its `test_sanitize_option`
holds the move: a parent whose copy of build-tools has another `build_tools_warnings.cmake` configures, with a mode set,
which it would not if the module were included below the top level.

## Steps

Each step ends in a checkpoint commit, `(plan warning-flags, step N)`, after a configure, a build and a full ctest on the
Mac, and is pushed; the run in `ubuntu-dev` follows the push, and CI is read when it finishes.

### Step 1 — the module

- `modules/build_tools_warnings.cmake` (D1).
- `tests/check_warnings.cmake` (`test_warnings`): cryptocogs' table without its top-level cases: the option's values as
  CMake reads them, 21 other compiler ids and near misses of the three, and the list compared as a string, so that order
  counts.
- **Done:** passes on the Mac and in `ubuntu-dev`; a scratch copy that matches `GNU|Clang` anywhere, or that puts
  `-Werror` first, fails it.

### Step 2 — the scan

- `checks/check_warning_flags.cmake` (D2) and `tests/check_warning_flags_fixtures.cmake`, over databases it writes.
  Accepted: a project tree with the option on and off, a dependency in the checkout's `_deps` and one in another tree's;
  a parent tree. Refused, each named: an own unit without each flag, with `-Werror` when the option is off and without it
  when on; a directory of `DIRECTORIES` with no unit; no dependency unit; a dependency unit with `-Wpedantic`; a parent
  unit with a flag; a `PARENT_UNIT` that is no unit; fewer units than `MIN_UNITS`; an id that gets no flags; an entry with
  no `"file"`; a missing database; a missing parameter.
- **Done:** as Step 1; a scratch copy that counts a unit in another tree's `_deps` as the project's, or that ignores
  `WARNINGS_AS_ERRORS`, fails the fixtures.

### Step 3 — the workflow rule

- `checks/check_workflow_options.cmake` (D3) and its fixtures: accepted, workflows that name the option in a comment
  only; refused, a `-D<option>=OFF` on a run line, the name in an `env:` entry, no workflow, and an empty `OPTIONS`.
- **Done:** as Step 1; a scratch copy that reads comments too, or that passes with no workflow, fails the fixtures.

### Step 4 — v0.5.0

- The README lists the module and the two checks; the release's notes say what a project changes at the pin move.
- **Done:** `gh release list` shows v0.5.0 as Latest, and the CI run dispatched on the tag is read when it finishes.

### Step 5 — flywheel-dag takes v0.5.0

An issue in flywheel-dag first, linking this plan, and a short plan there that names this one.

- The root calls the copy's function in place of its block, and keeps its line for an option that is off.
  `test_warning_flags` runs the copy's scan over the running tree (`DIRECTORIES=tests;examples;benchmarks`);
  `check_warning_option` runs it over the trees it makes, and its workflow part becomes `test_workflow_options`
  (`OPTIONS=FLYWHEEL_DAG_WARNINGS_AS_ERRORS`). The tests register for exactly the three ids. Its `check_warning_flags`
  goes.
- **Done:** the `compile_commands.json` of every tree on the Mac has the same arguments as before the step; the full
  build and ctest pass on the Mac and, in `ubuntu-dev`, in every configuration its workflows build.

### Step 6 — cryptocogs takes v0.5.0

An issue in cryptocogs first, linking this plan, and a short plan there that names this one.

- D5's include and its new case. `test_warning_flags` runs the copy's scan over the running tree in place of its table
  (`DIRECTORIES=src;tests`, and `tests/benchmarks` where the benchmarks are on); `check_warning_option` runs it over the
  trees it makes; `test_workflow_options` (`OPTIONS=CRYPTOCOGS_WARNINGS_AS_ERRORS`) is new. `cmake/cryptocogs_warnings.cmake`
  and its `check_warning_flags` go; `CLAUDE.md` follows, within its budget.
- **Done:** as Step 5, with cryptocogs' trees, its benchmark trees among them.

### Step 7 — the docs

- build-tools#4 is closed with a comment that names the release and the two projects' commits.

## Self-review

Risks:

- **A compile argument changes.** The list keeps its order, and each root keeps its call after the sanitizer's; the
  takes compare every tree's database before and after.
- **flywheel-dag narrows its compiler match** to the three ids. It builds with no other.
- **The scan refuses a tree the projects accept today:** a unit in another tree's `_deps` was flywheel-dag's own, and now
  is a dependency's; cryptocogs' trees are scanned for the first time. Each take runs its full ctest before its commit.

Assumptions:

- A `cmake -P` script includes a module of its own copy and runs the one-copy guard, as plan sanitizer-flags' scan does.

What could go wrong:

- A dependency that a project fetches starts to carry `-Wpedantic` itself, and the scan refuses it as a leak. The refusal
  names the unit; such a dependency's directory is then given to the scan to skip, by a parameter added in a release.

## Outcome

- **Step 1** (`ac77ed7`, review fixes `9d735ab`): `build_tools_get_warning_flags` and `test_warnings`, 193 cases, pass on
  the Mac and in `ubuntu-dev`. Deviation from D1: an empty `<compiler-id>` is refused, not given an empty list. CMake leaves
  the id empty before `project()` enables C++, where a call is a mistake, and for a compiler that it cannot identify, which
  build-tools does not support; the message names both. A call with the wrong number of arguments, or an empty `<out>`, is
  refused too, and `<as-errors>` is read as `if(<variable>)` reads a value, as a project's `if(<option>)` does. The review
  found no wrong list (540 ids and values against both projects; only ARMClang and XLClang lose the list, as planned) and
  eight changes that the table missed, each now a case.
- **Step 2** (`4b3b5f4`, `8cc985b`, `3c0236f`, review fixes `99dcd43`): `check_warning_flags` and its fixtures, 160 cases.
  It grew past D2:
  - a project's unit carries no `-w`, `--no-warnings`, `--warning-suppression-mappings`, no argument that starts with
    `-Wno-` and none that sets a warning's level to 0 or none, wherever it stands: GCC gives a more specific option
    priority over a less specific one whatever their order, and Clang's groups undo the flags in ways that no list of exact
    negations can follow;
  - no unit of the project takes a directory of the project as a system directory, which silences its headers' warnings
    (a library that marks its include directory `SYSTEM` for its users does that to its own tests);
  - arguments are read as the compiler reads them: response files in place, what `-Xclang`, `-Xpreprocessor`,
    `-Xarch_<arch>` and `-Wp,` pass on, long spellings as their short ones, `$$` as `$`, prefixes and sysroots followed;
  - a unit that CMake writes below the tree for a project's target (a precompiled header's, a unity build's, a generated
    source) is the project's, and counts for the directory whose binary directory holds it;
  - the parent mode takes `SOURCE_DIR`: the parent's unit and the project's carry none of the five flags, and any other unit
    carries neither `-Wpedantic` nor `-Werror=deprecated-declarations`, so that a dependency's own `-Wall`, `-Wextra` or
    `-Werror` is its own, as D2's own line on `-Werror` says.

  Every Mac tree of both projects passes, as do the trees that their `check_warning_option` scripts make and the arm64
  Linux trees on disk. Their smallest trees hold 42 and 107 of the project's units, so the takes pass `MIN_UNITS` 20 and
  50, which a few deleted tests cannot fail.
- **Step 3** (`46e9286`, review fixes `06db2e8`): `check_workflow_options` and its fixtures, 90 cases. It grew past D3:
  - the comments it sets aside are YAML's. A shell's comment in a `run:` block is code: bash, pwsh and cmd each read a `#`
    as a letter in places of their own (after a `\` that ends a line, inside quotes), which let a workflow pass the option
    while the check read a comment. The check reads YAML so far as to find its comments, and reads as code a line that it
    does not follow;
  - a local action that a workflow uses (`uses: ./<path>`) is read as a workflow is;
  - with `BINARY_DIR`, a run in GitHub Actions has each option on in the tree's cache, which holds the routes that name no
    option on a line: a repository variable, an input, a cache file, a preset, a script, the name spelled with escapes.

  The fixtures hold workflows of their own, not copies of the projects', which named no option. Both projects' workflows
  pass, and so do their trees with `BINARY_DIR`. The check is 690 lines and its fixtures take 1 s.
- **Step 4** (`8d55556`, tag `v0.5.0`): the README lists the module and the two checks with their parameters, and the
  release's notes say what a project does at the pin move. The CI runs of the push and of the tag passed.
- **Step 5** (flywheel-dag `e713461`, `f384da0`, flywheel-dag#112): as planned. Every Mac tree's `compile_commands.json`
  is byte for byte the one before. Mac: relwithdebinfo 145 of 145 with the clang-tidy gate on, release 93 of 93, debug
  93 of 93, asan 96 of 96, tsan 95 of 95; `ubuntu-dev`: relwithdebinfo 145 of 145 with the gate on, the benchmark's
  invariants the same, asan 97 of 97, tsan 95 of 95. Each tree gained `test_workflow_options` and lost none; the scan
  reads 57 to 59 of the project's units in each.
- **Step 6** (cryptocogs `40889a3`, `9db0d8e`, cryptocogs#117): as planned, with `MIN_UNITS` 10 in place of Step 2's 50.
  107 units is the smallest of the trees on disk, each of which builds every venue: a tree with one venue holds 31 to 56
  of the project's units and one with none 15. Every Mac tree's `compile_commands.json` is byte for byte the one before,
  the benchmark tree's among them. Mac: release 818 of 818, debug 818 of 818, asan 821 of 821, tsan 820 of 820, the
  benchmark tree 938 of 938; `ubuntu-dev`: release, asan and tsan the same, clang-tidy 120 of 120.
- **Both projects pass `WARNINGS_AS_ERRORS` as `ON` or `OFF`,** the option's value as `if()` reads it. The scan refuses
  an empty value as not set, where the module reads it as false, so a tree configured with the option empty failed
  `test_warning_flags` though it was as the root made it. build-tools#11 has the scan read a defined empty value as
  false, in a release; until then the README's row says to pass `ON` or `OFF`.
- **Step 7:** build-tools#4 is closed with a comment that names the release and the commits.

Issues opened along the way: cryptocogs#116 and flywheel-dag#110, on those projects' own text, and build-tools#11.
