# CLAUDE.md — build-tools

CMake modules and `cmake -P` check scripts that C++ projects share, taken at a tagged release as a copy in the project's
own tree, so that a fix is made here once and reaches the project when it moves its pin. MIT License. README.md says what
is here, how a project takes it and moves its pin, each check's parameters, and the version rule.

This repository is public and stands alone. Its code, comments, tests, docs, issues and commit messages describe
build-tools, and may name the public projects that take it (flywheel-dag, cryptocogs); they never name or describe any
other project that uses it, nor say how many projects use it.

## Layout and commands

- `VERSION`, `LICENSE`, `modules/` and `checks/` are the payload: `tools/vendor.cmake` copies them into a project, and
  nothing else reaches one. `tests/` holds a `cmake -P` script for each module, check and tool, and the `unittest` suite
  of `tools/check_public_leaks.py`, which ctest runs under the root's `Pipfile` (`pipenv sync` first).
- `VERSION` is the one version: the root's `project()` reads it, and a release's tag is `v` followed by it.

```bash
cmake --preset debug-macos-arm64 -Werror=author -Werror=deprecated    # debug-linux-arm64 in ubuntu-dev
cmake --build --preset debug-macos-arm64
ctest --preset debug-macos-arm64
```

## Rules

- Names: functions `build_tools_<verb>()`, helpers `_build_tools_<name>()`, global properties and variables
  `BUILD_TOOLS_<NAME>`, modules `build_tools_<design>.cmake`, checks `check_<name>.cmake`. A function takes values and
  returns results in variables that the caller names; where a message must name a project's option, the caller passes its
  name. A project keeps its own option, cache variable and test names.
- Function names are global in CMake, so a configure holds one version of each module: every module includes
  `build_tools_copy.cmake` before anything else and no other file of build-tools, and a second copy's module is taken only
  where it is byte for byte the first's. The guards of two releases can both run, so the guard defines no function or macro
  and its two global properties keep their names (`test_one_copy`).
- The payload lands in projects whose own checks read every file, and `test_payload` holds it to what they accept: it
  points at no issue and into no `docs/plans/`, holds no text that reads as a `FetchContent_Declare` call, and requires
  exactly CMake 4.0 in each script and in no module.
- build-tools never holds a denylist or an allowlist of the public-text audit: they name private code. The audit's
  tests use made-up names only, and spell a bare issue reference through `HASH`, so that this repository's own audit
  of them is clean.
- A test works under a directory with a new name each run: on the container's bind mount, a process that enters a
  directory removed and made again under the same name can fail to read its working directory.
- A release is gated on the Mac and in `ubuntu-dev`, each gate with `BUILD_TOOLS_CLANG_TIDY` set to a clang-tidy 23: the
  version commit, an annotated tag and a GitHub Release. A push that changes only `docs/` starts neither workflow, so
  run both on the tag (`gh workflow run ci.yml --ref vX.Y.Z`, and `clang-tidy.yml` the same).

## Conventions

- Plans are `docs/plans/<name>.md`, one per non-trivial change, linked both ways with a GitHub issue; the issue is the
  index of undone work and there is no index file. Cite a plan as `plan <name>`, and in a commit subject as
  `(plan <name>, step N)`.
- In a file, an issue is `build-tools#N`, or `<repo>#N` for another public repository, never a bare `#N`.
- CMake 4.0 or later, written as modern CMake: no branches, CI legs or flag spellings for older CMakes.
- A `.cmake` file begins with a comment that names it and says what it does. A check script's header also says what it
  holds and how it is run, and it takes its subject as a parameter, so that a hand-made change to a scratch copy must
  fail it. A new check ships with accept and reject cases.
- Build trees are `build/<kind>-<os>-<arch>`. The projects that take build-tools ignore other names that start with
  `build` too, so no directory that they copy is named that way. A pattern that also matches files (`build*`) matches the
  modules: `vendor.cmake` refuses a copy that a project's repository would take only in part.
