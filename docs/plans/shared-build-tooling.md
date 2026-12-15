# Shared build tooling: one copy of each build gate, which a project takes at a tagged release

**Status: Done (2026-12-08).** Rob asked for build-tools#1 to be done and changed none of the decisions at approval, so
D1 to D6 stood as the options that the steps below are written to. What changed after the plan was measured, the
amendment of D3 among it, is under "Since approval", and what each step did is under "Outcome".

Closes [build-tools#1](https://github.com/tomlin256/build-tools/issues/1).

**Not here:** the designs after the first. The roadmap at the end lists them; each gets its own issue at approval and its
own plan when it starts. No change to flywheel-dag or cryptocogs beyond taking the first design from here.

## Goal

Done means:

1. build-tools has its own tests, run by ctest on the Mac, in the `ubuntu-dev` container and in CI, and a release,
   v0.1.0: a version commit, an annotated tag and a GitHub Release.
2. A project takes a release as a copy that a script writes from the tag, and two checks prove that the copy equals the
   tag: one offline, in the project's ctest, and one in the project's CI against the tag itself (D1).
3. A configure that includes two copies of build-tools stops with an error that names both (D3, which Step 7 amends:
   a second copy's module that is byte for byte the first's is taken).
4. The first design, compile and link options given to targets (D6), lives here with its tests, and flywheel-dag and
   cryptocogs take it from v0.1.0: neither holds a module or a check of its own for it any more (except the checks that
   configure its own root, D4), and no compile or link argument of either project changes.
5. The README says how a project takes build-tools and moves its pin, and what each check's parameters are.

## Context — measured 2026-12-05

Read-only, at flywheel-dag `995644a` and cryptocogs `e19b272`, with CMake 4.4.5 (the Mac and `ubuntu-dev`) and 4.5.1 (the
version on CI's runners).

### What the two projects copy

| Design | Modules | Checks |
|---|---|---|
| One build tree per OS and architecture | the platform guard (`cmake/<prefix>_platform.cmake`), run before `project()` | `check_platform`, `check_tree_name`, `check_presets` |
| Warning flags | `cryptocogs_warnings`; flywheel-dag's are a block of its root | `check_warning_flags`, `check_warning_option` |
| Sanitizer flags | `<prefix>_sanitize` | `check_sanitize_flags`, `check_sanitizer_coverage`, `check_sanitize_option`, the canary runner |
| clang-tidy gate | `<prefix>_clang_tidy` | `check_clang_tidy_module`, `check_clang_tidy_wiring`, `check_clang_tidy_units`, the config and workflow checks |
| Options for targets (CMake 4.5) | `flywheel_dag_target_options`; cryptocogs#107 is to copy it | `check_target_options`, `check_non_target_directives` and its fixtures, `check_cmake_diagnostics`, `check_strict_configure` |
| A repo's own files | none | `check_cmake_floor`, `check_claude_md_budget`, `check_ci_paths`, `check_standard_guard`, `check_package_version` |

### How far the copies have drifted

Each pair compared on code lines alone: comments, blank lines and indentation dropped, each project's prefix replaced by
one token, then `diff`. *Shared* is the number of flywheel-dag's lines that the diff keeps.

| File | flywheel-dag | cryptocogs | Shared |
|---|---:|---:|---:|
| sanitizer module | 17 | 17 | 17 |
| platform guard module | 44 | 54 | 22 |
| clang-tidy module | 160 | 198 | 68 |
| `check_platform` | 146 | 100 | 25 |
| `check_tree_name` | 134 | 122 | 20 |
| `check_presets` | 373 | 288 | 79 |
| `check_warning_flags` | 71 | 55 | 9 |
| `check_warning_option` | 308 | 303 | 133 |
| `check_sanitize_flags` | 58 | 60 | 55 |
| `check_sanitizer_coverage` | 111 | 98 | 74 |
| `check_sanitize_option` | 177 | 137 | 90 |
| canary runner | 30 | 30 | 23 |
| `check_clang_tidy_module` | 213 | 185 | 19 |
| `check_clang_tidy_wiring` | 478 | 400 | 76 |
| `check_clang_tidy_units` | 76 | 61 | 42 |
| clang-tidy workflow check | 210 | 143 | 113 |
| `check_cmake_floor` | 66 | 65 | 61 |
| `check_claude_md_budget` | 77 | 53 | 18 |
| `check_ci_paths` | 300 | 279 | 177 |
| `check_standard_guard` | 39 | 46 | 33 |
| `check_package_version` | 66 | 66 | 65 |

Options for targets exist in flywheel-dag alone: the module has 73 code lines, `check_target_options` 226,
`check_non_target_directives` 70 and its fixtures 170, `check_cmake_diagnostics` 134 and `check_strict_configure` 192.

So the copies agree in what they do where it was compared (cryptocogs#64 brought the platform guards to the same rules),
but mostly not in how they say it. Merging the platform guard or the clang-tidy gate means rewriting one side; merging
options for targets, today, means nothing.

### Three facts the design rests on

1. **FetchContent works before `project()`.** A root that declares a git repository with a `SOURCE_SUBDIR` that names no
   directory, calls `FetchContent_MakeAvailable`, includes a module from `<name>_SOURCE_DIR` and only then calls
   `project()` configures, with no warning from the fetch, on 4.4.5 with `-Werror=dev` and on 4.5.1 with
   `-Werror=author -Werror=deprecated`, and offline through `FETCHCONTENT_SOURCE_DIR_<NAME>`. The fetch writes `_deps/`
   into the tree before anything after it runs.
2. **A subproject's copy of a function replaces the parent's.** A parent includes a module that defines `f()`, adds a
   subproject that includes another module defining `f()`, then calls `f()` again: the second call runs the subproject's
   definition, on 4.4.5 and on 4.5.1. CMake function names are global, so under one shared prefix a parent at one
   release that fetches a project at another would build with whichever copy was included last, and say nothing. Today
   each project's prefix keeps the copies apart. flywheel-dag includes its platform guard, sanitizer module and target
   options at the top level only; cryptocogs includes its sanitizer and warning modules as a subproject too
   (`CMakeLists.txt:99` and `:158`), where both return empty lists.
3. **A directory whose name starts with `build` is not committed.** cryptocogs' `.gitignore` has `build*` and
   flywheel-dag's `build*/`, and `git check-ignore` ignores `cmake/build-tools/x.cmake` and
   `third_party/build-tools/x.cmake` in both. flywheel-dag's `check_non_target_directives` also skips a top-level
   directory named `build*` as a build tree. A copy kept in a directory named for this repository would not be committed.

## Since approval — measured 2026-12-08

cryptocogs#107 landed (cryptocogs v5.0.1, `4265ab5`) before this plan was approved, with its own copy of the module and
its tests. flywheel-dag has moved only in its documents (`db32828`). The copy differs from flywheel-dag's in what it does
in two ways, and flywheel-dag#87 asks flywheel-dag to take both:

- `IN` does not descend into a directory that FetchContent added, so that a dependency that a named directory fetches
  gets none of that directory's options;
- the non-target-directive scan skips `.claude/`, `.cache/` and `node_modules/`, which hold copies of a checkout and other
  projects' files.

It also has no spelling half in `check_cmake_diagnostics`, because none of cryptocogs' files states CI's flags. So:

- Step 4 moves the behaviour with both changes and their cases. It is flywheel-dag's behaviour wherever nothing is fetched
  below a directory named in `IN`. D6 (a) stands: the copies are days old and merge in these two places only.
- Step 6 gives flywheel-dag both changes, which resolves flywheel-dag#87.
- Step 7 takes its first branch, and runs no `check_strict_flags`.

**D3's premise does not hold for the sanitizer** (found while reading cryptocogs for Step 4). Fact 2 and D3 say that
cryptocogs' lists are empty in a subproject. The warning list is; the sanitizer's is not: a project that fetches cryptocogs
and sets `CRYPTOCOGS_SANITIZE` has cryptocogs' targets, and the dependencies that cryptocogs fetches, instrumented. Its
root calls the target options for the sanitizer outside its top-level branch, and its plan non-target-directives keeps
that reach on purpose (D3 there). So for cryptocogs the two rules of this plan collide: moving the include under the
top-level branch drops that instrumentation, which goal 4 rules out, and including the copy below the top level departs
from D3, after which a parent that takes build-tools itself and sets `CRYPTOCOGS_SANITIZE` would stop at the one-copy
guard. Steps 4 to 6 do not depend on it: flywheel-dag includes build-tools at the top level only.

**Rob's choice (2026-12-08), which amends D3 and goal 3.** Offered:

1. cryptocogs includes the copy below the top level only when its sanitizer is set, and the guard also takes a second
   copy's module where it is byte for byte the first copy's, in a release v0.1.1;
2. the same include, the guard unchanged: every parent with a copy of its own that sets the sanitizer is stopped;
3. below the top level, directory properties in place of target options: no second copy, but it avoids the diagnostic
   that flywheel-dag#84 set out to answer;
4. the sanitizer at the top level only: a parent loses cryptocogs' instrumentation.

Rob asked for Step 7 with the first. So a configure holds one version of each module, not one copy: the guard compares
the module that includes it with the first copy's of the same name. For that comparison to be enough, a module includes no
other file of build-tools, and the guard, which runs in each copy's own version, defines no function and keeps the names
of its two global properties. A guard of v0.1.0 still refuses every second copy, so a parent that includes its own copy
after adding such a subproject needs v0.1.1 or later.

**The module names meet cryptocogs' ignore rule** (found at Step 6). Fact 3 looked at directories. cryptocogs'
`.gitignore` has `build*`, which matches files too, so it ignores `cmake/shared/modules/build_tools_*.cmake`: `git add`
would commit a copy without its modules, which the local gate, reading the files on disk, would pass. So Step 7 also:

- adds `!/cmake/shared/**` to cryptocogs' `.gitignore` (tried in a scratch repository);
- first has `tools/vendor.cmake` refuse a destination in a git work tree where git would take the copy only in part, with
  accept and reject cases in `test_copy`, so that a later project cannot meet the same without being told. `vendor.cmake`
  is not part of the payload, so this needs no release.

## Decisions

### D1. How a project takes build-tools: (a) a checked copy of a tag

- **(a) A copy (recommended).** `tools/vendor.cmake` writes the release's payload (D5) into the project, at
  `cmake/shared/`, from the tag itself (`git archive`, so the working tree of the build-tools checkout does not matter),
  with a `MANIFEST`: the tag, its commit and the SHA-256 of each file. The project's ctest runs the copy's
  `checks/check_copy.cmake`, offline: every file the manifest lists has its hash, and no other file is there. The
  project's CI runs the copy's `checks/check_copy_tag.cmake`, which clones the tag and requires its commit to be the
  manifest's and its payload to equal the copy byte for byte; that is what catches a file edited together with its
  manifest line. The platform guard is then an `include()` of a path in the checkout: before `project()` nothing is
  fetched and nothing is written to the tree it may refuse; no configure needs the network for it; a release archive of
  the project configures; a project fetched by another carries its own copy.
- **(b) FetchContent of a release archive pinned by its SHA-256,** offline through `FETCHCONTENT_SOURCE_DIR_BUILD_TOOLS`.
  It works before `project()` (fact 1), and a pin move is two lines. Against it: the guard can only run after the fetch,
  so a configure that the guard refuses has already written `_deps/` into that tree, which in a checkout shared by the Mac
  and the container can be the other platform's tree, and it needs the network or the override to refuse at all.
  FetchContent's first declaration wins, so a project that declared it under a parent would get the parent's version
  without a word.
- **(c) A git submodule.** GitHub's source archives leave submodules out, so a release archive of a project would not
  configure, and every clone and CI checkout needs them initialised. Rejected.

Cost of (a): each project holds the payload's files, about the lines its hand-made copies hold today, and a pin move's
diff shows every changed line of the payload. The diff is the release's diff, and the two checks prove it is.

### D2. Names: one prefix, `build_tools_`

Functions are `build_tools_<verb>()`, internal helpers `_build_tools_<name>()`, global properties and variables
`BUILD_TOOLS_<NAME>`, modules `modules/build_tools_<design>.cmake` and checks `checks/check_<name>.cmake`. A function
takes values and returns results in variables that the caller names, as the copies already do (`<prefix>_sanitizer_flags
("${<PREFIX>_SANITIZE}" <compile> <link>)`), so it needs no project's option names; where a message must name the
project's option, the caller passes its name (`OPTION_NAME <PREFIX>_SANITIZE`). Each project keeps its own option, cache
variable and ctest names.

### D3. One copy per configure: only the top-level project includes build-tools

Fact 2 makes a second copy in a configure a silent swap of functions. So:

- a project includes build-tools only when it is the top-level project. flywheel-dag's includes already are. The options
  for targets that cryptocogs#107 adds have nothing to give in a subproject, where cryptocogs' warning and sanitizer
  lists are empty, so they go under its top-level branch too, and its sanitizer and warning modules follow when they move
  here (roadmap), which changes nothing that a parent sees;
- every module first includes `modules/build_tools_copy.cmake`, which records the first copy's directory and version in
  a configure and stops with an error that names both copies, and says that only the top-level project includes
  build-tools, when a module of another copy is included. The same copy included again is allowed.

A project that fetches flywheel-dag or cryptocogs never meets build-tools: neither includes it as a subproject. (For
cryptocogs' sanitizer the premise of this section does not hold, and Rob's choice under "Since approval" amends it.)

### D4. What stays in each project

Its option declarations and their defaults; its presets; its lists (the files a scanner exempts, the files that state CI's
flags, the directories whose targets get the warning flags); the `add_test` lines that run the copy's checks with those
parameters; and the checks that configure the project's own root (`check_strict_configure`, `check_warning_option`),
which call the copy's scripts for whatever part of them is shared. A pin move needs no other edit unless the release's
notes say so.

### D5. Versions, releases and pin moves

- **Payload:** `VERSION`, `LICENSE`, `modules/` and `checks/`. The MIT notice travels with every copy.
- **Versions:** `VERSION` holds `X.Y.Z`, and the root's `project()` reads it. While the roadmap moves designs in, the
  version is `0.Y.Z`: a `Y` release may change a function's arguments, a check's parameters or a message that a project's
  test matches, and its notes say what a project changes at the pin move; a `Z` release changes none of them. 1.0.0 comes
  with the last design of the roadmap, and after it a break is a major.
- **A release** is a version commit, an annotated tag `vX.Y.Z` and a GitHub Release, after the local gate on the Mac and
  in `ubuntu-dev`; CI is read after the tag.
- **A pin move**, in a project: `cmake -DTAG=vX.Y.Z -DDEST=<project>/cmake/shared -P <build-tools>/tools/vendor.cmake`,
  the project's full gate, then one commit, `build: take build-tools vX.Y.Z`, with the release's notes in its body. A fix
  reaches a project by its pin move and by nothing else.
- **CI:** one workflow, on push and pull request, with a Linux job (`ubuntu-latest`: its CMake, 4.5.1 today, and GCC)
  and a macOS job (`macos-latest`, Apple clang). A change to `docs/**` or a Markdown file starts no run.

### D6. What moves first: (a) options for targets

- **(a) Options for targets (recommended).** There is one source today, flywheel-dag's module and its checks, and
  cryptocogs#107 is about to make a second: moved now it needs no merge, and the copy it would have made is never made.
  It is included at the end of a top-level root, so the copy, its checks, the one-copy guard and a release are proven on
  the plainest include. Under D1 (a) the platform guard needs nothing more when it moves second.
- **(b) The platform guard.** It would prove the include before `project()` first, and its next change would land once.
  Against: its three checks are the largest merge of the roadmap after the clang-tidy gate (`check_presets` alone keeps 79
  of 373 code lines), and that merge would hold up the foundation.

## Layout (D1, D2, D5)

build-tools:

```
VERSION                         payload: X.Y.Z, read by project() and by build_tools_copy.cmake
LICENSE                         payload
modules/build_tools_copy.cmake  payload: the one-copy guard (D3), included first by every module
modules/build_tools_<design>.cmake
checks/check_copy.cmake         payload: offline, in a project's ctest
checks/check_copy_tag.cmake     payload: against the tag, in a project's CI
checks/check_<name>.cmake       payload: what a project's ctest runs over its own checkout
tools/vendor.cmake              writes a copy from a tag
tests/                          build-tools' own tests: one script per module and check, accept and reject cases
CMakeLists.txt, CMakePresets.json, .github/workflows/ci.yml, README.md, CLAUDE.md, docs/plans/
```

A project: `cmake/shared/` holds the copy and its `MANIFEST` and is never edited by hand. Its root includes
`cmake/shared/modules/build_tools_<design>.cmake`, and its `tests/CMakeLists.txt` runs `cmake/shared/checks/...`.

## Steps

Each step ends in a checkpoint commit, `(plan shared-build-tooling, step N)`, after a configure, a build and a full ctest
on the Mac, and is pushed; the Linux run in `ubuntu-dev` follows the push, and CI is read when it finishes.

### Step 0 — approval

This plan is committed as Proposed and pushed (documentation only), and build-tools#1 names it. Rob's answers to D1 to
D6 go into this file in a second commit. Then one build-tools issue per roadmap design is opened, labelled, and listed in
the roadmap.

### Step 1 — the skeleton and its gate

- `VERSION` (`0.1.0`); `CMakeLists.txt`: `cmake_minimum_required(VERSION 4.0)`, `project(BUILD_TOOLS VERSION <VERSION>
  LANGUAGES CXX)` (nothing is compiled; the tests hand the tree's compiler and generator to the stub projects they
  configure), `include(CTest)`, `tests/`.
- `CMakePresets.json`: version 3, `cmakeMinimumRequired` 3.21, configure, build and test presets `debug-macos-arm64`,
  `debug-linux-arm64` and `debug-linux-x86_64`; each test preset with output on failure, a 120 s timeout and "no tests"
  as an error.
- `.github/workflows/ci.yml` (D5), each `uses:` pinned to a release whose `runs.using` is a supported Node runtime.
- **Tests:** `tests/check_version.cmake` (`test_version`): `VERSION` is one line `X.Y.Z`, equal to `PROJECT_VERSION`;
  it refuses `0.1`, `v0.1.0`, a second line and a trailing space, each with a message that names the file.
- **Done:** configure, build and ctest pass with `debug-macos-arm64` and, in `ubuntu-dev`, `debug-linux-arm64`.

### Step 2 — the copy and its two checks

- `tools/vendor.cmake` (`-DTAG=<ref> -DDEST=<dir>`): reads the payload of `TAG` from the repository it sits in with
  `git archive`. It refuses a `TAG` that names no commit, a tag whose name is not `v` followed by its `VERSION`, a `DEST`
  whose last component starts with `build` (fact 3), and a `DEST` that holds a file its old `MANIFEST` does not list;
  then it removes the old copy's files, writes the payload, and writes `MANIFEST`: `build-tools <tag> <commit>`, then
  `<sha256>  <path>` per file, sorted. A `TAG` that names a commit but no tag (a branch, a hash) is copied, for trying a
  change in a project, with `untagged` as the tag, which `check_copy` refuses: it can be tried, not committed green.
- `checks/check_copy.cmake` (`-DCOPY_DIR=<dir>`): offline, as in D1 (a); each difference is reported as its path and
  what is wrong.
- `checks/check_copy_tag.cmake` (`-DCOPY_DIR=<dir> -DSCRATCH_DIR=<dir> [-DREPOSITORY=<url>]`): a shallow clone of the
  manifest's tag from `REPOSITORY` (default `https://github.com/tomlin256/build-tools.git`), then as in D1 (a).
- **Tests:** `tests/check_copy_fixtures.cmake` (`test_copy`) builds a scratch git repository that holds a payload, and
  needs no network (`REPOSITORY` is that repository). Accept: a tag is copied while the scratch repository's working
  tree holds an uncommitted change, the copy has the tag's content, and both checks pass; a copy of a later tag replaces
  it and removes the file that tag dropped; a branch is copied as `untagged`. Reject, each with its reason: a `TAG` that
  names no commit, a tag that disagrees with its `VERSION`, a `DEST` named `build-x`, a `DEST` with a stray file;
  `check_copy` given an edited file, a missing file, an extra file, a malformed `MANIFEST` and an `untagged` one;
  `check_copy_tag` given a file edited together with its manifest line (which `check_copy` passes) and a manifest whose
  commit is not the tag's.
- **Done:** `test_copy` and `test_version` pass on the Mac and in `ubuntu-dev`; a hand-made change to a scratch copy of
  each script (`check_copy` that skips the extra-file rule; `vendor.cmake` that copies the working tree) makes `test_copy`
  fail, recorded in the Outcome.

### Step 3 — one copy per configure

- `modules/build_tools_copy.cmake`, as in D3: the message names both copies' directories and versions.
- **Tests:** `tests/check_one_copy.cmake` (`test_one_copy`), stub projects configured with the tree's generator: a
  parent that includes the copy and adds a subproject that includes the same copy configures; a parent and a subproject
  with two copies, of the same version and of different versions, fail, with the message; and fact 2 without the guard
  (two plain modules) still shows the parent's second call running the subproject's function, so that the case the guard
  covers is known to be live on the running CMake.
- **Done:** `test_one_copy` passes on the Mac and in `ubuntu-dev`; a scratch copy of the guard that allows a second copy
  of the same version makes it fail.

### Step 4 — options for targets moves here

- `modules/build_tools_target_options.cmake`: flywheel-dag's `cmake/flywheel_dag_target_options.cmake` at `995644a`,
  with `build_tools_add_target_options()` and `_build_tools_` helpers, the one-copy include, and its header naming the
  test here that holds it.
- `tests/check_target_options.cmake` (`test_target_options`): flywheel-dag's test, its cases unchanged.
- `checks/check_non_target_directives.cmake`: flywheel-dag's scanner with `EXEMPT` (paths relative to `SOURCE_DIR`, each
  a file or a directory) in place of the four files it names. build-tools runs it over its own checkout
  (`test_non_target_directives`), with its own exemptions. Its fixtures move to
  `tests/check_non_target_directives_fixtures.cmake` and gain the cases of `EXEMPT`: a call in an exempt file or below an
  exempt directory is not read, a call beside them is; an `EXEMPT` path that does not exist is refused, so that a rename
  cannot leave an exemption that exempts nothing.
- `check_cmake_diagnostics` splits. Its probes (an author warning, a deprecation and, from 4.5, a non-target directive
  fail a configure under `-Werror=author -Werror=deprecated`) test CMake, not a project, and move to
  `tests/check_cmake_diagnostics.cmake` (`test_cmake_diagnostics`). Its spelling half becomes
  `checks/check_strict_flags.cmake`, with `FILES` (the files of a project that state CI's flags: each says
  `-Werror=author -Werror=deprecated` and none `-Werror=dev`), and its fixtures are
  `tests/check_strict_flags_fixtures.cmake` (`test_strict_flags`).
- `check_strict_configure` stays in each project: it configures that project's root with that project's dependencies
  (D4).
- **Done:** the five tests pass on the Mac and in `ubuntu-dev`. The cases for the 4.5 category skip on 4.4.5, so they
  are run once on the Mac with a CMake 4.5.1 binary, and CI runs them. A scratch copy of the module that gives `COMPILE`
  to an `INTERFACE` library makes `test_target_options` fail.

### Step 5 — v0.1.0

- The README says what v0.1.0 holds, how a project takes it and moves its pin (D5), and each check's parameters.
- The release (D5); its notes pass through the same review as the plan.
- **Done:** `gh release list` shows v0.1.0 as Latest, not a draft.

### Step 6 — flywheel-dag takes v0.1.0

An issue in flywheel-dag first, linking this plan.

- `vendor.cmake` writes `cmake/shared/` at v0.1.0. The root includes `cmake/shared/modules/build_tools_target_options.cmake`
  and calls `build_tools_add_target_options`. `cmake/flywheel_dag_target_options.cmake`, `tests/check_target_options.cmake`,
  `tests/check_non_target_directives.cmake` and its fixtures, and `tests/check_cmake_diagnostics.cmake` are deleted.
  `tests/CMakeLists.txt` runs the copy's `check_non_target_directives` (`EXEMPT`: `cmake/shared` and
  `tests/check_strict_configure.cmake`), `check_strict_flags` (`FILES`: its three workflows, `README.md`, `CLAUDE.md`) and
  `check_copy` (`test_build_tools_copy`); `test_strict_configure` stays. The CI workflow gains a step that runs
  `check_copy_tag`.
- Every check of flywheel-dag that reads the checkout now reads the copy too; one that fails on it gets `cmake/shared` as
  an exemption, and the Outcome lists them.
- **Tests:** the deleted tests' cases now run in build-tools (Step 4); `test_build_tools_copy` is new.
- **Done:** the `compile_commands.json` and every `link.txt` of the relwithdebinfo, asan and tsan trees on the Mac have
  the same arguments as before the step, compared as flywheel-dag#84 compared them; the full build and ctest pass on the
  Mac and, in `ubuntu-dev`, in every configuration its workflows build.

### Step 7 — cryptocogs takes v0.1.0

An issue in cryptocogs first, linking this plan, or cryptocogs#107 itself if it is still open.

- If cryptocogs#107 has landed its copy: as Step 6, which deletes that copy and its checks. If not: cryptocogs#107 takes
  `build_tools_add_target_options` from the copy instead of making one, which changes that issue's plan and needs Rob's
  OK.
- **Done:** as Step 6, with cryptocogs' trees: debug, asan and tsan on the Mac, and on GCC in `ubuntu-dev` every
  configuration its workflows build.

### Step 8 — the docs

- build-tools' `CLAUDE.md` gains the layout, the commands, the copy and one-copy rules and the prefix. Each project's
  `CLAUDE.md` says that `cmake/shared/` is a copy of build-tools, never edited in place, and how to move its pin.
- build-tools#1 is closed with a comment that names the release and the two projects' commits.

## Roadmap

Each line becomes a build-tools issue at Step 0 and a plan of its own when it starts, in this order unless D6 changes it.

| Design | Issue | Moves here | Notes |
|---|---|---|---|
| Platform guard | build-tools#2 | the module; `check_platform`, `check_tree_name`, `check_presets` | the first include before `project()`; build-tools takes it for its own presets |
| Sanitizer flags | build-tools#3 | the module and the canary runner; `check_sanitize_flags`, `check_sanitizer_coverage`, `check_sanitize_option` | cryptocogs applies it below the top level too, so D3 needs the choice of "Since approval" |
| Warning flags | build-tools#4 | a module (flywheel-dag's are a root block); `check_warning_flags`, `check_warning_option` | as above |
| clang-tidy gate | build-tools#5 | the module; `check_clang_tidy_module`, `check_clang_tidy_wiring`, `check_clang_tidy_units`, the config and workflow checks | the largest merge |
| A repo's own files | build-tools#6 | `check_cmake_floor`, `check_claude_md_budget` and its fixtures, `check_ci_paths`, `check_standard_guard`, `check_package_version` | build-tools runs them over itself |

Approved on 2026-12-09, the designs move in the order that [plan repo-file-checks](repo-file-checks.md) gives in its D1,
each by a plan of its own, after the test of [plan payload-rules](payload-rules.md)
([build-tools#7](https://github.com/tomlin256/build-tools/issues/7)): a repo's own files (plan repo-file-checks), the
sanitizer flags ([plan sanitizer-flags](sanitizer-flags.md)), the platform guard
([plan platform-guard](platform-guard.md)), the warning flags ([plan warning-flags](warning-flags.md)) and the clang-tidy
gate ([plan clang-tidy-gate](clang-tidy-gate.md)), released as v0.2.0 to v0.5.0 and v1.0.0.

Every design in the table is in. v1.0.0 (2026-12-15) holds the last, the clang-tidy gate, and both projects take it:
flywheel-dag in `e6aa2a4` and cryptocogs in `34aaf58`. What moved for each design, where it differs from the table, is
in its plan's Outcome.

## Self-review

Risks:

- **A pin move's diff is large.** It is the release's diff, and the two checks prove that; the commit's body carries the
  release notes so that a reader knows what to look for.
- **A project's own checks read the copy.** Its scanners (non-target directives, comment rules, CI paths and others) see
  `cmake/shared/`. Steps 6 and 7 find each one by running the full ctest, and exempt the copy where a check fails on it;
  the copy is checked here instead.
- **The one-copy guard turns a silent swap into a failed configure.** No project that takes build-tools includes it as a
  subproject (D3), so it fires only on a mistake; the message names both copies and the rule.
- **`check_copy_tag` needs the network.** It runs in CI only, as one step; a GitHub outage fails that step and no other.
- **cryptocogs#107's copy may differ from flywheel-dag's module.** Step 7 compares them with the normalised diff of the
  Context first; a difference cryptocogs needs becomes a build-tools change and release before its pin.
- **The 4.5 category is skipped on 4.4.5,** the CMake of the Mac and the container, so a change that breaks those cases
  shows first in CI or in the one 4.5.1 run of Step 4.

Assumptions:

- flywheel-dag's module is the reference for options for targets: it is the design Rob approved for flywheel-dag#84, and
  the one cryptocogs#107 copies.
- build-tools compiles nothing; its tests configure stub projects with the tree's compiler and generator.
- A project's CI can clone a public GitHub repository.

What could go wrong:

- A moved check holds less than it did, for example an `EXEMPT` that skips more than the four names did. Each parameter
  has accept and reject cases (Steps 2 and 4), and a scratch-copy change to each moved script must fail its test.
- D1 (b) is chosen instead: Steps 2, 3 and 6 to 8 change (a `FetchContent_Declare` with a hash in place of the copy and
  its checks), and the guard's refusal writes `_deps/` into the refused tree, which its own plan has to accept.

## Outcome

- **Step 0** (`4eedaaf`). The roadmap's issues are build-tools#2 to build-tools#6; the repository has no milestones.
- **Step 1** (`0b58082`). Passed on the Mac and in `ubuntu-dev`, and its CI run succeeded. CI configures with
  `-Werror=author -Werror=deprecated`. A scratch `VERSION` that disagrees with the tree fails `test_version`.
- **Step 2** (`3c590c9`). Twelve hand-made changes to scratch copies of `vendor.cmake`, `check_copy` and `check_copy_tag`
  each fail `test_copy`, the two that the step names among them.
- **Step 3** (`0f3e75e`, `efe71fb`). A guard that allows a second copy of the same version, one that compares unresolved
  paths and one that never refuses each fail `test_one_copy`. `0f3e75e` was pushed over a failed `test_copy` in
  `ubuntu-dev`, because the command that ran it lost the exit status in a pipe. The cause was the container's bind
  mount: a process that enters a directory removed and made again under the same name can fail to read its working
  directory (a plain `cd` and `pwd` failed 11 times in 300). `efe71fb` gives `check_copy_tag` and the tests a new
  directory name each run; the full ctest then passed 40 runs in 40 there.
- **Step 4** (`b5a24fe`). The five tests pass on the Mac, in `ubuntu-dev` (10 runs) and with CMake 4.5.1 on the Mac, where the
  cases of the 4.5 category run too. Eleven hand-made changes fail their tests, among them `COMPILE` given to an
  `INTERFACE` library, a fetched dependency not left out, and a directive in the module (4.5.1). One change that dropped a
  check of how an `EXEMPT` entry is written survived, since an entry written wrongly matches no file and is refused anyway;
  that check was removed. Differences from the step as written:
  - `EXEMPT` refuses every entry at which the check reads no CMake file, not only a path that does not exist;
  - `test_cmake_diagnostics` has no skip for a CMake before 4.4: it fails there, where the strict flags do nothing;
  - `check_strict_flags` takes `SOURCE_DIR` and `FILES` relative to it;
  - `test_one_copy` also requires every module to include the guard before anything else.
- **Before v0.1.0**, an untagged copy of `b5a24fe` was tried in scratch clones. In flywheel-dag's, with Step 6's edits,
  the full build passed, and ctest but for `test_build_tools_copy`, which refuses an untagged copy; with CMake 4.5.1 its
  `test_strict_configure` passed too. In cryptocogs' clone, with the copy added and nothing else changed, its script tests
  passed but for two that need a built tree and its own directive scanner, which reads the copy and which Step 7
  replaces.
- **Step 5** (`fe0e82f`, tag `v0.1.0`). The GitHub Release is published as Latest. The version is `0.1.0` by D5. The
  release commit changed documents only, so its push started no run; the run dispatched on the tag succeeded on both
  runners (8 of 8 tests on CMake 4.5.1, its one annotation a notice of macOS queue times). A copy written from the pushed
  tag passes `check_copy`, and `check_copy_tag` against GitHub.
- **Step 6** (flywheel-dag `4b19bae`, flywheel-dag#89, plan take_build_tools_plan there). Every compile and link argument
  of the three Mac trees is as before. The full build and ctest pass on the Mac and, in `ubuntu-dev`, in every
  configuration its workflows build; no check needed an exemption beyond the scan's. flywheel-dag#87 is closed: its two
  changes arrived with the copy. On the push, clang-tidy and both jobs of the CI workflow passed. Its nightly `tsan` job
  was already failing before this step, on a test that the step does not touch (flywheel-dag#90): the runner's x86_64
  GCC 15.2.0 is a compiler that `ubuntu-dev` does not have.
- **Step 7** (`de4a49e`, `73afc71`, tag `v0.1.1`; cryptocogs `f326e29`, cryptocogs#109, plan take-build-tools there).
  The step took v0.1.1, not the v0.1.0 of its title. The guard takes a second copy's module that is the first's, and
  `vendor.cmake` refuses a copy that a repository would take only in part; eight hand-made changes to the guard and six
  to `vendor.cmake` each fail their tests. v0.1.1 is a patch by D5: no argument, parameter or matched message changes,
  and the payload differs from v0.1.0 in the guard and `VERSION`. It passed on the Mac (CMake 4.4.5 and 4.5.1) and in
  `ubuntu-dev` (10 runs), and the CI run of `73afc71` on both runners. In cryptocogs every compile and link argument is as
  before, a sanitized parent's too, and the full build and ctest pass on the Mac and, in `ubuntu-dev`, in every
  configuration its workflows build. flywheel-dag stays at v0.1.0, which it includes at the top level only.
- **Step 8**: build-tools' `CLAUDE.md` has the layout, the commands and the rules (`1ad3745`). Each project's `CLAUDE.md`
  says that its copy is never edited; flywheel-dag's README and cryptocogs' `docs/dev-recipes.md` say how to move the
  tag. build-tools#1 is closed with a comment that names the releases and the two projects' commits.
