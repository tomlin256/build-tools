# The public-text audit: a pre-push check that keeps private names out of public repositories

**Status: done 2026-12-19, with D1 to D4 each (a).**

Closes [build-tools#12](https://github.com/tomlin256/build-tools/issues/12).

A public repository must not publish what belongs to a private one: its names, modules, types or issues. A pre-push
hook holds this. Before a push publishes anything, it audits the files of each pushed commit, the new commit messages
and the message of any annotated tag against a denylist of regular expressions, and refuses the push on a finding. The
checker that does this, a Python script, has so far been kept outside build-tools, and every public checkout's hook
runs it from there. This plan brings it here, so that the public repositories that use it (flywheel-dag, cryptocogs,
build-tools itself and the public forks Rectangle, rbfx and IXWebSocket) take it from one public place, and closes
two gaps on the way. The denylists name what they deny, so they stay private and never enter this repository: the
checker takes them by path.

## Goal

Done means:

1. `tools/check_public_leaks.py`, on Python 3's standard library, audits as the checker does today: `--tree DIR`
   (with `--rev REV`), `--git-range RANGE`, `--pre-push REMOTE` and `--install-hook REPO`; denylist directives
   `@include`, `@exclude` and `@private-repo`; an allowlist of reviewed lines; the bare issue reference rule, which
   `--no-bare-issues` leaves out; and the check, with `--gh`, that a list's private repositories are the owner's.
2. `--denylist` and `--allowlist` are required: build-tools holds no list, so a missing one stops the checker with a
   message that names the option.
3. The pre-push audit reads the name of every ref it pushes, since a branch or tag name is published too.
4. A fork mode, `--upstream REF`: the audit of a pushed commit reads only the lines it adds over its merge base with
   `REF`, and skips the commits that `REF` holds, so that upstream's own text is never audited and every rule still
   holds for the fork's own text.
5. `tests/test_check_public_leaks.py` (`unittest`) covers each of these with fixtures made of made-up names, and ctest
   runs it as `test_check_public_leaks` on the Mac, in `ubuntu-dev` and in CI.
6. Release 1.1.0, and every public checkout's hook runs build-tools' checker.

It never holds, names or describes a denylist's rules, and the checker is not payload: `vendor.cmake` does not copy it
into a project.

## Context — measured 2026-12-19

| Item | Fact |
|---|---|
| build-tools | 1.0.0 at `f1c2577`; tests are `cmake -P` scripts registered in `tests/CMakeLists.txt`; CI runs `ctest` on `ubuntu-latest` and `macos-latest` (`.github/workflows/ci.yml`) |
| Python and pipenv | Mac: Python 3.14.2, pipenv 2025.0.4. `ubuntu-dev`: Python 3.12.3, and neither pipenv nor pipx (`docker exec ubuntu-dev bash -lc 'which python3 pipenv pipx'`) |
| The checker | Standard library only. Its hook bakes absolute paths to a Python interpreter, to the script and to the lists. Its tests of the mechanism use real private names as fixtures, so they cannot be copied here; the tests that read the shipped lists stay with the lists |
| Hooks today | build-tools, cryptocogs, flywheel-dag and Rectangle have one; rbfx and IXWebSocket have none |
| Ref names | The pre-push audit reads files and messages, not the names of the refs it pushes |
| A fork's push | Rectangle's checkout holds upstream's text, which the lists refuse: ordinary words that a private name shares, and upstream's own bare issue references. Its hook audits the whole tree of each pushed commit, so it refuses every push. With a list narrowed for the fork and bare references off, the same tree audits clean |

## Decisions

### D1. Where the lists live: (a) where they are today, outside build-tools

They name private code, so they never come here. (a) They stay where they are, and each hook names them by path; the
tests that read them stay beside them. (b) They move to a private repository of their own. The steps are written to
(a); (b) changes only where the hooks point.

### D2. A fork's upstream text: (a) the fork mode

(a) `--upstream REF`: the fork's own text keeps every rule, and no list needs to know the fork. (b) A list for each
fork, with `@exclude`s for the words its upstream uses, installed with `--no-bare-issues`: no code, but the fork's own
text loses the bare issue reference rule and the excluded words, and each fork needs a list. The steps are written to
(a).

### D3. The language: (a) Python under pipenv

(a) The checker stays Python: a `Pipfile` with no packages and no pinned Python, since the hosts run 3.12 to 3.14, and
ctest runs its tests through `pipenv run`. CI installs pipenv with pipx, and `ubuntu-dev` needs pipenv installed, which
its image does outside this repository. (b) A rewrite as `cmake -P` scripts: rejected, since CMake's regular
expressions have no lookahead, which the lists use.

### D4. Rectangle until the fork mode lands: (a) its pushes wait

(a) Rectangle's pushes wait for Step 3. (b) A list narrowed for it, installed with `--no-bare-issues`, now. The steps
are written to (a). Its first push, the seed of its `own-build` branch, went through on 2026-12-19 at Rob's request,
with its hook pointed at a list narrowed for that one push and put back on the shared list after it.

## Steps

The gate of every step, on the Mac and in `ubuntu-dev`:

```bash
cmake --preset debug-macos-arm64 -Werror=author -Werror=deprecated    # debug-linux-arm64 in ubuntu-dev
cmake --build --preset debug-macos-arm64
ctest --preset debug-macos-arm64
```

### Step 1 — the checker, its tests and the gate

- `tools/check_public_leaks.py`, opening with the project's banner and saying what it does; `--denylist` and
  `--allowlist` required; the hook it writes names build-tools.
- `Pipfile` and `Pipfile.lock`; `test_check_public_leaks` in `tests/CMakeLists.txt`; CI's two legs install pipenv
  with pipx; pipenv in `ubuntu-dev`.
- Unit tests, with made-up lists: `--tree` finds a denied word in a file and passes a clean tree; `--rev` reads a
  commit, not the work tree; `--git-range` reads messages; `@include` adds rules, `@exclude` drops exactly one, and a
  cycle, a missing file, a stale `@exclude` and an empty list each fail naming the list and line; `@private-repo`
  denies the name in its forms, and `no-bare` only its qualified forms; the allowlist suppresses a reviewed line only;
  bare issue references are found, and left out with `--no-bare-issues`; `--pre-push` refuses a denied word in a file,
  a commit message and an annotated tag's message, and passes a clean push and a deletion; the installed hook refuses
  a seeded push end to end in temporary repositories; `--gh` refuses a list whose private repositories differ from
  the owner's; a missing `--denylist` stops naming the option.
- Each public checkout audits, with its own lists, to the same findings as the checker it replaces (compared on the
  Mac; nothing of the findings is recorded here).

**Done when:** the gate passes on the Mac and in `ubuntu-dev`, CI passes on both legs, and the comparison is equal.
Commit `feat: the public-text audit (plan public-text-audit, step 1)`.

As built:

- The configure requires pipenv where the tests are on, and stops naming it when it is missing. `clang-tidy.yml`
  configures with the tests on, so it installs pipenv too, and runs no test of it.
- `ubuntu-dev`'s image has no pipenv yet: the live container got Ubuntu's `pipenv` package by hand, and the image's own
  change is tracked outside this repository.
- `--install-hook` replaces a hook that holds `check_public_leaks.py --install-hook`, which the hooks of the checker it
  replaces hold, so Step 4 reinstalls over them; it still refuses any other hook.
- The tests spell a bare issue reference with a `HASH` constant, so that build-tools' own audit of the test file finds
  none, and every fixture name is made up.
- The comparison, `--tree` on each checkout with its hook's lists and `--git-range HEAD` on build-tools and cryptocogs:
  every exit code and output equal.

### Step 2 — ref names

- `--pre-push` audits the name of each pushed ref.
- Unit tests: a branch and a tag whose name holds a denied word are refused, a clean name passes, and deleting a ref
  publishes nothing.

**Done when:** the gate passes. Commit `feat: the audit reads pushed ref names (plan public-text-audit, step 2)`.

As built: the audit reads the name the remote gets, which is what the push publishes, against the denylist only, as it
reads messages; a ref name cannot hold a space, so the bare issue reference rule would read little but `#N`, which a
branch named for its issue may hold. The tests also cover a push whose local name is denied and whose remote name is
not, and the installed hook refusing a branch.

### Step 3 — the fork mode

- `--upstream REF` for `--pre-push`, `--install-hook` and `--tree --rev`; a `REF` that does not resolve stops the
  checker naming it.
- Unit tests, in temporary repositories with an upstream and a fork: upstream's file with a denied word and a bare
  `#N` passes; the same word in a line the fork adds, in a new file or in an upstream file, is refused; a commit that
  `REF` holds is not read; a merge of upstream adds no finding; the fork's own bare `#N` is refused.

**Done when:** the gate passes, and Rectangle's `own-build` audits clean with `--upstream origin/main` and its lists.
Commit `feat: a fork mode audits only what the fork adds (plan public-text-audit, step 3)`.

As built:

- A pushed commit's lines are those `git diff --unified=0` gives as added over its merge base with `REF`, with renames
  off, so a renamed file is read whole; a changed line is read whole; a commit with no merge base is read whole.
- `--upstream` with `--git-range`, or with `--tree` and no `--rev`, is a usage error. The hook names `REF`, not the
  commit it names at install, and the install refuses a `REF` that names no commit.
- An annotated tag's message is read in the fork mode too: a fork's own tag can stand on a commit its upstream holds.
- The tests add: a line inserted above upstream's text is read alone, a rename is read whole, the allowlist applies,
  `--tree --rev` in a subdirectory, and the installed hook end to end.
- Rectangle's `own-build`: `--tree . --rev own-build --upstream origin/main` and a simulated `--pre-push` of its
  unpushed commit, with its hook's lists, are both clean; the same push without `--upstream` has findings.

### Step 4 — release 1.1.0 and the cut-over

- `VERSION` 1.1.0, gated on the Mac and in `ubuntu-dev`, an annotated tag and a GitHub Release.
- Every public checkout's hook reinstalled from build-tools: flywheel-dag, cryptocogs and build-tools as today;
  Rectangle, rbfx and IXWebSocket with `--upstream`. The checker it replaces is retired, and the private documents that
  name it point here, outside this repository.

**Done when:** each hook names build-tools' checker and passes on its checkout's refs, and Rectangle's next push goes
through. Commit `chore: release 1.1.0 (plan public-text-audit, step 4)`.

As built: the release gate passed on the Mac (Homebrew's clang-tidy 23) and in `ubuntu-dev` (`clang-tidy-23`), 38 tests
each with `clang_tidy_gate`.

### Step 5 — docs and close

- README: the checker in "What is here", and a section on the audit: what it reads, the list format, installing the
  hook, auditing issue and comment text with `--tree`, and the fork mode.
- CLAUDE.md: build-tools never holds a list, and the tests' fixtures use made-up names.
- The Outcome filled in, and the issue closed after its closing comment.

**Done when:** `test_claude_md_budget` passes and the issue is closed. Commit
`docs: the public-text audit (plan public-text-audit, step 5)`.

As built: the README and CLAUDE.md changes land before Step 4's release, so that the tag carries them; the Outcome and
the close follow the release.

## Self-review

### Assumptions

- The checker runs unchanged on Python 3.12 (`ubuntu-dev`) as it does on 3.14 (the Mac); Step 1 measures it.
- The runner images have pipx; Step 1's CI run measures it.
- A hook that bakes the path of build-tools' pipenv interpreter keeps working until that environment is recreated, as
  the hooks do today.

### Risks

- Publishing the checker shows how the audit works, not what it denies. A list never enters the repository, and
  build-tools' own hook audits each push of the fixtures with the private lists, so a real name in a fixture is refused.
- Rewriting the fixtures can drop a case: each test keeps its cases one for one, and Step 1's comparison on real
  checkouts catches a mechanism that drifted.
- A wrong `REF` makes the fork mode read too little. The hook names `REF`, and a `REF` that does not resolve stops it.
- Rectangle's pushes wait for Step 3 (D4).

### Not doing

- Any list, its rules or its tests.
- A check that a project takes as payload.
- Auditing text that never passes through a push (issues, comments, release notes): `--tree` on a scratch directory
  stays the way to audit it.

## Outcome

- Steps 1 to 3 landed as planned, with the additions each step's "As built" lists; the suite has 109 tests, all on
  made-up names, and passes on the Mac (Python 3.14) and in `ubuntu-dev` (Python 3.12). CI passed on both legs for every
  commit.
- 1.1.0 is released, gated on both hosts with `clang_tidy_gate`; its tag's runs of both workflows were started on the
  tag as the repository's release rule asks.
- The hooks of build-tools, cryptocogs and flywheel-dag run build-tools' checker with the lists and flags they had, and
  each passes on its checkout's branch. Rectangle's and IXWebSocket's run it in the fork mode, against `origin/main`
  and `upstream/master` (an `upstream` remote, added for it), and pass. Rectangle's next push was not made here: its
  hook passes a simulated push of its unpushed commit, which the old hook refused.
- Not done here, and tracked outside this repository, since each is a change elsewhere: rbfx's hook, which waits on a
  decision about its own published text; retiring the checker this one replaces and pointing the documents that name
  it here; and pipenv in `ubuntu-dev`'s image, which the live container has by hand.
