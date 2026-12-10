# Sanitizer flags: one copy, in build-tools

**Status: Done (2026-12-10).**

Closes [build-tools#3](https://github.com/tomlin256/build-tools/issues/3).

Roadmap design 2 of [plan shared-build-tooling](shared-build-tooling.md)
([build-tools#1](https://github.com/tomlin256/build-tools/issues/1)): the module that maps a sanitizer mode to compile and
link options, the canary runner, `check_sanitize_flags` and `check_sanitizer_coverage` move here, and flywheel-dag and
cryptocogs take them from v0.3.0. It starts when [plan repo-file-checks](repo-file-checks.md) is done, whose D1 gives the
roadmap's order.

## Goal

Done means:

1. `modules/build_tools_sanitizers.cmake`, `checks/check_sanitizer_canary.cmake` and
   `checks/check_sanitizer_coverage.cmake` are here, with tests of accept and reject cases, and pass on the Mac, in
   `ubuntu-dev` and in CI. A hand-made change to a scratch copy of each that drops a rule fails its test.
2. v0.3.0 is released.
3. flywheel-dag and cryptocogs take v0.3.0: neither holds a sanitizer module, canary runner, flags table or coverage
   scan of its own, and no compile or link argument of either changes, a sanitized parent of cryptocogs included.

## Context — measured 2026-12-09

Read-only, at flywheel-dag `60b6d71` and cryptocogs `471c189`, CMake 4.4.5; normalised code lines as in plan
repo-file-checks:

| File | flywheel-dag | cryptocogs | Shared |
|---|---:|---:|---:|
| module | 17 | 17 | 17 |
| `check_sanitize_flags` | 58 | 60 | 55 |
| `check_sanitizer_coverage` | 111 | 98 | 73 |
| `check_sanitize_option` | 177 | 226 | 89 |
| canary runner | 30 | 30 | 23 |

- **The module** behaves the same in both: `""` and `OFF` give two empty lists; `asan` gives
  `-fsanitize=address,undefined -fno-omit-frame-pointer -fno-sanitize-recover=undefined` to compile and
  `-fsanitize=address,undefined` to link; `tsan` gives `-fsanitize=thread -fno-omit-frame-pointer` and
  `-fsanitize=thread`; anything else stops with `<OPTION>='<mode>' is not a sanitizer mode. Use one of: OFF, asan, tsan.`
  Both tables of `check_sanitize_flags` (4 accepted, 13 refused) hold it.
- **Where it is included.** flywheel-dag includes it at the top level only, and gives the lists to every target of the
  tree with `build_tools_add_target_options`. cryptocogs includes and calls it at every level, and below the top level
  gives the lists, where a mode is set, to its own subtree and the dependencies it fetches, which plan
  shared-build-tooling's "Since approval" settled.
- **`check_sanitizer_coverage`** reads a sanitizer tree's `compile_commands.json` and `link.txt` files, and requires every
  unit and every link line to carry the mode's options. flywheel-dag's also refuses any `-fno-sanitize=` argument, splits
  a command as a shell would where cryptocogs' searches its text, and refuses an entry with no `"file"`, which
  cryptocogs' passes. Its floors are 40 units and 25 link lines; cryptocogs' 20 and 5.
- **The canary runner** is the same logic in both: a canary must stop, with output that matches `EXPECT`.
  flywheel-dag's message for a canary that exits 0 adds a hint about the leak canary. Both accept an empty `EXPECT`,
  which matches anything: `-DCANARY=/usr/bin/false -DEXPECT=` passes.
- **`check_sanitize_option`** configures the project's own root in scratch trees with each mode, and the parent cases
  differ by design: flywheel-dag's parent gets no instrumentation, cryptocogs' gets cryptocogs' subtree instrumented.
- **Fixtures:** flywheel-dag's `check_sanitizer_scripts` holds the runner (7 cases) and the coverage scan (13 cases);
  cryptocogs has none for either.
- **What else reads the module:** both projects' `check_presets` and flywheel-dag's `check_ci_sanitizers` include it in
  `cmake -P` scripts. flywheel-dag's `check_ci_sanitizers` (its workflow's shape) and `check_tsan_fences` (its headers)
  belong to flywheel-dag and stay.

## Decisions

### D1. The base: flywheel-dag's, for every file

The module and the flags table behave the same in both; for the coverage scan and the runner flywheel-dag's is stricter
and has the fixtures, and none of its files names an issue or a plan, which the payload must not (plan payload-rules).

### D2. The interface

- `build_tools_get_sanitizer_flags(<compile-out> <link-out> <mode> OPTION_NAME <name>)`, in
  `modules/build_tools_sanitizers.cmake`: the module's table, unchanged, with `<name>` in the refusal. `OPTION_NAME` is
  required, for `OFF` too, and an unknown argument is refused.
- `checks/check_sanitizer_canary.cmake`: `-DCANARY=<program> -DEXPECT=<regex>`, both required and neither empty.
  flywheel-dag's text. A project's canary sources and test names stay its own.
- `checks/check_sanitizer_coverage.cmake`: `-DBUILD_DIR=<dir> -DMODE=<asan|tsan> -DMIN_UNITS=<n>
  [-DMIN_EXECUTABLES=<n>] [-DUNITS_FROM=<dir>;...]`. It takes the options from the module of its own copy, so it needs
  no `SOURCE_DIR`. flywheel-dag's rules. The link side is read when `MIN_EXECUTABLES` is given, which a Makefiles tree
  can be asked for and a Ninja tree, which writes no `link.txt`, cannot; the status line says which sides it read. Each
  directory of `UNITS_FROM` must hold a unit, so that a project can require its fetched dependencies to be instrumented.

The steps added rules to the two checks; the Outcome lists them.

### D3. The floors are the project's

`MIN_UNITS` and `MIN_EXECUTABLES` have no default: one default would either hold cryptocogs' smaller trees to
flywheel-dag's floor or loosen flywheel-dag's. Each project passes its own at its take.

### D4. What stays in each project (D4 of plan shared-build-tooling)

The option's declaration and its `STRINGS`, the status line, the presets, the canaries' sources, `add_test` lines and
regexes, and `check_sanitize_option`, which configures the project's root and calls the copy's coverage scan for each
mode's tree. A shared `check_sanitize_option` would need about ten parameters, the parent's policy among them, and is not
made.

### D5. cryptocogs' include below the top level: only where a mode is set

cryptocogs includes the module at the top level, and below it only where `CRYPTOCOGS_SANITIZE` is neither `""` nor `OFF`,
compared as text, so that a value such as `off` or `adress` still reaches the module and is refused there. That keeps
"a parent that sets no mode never meets this project's copy". Its cost: a parent with a copy of build-tools of its own
that has no `build_tools_sanitizers.cmake` (every release before v0.3.0) or another one, and that sets
`CRYPTOCOGS_SANITIZE`, is stopped by the one-copy guard, which names the module; today such a parent configures. The
release's notes and the README say so. flywheel-dag includes it at the top level only.

## Steps

Each step ends in a checkpoint commit, `(plan sanitizer-flags, step N)`, after a configure, a build and a full ctest on
the Mac, and is pushed; the run in `ubuntu-dev` follows the push, and CI is read when it finishes.

### Step 1 — the module

- `modules/build_tools_sanitizers.cmake` (D2), its first command the guard's include.
- `tests/check_sanitizer_flags.cmake` (`test_sanitizer_flags`): the table, 4 accepted and 13 refused, each refusal
  naming the option and the modes; `OPTION_NAME` missing, and an unknown argument. `test_one_copy` holds its first
  command by its glob.
- **Done:** both pass on the Mac and in `ubuntu-dev`; a scratch copy whose asan list drops
  `-fno-sanitize-recover=undefined`, or that takes `off` for `OFF`, fails the test.

### Step 2 — the canary runner

- `checks/check_sanitizer_canary.cmake` (D2) and `tests/check_sanitizer_canary_fixtures.cmake`, with stand-in canaries
  written as shell scripts: flywheel-dag's 7 cases (a stop with the report accepted; the report with exit 0, no report
  with exit 0 and the leak hint, a stop without the report, another sanitizer's report, and no arguments refused) and an
  empty `CANARY` and an empty `EXPECT`.
- **Done:** as Step 1; a scratch copy that accepts an empty `EXPECT`, or that passes a canary which exits 0, fails the
  fixtures.

### Step 3 — the coverage scan

- `checks/check_sanitizer_coverage.cmake` (D2) and `tests/check_sanitizer_coverage_fixtures.cmake`, over trees it
  writes: flywheel-dag's 13 cases (a full asan tree accepted; the same tree refused as tsan; a unit without each option,
  a unit and a link line with `-fno-sanitize=all`, a link line without the option, an entry with no `"command"`, one unit
  and one link line under the floors, no database and no `TargetDirectories.txt` refused), and: an entry with no
  `"file"`, an option inside a quoted argument (refused) and a quoted option (accepted); `MIN_UNITS` missing, zero and not
  a number; no `MIN_EXECUTABLES`, where a tree without `link.txt` passes and says that the link side was not read; a
  `UNITS_FROM` directory with a unit, one without, and one that is not there; a `MODE` that is not a mode, and `OFF`.
- **Done:** as Step 1; a scratch copy that does not refuse `-fno-sanitize=`, that searches the command's text, or that
  ignores `UNITS_FROM`, fails the fixtures.

### Step 4 — v0.3.0

- The README lists the module and the two checks; the release's notes say what a project changes at the pin move and
  D5's cost.
- **Done:** `gh release list` shows v0.3.0 as Latest, and the CI run dispatched on the tag is read when it finishes.

### Step 5 — flywheel-dag takes v0.3.0

An issue in flywheel-dag first, linking this plan, and a short plan there that names this one.

- The root includes the copy's module and calls `build_tools_get_sanitizer_flags` with
  `OPTION_NAME FLYWHEEL_DAG_SANITIZE`; `check_presets` and `check_ci_sanitizers` include the copy's module.
  `check_sanitize_option` runs the copy's coverage scan on each mode's tree (`MIN_UNITS=5`, `UNITS_FROM` spdlog's
  sources). The canaries run the copy's runner, and `test_sanitizer_coverage` the copy's scan with `MIN_UNITS=40` and
  `MIN_EXECUTABLES=25`. The module, `check_sanitize_flags`, `check_sanitizer_coverage`, `run_sanitizer_canary` and
  `check_sanitizer_scripts` go, with `test_sanitize_flags` and `test_sanitizer_scripts`.
- **Done:** the `compile_commands.json` and every `link.txt` of the asan and tsan trees on the Mac have the same arguments
  as before the step, compared unit by unit and line by line; the full build and ctest pass on the Mac and, in
  `ubuntu-dev`, in every configuration its workflows build.

### Step 6 — cryptocogs takes v0.3.0

An issue in cryptocogs first, linking this plan, and a short plan there that names this one.

- The root includes the copy's module as D5 says, and calls it with `OPTION_NAME CRYPTOCOGS_SANITIZE`; `check_presets`
  includes the copy's module. `check_sanitize_option` runs the copy's scan on each mode's tree, and its parent cases
  change: the parent's other copy lacks `build_tools_sanitizers.cmake`, so that with no mode the parent configures and
  with one it is refused, naming that module. The canaries and `test_sanitizer_coverage` run the copy's runner and scan,
  with floors of its choosing at or above 20 units and 5 link lines. The module, `check_sanitize_flags`,
  `check_sanitizer_coverage` and `run_canary` go; `CLAUDE.md` names the copy's, within its budget.
- **Done:** the compile and link arguments of its debug, asan and tsan trees and of a sanitized parent are as before; the
  full build and ctest pass on the Mac and, in `ubuntu-dev`, in every configuration its workflows build.

### Step 7 — the docs

- build-tools#3 is closed with a comment that names the release and the two projects' commits.

## Self-review

Risks:

- **A compile or link argument changes.** The lists are copied with their order, and the call sites do not move; the
  takes compare every argument of each sanitizer tree, and a sanitized parent's for cryptocogs, before and after.
- **cryptocogs' trees under flywheel-dag's stricter scan.** Its Mac asan and tsan trees pass it (159 and 158 units, 50
  and 49 link lines, observed); its Linux link side was not read, and `ubuntu-dev` shows it at Step 6.
- **A sanitized parent of cryptocogs with an older copy is stopped** (D5). The error names both copies and the module.
- **Scripts that include the module in `cmake -P` mode now run the one-copy guard,** which needs the copy's `VERSION`;
  the copy has it.

Assumptions:

- A `cmake -P` script that includes a module of its own copy runs, as the coverage scan does (tried on CMake 4.4.5).
- No workflow selects the removed tests by name.

What could go wrong:

- A parent's case that cryptocogs holds today stops passing because its other copy differs in the wrong module: Step 6
  rewrites that case, and its done line runs it.

## Outcome

Steps 1–3 landed on 2026-12-10, each step's commits gated on the Mac (CMake 4.5.1) and in `ubuntu-dev` (CMake 4.4.5),
21 tests in both. A fresh review read each step; its findings were fixed in the same step. What the steps hold beyond
D2 and their own lists:

- **Step 1** (`4cfe854`, review fixes in `97d7f8d`). `test_sanitizer_flags` holds 35 cases: the table, 20 refused modes
  (`off`, `adress`, `" asan"`, `FALSE` and `0` among them), `OPTION_NAME` missing and empty, and an unknown argument.
  Each case compares every variable of its script before and after the call, so the function is seen to set only the
  caller's two, and one case configures the header's example with the generator of the tree (`-DGENERATOR`). On
  scratch copies, every hand-made change to the module fails a test, the done line's two among them: `test_one_copy`
  catches the guard's include moved, and `test_payload` a floor in the module.
- **Step 2** (`91107b7`, `97d7f8d`, `4d411be`). The test is `test_sanitizer_canary`, as the other tests are named for
  what they test. 18 cases. Two rules beyond D2:
  - An `EXPECT` that matches an empty output is refused, since it would pass a canary that stopped with no report.
  - `CANARY` must be the full path of a file that exists and is not a directory. It is refused before anything runs,
    with "build the tree first" where it does not exist.

  A rule refusing a file that is not executable was dropped. In `ubuntu-dev`, run as root on the bind mount,
  `if(IS_EXECUTABLE)` calls a file with no execute bit executable, so `test_sanitizer_canary` failed there. The
  stand-ins write a mark file, so a refused canary is seen not to have run. A stop by a signal with no report, and a
  report after other output, are cases. Every hand-made change to the runner fails the fixtures, the done line's two
  among them.
- **Step 3** (`9dbcb37`, `5617110`, `e213a06`, `5baaca4`, `81a1113`). `test_sanitizer_coverage` holds 74 cases. Beyond D2
  and Step 3's list:
  - **Negations.** An argument after one of the mode's options that undoes it is refused, as `-fsanitize-recover=all`
    after `-fno-sanitize-recover=undefined` or `-fomit-frame-pointer` after `-fno-omit-frame-pointer`, and the same
    argument before the option is accepted. The negations are derived from the module's lists.
  - **Arguments.** A command is split as CMake splits one, and each line of a `link.txt` is a command of its own, as
    `cmake -E cmake_link_script` runs it. A path or an argument may hold `é`, `[`, `]` or a `\` at its end.
  - **The tree's own files.** A tree is read only where its `CMakeCache.txt` says it was configured
    (`CMAKE_CACHEFILE_DIR`, by real path). A copied or moved tree would otherwise read the link lines of the tree it
    came from, and a container's tree read from the Mac would name paths that are not there. The directories that
    `TargetDirectories.txt` lists are read wherever they are, so a fetched dependency's binary directory under a
    `FETCHCONTENT_BASE_DIR` outside the tree is read. A rule that refused a listed directory outside `BUILD_DIR`
    (`5baaca4`) would have refused that layout, and `81a1113` replaced it.
  - **Reporting.** `MODE` is checked before the module is included, and every problem is reported in one run, with no
    cap.
  - **Speed.** The database is split at CMake's entry boundaries and each entry parsed alone. A database that does not
    split so is read an entry at a time, with the same verdict. A synthetic 2000-unit database takes 0.28 s, against
    10 s when each entry is read from the whole text.

  On scratch copies, 66 hand-made changes all fail the fixtures, the done line's three among them. The Mac trees pass
  with the floors that Steps 5 and 6 give, the same counts as each project's own scan: flywheel-dag asan 70 units and 45
  link lines, tsan 69 and 44; cryptocogs asan 159 and 50, tsan 158 and 49. The review also read the Linux trees through
  copies of their lists with the container's paths rewritten. flywheel-dag's asan tree passes with 71 and 46, its tsan
  tree with 69 and 44. cryptocogs' trees pass with 159 and 50, and 158 and 49, so its Linux link side, which the
  self-review left to Step 6, passes too.

Steps 4–7 landed on 2026-12-10:

- **Step 4.** v0.3.0: release commit `92b2d06`, an annotated tag, and a GitHub Release, Latest. Its notes say what a
  project changes at the pin move and what a project that includes the module below the top level needs of a parent's
  copy (D5). CI dispatched on the tag passed on both legs, macOS and Ubuntu.
- **Step 5.** flywheel-dag `ae9d04d`
  ([flywheel-dag#95](https://github.com/tomlin256/flywheel-dag/issues/95)).
  - The compile and link arguments of its asan and tsan trees are the same, unit by unit and line by line.
  - Its full build and ctest pass on the Mac and in `ubuntu-dev`: relwithdebinfo with the clang-tidy gate, asan and tsan,
    with the benchmark's invariants equal.
  - It lost `test_sanitize_flags` and `test_sanitizer_scripts`.
  - Its `test_sanitize_option` runs the copy's scan with `MIN_UNITS=5` and `UNITS_FROM` spdlog's sources. A scratch copy
    whose root leaves spdlog without the options fails it.
- **Step 6.** cryptocogs `a78d728`
  ([cryptocogs#113](https://github.com/tomlin256/cryptocogs/issues/113)).
  - The compile and link arguments of its debug, asan and tsan trees and of a sanitized parent are the same.
  - Its full build and ctest pass on the Mac and in `ubuntu-dev`, clang-tidy there included.
  - It lost `test_sanitize_flags`.
  - The root includes the module as D5 says. `test_sanitize_option` holds the rule's three cases: a parent whose older copy
    has no `build_tools_sanitizers.cmake` configures with no mode or an empty one, and is refused with asan, naming the
    module. A parent that sets `off` is refused, naming the option.
  - Its mode trees hold 30 units, and the scan's floor there is 20.
- **Step 7.** build-tools#3 closed with a comment that names the release and the two projects' commits.

Opened on the way: flywheel-dag#96, an unused variable in its `check_sanitize_option.cmake`. flywheel-dag#97 and
cryptocogs#114: `test_sanitizer_coverage` is registered only in a Makefiles tree, and the scan can read a Ninja tree's
compile side.
