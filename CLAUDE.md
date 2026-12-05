# CLAUDE.md — build-tools

CMake modules and `cmake -P` check scripts that C++ projects share: the build-tree platform guard, compiler warning flags,
sanitizer flags, the clang-tidy gate, compile and link options given to targets rather than directories, and checks of a
project's own files. A project takes them at a tagged release, so that a fix is made here once and reaches the project
when it moves its pin. MIT License.

This repository is public and stands alone. Its code, comments, tests, docs, issues and commit messages describe
build-tools, and may name the public projects that take it (flywheel-dag, cryptocogs); they never name or describe any
other project that uses it, nor say how many projects use it.

## Status

Nothing is built yet. [Plan shared-build-tooling](docs/plans/shared-build-tooling.md)
([build-tools#1](https://github.com/tomlin256/build-tools/issues/1)) settles how a project takes build-tools, the names,
what stays in each project, and build-tools' own tests, CI and releases. This file gains the layout, the commands and the
rules as its steps land.

## Conventions

- Plans are `docs/plans/<name>.md`, one per non-trivial change, linked both ways with a GitHub issue; the issue is the
  index of undone work and there is no index file. Cite a plan as `plan <name>`, and in a commit subject as
  `(plan <name>, step N)`.
- In a file, an issue is `build-tools#N`, or `<repo>#N` for another public repository, never a bare `#N`.
- CMake 4.0 or later, written as modern CMake: no branches, CI legs or flag spellings for older CMakes.
- A `.cmake` file begins with a comment that names it and says what it does. A check script's header also says what it
  holds and how it is run, and it takes its subject as a parameter, so that a hand-made change to a scratch copy must
  fail it. A new check ships with accept and reject cases.
- Build trees are `build/<kind>-<os>-<arch>`. A directory whose name starts with `build` anywhere else is ignored by the
  projects that take build-tools (their `.gitignore` has `build*`), so nothing that a project copies is named that way.
