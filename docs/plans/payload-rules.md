# The payload holds to what a taking project's own checks accept

**Status: Done (2026-12-10).**

Closes [build-tools#7](https://github.com/tomlin256/build-tools/issues/7).

The payload (`VERSION`, `LICENSE`, `modules/`, `checks/`) lands in projects whose own checks read every file of their
checkout, the copy included. `CLAUDE.md` says what the payload keeps to so that those checks accept it: it points at no
issue and into no `docs/plans/`, it holds no text that reads as a `FetchContent_Declare` call, and its scripts require
exactly CMake 4.0. Nothing here holds those rules, so a release could break a project's checks at its pin move, and the
project would find out first. This plan adds the test that holds them.

## Goal

Done means:

1. `test_payload` runs in build-tools' ctest, on the Mac, in `ubuntu-dev` and in CI, and fails on any file of the payload
   that breaks one of the four rules below, naming the file, the line and the rule, every one in one run.
2. `test_payload_fixtures` holds the test itself: payloads it must accept, and one for each way of breaking each rule.
3. A hand-made change to a scratch copy of the test that drops or weakens any rule makes `test_payload_fixtures` fail.

The payload does not change, so this needs no release.

## Context — measured 2026-12-09

The checks of the two projects that take build-tools that read the copy, at flywheel-dag `60b6d71` and cryptocogs
`471c189`:

| Check | Project | What it reads | What it refuses that a payload could hold |
|---|---|---|---|
| `check_comment_refs` | flywheel-dag | every file under `cmake/` (the copy is `cmake/shared/`) and five other roots | `flywheel-dag#N`, or an address under `issues/` or `pull/`, for an issue not in its list of open ones; the text `docs/plans` anywhere, an address included |
| `check_plan_docs` | cryptocogs | every text file (`.cmake` among them; `VERSION`, `LICENSE` and `MANIFEST` have no extension and are not read) | `docs/plans/<x>` where `<x>` is no plan of cryptocogs; an address is dropped before it reads |
| `check_fetch_declarations` | flywheel-dag | the code, comments dropped, of every `CMakeLists.txt` and `*.cmake` | `FetchContent_Declare(...)`, spelled so, that does not pin what it fetches |
| `check_cache_key` | cryptocogs | every `CMakeLists.txt`, `*.cmake` and `*.cmake.in`, whole-line comments dropped and the rest read in any case | a file with `fetchcontent_declare (`, in any case and a comment after code included, that the CI cache key does not hash |
| `check_cmake_floor` | both | the whole text, comments included, of every `CMakeLists.txt`, `*.cmake` and `*.cmake.in` | `cmake_minimum_required(VERSION <v>)`, spelled so, where `<v>` is not the root's floor, 4.0 in both |

None of them exempts `cmake/shared`. The payload of `v0.1.1` breaks none of the rules below: it holds no `#` followed by
a digit, no `docs/plans`, no `FetchContent_Declare`, and its four scripts each say `cmake_minimum_required(VERSION 4.0)`.

## Decisions

### D1. Where the rules live: (a) a test of build-tools, not a check of the payload

- **(a) `tests/check_payload.cmake` (recommended),** with `tests/check_payload_fixtures.cmake`. Each project's own checks
  already read the copy; what is missing is the same scrutiny before a release, and that is build-tools' own gate.
- **(b) `checks/check_payload.cmake`,** run by each project over its copy. It would hold the copy to rules the project's
  own checks already apply, and as part of the payload it would hold the text of its own rules, which it must refuse.

### D2. How strict each rule is: at least the strictest project's

The rules accept nothing that either project's check refuses, whatever case or spacing CMake would read the same:

1. **No issue.** No `#` followed by a digit, anywhere: that covers `<repository>#N` of any repository and a bare `#N`. No
   address under `/issues/` or `/pull/` followed by a number. flywheel-dag's check refuses its own name only; the payload
   points at no issue of any repository (`CLAUDE.md`).
2. **No plan.** No `docs/plans`, in any case, anywhere: flywheel-dag's check refuses it in an address too.
3. **No `FetchContent_Declare` call.** No `FetchContent_Declare`, in any case, followed by optional white space and an
   open parenthesis, anywhere, comments included. CMake reads a command in any case, and so does cryptocogs' check,
   which reads a comment after code too.
4. **The CMake floor.** Every `cmake_minimum_required` call in the payload, in any case and with white space before its
   parenthesis, is `VERSION <floor>` and nothing more (no range, no `FATAL_ERROR`); each script, a `.cmake` file directly
   in `checks/`, makes one, and a check's data in a directory below it (the canaries of plan clang-tidy-gate) need not;
   no module in `modules/` makes one, since a module runs in the scope of the project that includes it and the call would
   reset that project's policies. `<floor>` is a parameter, `FLOOR=4.0` in `tests/CMakeLists.txt`: it is the floor of the
   projects that take build-tools, which build-tools cannot read, and not necessarily its own root's.

A check that must name one of these texts spells it so that it does not read as the text, as flywheel-dag's own check
does (`docs/[p]lans`).

### D3. What the test reads: the payload that `vendor.cmake` copies

The test finds the payload in the line `set(payload ...)` of `tools/vendor.cmake`, so that one list says what a project
receives, and fails, naming the line it looks for, if that line is gone. Each entry must exist, and every file below an
entry is read, so a new file or directory of the payload is held without a change here.

## Steps

### Step 1 — the test and its fixtures

- `tests/check_payload.cmake` (`-DSOURCE_DIR=<repo> -DFLOOR=<version>`): D2 over D3's files. Each problem is reported as
  `<path>:<line>: <rule>`, all of them in one run; it fails, too, when an entry of the payload is missing, when the
  payload line cannot be found, and when `FLOOR` is not a version.
- `tests/check_payload_fixtures.cmake` (`test_payload_fixtures`): writes payloads under a new scratch directory each run
  and runs the test over each. Accepted: a payload that keeps every rule, with a check that spells a reference as
  `[#]` and the plans as `docs/[p]lans`, and a `.cpp` file in a directory of `checks/`. Refused, each with its file,
  line and rule: `build-tools#2`, `other-repo#12`, a `#` and a number with no repository before it, `/issues/4` and
  `/pull/5` in an address; `docs/plans/x.md` and `DOCS/PLANS`; `FetchContent_Declare(`, `fetchcontent_declare (` and the
  call in a comment; `cmake_minimum_required(VERSION 3.20)`, `VERSION 4.0...4.5`, `VERSION 4.0 FATAL_ERROR`,
  `CMAKE_MINIMUM_REQUIRED (VERSION 3.5)`, a script in `checks/` without the call, and a module with it; two problems in
  two files, both named; a missing entry of the payload; a `vendor.cmake` without the payload line; no `SOURCE_DIR`; no
  `FLOOR` and `FLOOR=4`. It writes each text that it tests from parts (`"docs/" "plans"`), so
  that it holds none of them itself: a file of build-tools cites no bare `#N` (`CLAUDE.md`), and plan repo-file-checks
  runs the CMake floor check over every CMake file of build-tools.
- `tests/CMakeLists.txt` runs both, `test_payload` over this checkout with `FLOOR=4.0`.
- `CLAUDE.md`: the rule's bullet says that `test_payload` holds it.
- **Done:** both tests pass with `debug-macos-arm64` and, in `ubuntu-dev`, `debug-linux-arm64`; a hand-made change to a
  scratch copy of `check_payload.cmake` that drops each of the four rules, that matches in one case only, that skips
  comments for rule 3, and that reads a fixed list in place of `vendor.cmake`'s each fails `test_payload_fixtures`,
  recorded in the Outcome; the push's CI run is read when it finishes.

## Self-review

Risks:

- **A rule stricter than a project's refuses text a later design needs,** such as a moved check that must name the plans
  directory. Such a check spells the text so that it does not read as it, which the fixtures show is accepted.
- **The test holds the rules that `CLAUDE.md` states, not every check of every project.** A project's other checks, or a
  later one, can still object to the copy; a pin move runs the project's full gate, which finds it, and a new rule joins
  this test.

Assumptions:

- Both projects' floor is 4.0, and a raise of it is made in build-tools' `FLOOR` with the projects' own.
- No file of the payload needs `#` followed by a digit (a colour, a regex): none does today.

What could go wrong:

- `vendor.cmake`'s payload line is reworded: the test fails, naming the line it expects, and is changed with it.

## Outcome

- **Step 1** (`e0e2fc1`, with a review's fix in `8c3f481`). `test_payload` reads the 13 files of the payload and passes;
  `test_payload_fixtures` passes its 35 cases and a dotfile case. The full ctest passes on the Mac (`debug-macos-arm64`)
  and in `ubuntu-dev` (`debug-linux-arm64`), 18 of 18. Rule 4 holds a call that data below `checks/` makes to the floor
  too, as D2 says, though data need not make one.
- Hand-made changes to scratch copies of `check_payload.cmake`, each failing `test_payload_fixtures`: each of the four
  rules dropped; the floor's comparison only; "a script makes one" only; "a module makes none" only; matching in one case
  only; rule 3 skipping whole-line comments, all comments, or comments after code; a fixed list in place of
  `vendor.cmake`'s; no addresses in rule 1; no white space before the parenthesis; `FLOOR` written in; `.DS_Store` read;
  the payload line not anchored, taken twice, or missing; a missing entry or an empty directory passing; lines counted
  from 0; a range or `FATAL_ERROR` accepted; every dotfile skipped. A fresh review found the dotfile case missing; the
  rest held.
- CI: the run on the v0.2.0 tag, whose commit `5ea672f` holds both commits, passed on both runners
  ([run 48635288696](https://github.com/tomlin256/build-tools/actions/runs/48635288696)).
