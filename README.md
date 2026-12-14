# build-tools

CMake modules and check scripts for C++ projects that hold their builds to strict, self-testing gates. A project takes a
tagged release as a copy in its own tree, so that a fix is made here once and reaches the project when it moves its pin.

CMake 4.0 or later.

## What is here

| File | What it does |
|---|---|
| `modules/build_tools_target_options.cmake` | `build_tools_add_target_options()`: compile and link options given to targets rather than directories, which CMake 4.5 asks for |
| `modules/build_tools_sanitizers.cmake` | `build_tools_get_sanitizer_flags()`: the compile and link options of a sanitizer mode, `asan` or `tsan` |
| `modules/build_tools_platform.cmake` | `build_tools_guard_tree()`: before `project()`, refuses a build tree whose name or record says another platform than the host's, or that is named for a sanitizer it is not configured for, and records the host's platform in a tree that it accepts |
| `modules/build_tools_warnings.cmake` | `build_tools_get_warning_flags()`: the warning flags of a project's own targets, with `-Werror` where the project's option is on |
| `modules/build_tools_copy.cmake` | stops a configure in which a second copy's module is not the first copy's; every module includes it |
| `checks/check_copy.cmake` | a project's copy is what its `MANIFEST` says, offline |
| `checks/check_copy_tag.cmake` | the copy is the tag that its `MANIFEST` names |
| `checks/check_non_target_directives.cmake` | no CMake file calls a command that CMake 4.5 reports as a non-target directive |
| `checks/check_strict_flags.cmake` | the files that state CI's strict configure flags state them as `-Werror=author -Werror=deprecated` |
| `checks/check_cmake_floor.cmake` | every CMake file and the README say the CMake floor that the root `CMakeLists.txt` states |
| `checks/check_claude_md_budget.cmake` | the `CLAUDE.md` files, and the files the root one imports, stay within their limits |
| `checks/check_ci_paths.cmake` | CI's `paths-ignore` entries match files, and none covers a build input or a file a check reads |
| `checks/check_standard_guard.cmake` | each header that a project names refuses, with an `#error`, every C++ standard before the one it requires |
| `checks/check_package_version.cmake` | a package's version file answers `find_package` as `SameMajorVersion` does |
| `checks/check_sanitizer_canary.cmake` | a sanitizer tree's canary stops, with the sanitizer's own report in its output |
| `checks/check_sanitizer_coverage.cmake` | every compile unit of a sanitizer tree, and every link line where asked, carries the options of its mode, and none switches the sanitizer off |
| `checks/check_presets.cmake` | `CMakePresets.json` names one build tree for each kind on each platform, in one shape, and the documents name only those trees |
| `checks/check_tree_name.cmake` | the root guards its build trees before `project()`, at the top level only |
| `checks/check_warning_flags.cmake` | every compile unit of a project's tree carries its warning flags, none undoes them, and no dependency's carries them; in a parent's tree, neither the parent's unit nor the project's carries any |
| `checks/check_workflow_options.cmake` | no workflow, nor a local action that one uses, names an option that CI leaves at its default outside a YAML comment; in a run of GitHub Actions, the tree has each such option on |
| `tools/vendor.cmake` | writes a release's copy into a project |

Still to move here: a clang-tidy gate ([build-tools#5](https://github.com/tomlin256/build-tools/issues/5)).

## Taking it

From a checkout of build-tools, write a release into the project:

```bash
cmake -DTAG=v0.5.0 -DDEST=<project>/cmake/shared -P tools/vendor.cmake
```

The copy is the tag's `VERSION`, `LICENSE`, `modules/` and `checks/`, whatever the checkout's working tree holds, with a
`MANIFEST` of the tag, its commit and the SHA-256 of each file. Commit it with the project. A directory whose name starts
with `build` is refused, since projects ignore such directories as build trees.

A `.gitignore` pattern can leave some of the copy's files out of a commit without a word: `build*` matches the modules,
which are named `build_tools_*.cmake`. `vendor.cmake` refuses to write a copy that git would take only in part, and
prints the line that re-includes it.

Two rules go with it:

- **The copy is never edited in place.** A fix is made here and released.
- **A project includes build-tools where it is the top-level project,** and below the top level only where it has something
  to give its own targets there. CMake's function names are global, so a second copy in one configure could replace the
  first's functions without a word: a second copy's module is taken only where it is byte for byte the first's, and
  otherwise the configure stops and names both. Version 0.1.0 refuses every second copy, so where such a project is added
  before the top-level one includes its own copy, the top-level copy has to be 0.1.1 or later.

Include a module from the root `CMakeLists.txt`, and call it:

```cmake
if(PROJECT_IS_TOP_LEVEL)
    include(${CMAKE_CURRENT_SOURCE_DIR}/cmake/shared/modules/build_tools_target_options.cmake)
    build_tools_add_target_options(IN src tests COMPILE -Wall -Wextra)
endif()
```

Run the copy's checks from the project's tests, with the project's own lists as parameters:

```cmake
add_test(NAME test_build_tools_copy
    COMMAND ${CMAKE_COMMAND} -DCOPY_DIR=${PROJECT_SOURCE_DIR}/cmake/shared
        -P ${PROJECT_SOURCE_DIR}/cmake/shared/checks/check_copy.cmake)

add_test(NAME test_non_target_directives
    COMMAND ${CMAKE_COMMAND} -DSOURCE_DIR=${PROJECT_SOURCE_DIR} -DMIN_FILES=3 "-DEXEMPT=cmake/shared"
        -P ${PROJECT_SOURCE_DIR}/cmake/shared/checks/check_non_target_directives.cmake)

add_test(NAME test_strict_flags
    COMMAND ${CMAKE_COMMAND} -DSOURCE_DIR=${PROJECT_SOURCE_DIR} "-DFILES=.github/workflows/ci.yml;README.md"
        -P ${PROJECT_SOURCE_DIR}/cmake/shared/checks/check_strict_flags.cmake)
```

and, in CI, hold the copy to the tag itself:

```bash
cmake -DCOPY_DIR=cmake/shared -DSCRATCH_DIR="$RUNNER_TEMP" -P cmake/shared/checks/check_copy_tag.cmake
```

A project's own scanners read the copy too. Exempt `cmake/shared` where one of them objects to it: build-tools holds
those files to its own rules.

## Moving the pin

```bash
cmake -DTAG=vX.Y.Z -DDEST=<project>/cmake/shared -P <build-tools>/tools/vendor.cmake
```

then the project's full build and tests, and one commit, `build: take build-tools vX.Y.Z`, with the release's notes in
its body. `vendor.cmake` removes the files of the old copy and refuses a directory that holds a file its `MANIFEST` does
not list.

To try an unreleased change in a project, give `TAG` a branch or a commit hash. The copy is then `untagged`, which
`check_copy.cmake` refuses: it can be tried, and not committed green.

## The modules

```
build_tools_add_target_options([IN <directory>...] [COMPILE <option>...] [LINK <option>...])
```

Gives the options, as `PRIVATE` ones, to the targets of the current directory and below, or with `IN` to those of the
named directories and of what they add, less the dependencies that `FetchContent` added there. `COMPILE` goes to
executables and to static, shared, module and object libraries; `LINK` to executables, shared libraries and modules.
Only targets that exist when it is called get them, so call it after the last one is made. The module's header has the
rest.

```
build_tools_get_sanitizer_flags(<compile-out> <link-out> <mode> OPTION_NAME <name>)
```

Sets the two variables to the compile and link options of a sanitizer mode: none for `""` and `OFF`,
AddressSanitizer with UndefinedBehaviorSanitizer for `asan`, and ThreadSanitizer for `tsan`. Any other mode, matched
exactly, stops the configure with a message that names `<name>`, the project's option that holds the mode. A project
gives the lists to its targets with `build_tools_add_target_options`. One that includes the module below the top level
needs its parent's copy of build-tools, where the parent has one, to hold the same module: a copy before v0.3.0 holds
none, and the configure stops and names it. Including the module there only where a mode is set leaves a parent that
sets none unaffected.

```
build_tools_guard_tree(RECORD <cache-entry> [SANITIZE <mode> SANITIZE_OPTION <option>])
```

The guard of a project's build trees, called in its root `CMakeLists.txt` before `project()` and at the top level only,
so that a tree that it refuses is left with no compiler detected and a consumer's tree is the consumer's. A tree is
named `<kind>-<os>-<arch>`, as `release-macos-arm64` or `asan-linux-x86_64`, and kept under `build/`, so that a Mac and
a Linux container that share a checkout each have their own. The guard stops the configure where the tree's name claims
another platform than this host's, where a tree of this host named for `asan` or `tsan` is not configured for that mode,
and where the tree recorded another platform in `<cache-entry>`, an `INTERNAL` entry that the project names; a tree
that it accepts records the host's platform there. `<mode>` is the project's sanitizer option as the cache holds it,
quoted, and `<option>` its name; a project with no sanitizer mode passes neither. The module also has
`build_tools_get_platform(<out> <system-name> <machine>)`, a host's `<os>-<arch>`, and `build_tools_check_tree_name`,
the guard's rules as a function; its header has the rules.

```
build_tools_get_warning_flags(<out> <compiler-id> <as-errors>)
```

Sets `<out>` to the warning flags of a project's own targets: for `GNU`, `Clang` and `AppleClang`, each matched whole,
`-Wall -Wextra -Wpedantic -Werror=deprecated-declarations` in that order, then `-Werror` where `<as-errors>`, the value
of the project's option, is true as `if()` reads it; for any other id, none. An empty id stops the configure: CMake
leaves `CMAKE_CXX_COMPILER_ID` empty before `project()` enables C++, and for a compiler that it cannot identify. A
project includes the module and calls it at the top level only, after `project()`, and gives the list to the targets of
its own directories with `build_tools_add_target_options(IN ...)`; the module's header has an example.

## The checks

Each is run as `cmake -D<name>=<value>... -P <check>`, and its header says what it holds.

| Check | Parameters |
|---|---|
| `check_copy.cmake` | `COPY_DIR`: the copy |
| `check_copy_tag.cmake` | `COPY_DIR`; `SCRATCH_DIR`: where it fetches the tag; `REPOSITORY`: optional, this repository by default. Needs git and the network |
| `check_non_target_directives.cmake` | `SOURCE_DIR`; `MIN_FILES`: the fewest CMake files it must find; `EXEMPT`: optional, a list of files and directories relative to `SOURCE_DIR` that it does not read |
| `check_strict_flags.cmake` | `SOURCE_DIR`; `FILES`: the list of files, relative to `SOURCE_DIR`, that state the flags |
| `check_cmake_floor.cmake` | `SOURCE_DIR`, whose root `CMakeLists.txt` states the floor that every CMake file and `README.md` must say; `EXEMPT`: optional, as above |
| `check_claude_md_budget.cmake` | `SOURCE_DIR`; `ROOT_BYTES`: the root `CLAUDE.md`'s limit in bytes; `FILE_CHARS`: every `CLAUDE.md`'s limit in characters; `IMPORTS` and `IMPORT_BYTES`: optional together, files the root imports and their limit in bytes |
| `check_ci_paths.cmake` | `SOURCE_DIR`; `CHECK_DIRS`: the directories whose scripts name the files the checks read (`${SOURCE_DIR}/<file>`); `READS`: optional, files read that no script names; `INPUTS`: optional, build inputs beyond the CMake files, sources and `.github/`; `LINT_TESTS`: optional, the `-R` of a lint-only workflow, which may ignore what the checks read; `SAME_LISTS`: optional, every workflow's lists the same |
| `check_standard_guard.cmake` | `CXX`: the compiler; `INCLUDE_DIR`; `HEADERS`: globs below it; `STANDARD`: the standard the headers require, which each must refuse below; `WORK_DIR`; `INCLUDE_DIRS`: optional, more include directories |
| `check_package_version.cmake` | `VERSION_FILE`: the `ConfigVersion.cmake` a configure wrote; `PROJECT_VERSION`; `REFUSED`: optional, more requests the file must refuse |
| `check_sanitizer_canary.cmake` | `CANARY`: the canary's full path; `EXPECT`: a regular expression that the sanitizer's report matches and an empty output does not |
| `check_sanitizer_coverage.cmake` | `BUILD_DIR`: the sanitizer tree; `MODE`: `asan` or `tsan`; `MIN_UNITS`: the fewest compile units; `MIN_EXECUTABLES`: optional, the fewest link lines, given for a tree of the Makefiles generator, whose link lines it then reads; `UNITS_FROM`: optional, full paths of directories, each of which must hold a compile unit |
| `check_presets.cmake` | `SOURCE_DIR`; `HOST_SYSTEM_NAME`: `CMAKE_HOST_SYSTEM_NAME`, `Darwin` or `Linux`; `KINDS`: the project's kinds of tree, each `<kind>:<build-type>[:<mode>]`; `SANITIZE_OPTION`: optional, the option that holds the sanitizer mode, needed by a kind with a mode; `DOCS`: optional, documents relative to `SOURCE_DIR` that may name only the presets' trees |
| `check_tree_name.cmake` | `SOURCE_DIR`; `SCRATCH_DIR`: where it configures the root into trees of its own; `GENERATOR`; `RECORD`: the cache entry of the root's guard; `KIND`: the project's own kind of tree, as `debug`; `SANITIZE_OPTION`: optional, as above; `CONFIGURE_ARGS`: optional, what the root needs to configure offline |
| `check_warning_flags.cmake` | `BINARY_DIR`: the tree; `SOURCE_DIR`: the checkout; `COMPILER_ID`: the tree's `CMAKE_CXX_COMPILER_ID`; `MIN_UNITS`: the fewest compile units. Over the project's own tree, `WARNINGS_AS_ERRORS`: `ON` or `OFF`, the option's value as `if()` reads it (an empty value is refused as not set, build-tools#11), and `DIRECTORIES`: directories relative to `SOURCE_DIR` that each hold one of its units; over a parent's tree, `PARENT_UNIT`: a source file of the parent's own, in place of those two |
| `check_workflow_options.cmake` | `SOURCE_DIR`: the checkout; `OPTIONS`: the options that no workflow names; `BINARY_DIR`: optional, the tree of the run, whose cache must hold each option, and hold it on where `GITHUB_ACTIONS` is `true`: options on by default |

A list is one quoted argument, `"-DFILES=a;b"`.

## Versions

While designs are moving in, versions are `0.Y.Z`: a `Y` release may change a function's arguments, a check's parameters
or a message that a project's test matches, and its notes say what a project changes at the pin move. A `Z` release
changes none of them.

## Working on build-tools

```bash
cmake --preset debug-macos-arm64        # -linux-arm64 or -linux-x86_64 on Linux
cmake --build --preset debug-macos-arm64
ctest --preset debug-macos-arm64
```

A tree is `build/<preset>`, and the root's guard refuses one whose name claims another platform than the host's.
Nothing is compiled: the tests are `cmake -P` scripts that configure stub projects, and build-tools' own root in
`test_tree_name`. They need CMake 4.4 or later, and git. They need a C++ compiler too, GCC or Clang: the configure finds
it, `test_target_options`, `test_warnings`, `test_clang_tidy_wiring` and `clang_tidy_gate` configure stub projects with
it, `test_tree_name` configures the root with it, and `test_standard_guard` preprocesses headers with it.

`clang_tidy_gate` runs the clang-tidy gate with a real clang-tidy 23: it configures stub projects with the gate on and
runs their `clang_tidy_` tests, each of which must pass or fail as its stub says, so that a canary that does not bite
fails here. A tree registers it where `BUILD_TOOLS_CLANG_TIDY` names the tool, Homebrew's on the Mac:

```bash
cmake --preset debug-macos-arm64 -DBUILD_TOOLS_CLANG_TIDY="$(brew --prefix llvm)/bin/clang-tidy"
ctest --preset debug-macos-arm64 -R '^clang_tidy_'
```

and `-DBUILD_TOOLS_CLANG_TIDY=clang-tidy-23` in a Linux container, with its preset. The option stays in the tree's
cache, so a full `ctest` runs the gate too, and an empty one, `-DBUILD_TOOLS_CLANG_TIDY=`, leaves it out.
`.github/workflows/clang-tidy.yml` runs it in CI.

The design is [plan shared-build-tooling](docs/plans/shared-build-tooling.md),
[build-tools#1](https://github.com/tomlin256/build-tools/issues/1).

## License

MIT. See [LICENSE](LICENSE).
