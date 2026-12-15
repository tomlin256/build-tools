# The clang-tidy gate: one copy, in build-tools

**Status: Done (2026-12-15).** Approved on 2026-12-09.

Closes [build-tools#5](https://github.com/tomlin256/build-tools/issues/5).

Roadmap design 4 of [plan shared-build-tooling](shared-build-tooling.md)
([build-tools#1](https://github.com/tomlin256/build-tools/issues/1)): the module that registers a clang-tidy test for each
of a project's units, its canaries, and the checks of its units, its configuration and its workflow move here; build-tools
runs the gate over stub projects with a real clang-tidy; flywheel-dag and cryptocogs take it from v1.0.0. It is the last
design ([plan repo-file-checks](repo-file-checks.md), D1), so its release is 1.0.0 (D5 of plan shared-build-tooling).

## Goal

Done means:

1. `modules/build_tools_clang_tidy.cmake`, `checks/check_clang_tidy_units.cmake`, `checks/check_clang_tidy_config.cmake`,
   `checks/check_clang_tidy_workflow.cmake` and the canary sources in `checks/clang_tidy_canary/` are here, with tests of
   accept and reject cases that need no clang-tidy, and pass on the Mac, in `ubuntu-dev` and in CI. A hand-made change to
   a scratch copy of each that drops a rule fails its test.
2. `clang_tidy_gate` runs the gate with clang-tidy 23 over stub projects, on the Mac, in `ubuntu-dev` and in a workflow of
   build-tools' own, and fails when a canary does not bite (D10).
3. v1.0.0 is released.
4. flywheel-dag and cryptocogs take v1.0.0: neither holds a clang-tidy module, canary, or units, config or workflow check
   of its own, and each one's `ctest -R '^clang_tidy_'` with clang-tidy 23 passes with every unit it has today.

## Context — measured 2026-12-09

Read-only, at flywheel-dag `60b6d71` and cryptocogs `471c189`, CMake 4.4.5; normalised code lines as in plan
repo-file-checks:

| File | flywheel-dag | cryptocogs | Shared |
|---|---:|---:|---:|
| module | 160 | 198 | 68 |
| module test | 213 | 185 | 19 |
| wiring test | 478 | 400 | 75 |
| units check | 76 | 61 | 42 |
| workflow check | 210 | 143 | 113 |

The gate is one design in both. With the project's option set to a clang-tidy at the top level (it is empty by default),
the module walks the tree's targets after the root's last `add_subdirectory` and registers a test for each unit: a `.cpp`,
`.cc` or `.cxx` source of an executable or library target, below the checkout, outside the build tree and every `_deps`.
Each runs `<tool> -p <tree> --quiet --warnings-as-errors=* --extra-arg=-Wno-error=deprecated-declarations` on its unit,
with the SDK from `xcrun` on a Mac where `CMAKE_OSX_SYSROOT` is empty. Beside them it registers `clang_tidy_units`, which
holds the registered units to the tree's database both ways; `clang_tidy_version` ("LLVM version 23."); `clang_tidy_checks`,
which holds the checks of `.clang-tidy` (`bugprone-use-after-move`, `cppcoreguidelines-pro-type-member-init` and
`performance-unnecessary-value-param` on; `bugprone-easily-swappable-parameters`, `bugprone-narrowing-conversions`,
`readability-*` and `modernize-*` off); and three canaries, a unit and two headers that configure copies under the tree:
the unit's `bugprone-use-after-move` and its own header's `performance-unnecessary-value-param` must be reported, the
same defect in the dependency's header must not. A workflow, `clang-tidy.yml`, installs clang-tidy 23 and runs
`ctest -R '^clang_tidy_'`; the main CI runs the scripts, which need no clang-tidy.

Where the two differ:

| | flywheel-dag | cryptocogs |
|---|---|---|
| A unit's test | `clang_tidy_<stem>` | `clang_tidy_<path>`, `/` as `_`; its stems collide (`types` five times, `rest_client`, `rest_api` and `auth` four) |
| `--config-file` on a unit | no: clang-tidy reads the nearest `.clang-tidy` | `<root>/.clang-tidy` |
| A caller's arguments | before the SDK | after it, so that a caller's `-isysroot` wins |
| Off | any false value of CMake, `OFF` and `X-NOTFOUND` among them | `""` only; `OFF` is refused as no command |
| Generators | any whose name holds `Makefiles` or `Ninja` | a Makefiles generator or `Ninja`: Ninja Multi-Config writes an entry per configuration for each file (observed: 3) |
| Directories left out | none | its two canary directories, written in the module |
| Canary headers | own in its header directory below `include/`; the dependency's in `_deps/canary-src/include/`, which the filter does not admit | own in `include/exchange/`; the dependency's in `_deps/canary-src/tests/`, which the filter admits and `ExcludeHeaderFilterRegex: '/_deps/'` keeps out |
| Own header's canary | `clang_tidy_canary_engine_header` | `clang_tidy_canary_own_header` |
| Only here | `clang_tidy_headers_alone`, each public header alone | `test_clang_tidy_config`, which reads `.clang-tidy`, `.clangd` and the root |

- **Tests.** flywheel-dag's module test has 32 cases (the unit selection, and the units check); cryptocogs' 34 (the tool,
  the SDK with a stand-in `xcrun`, the arguments, the names, the selection), none of them of its units check.
  flywheel-dag's wiring test configures a stub with every kind of target and the tree's generator, checks every unit's
  command, runs `clang_tidy_units` over it, and fails a late target and a generator expression; cryptocogs' checks the
  gate off, where dependencies sit, the version regex exactly, the canaries byte for byte, the tool's absolute path, and
  its root's refusals and inertness as a subproject. flywheel-dag's accepts any major.
- **The workflow checks** share a core: the major in one place, the tool installed and passed, `-R`, nothing that lets a
  step pass by failing, presets that exist. flywheel-dag's also requires the apt source line, the strict configure flags,
  `-R '^clang_tidy_'` on every ctest line with one real, unpiped run, and an Ubuntu and a macOS leg of one matrix;
  cryptocogs' requires the tool to be exactly `clang-tidy-$LLVM_MAJOR`, which flywheel-dag's matches as a substring, the
  benchmarks on, and one `PRESET` in `env`. Each fails the other's workflow.
- **No reject cases:** either workflow check, cryptocogs' config check, cryptocogs' units check.
- **Holes:** flywheel-dag's filter would admit a fetched dependency's header below a `tests/`, `examples/` or
  `benchmarks/` directory, and its dependency canary, which the filter does not admit, cannot show it; nothing of
  flywheel-dag holds its filter, a `WarningsAsErrors` or `.clangd`, and nothing tests its root's refusals; neither
  selection refuses a unit whose test name is a fixed test's, where CMake stops with a duplicate name and names no file.
- **The payload:** cryptocogs' files cite its plans and issues, which the payload must not (plan payload-rules);
  flywheel-dag's cite none.
- **A job's cost:** the latest successful runs took 160 s and 198 s (flywheel-dag's legs) and 344 s (cryptocogs'), of which
  installing clang-tidy 23 from apt.llvm.org took 9 s and 19 s, and Homebrew's LLVM 42 s.

## Decisions

### D1. The base of each file

| File | Base | Why |
|---|---|---|
| module | cryptocogs' functions, with flywheel-dag's selection, which returns its problem where cryptocogs' stops | each step a function its test can call; a selection a check can run in `cmake -P` |
| units check | flywheel-dag's | its own messages for a bad database and an entry with no file, and a normalised list |
| module test | both | neither holds the other's cases |
| wiring test | flywheel-dag's stub and cases, with cryptocogs' | as above; the real-root cases stay in each project (D11) |
| workflow check | flywheel-dag's, with parameters (D8) | the stricter core |
| config check | cryptocogs' | the only one |

### D2. A unit's test is named by its path

`clang_tidy_<path>`: the unit's path below the root without its extension, `/` as `_`. cryptocogs' stems force it. Two
units of one name, and a unit whose name is a fixed test's (`clang_tidy_units`, `clang_tidy_version`,
`clang_tidy_checks`, `clang_tidy_canary_*`), are refused, naming the files. flywheel-dag's tests take new names
(`clang_tidy_tests_<stem>`, `clang_tidy_examples_<stem>`, `clang_tidy_benchmarks_<stem>`); its workflow selects them by
`^clang_tidy_`, and its README's list follows.

### D3. One configuration for every unit, and the caller's arguments last

Each unit's run reads `<root>/.clang-tidy` by `--config-file`, so that a `.clang-tidy` below the root cannot change a
unit's checks (flywheel-dag has one, a fixture with no unit below it). Its arguments are the gate's, then the SDK, then
the caller's, so that a caller's `-isysroot` wins.

### D4. Only `""` is off, and only generators that write one entry for each file

`build_tools_clang_tidy_tool(<out> REQUESTED <value> GENERATOR <name> OPTION_NAME <name>)`: `""` gives `""`; a generator
whose name neither ends in `Makefiles` nor is `Ninja` is refused (Ninja Multi-Config, Xcode, Visual Studio); a value that
is no command or path the host can run is refused, `OFF` and the `X-NOTFOUND` of a failed `find_program` among them,
which flywheel-dag reads as off; anything else gives the tool's absolute path. Each refusal names `OPTION_NAME` and the
way out. The root's refusal when its tests are off stays the project's.

### D5. The canaries, and the checks they need

- The copy holds the canary sources in `checks/clang_tidy_canary/` under neutral names, side by side (`canary.cpp`,
  `canary_own.hpp`, `canary_dep.hpp`), with build-tools' banner; the unit includes the headers by name alone. The module
  copies them under the tree as both projects do: the own header to `include/<OWN_HEADER_DIR>/`, the dependency's to
  `_deps/canary-src/tests/` (cryptocogs' place), each with its `-I`. So the filter sees the own header at the project's
  path, and the dependency's inside its `/tests/`, where only `ExcludeHeaderFilterRegex: '/_deps/'` keeps it out: the
  config check requires the exclusion (D9), and flywheel-dag gains it (clang-tidy reads it from 19; both use 23).
- The canaries' tests are `clang_tidy_canary_source`, `clang_tidy_canary_own_header` and
  `clang_tidy_canary_dependency_header`.
- `clang_tidy_checks` holds the checks named in the Context, written in the module: two of them are the canaries'
  defects, and both projects hold the same set. A project that needs another set needs a parameter in a later release.

### D6. The call

`build_tools_clang_tidy_add_tests(TOOL <path> MAJOR <n> OWN_HEADER_DIR <dir> [ARGS <arg>...] [EXCLUDE <dir>...]
[ARGS_OUT <var>])`, in the top-level `CMakeLists.txt` after its last `add_subdirectory`; a call below the top level is
refused, and `TOOL ""` registers nothing.

- It registers the gate's tests. They are the module's output, as each project's are today, not the `add_test` lines that
  D4 of plan shared-build-tooling keeps in a project.
- `MAJOR` is the one place of the LLVM major: the project sets it in a variable before `add_subdirectory(tests)` and
  passes it to the workflow check too (D8).
- `EXCLUDE` leaves out the units below directories of the root, each of which must exist: cryptocogs' sanitizer canaries,
  which its module names today, and flywheel-dag's, which in a sanitizer tree with the gate on would be units.
- `ARGS_OUT` gives a unit's arguments, for flywheel-dag's `clang_tidy_headers_alone`, which stays its own.

### D7. The module finds its check and canaries through the first copy

The module names `checks/check_clang_tidy_units.cmake` and the canaries below `BUILD_TOOLS_COPY_DIR`, the directory that
the one-copy guard records, not below its own: a second copy's module that is the first's byte for byte defines its
functions again, and from then on their own directory would be the second copy's, whose checks and canaries the guard
never compared. `test_one_copy` gains the rule that a module reads `CMAKE_CURRENT_LIST_DIR` in its first command only and
`CMAKE_CURRENT_FUNCTION_LIST_DIR` never, with a case of each.

### D8. The workflow check: one layout, the legs a parameter

`-DSOURCE_DIR=<dir> -DWORKFLOW=<path> -DOPTION_NAME=<name> -DMAJOR=<n> -DLEGS=<runner>:<preset>;...
[-DCONFIGURE_WITH=<arg>;...]`, in flywheel-dag's layout: one job, a matrix of legs that each name a runner and a preset;
an install step for each kind of runner writes `CLANG_TIDY`, exactly `clang-tidy-$LLVM_MAJOR` on an apt leg and
`$(brew --prefix llvm)/bin/clang-tidy` on a Homebrew leg; each configure line passes `-D<OPTION_NAME>="$CLANG_TIDY"` and
every argument of `CONFIGURE_WITH`. The other rules of both checks hold: `LLVM_MAJOR` is `MAJOR`, and no major is written
elsewhere in any of flywheel-dag's forms; the apt source line; `-R '^clang_tidy_'` on every ctest line, one run real and
unpiped; no `continue-on-error`, `|| true` or `|| :`; the legs are exactly `LEGS`, and each preset is a configure and a
test preset. flywheel-dag passes its two legs and the strict configure flags; cryptocogs its one leg and
`-DCRYPTOCOGS_BUILD_BENCHMARKS=ON`, since two of its dependencies ask for CMakes older than 3.10 and
`-Werror=deprecated` fails its configure.

- **(a) One layout (recommended):** one parser; cryptocogs' workflow is rewritten, its runner, preset, tool and options
  kept.
- **(b) Both layouts,** a matrix or one `PRESET` in `env`: two parsers, and neither workflow changes.

### D9. The config check

`-DSOURCE_DIR=<dir> -DHEADER_DIRS=<dir>;... -DOWN_HEADER_DIR=<dir>`, cryptocogs' rules: `.clang-tidy` and `.clangd`
exist; `HeaderFilterRegex` admits every header (`.hpp`, `.h`, `.hxx`, `.inl`) below the directories of `HEADER_DIRS`, of
which there is at least one, and the own canary's place under a tree; `ExcludeHeaderFilterRegex` is `'/_deps/'` and
refuses the dependency canary's place; `Checks` is set and `WarningsAsErrors` is not; the root's last
`build_tools_clang_tidy_add_tests(` follows its last `add_subdirectory(`, comments aside, where cryptocogs' compares raw
text; `.clangd` names a `CompilationDatabase` and has no `ClangTidy` section. It matches the filters with CMake's regex,
as cryptocogs' does, which reads the patterns both projects use as clang-tidy does.

### D10. build-tools runs the gate with a real clang-tidy

Today a release's canaries are proven only by each project's clang-tidy job after its pin move.

- **(a) A test and a workflow (recommended).** `BUILD_TOOLS_CLANG_TIDY`, empty by default and read by the module's tool
  function, registers `clang_tidy_gate`, which configures stub projects with the gate on and runs their `clang_tidy_`
  tests: a clean stub passes them all; a defect in a unit fails that unit's test; a filter that does not admit the own
  header fails `clang_tidy_canary_own_header`; no exclusion fails `clang_tidy_canary_dependency_header`; a needed check
  turned off fails `clang_tidy_checks`. `.github/workflows/clang-tidy.yml` runs it on `ubuntu-latest` with clang-tidy 23
  from apt.llvm.org, an install of 9 s in flywheel-dag's runs, and `test_ci_clang_tidy` holds that workflow with the
  copy's own check. A release's local gate runs it on the Mac and in `ubuntu-dev`.
- **(b) None:** a release whose canaries do not bite is found by the first project that takes it.

### D11. What stays in each project

The two options and their defaults, the major's value, the "turn the tests on" refusal, the calls, flywheel-dag's
`clang_tidy_headers_alone`, `.clang-tidy`, `.clangd`, the workflow, the presets, the `add_test` lines of the copy's config
and workflow checks, and each project's real-root wiring test, which configures its root. flywheel-dag's gains
cryptocogs' root cases: a tool that is not there and the tests off are refused, and the gate is inert in a subproject.

### D12. v1.0.0

The last design of the roadmap; after it, a release that makes a project change a call, a parameter or a matched message
is a major. So the takes are rehearsed on scratch copies of both projects before the tag (Step 6).

## Steps

Each step ends in a checkpoint commit, `(plan clang-tidy-gate, step N)`, after a configure, a build and a full ctest on
the Mac, and is pushed; the run in `ubuntu-dev` follows the push, and CI is read when it finishes.

### Step 1 — the module

- `modules/build_tools_clang_tidy.cmake` (D2 to D7): the tool, the SDK, the arguments, a unit's name, the selection, the
  walk and the call.
- `tests/check_clang_tidy_module.cmake` (`test_clang_tidy_module`): both projects' cases (the tool's 9, the SDK's 8 with a
  stand-in `xcrun`, the arguments' 4, the names' 7 and the selection's 23) and: an `EXCLUDE` directory with a unit, and
  one that is not there; a unit named as each fixed test; two units of one name; `OPTION_NAME` in each refusal; a call
  below the top level. `test_one_copy` gains D7's rule and a case of each.
- **Done:** both pass on the Mac and in `ubuntu-dev`; a scratch copy that names units by stem, that drops
  `--config-file`, that reads `OFF` as off, that takes Ninja Multi-Config, or that finds its check by
  `CMAKE_CURRENT_FUNCTION_LIST_DIR`, fails one of them.

### Step 2 — the units check

- `checks/check_clang_tidy_units.cmake`: `-DSOURCE_DIR=<dir> -DBUILD_DIR=<dir> -DREGISTERED=<unit>;...
  [-DEXCLUDE=<dir>;...]`, flywheel-dag's, with its copy's module.
- `tests/check_clang_tidy_units_fixtures.cmake`: flywheel-dag's 2 accepted and 13 refused cases, and an excluded unit
  left unregistered, a registered path that normalises to a unit, and a copy with no module.
- **Done:** as Step 1; a scratch copy that compares one way only, or that ignores `EXCLUDE`, fails the fixtures.

### Step 3 — the canaries and the wiring

- `checks/clang_tidy_canary/` (D5).
- `tests/check_clang_tidy_wiring.cmake` (`test_clang_tidy_wiring`), with the tree's generator and `sh` as the tool:
  flywheel-dag's stub (every kind of target, a `.cc` unit and a dotted name, one source in two targets, nested
  directories, a generated file, a custom target's sources, a `_deps` in the root, a file outside it), every unit's
  command and the fixed tests', and `clang_tidy_units` run over it; its late-target and generator-expression stubs fail,
  naming the file. cryptocogs' cases: the gate off registers nothing and copies no canary; dependencies in the tree's
  `_deps`, in another directory of the tree, in a `_deps` of the checkout and outside it; the version regex exactly
  `LLVM version <MAJOR>\.`; the canaries laid out byte for byte; the tool's absolute path in `CTestTestfile.cmake`; a unit
  that goes away.
- **Done:** as Step 1; a scratch copy that accepts any major, or that lays the dependency canary outside `/tests/`, fails
  it.

### Step 4 — the config and workflow checks

- `checks/check_clang_tidy_config.cmake` (D9) and its fixtures. Accepted: each project's files as they will be. Refused,
  each named: no `.clang-tidy`, no `.clangd`, a header the filter does not admit, no header below `HEADER_DIRS`, an own
  canary the filter does not admit, no exclusion and another one, no `Checks`, a `WarningsAsErrors`, the call before an
  `add_subdirectory`, the call only in a comment, a `.clangd` without its database or with a `ClangTidy` section.
- `checks/check_clang_tidy_workflow.cmake` (D8) and its fixtures. Accepted: a workflow of two legs and one of one.
  Refused, each named: a major written in each of flywheel-dag's forms, `LLVM_MAJOR` other than `MAJOR`, no apt source
  line, an apt leg's tool other than `clang-tidy-$LLVM_MAJOR` (a suffix included), a configure line without the option or
  an argument of `CONFIGURE_WITH`, a ctest line without `-R '^clang_tidy_'`, only `-N` runs, a piped run,
  `continue-on-error`, `|| true` and `|| :`, a leg missing and one too many, a preset not in `CMakePresets.json`.
- **Done:** as Step 1; a scratch copy of the config check that reads the call in a comment, and one of the workflow check
  that matches the tool as a substring, fail their fixtures.

### Step 5 — build-tools' own gate

- D10 (a): the option, `tests/check_clang_tidy_gate.cmake` (`clang_tidy_gate`), `.github/workflows/clang-tidy.yml`, and
  `test_ci_clang_tidy` (`LEGS=ubuntu-latest:debug-linux-x86_64`, `CONFIGURE_WITH=-Werror=author;-Werror=deprecated`,
  `MAJOR=23`). The README says how to run it.
- **Done:** `clang_tidy_gate` passes on the Mac with Homebrew's clang-tidy 23 and in `ubuntu-dev` with clang-tidy 23; a
  scratch copy of the module that lays the dependency canary outside `/tests/`, or whose own-header canary expects no
  finding, fails it; the workflow's first run is read when it finishes.

### Step 6 — v1.0.0

- Before the tag, both takes are rehearsed: the release's commit is copied, untagged, into a scratch copy of each project
  with Steps 7 and 8's changes, and each passes its full ctest, but `test_copy`, which refuses an untagged copy, and
  `ctest -R '^clang_tidy_'` with clang-tidy 23. A change that either needs is made here first.
- The README lists the module, the three checks and the canaries; the release's notes say what a project changes at the
  pin move: the calls, the units' and the canary's names, `--config-file`, `OFF` and Ninja Multi-Config refused, the
  exclusion, and the workflow's layout.
- **Done:** `gh release list` shows v1.0.0 as Latest, and the CI run dispatched on the tag is read when it finishes.

### Step 7 — flywheel-dag takes v1.0.0

An issue in flywheel-dag first, linking this plan, and a short plan there that names this one.

- The root sets the major before `add_subdirectory(tests)`, includes the copy's module at the top level, and calls
  `build_tools_clang_tidy_tool` before its fetches and `build_tools_clang_tidy_add_tests` after its last
  `add_subdirectory`, with `OWN_HEADER_DIR` its header directory below `include/`, `EXCLUDE tests/sanitizer_canary` and
  `ARGS_OUT` for `clang_tidy_headers_alone`. `.clang-tidy` gains `ExcludeHeaderFilterRegex: '/_deps/'`.
  `test_clang_tidy_config` (`HEADER_DIRS=include;tests;examples;benchmarks`, the same `OWN_HEADER_DIR`) is new;
  `test_ci_clang_tidy` runs the copy's workflow check with its two legs and the strict flags; its real-root wiring test
  gains D11's cases. Its module, units check, module test, the stub part of its wiring test and its canaries go;
  `test_ci_paths` drops `tests/clang_tidy_canary` from `INPUTS`; the README's list of tests follows.
- **Done:** the full build and ctest pass on the Mac and, in `ubuntu-dev`, in every configuration its workflows build;
  `ctest -R '^clang_tidy_'` with the gate on passes on the Mac with Homebrew's clang-tidy 23 and in `ubuntu-dev`, with as
  many unit tests as before.

### Step 8 — cryptocogs takes v1.0.0

An issue in cryptocogs first, linking this plan, and a short plan there that names this one.

- The root sets the major before `add_subdirectory(tests)` and calls the copy's two functions (`OWN_HEADER_DIR exchange`,
  `EXCLUDE tests/sanitize_checks/canaries`). Its workflow takes D8's layout with one leg, `debug-linux-x86_64`, and the
  benchmarks on; `test_clang_tidy_config` (`HEADER_DIRS=include;src;tests`) and `test_ci_clang_tidy` run the copy's
  checks. Its module, units check, module test, the stub part of its wiring test, its config and workflow checks and its
  canaries go; `CLAUDE.md` follows where it names a removed file, within its budget.
- **Done:** as Step 7, with cryptocogs' configurations; the clang-tidy run in `ubuntu-dev` registers the same units under
  the same names as before.

### Step 9 — the docs

- build-tools#5 is closed with a comment that names the release and the two projects' commits; plan
  shared-build-tooling's Roadmap says that every design is in.

## Self-review

Risks:

- **flywheel-dag's tests are renamed:** each unit's, and its own header's canary. Its workflow selects `^clang_tidy_`, its
  README's list is rewritten, and the count is compared before and after.
- **flywheel-dag's unit runs change:** `--config-file` and the order of the arguments. The same root file is read, and no
  unit is below another `.clang-tidy`; every unit's test runs with the real tool at the take.
- **flywheel-dag's dependency canary moves inside its filter:** without the exclusion it fails, which is what it is for.
- **`OFF` and Ninja Multi-Config become configure errors in flywheel-dag:** no preset, workflow or test passes either.
- **cryptocogs' workflow is rewritten (D8 a):** its runner, preset, tool and options stay, and its job's name gains the
  leg's.
- **The guard compares modules only:** D7 keeps the module to the first copy's check and canaries, and `test_one_copy`
  holds it.
- **The projects' scans read the canaries in the copy:** they cite no issue or plan (plan payload-rules, whose rule for
  `checks/` scripts reads `.cmake` files only), they are build inputs by their extensions, and neither project's
  `.gitignore` matches their names.
- **build-tools' CI gains a job** (D10): the install's seconds and a few stub configures on each push, and apt.llvm.org
  must answer.

Assumptions:

- Homebrew's LLVM on the Mac and `ubuntu-dev`'s clang-tidy are major 23, as both projects' runs assume; `clang_tidy_version`
  says so wherever the gate runs.
- `ExcludeHeaderFilterRegex` is read by clang-tidy 19 and later.
- A quoted list passes through `add_test` as one argument, as `EXEMPT` does in build-tools' tests.

What could go wrong:

- A unit of flywheel-dag fails under the shared command: the take compares the old and new commands' findings for it, and
  a difference is a defect of the unit, fixed with an issue, or of the design, fixed here before the tag (Step 6).
- The rehearsal finds that 1.0.0's interface needs a change: it is made before the tag, which is why the rehearsal comes
  first.

## Outcome

### Steps 1 to 4 (2026-12-14)

- **Commits.** Step 1: fe3b4d3, and 6fd97e9, which makes `test_clang_tidy_module`'s file that is not a program on the
  host's own filesystem, since on `ubuntu-dev`'s bind mount `access(X_OK)` reports every file as executable. Step 2:
  21d06f0. Step 3: be46db7. Step 4: f3fd694. A read-only review of each step followed, and a fix of what it found:
  addd60c (Step 2), 246b129 and 6951dda (Step 4), 400eb2d and 122d1aa (Steps 1 and 3). A second review, of the
  module's fix, found more, fixed in aa8898f and 1497598.
- **Where the decisions changed.** Each change closes a defect that a review measured.
  - D4 and D6: the functions are `build_tools_get_clang_tidy` and `build_tools_add_clang_tidy_tests`, after the
    repository's rule, `build_tools_<verb>()`; the text above keeps the names it was approved with.
  - D4: a true value of CMake (`ON`, `YES`, `TRUE`, `Y`, a number not zero) is refused as a false one is: on a
    filesystem that ignores case, `TRUE` and `YES` found `/usr/bin/true` and `/usr/bin/yes`.
  - D3: the SDK goes in by `--extra-arg-before`, so that a compile command's own `-isysroot` wins over it, as the
    caller's arguments do.
  - D6: the call is refused where the top level has not enabled testing, since ctest would never see its tests. It
    takes `RESERVE <name>...`, names that no unit may take (flywheel-dag's `clang_tidy_headers_alone`). A unit is a
    source with one of the tree's C++ extensions (`CMAKE_CXX_SOURCE_FILE_EXTENSIONS` less Objective-C's), which the
    units check takes as `EXTENSIONS`; a relative generated source is the target's binary directory's, and a
    `HEADER_FILE_ONLY` source is no unit. A `[`, `]` or `;` in a path is held through every list. The walk reads each
    target's `INTERFACE_SOURCES` too, and a relative source that is `GENERATED` in its source directory is that
    directory's. A unit's name in the family `clang_tidy_gate_` is refused as one in `clang_tidy_canary_` is, so that a
    1.x release may add a fixed test of that family, and `RESERVE` refuses the gate's names and both families.
  - D1: `clang_tidy_units` also refuses a source in a unit's place that the database compiles as C++ by an explicit
    language option (`-x c++`, `/TP`, `/Tp`) and whose extension is none of the units': CMake writes that option only
    where a project sets the source's `LANGUAGE`, which the walk cannot tell from the `LANGUAGE` that CMake derives.
  - D5: a fourth canary file, `canary_outside.hpp`, laid at `<tree>/clang_tidy_canary/outside/`. The own-header canary
    fails where the filter admits it, since a filter that admits the tree through a directory above it (a tree below
    `tests/`, with a filter that names `tests`) passed the own-header canary whatever `OWN_HEADER_DIR` was. Every
    canary fails on a `clang-diagnostic-error`, and the canaries are copied again at each configure where they differ.
  - D8: the workflow check also refuses an `if:` on the job or on a step that configures or runs ctest, an operator
    after a run, `set +e`, `trap` and another shell, a folded or continued `run:`, a selector but the one `-R`, a second
    `-D` or a `-U` of the option or of a `CONFIGURE_WITH` variable, a matrix key but `include:`, and a leg whose test
    preset does not make no tests an error.
  - D9: the config check also refuses a filter that admits the outside canary's place, `CompilationDatabase: None`, and
    a `ClangTidy` key anywhere in `.clangd`; it matches headers under a made-up checkout, the same on both hosts.
- **Cost.** The cases: `test_clang_tidy_module` 246, `test_clang_tidy_wiring` 146, `test_clang_tidy_units_fixtures` 54,
  `test_clang_tidy_config_fixtures` 69, `test_clang_tidy_workflow_fixtures` 215, `test_one_copy` 47. They take 16 s of
  the Mac's 62 s ctest; the wiring test, which configures its stubs, takes 8 s of them. Each fix came with a table of
  hand-made changes to scratch copies, the earlier tables' changes run again over it: every change fails a test but
  five, which change no result.

### Step 5 (2026-12-14)

- **Commits.** c675179: `BUILD_TOOLS_CLANG_TIDY`, `clang_tidy_gate`, `.github/workflows/clang-tidy.yml` and
  `test_ci_clang_tidy`; 6972a6d: the root refuses the option where its tests are off (`test_clang_tidy_option`), and a
  release runs both workflows on its tag. The workflow's first run, on c675179, passed. At 1497598 the full ctest passes
  with the gate on, 37 tests, on the Mac with Homebrew's clang-tidy 23.1.7 and in `ubuntu-dev` with 23.1.6.
- **The gate.** `clang_tidy_gate` configures 8 stubs with the tool and holds each `clang_tidy_` test's verdict by name
  (104 cases, 4 s): a clean stub passes; a defect in a unit fails that unit's test; a filter that does not admit the own
  header, no exclusion, a needed check off, and each canary copied without its defect fail the canary or the test that
  they must. Its stubs sit in `${PROJECT_BINARY_DIR}/clang_tidy_gate`, since every other test's scratch is below
  `tests/`, which their filter names: one case puts a stub below `tests/` and holds that the outside canary fails it.
  Hand-made changes to scratch copies of the module and the canaries (the dependency canary laid outside `/tests/`, the
  own-header canary expecting another finding, `--warnings-as-errors` dropped, each canary's defect taken out, each fail
  regex narrowed) each fail it.

### Steps 6 to 9 (2026-12-15)

- **The rehearsal** ran in the takes' own places rather than in scratch copies: a worktree of flywheel-dag and
  cryptocogs' checkout, each holding the release's commit untagged with Steps 7 and 8's changes, uncommitted until the
  tag. Both passed on the Mac and in `ubuntu-dev`, but for the copy test, and neither needed a change to build-tools.
  One rule of the copy bit both: an `EXCLUDE` directory must exist whatever the tool, and each project's
  strict-configure test configures a copy of its root with the tests off and without that directory, so each makes the
  call only where its tests are on. The release's notes say so.
- **v1.0.0** is 380be2b, tagged and published as Latest on 2026-12-15. The CI and clang-tidy runs dispatched on the tag
  passed, CI on both runners and the clang-tidy job, every step; their one annotation is a notice of macOS queue
  times. The CI runs of 122d1aa, c675179, 6972a6d and aa8898f failed only because their macOS job never got a
  runner, as GitHub's annotation says ("not acquired by Runner of type hosted"); the runs of 1497598 and 380be2b passed
  on both runners.
- **Step 7** (flywheel-dag `e6aa2a4`, flywheel-dag#113, plan take_build_tools_clang_tidy_gate_plan there): the gate has
  52 tests on both hosts before and after, the same 45 units, each named by its path. The full build and ctest pass on
  the Mac in its five trees and in `ubuntu-dev` in relwithdebinfo with the gate, asan and tsan. Its
  `clang_tidy_headers_alone` takes a unit's arguments from `ARGS_OUT`.
- **Step 8** (cryptocogs `34aaf58`, cryptocogs#118, plan take-build-tools-clang-tidy-gate there): the gate registers the
  same units under the same names before and after, 113 tests in the debug tree and 120 with the benchmarks on, on both
  hosts. The full build and ctest pass on the Mac in its five trees and in `ubuntu-dev` in release, asan and tsan. Its
  wiring test gains two cases that hold what its module test held of the root.
- **Step 9:** build-tools#5 is closed with a comment that names the release and the two commits, and plan
  shared-build-tooling's Roadmap says that every design is in.
