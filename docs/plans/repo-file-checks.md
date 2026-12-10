# Checks of a project's own files: one copy, in build-tools

**Status: Done (2026-12-10).**

Closes [build-tools#6](https://github.com/tomlin256/build-tools/issues/6).

Roadmap design 5 of [plan shared-build-tooling](shared-build-tooling.md)
([build-tools#1](https://github.com/tomlin256/build-tools/issues/1)): `check_cmake_floor`, `check_claude_md_budget` and its
fixtures, `check_ci_paths`, `check_standard_guard` and `check_package_version` move here, build-tools runs the three that
apply to it over its own checkout, and flywheel-dag and cryptocogs take them from v0.2.0. D1 moves this design to the
front of the roadmap.

## Goal

Done means:

1. The five checks are in `checks/`, each with a fixtures test of accept and reject cases, and pass on the Mac, in
   `ubuntu-dev` and in CI. A hand-made change to a scratch copy of each that drops a rule fails its fixtures.
2. build-tools runs `check_cmake_floor`, `check_claude_md_budget` and `check_ci_paths` over its own checkout, and its CI
   ignores `docs/**` alone (D7).
3. v0.2.0 is released.
4. flywheel-dag and cryptocogs take v0.2.0: neither holds a copy of its own of the five checks or their fixtures, each
   runs the copy's under its own test names with its own values, and each project's `test_ci_paths` still protects every
   file it protects today.
5. The README lists the five checks and their parameters.

## Context — measured 2026-12-09

Read-only, at flywheel-dag `60b6d71` (build-tools v0.1.0) and cryptocogs `471c189` (v0.1.1), CMake 4.4.5.

On code lines, as plan shared-build-tooling measured them (comments, blank lines and indentation dropped, each prefix
replaced by one token; *shared* is the number of flywheel-dag's lines that `diff` keeps):

| Check | flywheel-dag | cryptocogs | Shared |
|---|---:|---:|---:|
| `check_cmake_floor` | 66 | 65 | 61 |
| `check_claude_md_budget` | 77 | 53 | 18 |
| `check_ci_paths` | 300 | 279 | 174 |
| `check_standard_guard` | 39 | 46 | 33 |
| `check_package_version` | 66 | 66 | 65 |

Where the two behave differently:

- **Floor.** The same rules: the root states one plain version, every `cmake_minimum_required(VERSION ...)` of every CMake
  file says it, comments and strings included, and `README.md` says "CMake <floor> or later". flywheel-dag reads a
  `cmake-build-*/` directory that cryptocogs skips. Both read `.claude/`, `.cache/` and `node_modules/`, which hold copies
  of a checkout and other projects' files, and an upper-case call escapes both. Both read the copy, whose scripts say 4.0.
- **CLAUDE.md budget.** flywheel-dag takes its limits as parameters (6500 bytes for the root, 6000 for
  `docs/engine_rules.md`, which its `CLAUDE.md` imports, 38000 characters for every `CLAUDE.md`); cryptocogs writes them
  in the script (21000 and 38000) and has no imported file. Both count a character as a byte that is not a UTF-8
  continuation byte. Their skipped directories differ (`cmake-build-*/` and `.cache/` against `node_modules/` at any
  depth). flywheel-dag names `${SOURCE_DIR}/CLAUDE.md` in its script, so its `test_ci_paths` counts the file as read;
  cryptocogs finds it by glob on purpose, so that its suite workflow may ignore `CLAUDE.md`.
- **CI paths.** Both refuse a `paths-ignore` entry that is not a file name or `<dir>/**`, one that matches no file, one
  that covers a build input, and one that covers a file a check reads, which they find by searching the scripts under
  `tests/` for `${SOURCE_DIR}/<name>`. cryptocogs requires every workflow that a push or a pull request starts to have a
  non-empty list under both triggers, and every list to be the same. flywheel-dag holds lists per workflow, lets a
  workflow have none, and exempts a workflow whose ctest line runs only `-R '^clang_tidy_'` from the read rule. Its build
  inputs are cryptocogs' (`CMakeLists.txt`, `*.cmake`, `*.cmake.in`, `*.cpp`, `*.hpp`, `*.inl`) and `CMakePresets.json`,
  `.clang-tidy`, `.github/` and `tests/clang_tidy_canary/`.
- **Standard guard.** Each header alone, at `-std=c++17` and `-std=c++20`, must fail with "requires C++23".
  flywheel-dag compiles with `-fsyntax-only`, cryptocogs preprocesses with `-E` and adds include directories (`|` between
  them). Both projects' guards are an `#error`, so the two give the same results today. Header globs are written in each
  script.
- **Package version.** The same table, derived from the version; only the requests from the series before 1.0 differ
  (flywheel-dag `0.3;0.3.2;0.9`, cryptocogs `0.5.6;0.6;0.6.0;0.9`).

Neither project has a reject case for the floor, CI paths, standard guard or package version checks; both have fixtures
for the budget (flywheel-dag in the tree, cryptocogs written at run time).

Over build-tools' own checkout today: both floor checks pass; cryptocogs' budget check passes (`CLAUDE.md` is 3838
bytes); both CI path checks fail on `ci.yml`'s `'**.md'`, which is neither a file name nor `<dir>/**`.

## Decisions

### D1. The roadmap's order: this design first

The projects' `test_ci_paths` learn which files a check reads from the scripts under `tests/`. A check that moves into
`cmake/shared/` leaves that view, so each move before this one would take files out of the check's protection without a
word: cryptocogs' `CMakePresets.json`, for one, is protected only because its `check_presets` names it. Moved first, the
shared check reads the copy's checks too (D4). The platform guard's preset check calls the sanitizer module, so the
sanitizer flags move before it.

| Order | Plan | Issue | Release |
|---|---|---|---|
| 1 | [plan payload-rules](payload-rules.md) | [build-tools#7](https://github.com/tomlin256/build-tools/issues/7) | none (a test) |
| 2 | this plan | [build-tools#6](https://github.com/tomlin256/build-tools/issues/6) | v0.2.0 |
| 3 | [plan sanitizer-flags](sanitizer-flags.md) | [build-tools#3](https://github.com/tomlin256/build-tools/issues/3) | v0.3.0 |
| 4 | [plan platform-guard](platform-guard.md) | [build-tools#2](https://github.com/tomlin256/build-tools/issues/2) | v0.4.0 |
| 5 | [plan warning-flags](warning-flags.md) | [build-tools#4](https://github.com/tomlin256/build-tools/issues/4) | v0.5.0 |
| 6 | [plan clang-tidy-gate](clang-tidy-gate.md) | [build-tools#5](https://github.com/tomlin256/build-tools/issues/5) | v1.0.0 (D5: the last design) |

Each starts when the one before it is done, its release taken by both projects. Each design is a `Y` release: by D5 of
plan shared-build-tooling it changes what a project does at its pin move, which its notes say.

### D2. `check_cmake_floor`: both projects' rules, read in any case, with `EXEMPT`

`-DSOURCE_DIR=<dir> [-DEXEMPT=<path>;...]`. cryptocogs' script, with flywheel-dag's refusal of an empty `SOURCE_DIR`, and:

- it skips what `check_non_target_directives` skips: `build*`, `cmake-build-*`, `.git`, `.claude`, `.cache` and
  `node_modules` at the top;
- it reads a call in any case and with white space before its parenthesis, as CMake does;
- `EXEMPT`, as in `check_non_target_directives`: files or directories not read, and an entry that exempts nothing is
  refused. A project that raises its floor above the copy's 4.0 exempts `cmake/shared`; neither does today.

### D3. `check_claude_md_budget`: flywheel-dag's parameters, the file found by glob

`-DSOURCE_DIR=<dir> -DROOT_BYTES=<n> -DFILE_CHARS=<n> [-DIMPORTS=<path>;... -DIMPORT_BYTES=<n>]`: the root `CLAUDE.md`
at most `ROOT_BYTES` bytes, every `CLAUDE.md` of the checkout, the root's included, at most `FILE_CHARS` characters, and
each file of `IMPORTS` at most `IMPORT_BYTES` bytes; a missing root or import is refused. It skips the union of the two
projects' directories (`build*`, `cmake-build-*`, `.git`, `.claude`, `.cache` at the top, `node_modules` at any depth).
It finds `CLAUDE.md` by glob and names no file, so that each project says in `test_ci_paths` (D4) whether a change to it
must start its suite.

### D4. `check_ci_paths`: flywheel-dag's model, with cryptocogs' rule as an option

`-DSOURCE_DIR=<dir> -DCHECK_DIRS=<dir>;... [-DREADS=<path>;...] [-DINPUTS=<path>;...] [-DLINT_TESTS=<regex>]
[-DSAME_LISTS=ON]`.

- flywheel-dag's rules, which can express cryptocogs' where cryptocogs' cannot express flywheel-dag's: with `SAME_LISTS`,
  every workflow that a push or a pull request starts has a non-empty list under both triggers, and all lists are the
  same, as cryptocogs requires.
- The build inputs are flywheel-dag's set, less its own directory; `INPUTS` adds a project's paths. The larger set
  changes neither project's result.
- The files a check reads are those that a script below a directory of `CHECK_DIRS` names as `${SOURCE_DIR}/<name>`, and
  those of `READS`. A project passes `tests;cmake/shared/checks`, so that a check that moves into the copy keeps its reads
  in view; `READS` names what a check reads through a parameter, which no search can see. An entry of `CHECK_DIRS`,
  `READS` or `INPUTS` that is not there is refused.
- `LINT_TESTS` is flywheel-dag's exemption: a workflow whose every ctest line selects only tests matching it may ignore
  files a check reads.

### D5. `check_standard_guard`: preprocessed, the standard a parameter

`-DCXX=<compiler> -DINCLUDE_DIR=<dir> -DHEADERS=<glob>;... -DSTANDARD=<n> -DWORK_DIR=<dir> [-DINCLUDE_DIRS=<dir>;...]`.
Each header that a glob of `HEADERS` finds below `INCLUDE_DIR` (each glob must find one) gets a unit of its own, named
for its whole path, and is preprocessed (`-E`) at every standard from C++17 below `STANDARD`; each must fail, with
"requires C++<STANDARD>". Preprocessing is enough for an `#error` guard, which both projects use, and does not parse the
headers' dependencies at an old standard; a `static_assert` guard is refused. `INCLUDE_DIRS` is a list like any other,
not `|`-separated. The units go in a new directory below `WORK_DIR` each run.

### D6. `check_package_version`: the older series a parameter

`-DVERSION_FILE=<file> -DPROJECT_VERSION=<version> [-DREFUSED=<request>;...]`: the table derived from the version, plus
the requests of `REFUSED`, each of which must be refused. Either copy is the base; the code is the same.

### D7. build-tools' CI ignores `docs/**` alone

Once build-tools runs the floor and budget checks over itself, `README.md` and `CLAUDE.md` are files a check reads, and
`'**.md'` is no entry that D4 accepts. So `ci.yml` ignores `docs/**` alone, and a push that changes `README.md` or
`CLAUDE.md` starts a run. `CLAUDE.md`'s rule and `ci.yml`'s comment change to say so. Not taken: leaving
`check_ci_paths` off build-tools, which the issue asks for.

## Steps

Each step ends in a checkpoint commit, `(plan repo-file-checks, step N)`, after a configure, a build and a full ctest on
the Mac, and is pushed; the run in `ubuntu-dev` follows the push, and CI is read when it finishes. Each check's step
records its hand-made changes in the Outcome.

### Step 0 — approval

This plan, and the four plans after it in D1, are committed as Proposed and pushed; each issue names its plan. On
approval, plan shared-build-tooling's Roadmap gains a line that gives D1's order and names the plans.

### Step 1 — `check_cmake_floor`

- `checks/check_cmake_floor.cmake` (D2); `tests/check_cmake_floor_fixtures.cmake` (`test_cmake_floor_fixtures`) writes
  trees under a new scratch directory each run. Accepted: a root, a module, a script and a `.cmake.in` that say the
  floor, with `README.md` saying it; another version below each skipped directory and in an exempt file. Refused, each
  named: two calls in the root, a range there, none there; another version in a module, a range in a script, an
  upper-case call and one with a space before its parenthesis; a `README.md` without the phrase, and none; an `EXEMPT`
  entry that exempts nothing; no `SOURCE_DIR`, and an empty one. The fixtures write each call from parts, so that the
  fixture file states no other floor.
- `test_cmake_floor` runs it over build-tools.
- **Done:** both pass on the Mac and in `ubuntu-dev`; a scratch copy that reads in one case only, that skips the
  `README.md` rule, or that reads `.claude/` fails the fixtures.

### Step 2 — `check_claude_md_budget`

- `checks/check_claude_md_budget.cmake` (D3) and `tests/check_claude_md_budget_fixtures.cmake`, cryptocogs' cases with
  flywheel-dag's: accepted at each limit exactly, a nested `CLAUDE.md` over the cap in bytes and at it in characters, an
  import at its limit, and files over every cap below each skipped directory; refused, each named, a root one byte over,
  a root over in bytes through multibyte characters, a nested file one character over (also multibyte), no root, an
  import over and a missing one, `IMPORTS` without `IMPORT_BYTES`, a limit that is not a count, and no `SOURCE_DIR`.
- `test_claude_md_budget` runs it over build-tools with `ROOT_BYTES=6000` and `FILE_CHARS=38000`.
- **Done:** as Step 1; a scratch copy that counts bytes as characters, or that skips the imports, fails the fixtures.

### Step 3 — `check_ci_paths`, and build-tools' CI

- `checks/check_ci_paths.cmake` (D4) and `tests/check_ci_paths_fixtures.cmake`. Accepted: a workflow with no list,
  lists the same under both triggers, a lint workflow that ignores a file a check reads, `SAME_LISTS` with equal lists.
  Refused, each named: no workflow, none that a push or a pull request starts, triggers on the `on:` line, an entry
  `**.md`, an entry that matches no file, one that covers each kind of build input and an `INPUTS` path, one that covers
  a file named by a script in `CHECK_DIRS` and one in `READS`, two lists in one workflow that differ, and under
  `SAME_LISTS` a workflow with one trigger, an empty list and lists that differ between workflows; a `CHECK_DIRS`,
  `READS` or `INPUTS` entry that is not there.
- `ci.yml` ignores `docs/**` alone (D7); `test_ci_paths` runs the check over build-tools with
  `CHECK_DIRS=tests;checks` and `READS=CLAUDE.md`. `CLAUDE.md` and `ci.yml`'s comment say that a push that changes only
  `docs/` starts no run.
- **Done:** as Step 1, and the push's CI run starts; a scratch copy that does not search `CHECK_DIRS`, or that drops
  `SAME_LISTS`, fails the fixtures.

### Step 4 — `check_standard_guard`

- `checks/check_standard_guard.cmake` (D5) and `tests/check_standard_guard_fixtures.cmake`, run with the tree's
  compiler. Accepted: headers with the guard, two of one file name in two directories, and a header whose guard follows
  an include found through `INCLUDE_DIRS`. Refused, each named: a header with no guard, one whose guard says another
  standard, one that fails on a missing include before its guard, one guarded by a `static_assert`, a glob that finds no
  header, a `STANDARD` that is not a number, and no `CXX`.
- The README says the tests need a C++ compiler too.
- **Done:** as Step 1; a scratch copy that accepts a header that compiles, or that names units by file name alone, fails
  the fixtures.

### Step 5 — `check_package_version`

- `checks/check_package_version.cmake` (D6) and `tests/check_package_version_fixtures.cmake`, whose version files
  `write_basic_package_version_file` writes. Accepted: `SameMajorVersion` files for 1.4.0 and 5.0.1, with and without
  `ARCH_INDEPENDENT`, with `REFUSED`. Refused, each named: `AnyNewerVersion`, `SameMinorVersion` and `ExactVersion` files,
  a file for another version, a `REFUSED` request that the file accepts, a version that is not `M.N.P`, and a missing
  file.
- **Done:** as Step 1; a scratch copy that ignores `REFUSED` fails the fixtures.

### Step 6 — v0.2.0

- The README lists the five checks and their parameters.
- The release (D5 of plan shared-build-tooling). Its notes say what a project changes at the pin move: it registers the
  copy's five checks with its values and deletes its own, and passes `CHECK_DIRS` and `READS` to `test_ci_paths`.
- **Done:** `gh release list` shows v0.2.0 as Latest, and the CI run dispatched on the tag is read when it finishes.

### Step 7 — flywheel-dag takes v0.2.0

An issue in flywheel-dag first, linking this plan, and a short plan there that names this one.

- The copy moves from v0.1.0 to v0.2.0. Its tests run the copy's checks: the floor; the budget with
  `ROOT_BYTES=6500`, `FILE_CHARS=38000`, `IMPORTS=docs/engine_rules.md` and `IMPORT_BYTES=6000`; the CI paths with
  `CHECK_DIRS=tests;cmake/shared/checks`, `READS=CLAUDE.md;docs/engine_rules.md`, `LINT_TESTS=^clang_tidy_` and
  `INPUTS=tests/clang_tidy_canary`; the guard with its public headers' glob in `HEADERS` and `STANDARD=23`; the
  package version with `REFUSED=0.3;0.3.2;0.9`. The five scripts, `tests/claude_md_budget/` and the budget fixtures'
  registrations go, and the comments that name the scripts follow.
- **Done:** the full build and ctest pass on the Mac and, in `ubuntu-dev`, in every configuration its workflows build; a
  scratch copy of flywheel-dag whose `ci.yml` ignores `CLAUDE.md` fails `test_ci_paths`.

### Step 8 — cryptocogs takes v0.2.0

An issue in cryptocogs first, linking this plan, and a short plan there that names this one.

- The copy moves from v0.1.1 to v0.2.0. Its tests run the copy's checks: the floor; the budget with `ROOT_BYTES=21000`
  and `FILE_CHARS=38000`; the CI paths with `CHECK_DIRS=tests;cmake/shared/checks` and `SAME_LISTS=ON`; the guard with
  `HEADERS=exchange/*/*.hpp`, `STANDARD=23` and its include directories as a list; the package version with
  `REFUSED=0.5.6;0.6;0.6.0;0.9`. Its six files and the fixtures' registration go, and `CLAUDE.md` names the copy's
  checks, within its budget.
- **Done:** as Step 7, with cryptocogs' configurations; a scratch copy whose workflow ignores `CMakePresets.json` fails
  `test_ci_paths`.

### Step 9 — the docs

- build-tools#6 is closed with a comment that names the release and the two projects' commits.

## Self-review

Risks:

- **A project's `test_ci_paths` loses a read.** flywheel-dag's knows that `CLAUDE.md` and `docs/engine_rules.md` are read
  only from the scripts that move; without `READS` its suite could ignore them and pass. Step 7 passes them, and its done
  line proves it.
- **cryptocogs' `CLAUDE.md` is 20920 of its 21000 bytes,** and flywheel-dag's 6472 of 6500: a take that adds a line can
  fail its own budget. Each take's edits to `CLAUDE.md` replace text rather than add it.
- **build-tools' CI runs on a change to `README.md` or `CLAUDE.md`** (D7). The run takes about two minutes.
- **`-E` in place of `-fsyntax-only`** refuses a `static_assert` guard in flywheel-dag, which has none.
- **The fixtures hold texts that build-tools' own checks read:** a floor fixture states another version, a CI fixture a
  path. They write those texts from parts, and run over trees under the build tree, which no check of the checkout reads.

Assumptions:

- No compile or link argument of either project changes: these checks read files and configure nothing of the project.
- `write_basic_package_version_file` runs in a `cmake -P` script, as the fixtures need; if it does not, they write the
  files from CMake's template with `configure_file`.

What could go wrong:

- A rule merged from the stricter copy refuses a file of the other project. Each take runs the project's full ctest before
  its commit; a refusal there is either a defect of the project, fixed in its take with an issue, or a rule this plan
  got wrong, changed here before the release.

## Outcome

- **Step 0** (`857dbb0`). Rob approved the plans of D1 with their recommended options; plan shared-build-tooling's Roadmap
  names them.
- **Steps 1 to 5** (`07de66b`, `49ccfa2`, `e2b0294`, `98722bd`, `a9e16ac`; a review's fixes in `8c3f481`). Each was
  written by an agent in a worktree of its own and taken onto `main` one at a time, the full ctest passing on the Mac
  after each; at `8c3f481` it passes on the Mac and in `ubuntu-dev`, 18 of 18.
  - The floor (23 fixture cases): 26 hand-made changes failed them, among them a call read in one case only, the README
    rule dropped, `.claude/` read, each other skipped directory read, and only a file's first call read. A call counts
    wherever `VERSION` stands among its arguments, and a refusal names the file and line.
  - The budget (43 cases): bytes counted as characters, the imports skipped, each limit made exclusive, a skipped
    directory read, and 25 more failed them; `IMPORTS` and `IMPORT_BYTES` come as a pair.
  - The CI paths (78 cases): `CHECK_DIRS` not searched, `SAME_LISTS` dropped, and 23 more failed them. It refuses a
    layout it cannot read (an inline `on:`, a flow-style list); `LINT_TESTS` must equal a command's `-R` exactly. Its
    `uses:` audit found `actions/checkout@v6` on `node24`.
  - The standard guard (45 cases, `test_standard_guard`): units named by file name alone and a header that preprocesses
    accepted, among 15 changes, failed them; every unit is written before any is preprocessed, and a control unit names a
    compiler that cannot preprocess.
  - The package version (38 cases, `test_package_version`): `REFUSED` ignored, and 33 more, failed them. Beyond D6 it
    refuses the series before the major (`M-1`) when the major is not 0, and reads a request's missing minor or patch as
    0, as `find_package` does.
  - A fresh review's findings were fixed in `8c3f481`, each with a case that a change restoring the old behaviour fails: a
    relative `SOURCE_DIR` read nothing in the floor check; a lint was found per line and not per command; `test_ci_paths`
    passes `READS=CLAUDE.md;LICENSE`, since `test_payload` reads `LICENSE`; the skip lists skipped files named `build*` at
    the top; and macOS and Linux gave different verdicts, since CMake's glob ignores case on macOS only (CMake files and
    `CLAUDE.md` are now read in any case on both, header globs and CI paths matched in exact case on both).
  - Read-only, with Steps 7 and 8's values, each of the five checks passes over flywheel-dag and cryptocogs.
  - Not held, by design: a `.claude/CLAUDE.md`, since `.claude/` holds worktrees' copies of a checkout and is skipped.
  - Found on the way and opened: build-tools#8 (a case of `test_strict_flags` passes one file where it means two) and
    build-tools#9 (`check_non_target_directives` skips a top-level file named `build*`, and its walk depends on case).
- **Step 6** (`5ea672f`). The README lists the five checks, what each holds and its parameters.
  [v0.2.0](https://github.com/tomlin256/build-tools/releases/tag/v0.2.0) is tagged and released, Latest; its notes say
  what a project changes at the pin move. The full ctest passed on the Mac and in `ubuntu-dev` before the tag, 18 of 18,
  and the CI run dispatched on the tag passed on both runners
  ([run 48635288696](https://github.com/tomlin256/build-tools/actions/runs/48635288696)).
- **Step 7** (flywheel-dag `31fe87b`,
  [flywheel-dag#93](https://github.com/tomlin256/flywheel-dag/issues/93)). The copy is v0.2.0 and the five tests run its
  checks with Step 7's values; the five scripts, `tests/claude_md_budget/` and its six tests are gone. The full ctest
  passes on the Mac (relwithdebinfo with the clang-tidy gate 147 of 147, asan 98 of 98, tsan 97 of 97) and in
  `ubuntu-dev` (relwithdebinfo with the gate 147 of 147, the benchmark's invariants equal, asan 99 of 99, tsan 97 of 97).
  A scratch copy whose `ci.yml` ignores `CLAUDE.md` fails `test_ci_paths`; without `READS` it passes, the checks reading
  18 files in place of 20, so `READS` is what keeps the two files read. No check refused a file of flywheel-dag, and its
  `CLAUDE.md` needed no edit.
- **Step 8** (cryptocogs `748ce52`, [cryptocogs#111](https://github.com/tomlin256/cryptocogs/issues/111)). The copy is
  v0.2.0 and the five tests run its checks with Step 8's values; the six files and `test_claude_md_budget_fixtures` are
  gone. The full ctest passes on the Mac (release and debug 819 of 819, asan 822 of 822, tsan 821 of 821) and in
  `ubuntu-dev` (release 819 of 819, asan 822 of 822, tsan 821 of 821, clang-tidy as its workflow runs it 120 of 120). A
  scratch copy whose workflows ignore `CMakePresets.json` fails `test_ci_paths`, on the build-input rule alone when no
  script of `CHECK_DIRS` names the file. `CLAUDE.md` is 20940 of its 21000 bytes. D1's example was inexact: the script
  that names cryptocogs' `CMakePresets.json` is its `check_clang_tidy_workflow.cmake`, not `check_presets`, which reads
  it through a parameter; under v0.2.0 the file is a build input as well, so it stayed protected either way.
- Found on the way and opened: flywheel-dag#94 (its README gives build-tools a check that is its own) and cryptocogs#112
  (comments of its CMake files cite closed issues and plans).
- **Step 9.** build-tools#6 is closed with a comment that names the release and the two commits.
