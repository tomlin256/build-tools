# check_clang_tidy_workflow_fixtures.cmake — test_clang_tidy_workflow_fixtures: checks/check_clang_tidy_workflow.cmake accepts
# clang-tidy workflows of two legs and of one in the layout that it holds, and refuses each one that breaks a rule, naming what is
# wrong.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_clang_tidy_workflow_fixtures.cmake
#
# It writes checkouts under SCRATCH_DIR, each a .github/workflows/clang-tidy.yml and a CMakePresets.json, and runs
# SOURCE_DIR/checks/check_clang_tidy_workflow.cmake over each with the parameters of its shape. The two shapes are build-tools' own
# text: an Ubuntu and a macOS leg with the strict configure flags, as flywheel-dag runs, and one Ubuntu leg that turns a project's
# benchmarks on, as cryptocogs runs in this layout. Each case changes one of them, and a change is made only where the text that it
# replaces is there once.
#
# What it holds:
#
#   - accepted: each shape, whose comments break every rule, and which between them write each variable of the env in its three
#     forms and turn the gate on with the value or the whole argument quoted; the first with LEGS in the other order, with its
#     configure split over lines that end in \, in a workflow that breaks its lines with CRLF and in one that breaks them with a
#     CR alone, and with no CONFIGURE_WITH; a cmake command in each mode that does not configure; Homebrew's tool and the gate
#     written without quotes; the gate typed :FILEPATH, and typed :STRING in two words; a run whose $(...), unquoted, holds a
#     pipe; a --preset in quotes, and one after an =; command -v, which runs nothing; an install step's if: in ${{ }} with a
#     comment after it; an exec that only redirects the shell's output; test presets that inherit noTestsAction error through a
#     chain of two, and from the second of two parents; a test preset without a name before the others; a test preset that ignores
#     a run of no tests, where the run says --no-tests=error; a matrix whose items sit at its include:'s column with keys of their
#     own, and a step's with: below it;
#   - refused, each named: a major written as clang-tidy-<n>, as clang-tidy <n> in a step's name, and in apt.llvm.org's
#     repository; LLVM_MAJOR other than MAJOR, on no line, on two and not a number; no apt source line; no apt-get install of the
#     tool, and one of the package with a suffix; an apt leg's tool with a suffix, with a prefix and with no major, and none
#     written; a Homebrew leg's tool other than Homebrew's llvm, and none at all; a write of a tool besides the two; CLANG_TIDY
#     set other than in $GITHUB_ENV, exported, written in single quotes, with printf, with printf and one argument, and with tee,
#     written with a ${{ }} that holds a }, and set by a step's env:; an apt install step with if: false, and a Homebrew one that
#     runs on Linux;
#   - refused, each named: a configure without the option, with the option set to another tool, and without an argument of
#     CONFIGURE_WITH, in each shape; a second configure without the option, and one without an argument of CONFIGURE_WITH; a
#     configure carried on by a \ to an empty line, which ends it; no configure; a configure that sets a variable of
#     CONFIGURE_WITH again, that sets the option again, empty and typed, that unsets the option, that unsets a variable of
#     CONFIGURE_WITH with a pattern, with -Wno-dev, and with -C; the gate in a YAML comment and in a shell comment; a configure
#     without the gate after each word that can come before a program, and after an option of one, and an option that takes a
#     word: sudo, sudo -E, sudo -u, env with a variable and env -u, command, exec, time, and time by its path with -p;
#   - refused, each named: a ctest without -R '^clang_tidy_', one whose one -R selects one clang_tidy_ test, one with -E
#     '^clang_tidy_' in its place, and one without it after && on its line; only -N runs and only --show-only runs; a piped run,
#     one of ctest by its path, and one piped on its next line; no ctest; a run that selects with each selector besides the one
#     -R, and with a second -R; a run with each word with which ctest runs no test; a run with each word that names another tree
#     or presets, sets what an empty selection does, --no-tests error in two words among them, or forwards arguments to every
#     test; a run without --preset, and one of another preset; CTEST_NO_TESTS_ACTION in the env; a run followed by && and a line,
#     in the background with & before a wait on its next line and before one on its line, followed by ||, and piped with |&; a run
#     after &&, and after ||; a piped run past a # inside a word; a run after exit, and after an exec of a program; a piped run
#     after env, command, exec, sudo -u and time; a test preset that sets noTestsAction to ignore over a base that sets error, one
#     whose first parent sets ignore over a second that sets error, and chains in which no preset sets it; --no-tests=error on the
#     ctest that lists the tests alone, and on one run of two; a chain of inherits that comes back to a preset, and one with a
#     preset that CMakePresets.json does not hold;
#   - refused, each named: continue-on-error, || true and || :; an if: on the job, if: false on the configure step, and an if: on
#     the step that runs ctest; shell: sh, bash {0}, bash -l {0} and pwsh; set +e, set +o errexit, set -x +e and set +eu, shopt -u
#     -o errexit, and a trap; a run inside if, while, for, case, a group in { }, a subshell, a function, one declared with the
#     keyword function, and a here-document; a run: > block, a plain run: value continued on its next line, a run only in an env:
#     block scalar, and a run: value in quotes and one that is an alias;
#   - refused, each named: a leg missing, one too many, and one twice; a runner paired with another leg's preset; a matrix with
#     more os: lines than preset: lines; a job that does not run on the matrix's os; a matrix with exclude:, with a key whose
#     values it crosses with the others', with os: besides include:, and one written on its key's line; a second job whose matrix,
#     at another column, has a key besides include:; a preset that is no test preset, and one that is no configure preset; no
#     CMakePresets.json; a --preset that is not the matrix's; no --preset; every problem of a workflow in one run;
#   - the parameters: no SOURCE_DIR, no WORKFLOW, one that is not there and an absolute one, no OPTION_NAME and one that is no
#     name, no MAJOR and one that is no number, no LEGS, a leg that is not <runner>:<preset>, one on a runner of no kind that the
#     check knows, one named twice, and a CONFIGURE_WITH argument with a space, each refused, naming it.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the check and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_clang_tidy_workflow_fixtures.cmake")
    endif()
endforeach()
set(script "${SOURCE_DIR}/checks/check_clang_tidy_workflow.cmake")
if(NOT EXISTS "${script}")
    message(FATAL_ERROR "test_clang_tidy_workflow_fixtures: ${script} does not exist")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${SCRATCH_DIR}/run-${suffix}")
set(failures "")
set(cases 0)

# ── the shapes ───────────────────────────────────────────────────────────────
set(two_workflow [=[
# clang-tidy over the project's own sources, in a workflow of its own: each leg configures a tree with the gate on and runs the
# tests whose names begin clang_tidy_. Nothing is built, since clang-tidy reads the tree's compile database.
#
# The LLVM major is written once, in the env below. The same on a laptop, with the tool on the path:
#   cmake --preset relwithdebinfo-macos-arm64 -DSTUB_CLANG_TIDY=clang-tidy-23
#   ctest --preset relwithdebinfo-macos-arm64 -j8 | tail -1 || true
# continue-on-error is never set here.
name: clang-tidy

on:
  push:
    branches: [ "main" ]
    paths-ignore:
      - 'docs/**'
  pull_request:
    branches: [ "main" ]
    paths-ignore:
      - 'docs/**'
  workflow_dispatch:

permissions:
  contents: read

env:
  # The tool's LLVM major: the apt source, the package and the tool say $LLVM_MAJOR.
  LLVM_MAJOR: "23"

jobs:
  clang-tidy:
    strategy:
      fail-fast: false
      matrix:
        # - os: windows-latest
        include:
          - os: ubuntu-latest
            preset: relwithdebinfo-linux-x86_64
          - os: macos-latest
            preset: relwithdebinfo-macos-arm64
    runs-on: ${{ matrix.os }}
    timeout-minutes: 30
    # continue-on-error is not set, so that a red run fails the job.

    steps:
    - uses: actions/checkout@v6

    # The key is checked against its fingerprint before apt trusts it.
    - name: Install clang-tidy ${{ env.LLVM_MAJOR }} (Ubuntu)
      if: runner.os == 'Linux'
      run: |
        . /etc/os-release
        curl -fsSL -o "$RUNNER_TEMP/llvm.asc" https://apt.llvm.org/llvm-snapshot.gpg.key
        found=$(gpg --show-keys --with-colons "$RUNNER_TEMP/llvm.asc" | awk -F: '/^fpr/ { print $10; exit }')
        test "$found" = 6084F3CF814B57C1CF12EFD515CF4D18AF4F7421 || { echo "the key is $found" >&2; exit 1; }
        sudo install -D -m 0644 "$RUNNER_TEMP/llvm.asc" /etc/apt/keyrings/apt.llvm.org.asc
        echo "deb [signed-by=/etc/apt/keyrings/apt.llvm.org.asc] https://apt.llvm.org/$VERSION_CODENAME/ llvm-toolchain-$VERSION_CODENAME-$LLVM_MAJOR main" | sudo tee /etc/apt/sources.list.d/llvm.list
        sudo apt-get update
        sudo apt-get install -y --no-install-recommends "clang-tidy-$LLVM_MAJOR"
        echo "CLANG_TIDY=clang-tidy-$LLVM_MAJOR" >> "$GITHUB_ENV"

    # Homebrew's llvm is keg-only, so the tool is found by its prefix.
    - name: Install clang-tidy (macOS)
      if: runner.os == 'macOS'
      run: |
        brew install llvm
        echo "CLANG_TIDY=$(brew --prefix llvm)/bin/clang-tidy" >> "$GITHUB_ENV"

    - name: Tool versions
      run: |
        cmake --version | head -1
        "$CLANG_TIDY" --version | head -1

    # The strict flags make a CMake author warning or deprecation fail the configure.
    - name: Configure
      run: cmake --preset ${{ matrix.preset }} -Werror=author -Werror=deprecated -DSTUB_CLANG_TIDY="$CLANG_TIDY"

    # The first ctest prints how many tests the run is, and the second runs them.
    - name: clang-tidy
      run: |
        # Not ctest --preset relwithdebinfo-linux-x86_64 -R '^clang_tidy_' | tee ctest.log || true, which passes by failing.
        cores=$(getconf _NPROCESSORS_ONLN)
        ctest --preset ${{ matrix.preset }} -N -R '^clang_tidy_' | tail -1
        ctest --preset ${{ matrix.preset }} -R '^clang_tidy_' -j "$cores"
]=])
set(two_presets [=[
{
  "version": 6,
  "configurePresets": [
    { "name": "base", "hidden": true, "binaryDir": "${sourceDir}/build/${presetName}" },
    { "name": "relwithdebinfo-linux-x86_64", "inherits": "base" },
    { "name": "relwithdebinfo-macos-arm64", "inherits": "base" }
  ],
  "testPresets": [
    { "name": "base", "hidden": true, "execution": { "timeout": 120, "noTestsAction": "error" } },
    { "name": "linux-x86_64", "hidden": true, "inherits": "base" },
    { "name": "macos-arm64", "hidden": true, "inherits": "base" },
    { "name": "relwithdebinfo-linux-x86_64", "inherits": "linux-x86_64", "configurePreset": "relwithdebinfo-linux-x86_64" },
    { "name": "relwithdebinfo-macos-arm64", "inherits": "macos-arm64", "configurePreset": "relwithdebinfo-macos-arm64" }
  ]
}
]=])
set(two_legs "ubuntu-latest:relwithdebinfo-linux-x86_64;macos-latest:relwithdebinfo-macos-arm64")
set(two_with "-Werror=author;-Werror=deprecated")

set(one_workflow [=[
# clang-tidy over the project's own sources, as a job of its own. The benchmarks are on, so that their units are held too: a tree
# without them does not compile them. The same in a container:
#   cmake --preset debug-linux-x86_64 -DLIB_CLANG_TIDY=clang-tidy-23
#   ctest --preset debug-linux-x86_64 -R '^clang_tidy_' -j4 | tee ctest.log
name: clang-tidy

on:
  push:
    branches: [ "main" ]
  pull_request:
    branches: [ "main" ]
  workflow_dispatch:

permissions:
  contents: read

env:
  LLVM_MAJOR: '23'

jobs:
  clang-tidy:
    strategy:
      matrix:
        include:
          - os: ubuntu-latest
            preset: debug-linux-x86_64
    runs-on: ${{ matrix.os }}
    timeout-minutes: 15

    steps:
    - uses: actions/checkout@v6

    - name: Add apt.llvm.org
      run: |
        . /etc/os-release
        curl -fsSL -o "$RUNNER_TEMP/llvm.asc" https://apt.llvm.org/llvm-snapshot.gpg.key
        sudo install -D -m 0644 "$RUNNER_TEMP/llvm.asc" /etc/apt/keyrings/apt.llvm.org.asc
        echo "deb [signed-by=/etc/apt/keyrings/apt.llvm.org.asc] https://apt.llvm.org/${VERSION_CODENAME}/ llvm-toolchain-${VERSION_CODENAME}-${LLVM_MAJOR} main" | sudo tee /etc/apt/sources.list.d/llvm.list

    # One apt-get update for both sources.
    - name: Install dependencies and clang-tidy
      run: |
        sudo apt-get update
        sudo apt-get install -y libssl-dev zlib1g-dev
        sudo apt-get install -y --no-install-recommends "clang-tidy-${{ env.LLVM_MAJOR }}"
        echo "CLANG_TIDY=clang-tidy-${LLVM_MAJOR}" >> "$GITHUB_ENV"

    - name: Tool versions
      run: |
        cmake --version | head -1
        c++ --version | head -1
        "$CLANG_TIDY" --version | head -2

    - name: Configure CMake
      run: cmake --preset ${{ matrix.preset }} -DLIB_BUILD_BENCHMARKS=ON "-DLIB_CLANG_TIDY=$CLANG_TIDY"

    - name: clang-tidy
      run: |
        echo "runner cores: $(nproc)"
        ctest --preset ${{ matrix.preset }} -N -R '^clang_tidy_' | tail -1
        time ctest --preset ${{ matrix.preset }} -R '^clang_tidy_' -j "$(nproc)"
]=])
set(one_presets [=[
{
  "version": 3,
  "configurePresets": [
    { "name": "debug-linux-x86_64", "binaryDir": "${sourceDir}/build/${presetName}",
      "cacheVariables": { "CMAKE_BUILD_TYPE": "Debug" } }
  ],
  "buildPresets": [ { "name": "debug-linux-x86_64", "configurePreset": "debug-linux-x86_64" } ],
  "testPresets": [
    { "name": "output", "hidden": true, "output": { "outputOnFailure": true } },
    { "name": "base", "hidden": true, "execution": { "noTestsAction": "error" } },
    { "name": "debug-linux-x86_64", "inherits": ["output", "base"], "configurePreset": "debug-linux-x86_64" }
  ]
}
]=])
set(one_legs "ubuntu-latest:debug-linux-x86_64")
set(one_with "-DLIB_BUILD_BENCHMARKS=ON")

set(workflow .github/workflows/clang-tidy.yml)

# put(<dir> <path> <text>): writes <text> to <dir>/<path>.
function(put dir path text)
    file(WRITE "${dir}/${path}" "${text}")
endfunction()

# edit(<dir> <path> <old> <new>): <new> in place of <old>, which <dir>/<path> must hold once.
function(edit dir path old new)
    file(READ "${dir}/${path}" text)
    string(FIND "${text}" "${old}" first)
    string(FIND "${text}" "${old}" last REVERSE)
    if(first EQUAL -1 OR NOT first EQUAL last)
        message(FATAL_ERROR "test_clang_tidy_workflow_fixtures: ${dir}/${path} does not hold this once:\n${old}")
    endif()
    string(REPLACE "${old}" "${new}" text "${text}")
    file(WRITE "${dir}/${path}" "${text}")
endfunction()

# two(<name>) and one(<name>): a checkout of the shape, in a directory of its own under the run's, whose path they set in <name>.
function(two name)
    set(dir "${scratch}/${name}")
    put("${dir}" "${workflow}" "${two_workflow}")
    put("${dir}" CMakePresets.json "${two_presets}")
    set(${name} "${dir}" PARENT_SCOPE)
endfunction()
function(one name)
    set(dir "${scratch}/${name}")
    put("${dir}" "${workflow}" "${one_workflow}")
    put("${dir}" CMakePresets.json "${one_presets}")
    set(${name} "${dir}" PARENT_SCOPE)
endfunction()

# ── running the check ────────────────────────────────────────────────────────
# run(<first> <last>): the check with the arguments ARGV<first> to ARGV<last> of the function that calls it, each passed as one, a
# list among them. Sets r_rc and r_text, the output and the error output with each run of white space as one space, in the scope of
# that function.
macro(run first last)
    set(r_arguments "")
    if(${last} GREATER_EQUAL ${first})
        foreach(r_i RANGE ${first} ${last})
            string(REPLACE ";" "\\;" r_argument "${ARGV${r_i}}")
            list(APPEND r_arguments "${r_argument}")
        endforeach()
    endif()
    execute_process(COMMAND "${CMAKE_COMMAND}" ${r_arguments} -P "${script}"
        RESULT_VARIABLE r_rc OUTPUT_VARIABLE r_out ERROR_VARIABLE r_err)
    string(REGEX REPLACE "[ \t\r\n]+" " " r_text "${r_out} ${r_err}")
endmacro()

# expect_pass(<label> <arguments>...) and expect_fail(<label> <needles> <arguments>...): <needles> is a list, each of which the
# refusal must say.
function(expect_pass label)
    math(EXPR last "${ARGC} - 1")
    run(1 ${last})
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(NOT r_rc EQUAL 0)
        set(failures "${failures}\n  ${label}: refused, want a pass: ${r_text}" PARENT_SCOPE)
    elseif(NOT r_text MATCHES "the clang-tidy workflow runs LLVM [0-9]+ on [0-9]+ legs? ")
        set(failures "${failures}\n  ${label}: passed without its status line: ${r_text}" PARENT_SCOPE)
    endif()
endfunction()
function(expect_fail label needles)
    math(EXPR last "${ARGC} - 1")
    run(2 ${last})
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(r_rc EQUAL 0)
        set(failures "${failures}\n  ${label}: passed, want a refusal: ${r_text}" PARENT_SCOPE)
        return()
    endif()
    foreach(needle IN LISTS needles)
        string(FIND "${r_text}" "${needle}" at)
        if(at EQUAL -1)
            set(failures "${failures}\n  ${label}: the refusal does not say '${needle}': ${r_text}" PARENT_SCOPE)
        endif()
    endforeach()
endfunction()

# check_two(<label> <dir> [<needles>]) and check_one(...): the check over a checkout with its shape's parameters. It passes where no
# needles are given.
function(check_two label dir)
    set(fixed "-DSOURCE_DIR=${dir}" "-DWORKFLOW=${workflow}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23)
    if(ARGC GREATER 2)
        expect_fail("${label}" "${ARGV2}" ${fixed} "-DLEGS=${two_legs}" "-DCONFIGURE_WITH=${two_with}")
    else()
        expect_pass("${label}" ${fixed} "-DLEGS=${two_legs}" "-DCONFIGURE_WITH=${two_with}")
    endif()
    set(cases ${cases} PARENT_SCOPE)
    set(failures "${failures}" PARENT_SCOPE)
endfunction()
function(check_one label dir)
    set(fixed "-DSOURCE_DIR=${dir}" "-DWORKFLOW=${workflow}" -DOPTION_NAME=LIB_CLANG_TIDY -DMAJOR=23)
    if(ARGC GREATER 2)
        expect_fail("${label}" "${ARGV2}" ${fixed} "-DLEGS=${one_legs}" "-DCONFIGURE_WITH=${one_with}")
    else()
        expect_pass("${label}" ${fixed} "-DLEGS=${one_legs}" "-DCONFIGURE_WITH=${one_with}")
    endif()
    set(cases ${cases} PARENT_SCOPE)
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

# two_edited(<name> <label> <old> <new> [<needles>]) and one_edited(...): the check over a checkout of the shape in a directory
# named <name>, whose workflow has <new> in place of <old>. It passes where no needles are given.
function(two_edited name label old new)
    two(${name})
    edit("${${name}}" "${workflow}" "${old}" "${new}")
    if(ARGC GREATER 4)
        check_two("${label}" "${${name}}" "${ARGV4}")
    else()
        check_two("${label}" "${${name}}")
    endif()
    set(cases ${cases} PARENT_SCOPE)
    set(failures "${failures}" PARENT_SCOPE)
endfunction()
function(one_edited name label old new)
    one(${name})
    edit("${${name}}" "${workflow}" "${old}" "${new}")
    if(ARGC GREATER 4)
        check_one("${label}" "${${name}}" "${ARGV4}")
    else()
        check_one("${label}" "${${name}}")
    endif()
    set(cases ${cases} PARENT_SCOPE)
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

set(configure_line [=[
      run: cmake --preset ${{ matrix.preset }} -Werror=author -Werror=deprecated -DSTUB_CLANG_TIDY="$CLANG_TIDY"
]=])
set(run_line [=[
        ctest --preset ${{ matrix.preset }} -R '^clang_tidy_' -j "$cores"
]=])
set(list_line [=[
        ctest --preset ${{ matrix.preset }} -N -R '^clang_tidy_' | tail -1
]=])
set(brew_step [=[
    # Homebrew's llvm is keg-only, so the tool is found by its prefix.
    - name: Install clang-tidy (macOS)
      if: runner.os == 'macOS'
      run: |
        brew install llvm
        echo "CLANG_TIDY=$(brew --prefix llvm)/bin/clang-tidy" >> "$GITHUB_ENV"
]=])
set(macos_leg [=[
          - os: macos-latest
            preset: relwithdebinfo-macos-arm64
]=])
set(apt_write [=[echo "CLANG_TIDY=clang-tidy-$LLVM_MAJOR" >> "$GITHUB_ENV"]=])
set(apt_source_line [=[
        echo "deb [signed-by=/etc/apt/keyrings/apt.llvm.org.asc] https://apt.llvm.org/$VERSION_CODENAME/ llvm-toolchain-$VERSION_CODENAME-$LLVM_MAJOR main" | sudo tee /etc/apt/sources.list.d/llvm.list
]=])
set(literal "names the tool with a literal major, where it must say clang-tidy-$LLVM_MAJOR or leave the major out")
set(apt_tool_missing "no line writes CLANG_TIDY=clang-tidy-$LLVM_MAJOR to $GITHUB_ENV, the tool of the apt legs")
set(brew_tool_missing "no line writes CLANG_TIDY=$(brew --prefix llvm)/bin/clang-tidy to $GITHUB_ENV, the tool of the Homebrew legs")
set(no_gate "a configure does not turn the gate on with -DSTUB_CLANG_TIDY=\"$CLANG_TIDY\"")
set(lists_only "every ctest command only lists tests or runs none")
set(piped_run "a run of the tests is piped, and a pipe's status is its last command's")
set(selects_besides "a ctest command selects or leaves out tests besides -R '^clang_tidy_', with")
set(step_if "a step that configures or runs ctest has an if:, which can skip it")
set(compound "a compound command or a here-document, inside which a line that this check reads as a run may never run")
set(env_named "a command names $GITHUB_ENV other than as echo \"<NAME>=<value>\" >> \"$GITHUB_ENV\"")
set(version_line "        cmake --version | head -1\n")

# ── accepted ─────────────────────────────────────────────────────────────────
two(accept_two)
check_two("an Ubuntu and a macOS leg with the strict flags" "${accept_two}")
one(accept_one)
check_one("one Ubuntu leg with the benchmarks on" "${accept_one}")

expect_pass("LEGS in the other order" "-DSOURCE_DIR=${accept_two}" "-DWORKFLOW=${workflow}" -DOPTION_NAME=STUB_CLANG_TIDY
            -DMAJOR=23 "-DLEGS=macos-latest:relwithdebinfo-macos-arm64;ubuntu-latest:relwithdebinfo-linux-x86_64"
            "-DCONFIGURE_WITH=${two_with}")
expect_pass("no CONFIGURE_WITH" "-DSOURCE_DIR=${accept_two}" "-DWORKFLOW=${workflow}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23
            "-DLEGS=${two_legs}")

two(continued)
edit("${continued}" "${workflow}" "${configure_line}" [=[
      run: |
        cmake --preset ${{ matrix.preset }} \
          -Werror=author -Werror=deprecated \
          -DSTUB_CLANG_TIDY="$CLANG_TIDY"
]=])
check_two("a configure split over lines that end in \\" "${continued}")

# YAML reads a CRLF and a CR alone as a line break, and gives bash a line feed for each, so that the split configure is read
# whole.
file(READ "${continued}/${workflow}" continued_text)
two(crlf)
string(REPLACE "\n" "\r\n" crlf_text "${continued_text}")
put("${crlf}" "${workflow}" "${crlf_text}")
check_two("a split configure in a workflow that breaks its lines with CRLF" "${crlf}")
two(lone_cr)
string(REPLACE "\n" "\r" cr_text "${continued_text}")
put("${lone_cr}" "${workflow}" "${cr_text}")
check_two("a split configure in a workflow that breaks its lines with a CR alone" "${lone_cr}")
# bash ends a command that a \ carries on to an empty line there, and runs the next line as a command of its own.
two(blank_continued)
edit("${blank_continued}" "${workflow}" "${configure_line}" [=[
      run: |
        cmake --preset ${{ matrix.preset }} -Werror=author -Werror=deprecated \

          -DSTUB_CLANG_TIDY="$CLANG_TIDY"
]=])
check_two("a configure carried on by a \\ to an empty line, which ends it" "${blank_continued}" "${no_gate}")

# A cmake command in each mode that does not configure: none of them turns the gate on, and none has to.
two_edited(modes "a cmake command in each mode that does not configure" "${version_line}" [=[
        cmake --version | head -1
        cmake --build --preset ${{ matrix.preset }} --target help
        cmake --install build/tree --prefix "$RUNNER_TEMP/stage"
        cmake --open build/tree
        cmake -E echo "cmake runs a command"
        cmake -P cmake/print_version.cmake
        cmake --find-package -DNAME=Threads -DCOMPILER_ID=GNU -DLANGUAGE=CXX -DMODE=EXIST
        cmake --system-information info.txt
        cmake --list-presets=all
        cmake --help-command add_test
        cmake --help
]=])
two(unquoted)
edit("${unquoted}" "${workflow}" [=[echo "CLANG_TIDY=$(brew --prefix llvm)/bin/clang-tidy" >> "$GITHUB_ENV"]=]
                                 [=[echo CLANG_TIDY=$(brew --prefix llvm)/bin/clang-tidy >> $GITHUB_ENV]=])
edit("${unquoted}" "${workflow}" [=[-DSTUB_CLANG_TIDY="$CLANG_TIDY"]=] [=[-DSTUB_CLANG_TIDY=${{ env.CLANG_TIDY }}]=])
check_two("Homebrew's tool and the gate written without quotes" "${unquoted}")
two_edited(typed "the gate typed :FILEPATH" [=[-DSTUB_CLANG_TIDY="$CLANG_TIDY"]=] [=[-DSTUB_CLANG_TIDY:FILEPATH="$CLANG_TIDY"]=])
one_edited(typed_apart "the gate typed :STRING, in two words" [=["-DLIB_CLANG_TIDY=$CLANG_TIDY"]=]
           [=[-D LIB_CLANG_TIDY:STRING="${CLANG_TIDY}"]=])
one_edited(pipe_inside "a run whose $(...), unquoted, holds a pipe" [=[-j "$(nproc)"]=] [=[-j $(nproc | head -1)]=])
two(preset_spellings)
edit("${preset_spellings}" "${workflow}" "${configure_line}" [=[
      run: cmake --preset "${{ matrix.preset }}" -Werror=author -Werror=deprecated -DSTUB_CLANG_TIDY="$CLANG_TIDY"
]=])
edit("${preset_spellings}" "${workflow}" "${run_line}" [=[
        ctest --preset=${{ matrix.preset }} -R '^clang_tidy_' -j "$cores"
]=])
check_two("a --preset in quotes, and one after an =" "${preset_spellings}")
two_edited(command_v "command -v, which runs nothing" "${version_line}" "        command -v cmake ctest\n${version_line}")
two_edited(if_expression "an install step's if: in \${{ }}, with a comment" "      if: runner.os == 'Linux'\n"
           "      if: \${{ runner.os == 'Linux' }} # the apt leg\n")
# An exec with no program, which only redirects the shell's output, after which the shell runs on.
two_edited(exec_redirect "an exec that only redirects" "${list_line}" "        exec > >(tee \"$RUNNER_TEMP/clang-tidy.log\") 2>&1
        exec 3> \"$RUNNER_TEMP/fd3.log\"
${list_line}")

# ── refused: the major ───────────────────────────────────────────────────────
two(literal_tool)
edit("${literal_tool}" "${workflow}" [=["$CLANG_TIDY" --version | head -1]=] "clang-tidy-23 --version | head -1")
check_two("a major written as clang-tidy-<n>" "${literal_tool}" "${literal}:;clang-tidy-23 --version | head -1")
two(literal_name)
edit("${literal_name}" "${workflow}" "Install clang-tidy \${{ env.LLVM_MAJOR }} (Ubuntu)" "Install clang-tidy 23 (Ubuntu)")
check_two("a major written as clang-tidy <n> in a step's name" "${literal_name}" "${literal}:;- name: Install clang-tidy 23 (Ubuntu)")
two(literal_source)
edit("${literal_source}" "${workflow}" "llvm-toolchain-$VERSION_CODENAME-$LLVM_MAJOR main" "llvm-toolchain-$VERSION_CODENAME-23 main")
check_two("a major written in apt.llvm.org's repository" "${literal_source}"
          "names apt.llvm.org's repository with a literal major, where it must say llvm-toolchain-<codename>-$LLVM_MAJOR:;no line adds apt.llvm.org's source")

two(other_major)
edit("${other_major}" "${workflow}" "LLVM_MAJOR: \"23\"" "LLVM_MAJOR: \"22\"")
check_two("LLVM_MAJOR other than MAJOR" "${other_major}" "LLVM_MAJOR is 22 and MAJOR is 23")
two(no_major)
edit("${no_major}" "${workflow}" "  LLVM_MAJOR: \"23\"\n" "")
check_two("LLVM_MAJOR on no line" "${no_major}" "LLVM_MAJOR is set on 0 lines of the workflow")
two(two_majors)
edit("${two_majors}" "${workflow}" "      if: runner.os == 'Linux'\n" "      if: runner.os == 'Linux'\n      env:\n        LLVM_MAJOR: 23\n")
check_two("LLVM_MAJOR on two lines" "${two_majors}" "LLVM_MAJOR is set on 2 lines of the workflow")
two(word_major)
edit("${word_major}" "${workflow}" "LLVM_MAJOR: \"23\"" "LLVM_MAJOR: \"latest\"")
check_two("LLVM_MAJOR that is no number" "${word_major}" "LLVM_MAJOR is 'latest', not a number")

# ── refused: the tool ────────────────────────────────────────────────────────
two(no_source)
edit("${no_source}" "${workflow}" "${apt_source_line}" "")
check_two("no apt source line" "${no_source}" "no line adds apt.llvm.org's source llvm-toolchain-<codename>-$LLVM_MAJOR")
two(no_install)
edit("${no_install}" "${workflow}" "--no-install-recommends \"clang-tidy-$LLVM_MAJOR\"" "--no-install-recommends clang-tidy")
check_two("no apt-get install of the tool" "${no_install}" "no 'apt-get install' line installs clang-tidy-$LLVM_MAJOR")
two(install_suffix)
edit("${install_suffix}" "${workflow}" "--no-install-recommends \"clang-tidy-$LLVM_MAJOR\"" "--no-install-recommends \"clang-tidy-$LLVM_MAJOR-tools\"")
check_two("an apt-get install of a package with a suffix" "${install_suffix}" "no 'apt-get install' line installs clang-tidy-$LLVM_MAJOR")
two(no_apt_write)
edit("${no_apt_write}" "${workflow}" "        ${apt_write}\n" "")
check_two("no apt tool written" "${no_apt_write}" "${apt_tool_missing} (ubuntu-latest:relwithdebinfo-linux-x86_64)")
two(other_write)
edit("${other_write}" "${workflow}" "        cmake --version | head -1\n" "        cmake --version | head -1\n        echo \"CLANG_TIDY=/opt/llvm/bin/clang-tidy\" >> \"$GITHUB_ENV\"\n")
check_two("a write of another tool besides the two" "${other_write}" "sets CLANG_TIDY to '/opt/llvm/bin/clang-tidy', which is neither")
two(apt_suffix)
edit("${apt_suffix}" "${workflow}" "${apt_write}" [=[echo "CLANG_TIDY=clang-tidy-$LLVM_MAJOR-wrapper" >> "$GITHUB_ENV"]=])
check_two("an apt leg's tool with a suffix" "${apt_suffix}" "sets CLANG_TIDY to 'clang-tidy-$LLVM_MAJOR-wrapper';${apt_tool_missing}")
two(apt_prefix)
edit("${apt_prefix}" "${workflow}" "${apt_write}" [=[echo "CLANG_TIDY=/usr/bin/clang-tidy-$LLVM_MAJOR" >> "$GITHUB_ENV"]=])
check_two("an apt leg's tool with a prefix" "${apt_prefix}" "sets CLANG_TIDY to '/usr/bin/clang-tidy-$LLVM_MAJOR';${apt_tool_missing}")
two(apt_unversioned)
edit("${apt_unversioned}" "${workflow}" "${apt_write}" [=[echo "CLANG_TIDY=clang-tidy" >> "$GITHUB_ENV"]=])
check_two("an apt leg's tool with no major" "${apt_unversioned}" "sets CLANG_TIDY to 'clang-tidy';${apt_tool_missing}")
two(brew_other)
edit("${brew_other}" "${workflow}" "$(brew --prefix llvm)/bin/clang-tidy\"" "$(brew --prefix llvm@20)/bin/clang-tidy\"")
check_two("a Homebrew leg's tool other than Homebrew's llvm" "${brew_other}"
          "sets CLANG_TIDY to '$(brew --prefix llvm@20)/bin/clang-tidy';${brew_tool_missing}")
two(no_brew)
edit("${no_brew}" "${workflow}" "${brew_step}" "")
check_two("no Homebrew tool for a macOS leg" "${no_brew}" "${brew_tool_missing} (macos-latest:relwithdebinfo-macos-arm64)")
two(not_exported)
edit("${not_exported}" "${workflow}" "${apt_write}" [=[echo "CLANG_TIDY=clang-tidy-$LLVM_MAJOR"]=])
check_two("CLANG_TIDY set other than in GITHUB_ENV" "${not_exported}"
          "a line sets or names CLANG_TIDY other than by writing it to $GITHUB_ENV with echo;${apt_tool_missing}")
two_edited(exported "CLANG_TIDY exported" "${version_line}" "        export CLANG_TIDY=/usr/bin/true\n${version_line}"
           "a line sets or names CLANG_TIDY other than by writing it to $GITHUB_ENV with echo")
two_edited(single_quoted "a write of CLANG_TIDY in single quotes" "${version_line}"
           "${version_line}        echo 'CLANG_TIDY=/usr/bin/true' >> \"$GITHUB_ENV\"\n"
           "a line sets CLANG_TIDY to '/usr/bin/true', which is neither")
two_edited(printf_write "a write of CLANG_TIDY with printf" "${version_line}"
           "${version_line}        printf 'CLANG_TIDY=%s\\n' /usr/bin/true >> \"$GITHUB_ENV\"\n" "${env_named}")
two_edited(printf_alone "a write of the tool with printf and one argument" "${version_line}"
           "${version_line}        printf \"CLANG_TIDY=clang-tidy-$LLVM_MAJOR\" >> \"$GITHUB_ENV\"\n" "${env_named}")
two_edited(format_value "a write whose value is a \${{ }} that holds a }" "${version_line}"
           "${version_line}        echo CLANG_TIDY=\${{ format('clang-tidy-{0}', env.LLVM_MAJOR) }} >> \"$GITHUB_ENV\"\n"
           "a line sets CLANG_TIDY to '\${{ format('clang-tidy-{0}', env.LLVM_MAJOR) }}', which is neither")
two_edited(tee_write "a write of CLANG_TIDY with tee" "${version_line}"
           "${version_line}        echo \"CLANG_TIDY=/usr/bin/true\" | tee -a \"$GITHUB_ENV\"\n" "${env_named}")
two_edited(step_env "a step's env: that sets CLANG_TIDY" "    - name: Configure\n"
           "    - name: Configure\n      env:\n        CLANG_TIDY: /usr/bin/true\n"
           "an env: sets CLANG_TIDY, which the steps that it covers read in place of what was written to $GITHUB_ENV")
two_edited(apt_if_false "an apt install step with if: false" "      if: runner.os == 'Linux'\n" "      if: false\n"
           "a step that writes the apt tool has an if: other than runner.os == 'Linux', which can leave an apt leg without its tool (if: false)")
two_edited(brew_if_linux "a Homebrew install step that runs on Linux" "      if: runner.os == 'macOS'\n" "      if: runner.os == 'Linux'\n"
           "a step that writes Homebrew's tool has an if: other than runner.os == 'macOS'")

# ── refused: the configure ───────────────────────────────────────────────────
two(no_option)
edit("${no_option}" "${workflow}" " -DSTUB_CLANG_TIDY=\"$CLANG_TIDY\"" "")
check_two("a configure without the option" "${no_option}" "${no_gate}")
two(other_tool)
edit("${other_tool}" "${workflow}" "-DSTUB_CLANG_TIDY=\"$CLANG_TIDY\"" "-DSTUB_CLANG_TIDY=clang-tidy")
check_two("a configure with the option set to another tool" "${other_tool}" "${no_gate}")
two(no_strict)
edit("${no_strict}" "${workflow}" " -Werror=deprecated -DSTUB" " -DSTUB")
check_two("a configure without an argument of CONFIGURE_WITH" "${no_strict}"
          "a configure does not pass -Werror=deprecated, which CONFIGURE_WITH names")
one(no_benchmarks)
edit("${no_benchmarks}" "${workflow}" " -DLIB_BUILD_BENCHMARKS=ON" "")
check_one("a configure without the benchmarks" "${no_benchmarks}"
          "a configure does not pass -DLIB_BUILD_BENCHMARKS=ON, which CONFIGURE_WITH names")
one(one_no_option)
edit("${one_no_option}" "${workflow}" " \"-DLIB_CLANG_TIDY=$CLANG_TIDY\"" "")
check_one("a configure without the option, one leg" "${one_no_option}" "a configure does not turn the gate on with -DLIB_CLANG_TIDY=")
two(second_configure)
edit("${second_configure}" "${workflow}" "${configure_line}" "${configure_line}
    - name: Configure again
      run: cmake --preset \${{ matrix.preset }} -Werror=author -Werror=deprecated
")
check_two("a second configure without the option" "${second_configure}" "${no_gate}")
two_edited(second_strict "a second configure without an argument of CONFIGURE_WITH" "${configure_line}" "${configure_line}
    - name: Configure again
      run: cmake --preset \${{ matrix.preset }} -Werror=author -DSTUB_CLANG_TIDY=\"$CLANG_TIDY\"
" "a configure does not pass -Werror=deprecated, which CONFIGURE_WITH names")
two(no_configure)
edit("${no_configure}" "${workflow}" "    - name: Configure\n${configure_line}" "")
check_two("no configure" "${no_configure}" "no cmake command of the workflow configures a tree")

set(gate_arg [=[-DSTUB_CLANG_TIDY="$CLANG_TIDY"]=])
one_edited(benchmarks_off "a configure that sets a variable of CONFIGURE_WITH again" [=["-DLIB_CLANG_TIDY=$CLANG_TIDY"]=]
           [=["-DLIB_CLANG_TIDY=$CLANG_TIDY" -DLIB_BUILD_BENCHMARKS=OFF]=]
           "a configure sets LIB_BUILD_BENCHMARKS 2 times, and the last one counts, where CONFIGURE_WITH sets it once")
two_edited(gate_twice "a configure that sets the option again, empty" "${gate_arg}" "${gate_arg} -DSTUB_CLANG_TIDY="
           "a configure sets STUB_CLANG_TIDY 2 times, and the last one counts")
two_edited(gate_typed_twice "a configure that sets the option again, typed" "${gate_arg}"
           "${gate_arg} -DSTUB_CLANG_TIDY:FILEPATH=/usr/bin/true" "a configure sets STUB_CLANG_TIDY 2 times")
two_edited(gate_unset "a configure that unsets the option" "${gate_arg}" "${gate_arg} -U STUB_CLANG_TIDY"
           "a configure unsets STUB_CLANG_TIDY with -USTUB_CLANG_TIDY")
one_edited(glob_unset "a configure that unsets a variable of CONFIGURE_WITH with a pattern" [=["-DLIB_CLANG_TIDY=$CLANG_TIDY"]=]
           [=["-DLIB_CLANG_TIDY=$CLANG_TIDY" '-ULIB_BUILD_*']=] "a configure unsets LIB_BUILD_BENCHMARKS with -ULIB_BUILD_*")
two_edited(no_dev "a configure with -Wno-dev" " -Werror=deprecated -DSTUB" " -Werror=deprecated -Wno-dev -DSTUB"
           "a configure passes -Wno-dev, which can undo an argument of CONFIGURE_WITH")
two_edited(cache_script "a configure that loads a cache script" " -Werror=deprecated -DSTUB" " -Werror=deprecated -C ci.cmake -DSTUB"
           "a configure loads a cache script with -C")
two_edited(yaml_comment "a configure whose gate is in a YAML comment" "${configure_line}" [=[
      run: cmake --preset ${{ matrix.preset }} -Werror=author -Werror=deprecated #-DSTUB_CLANG_TIDY="$CLANG_TIDY"
]=] "${no_gate}")
two_edited(shell_comment "a configure whose gate is in a shell comment" "${configure_line}" [=[
      run: |
        cmake --preset ${{ matrix.preset }} -Werror=author -Werror=deprecated # -DSTUB_CLANG_TIDY="$CLANG_TIDY"
]=] "${no_gate}")
# The words before a program: each one, and the options after one with the word after an option that takes one.
foreach(prefix IN ITEMS sudo "sudo -E" "sudo -u \"$USER\"" "env CMAKE_COLOR_DIAGNOSTICS=ON" "env -u CC" command exec time "/usr/bin/time -p")
    string(MAKE_C_IDENTIFIER "prefix_${prefix}" name)
    two_edited(${name} "a configure without the gate after ${prefix}" "${version_line}"
               "        ${prefix} cmake --preset \${{ matrix.preset }} -Werror=author -Werror=deprecated\n${version_line}" "${no_gate}")
endforeach()

# ── refused: the run ─────────────────────────────────────────────────────────
two(no_select)
edit("${no_select}" "${workflow}" "${run_line}" "        ctest --preset \${{ matrix.preset }} -j \"$cores\"\n")
check_two("a ctest without -R '^clang_tidy_'" "${no_select}" "a ctest command does not select the gate's tests with -R '^clang_tidy_'")
two_edited(narrow_select "a ctest whose one -R selects one clang_tidy_ test" "${run_line}"
           "        ctest --preset \${{ matrix.preset }} -R '^clang_tidy_version' -j \"$cores\"\n"
           "a ctest command does not select the gate's tests with -R '^clang_tidy_'")
two(excluded)
edit("${excluded}" "${workflow}" "${run_line}" "        ctest --preset \${{ matrix.preset }} -E '^clang_tidy_' -j \"$cores\"\n")
check_two("a ctest that leaves the gate's tests out with -E" "${excluded}" "a ctest command does not select the gate's tests")
two(after_and)
edit("${after_and}" "${workflow}" "${run_line}" "        echo start && ctest --preset \${{ matrix.preset }} -j \"$cores\"\n")
check_two("a ctest without -R after another command on its line" "${after_and}" "a ctest command does not select the gate's tests")
two(only_lists)
edit("${only_lists}" "${workflow}" "${run_line}" "")
check_two("only -N runs" "${only_lists}" "${lists_only}")
two(show_only)
edit("${show_only}" "${workflow}" "${run_line}" "        ctest --preset \${{ matrix.preset }} -R '^clang_tidy_' --show-only=json-v1\n")
check_two("only --show-only runs" "${show_only}" "${lists_only}")
two(piped)
edit("${piped}" "${workflow}" "-j \"$cores\"\n" "-j \"$cores\" | tee ctest.log\n")
check_two("a piped run" "${piped}" "${piped_run}")
two(piped_by_path)
edit("${piped_by_path}" "${workflow}" "${run_line}" "        /usr/local/bin/ctest --preset \${{ matrix.preset }} -R '^clang_tidy_' -j \"$cores\" | tee ctest.log\n")
check_two("a piped run of ctest by its path" "${piped_by_path}" "${piped_run}")
two(piped_on)
edit("${piped_on}" "${workflow}" "-j \"$cores\"\n" "-j \"$cores\" \\\n          | tee ctest.log\n")
check_two("a run piped on its next line" "${piped_on}" "${piped_run}")
two(no_ctest)
edit("${no_ctest}" "${workflow}" "${list_line}${run_line}" "")
check_two("no ctest" "${no_ctest}" "the workflow never runs ctest")

# Each selector besides the one -R, and a second -R, in the run.
foreach(selector IN ITEMS "-R '^clang_tidy_version'" "-E '^clang_tidy_canary'" "--exclude-regex=canary" "--tests-regex version"
                          "-L lint" "--label-regex lint" "-LE slow" "--label-exclude slow" "-I 1,2" "--tests-information 1,2"
                          "-U" "--union" "--rerun-failed" "--out-of-date" "--tests-from-file t.txt" "--exclude-from-file t.txt"
                          "-FA db" "--fixture-exclude-any db" "-FS db" "--fixture-exclude-setup db" "-FC db"
                          "--fixture-exclude-cleanup db")
    string(REGEX MATCH "^[^ ]+" word "${selector}")
    string(MAKE_C_IDENTIFIER "selector_${selector}" name)
    two_edited(${name} "a run that selects with ${selector} too" "-j \"$cores\"\n" "-j \"$cores\" ${selector}\n"
               "${selects_besides} ${word}")
endforeach()
# Each word with which ctest runs no test, in the run.
foreach(no_run IN ITEMS --print-labels --version --help --help-full --list-presets "--show-only=human" "-S gate.cmake"
                        "-SP gate.cmake" "--script gate.cmake" "--script-new-process gate.cmake" "-D Experimental"
                        "--dashboard Experimental" "-T Test" "--test-action Test" "-M Nightly" "--test-model Nightly"
                        "--build-and-test . build/tree")
    string(MAKE_C_IDENTIFIER "no_run_${no_run}" name)
    two_edited(${name} "a run with ${no_run}, which runs no test" "-j \"$cores\"\n" "-j \"$cores\" ${no_run}\n" "${lists_only}")
endforeach()
# Each word that names another tree or presets, sets what an empty selection does, or forwards arguments to every test.
foreach(elsewhere IN ITEMS "--test-dir build/tree" "--test-dir=build/tree" "--build-dir build/tree" "--presets-file other.json"
                           "--no-tests=ignore" "--no-tests ignore" "--no-tests error" "-- --extra")
    string(REGEX MATCH "^[^ ]+" word "${elsewhere}")
    string(MAKE_C_IDENTIFIER "elsewhere_${elsewhere}" name)
    two_edited(${name} "a run with ${elsewhere}" "-j \"$cores\"\n" "-j \"$cores\" ${elsewhere}\n" "a ctest command says ${word}, which")
endforeach()
two_edited(run_off_preset "a run without --preset" "${run_line}" "        ctest -R '^clang_tidy_' -j \"$cores\"\n"
           "a ctest command does not test the matrix's preset with --preset \${{ matrix.preset }}")
two_edited(run_other_preset "a run of another preset" "${run_line}"
           "        ctest --preset \${{ matrix.preset }}-asan -R '^clang_tidy_' -j \"$cores\"\n"
           "a ctest command does not test the matrix's preset;a --preset argument is not the matrix's preset")
two_edited(no_tests_env "CTEST_NO_TESTS_ACTION in the env" "  LLVM_MAJOR: \"23\"\n" "  LLVM_MAJOR: \"23\"\n  CTEST_NO_TESTS_ACTION: ignore\n"
           "a line names CTEST_NO_TESTS_ACTION, which can make a ctest that selects no test pass")

# What follows a run, and what comes before it.
two_edited(and_after "a run followed by && and a line after it" "${run_line}" [=[
        ctest --preset ${{ matrix.preset }} -R '^clang_tidy_' -j "$cores" && echo clean
        echo "the gate ran"
]=] "a run of the tests is followed by &&, and bash goes on past a command that fails before &&")
two_edited(background "a run in the background, and a wait" "${run_line}" [=[
        ctest --preset ${{ matrix.preset }} -R '^clang_tidy_' -j "$cores" &
        wait
]=] "a run of the tests is put in the background with &, so its status is not the step's")
two_edited(background_on "a run in the background before another command on its line" "${run_line}" [=[
        ctest --preset ${{ matrix.preset }} -R '^clang_tidy_' -j "$cores" & wait
]=] "a run of the tests is put in the background with &")
two_edited(or_after "a run followed by ||" "${run_line}" [=[
        ctest --preset ${{ matrix.preset }} -R '^clang_tidy_' -j "$cores" || { echo "the gate failed"; exit 1; }
]=] "a run of the tests is followed by ||, so the step's status is the command's after it and not the run's;holds {, ${compound}")
two_edited(piped_stderr "a run piped with |&" "-j \"$cores\"\n" "-j \"$cores\" |& tee ctest.log\n" "${piped_run}")
two_edited(after_and_run "a run after &&" "${run_line}"
           "        echo start && ctest --preset \${{ matrix.preset }} -R '^clang_tidy_' -j \"$cores\"\n"
           "a run of the tests comes after &&, so another command's status decides whether it runs")
two_edited(after_or_run "a run after ||" "${run_line}"
           "        test -n \"$CI\" || ctest --preset \${{ matrix.preset }} -R '^clang_tidy_' -j \"$cores\"\n"
           "a run of the tests comes after ||")
two_edited(hash_in_word "a piped run past a # inside a word" "-j \"$cores\"\n" "-j \"$cores\" --output-junit ctest#tidy.xml | tee ctest.log\n"
           "${piped_run}")
two_edited(exit_before "a run after exit" "${run_line}" "        exit 0\n${run_line}"
           "a run of the tests comes after exit 0 in its step, which ends the shell before it")
two_edited(exec_before "a run after an exec of a program" "${run_line}" "        exec echo done\n${run_line}"
           "a run of the tests comes after exec echo done in its step")
foreach(prefix IN ITEMS "env CTEST_OUTPUT_ON_FAILURE=1" command exec "sudo -u \"$USER\"" time)
    string(MAKE_C_IDENTIFIER "run_prefix_${prefix}" name)
    two_edited(${name} "a piped run after ${prefix}" "${run_line}"
               "        ${prefix} ctest --preset \${{ matrix.preset }} -R '^clang_tidy_' -j \"$cores\" | tee ctest.log\n" "${piped_run}")
endforeach()

# ── refused: what lets a job pass by failing ─────────────────────────────────
two(continues)
edit("${continues}" "${workflow}" "    timeout-minutes: 30\n" "    timeout-minutes: 30\n    continue-on-error: true\n")
check_two("continue-on-error" "${continues}" "the workflow says continue-on-error")
two(or_true)
edit("${or_true}" "${workflow}" "        sudo apt-get update\n" "        sudo apt-get update || true\n")
check_two("|| true" "${or_true}" "a line says '|| true' or '|| :';sudo apt-get update || true")
two(or_colon)
edit("${or_colon}" "${workflow}" "        brew install llvm\n" "        brew install llvm ||:\n")
check_two("|| :" "${or_colon}" "a line says '|| true' or '|| :';brew install llvm ||:")

set(run_step "    - name: clang-tidy\n      run: |\n")
two_edited(job_if "an if: on the job" "    runs-on: \${{ matrix.os }}\n" "    if: github.event_name == 'push'\n    runs-on: \${{ matrix.os }}\n"
           "the job has an if:, which can skip it and every run with it")
two_edited(configure_if "if: false on the configure step" "    - name: Configure\n" "    - name: Configure\n      if: false\n"
           "${step_if} (if: false)")
two_edited(run_if "an if: on the step that runs ctest" "${run_step}" "    - name: clang-tidy\n      if: runner.os == 'Linux'\n      run: |\n"
           "${step_if} (if: runner.os == 'Linux')")
foreach(shell IN ITEMS sh "bash {0}" "bash -l {0}" pwsh)
    string(MAKE_C_IDENTIFIER "shell_${shell}" name)
    two_edited(${name} "shell: ${shell}" "${run_step}" "    - name: clang-tidy\n      shell: ${shell}\n      run: |\n"
               "a shell: other than bash, which GitHub runs with -e")
endforeach()
foreach(off IN ITEMS "set +e" "set +o errexit" "set -x +e" "set +eu")
    string(MAKE_C_IDENTIFIER "errexit_${off}" name)
    two_edited(${name} "${off}" "${list_line}" "        ${off}\n${list_line}" "a set turns errexit off, so that the step runs on past a failing command")
endforeach()
two_edited(shopt_off "shopt -u -o errexit" "${list_line}" "        shopt -u -o errexit\n${list_line}" "a shopt turns errexit off")
two_edited(trapped "a trap" "${list_line}" "        trap 'exit 0' EXIT\n${list_line}" "a trap, which can end a failing step with the status of its own command")

# A run inside a compound command or a here-document, which might never run.
set(gate_run [=[ctest --preset ${{ matrix.preset }} -R '^clang_tidy_' -j "$cores"]=])
foreach(form IN ITEMS if while for case group subshell function keyword heredoc)
    if(form STREQUAL "if")
        set(text "        if false; then\n          ${gate_run}\n        fi\n")
        set(word if)
    elseif(form STREQUAL "while")
        set(text "        while false; do\n          ${gate_run}\n        done\n")
        set(word while)
    elseif(form STREQUAL "for")
        set(text "        for preset in none; do\n          ${gate_run}\n        done\n")
        set(word for)
    elseif(form STREQUAL "case")
        set(text "        case x in\n          y)\n            ${gate_run}\n            ;;\n        esac\n")
        set(word case)
    elseif(form STREQUAL "group")
        set(text "        false && {\n          ${gate_run}\n        }\n")
        set(word "{")
    elseif(form STREQUAL "subshell")
        set(text "        false && (\n          ${gate_run}\n        )\n")
        set(word "(")
    elseif(form STREQUAL "function")
        set(text "        gate() {\n          ${gate_run}\n        }\n")
        set(word "gate()")
    elseif(form STREQUAL "keyword")
        set(text "        function gate {\n          ${gate_run}\n        }\n")
        set(word function)
    else()
        set(text "        cat > gate.sh <<EOF\n        ${gate_run}\n        EOF\n")
        set(word "<<")
    endif()
    two_edited(compound_${form} "a run inside ${form}" "${run_line}" "${text}" "a step that runs the tests holds ${word}, ${compound}")
endforeach()

# The YAML around the shell.
two_edited(folded "a run: > block" "${configure_line}" [=[
      run: >
        cmake --preset ${{ matrix.preset }} -Werror=author -Werror=deprecated
        -DSTUB_CLANG_TIDY="$CLANG_TIDY"
]=] "a run: > block, whose lines YAML folds into one")
two_edited(continued_plain "a plain run: value continued on its next line" "${configure_line}" [=[
      run: cmake --preset ${{ matrix.preset }} -Werror=author -Werror=deprecated
        -DSTUB_CLANG_TIDY="$CLANG_TIDY"
]=] "a run: value goes on past its line, and YAML folds its lines into one")
two(in_env)
edit("${in_env}" "${workflow}" "${run_line}" "")
edit("${in_env}" "${workflow}" "${run_step}" "    - name: clang-tidy\n      env:\n        NOTE: |\n          ${gate_run}\n      run: |\n")
check_two("a run only in an env: block scalar" "${in_env}" "${lists_only}")
two_edited(quoted_run "a run: value in quotes" "${configure_line}"
           "      run: \"cmake --preset \${{ matrix.preset }} -Werror=author -Werror=deprecated -DSTUB_CLANG_TIDY=$CLANG_TIDY\"\n"
           "a run: value that YAML does not read as plain text")
two_edited(alias_run "a run: value that is an alias" "${configure_line}" "      run: *configure\n"
           "a run: value that YAML does not read as plain text")

# ── refused: the legs ────────────────────────────────────────────────────────
two(leg_missing)
edit("${leg_missing}" "${workflow}" "${macos_leg}" "")
check_two("a leg missing" "${leg_missing}" "the matrix has no leg macos-latest:relwithdebinfo-macos-arm64, which LEGS names")
two(leg_extra)
expect_fail("one leg too many" "the matrix has the leg macos-latest:relwithdebinfo-macos-arm64, which LEGS does not name"
            "-DSOURCE_DIR=${leg_extra}" "-DWORKFLOW=${workflow}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23
            "-DLEGS=ubuntu-latest:relwithdebinfo-linux-x86_64" "-DCONFIGURE_WITH=${two_with}")
two_edited(swapped "a runner paired with another leg's preset" [=[
          - os: ubuntu-latest
            preset: relwithdebinfo-linux-x86_64
          - os: macos-latest
            preset: relwithdebinfo-macos-arm64
]=] [=[
          - os: ubuntu-latest
            preset: relwithdebinfo-macos-arm64
          - os: macos-latest
            preset: relwithdebinfo-linux-x86_64
]=] "the matrix has no leg ubuntu-latest:relwithdebinfo-linux-x86_64, which LEGS names;the matrix has the leg ubuntu-latest:relwithdebinfo-macos-arm64, which LEGS does not name")
two(leg_twice)
edit("${leg_twice}" "${workflow}" "${macos_leg}" "${macos_leg}${macos_leg}")
check_two("a leg twice" "${leg_twice}" "the matrix has the leg macos-latest:relwithdebinfo-macos-arm64 twice")
two(lone_os)
edit("${lone_os}" "${workflow}" "            preset: relwithdebinfo-macos-arm64\n" "")
check_two("more os: lines than preset: lines" "${lone_os}" "the matrix has 2 'os:' lines and 1 'preset:' lines")
two(fixed_runner)
edit("${fixed_runner}" "${workflow}" "runs-on: \${{ matrix.os }}" "runs-on: ubuntu-latest")
check_two("a job that does not run on the matrix's os" "${fixed_runner}" "a job runs on 'ubuntu-latest', not on its leg's runner")

# The matrix holds include: alone. Its items may hold keys of their own, and sit at its column, and a step's keys below the
# matrix are no keys of it.
set(matrix_block [=[
      matrix:
        # - os: windows-latest
        include:
          - os: ubuntu-latest
            preset: relwithdebinfo-linux-x86_64
          - os: macos-latest
            preset: relwithdebinfo-macos-arm64
]=])
two(matrix_items)
edit("${matrix_items}" "${workflow}" "${matrix_block}" [=[
      matrix:
        include:
        - os: ubuntu-latest
          preset: relwithdebinfo-linux-x86_64
          name: Linux
        - os: macos-latest
          preset: relwithdebinfo-macos-arm64
          name: macOS
]=])
edit("${matrix_items}" "${workflow}" "    - uses: actions/checkout@v6\n" "    - uses: actions/checkout@v6\n      with:\n        fetch-depth: 1\n")
check_two("a matrix whose items sit at its include:'s column with keys of their own, and a step's with: below it" "${matrix_items}")
set(matrix_alone "and holds include: alone, one leg to each of its items")
two_edited(matrix_exclude "a matrix with exclude:" "            preset: relwithdebinfo-macos-arm64\n"
           "            preset: relwithdebinfo-macos-arm64\n        exclude:\n          - os: macos-latest\n"
           "the matrix has exclude:, ${matrix_alone}")
two_edited(matrix_key "a matrix with a key whose values it crosses with the others'" "        include:\n"
           "        compiler: [gcc, clang]\n        include:\n" "the matrix has compiler:, ${matrix_alone}")
two_edited(matrix_os "a matrix with os: besides include:" "        include:\n" "        os: [ubuntu-latest, macos-latest]\n        include:\n"
           "the matrix has os:, ${matrix_alone}")
two_edited(matrix_inline "a matrix written on its key's line" "${matrix_block}" "      matrix: \${{ fromJSON(vars.LEGS) }}\n"
           "the matrix is written on its key's line, where this check does not read its legs")
two(second_matrix)
file(APPEND "${second_matrix}/${workflow}" [=[
  extra:
    strategy:
        matrix:
            compiler: [gcc]
    runs-on: ${{ matrix.os }}
]=])
check_two("a second job whose matrix, at another column, has a key besides include:" "${second_matrix}"
          "the matrix has compiler:, ${matrix_alone}")
two(no_test_preset)
edit("${no_test_preset}" CMakePresets.json
     ",\n    { \"name\": \"relwithdebinfo-macos-arm64\", \"inherits\": \"macos-arm64\", \"configurePreset\": \"relwithdebinfo-macos-arm64\" }"
     "")
check_two("a preset that is no test preset" "${no_test_preset}"
          "the preset 'relwithdebinfo-macos-arm64' is not the name of any of CMakePresets.json's testPresets")
two(no_configure_preset)
edit("${no_configure_preset}" CMakePresets.json ",\n    { \"name\": \"relwithdebinfo-linux-x86_64\", \"inherits\": \"base\" }" "")
check_two("a preset that is no configure preset" "${no_configure_preset}"
          "the preset 'relwithdebinfo-linux-x86_64' is not the name of any of CMakePresets.json's configurePresets")
two(no_presets)
file(REMOVE "${no_presets}/CMakePresets.json")
check_two("no CMakePresets.json" "${no_presets}" "${no_presets}/CMakePresets.json does not exist")

# A leg whose gate is off selects no test: its test preset, through its inherits, makes that fail, or every run does.
set(empty_passes "lets a run that selects no test pass")
set(ways_out "set \"noTestsAction\": \"error\" in the execution of it or of a preset that it inherits, or pass --no-tests=error to every ctest command that runs the tests")
set(linux_test_preset [=[{ "name": "relwithdebinfo-linux-x86_64", "inherits": "linux-x86_64",]=])
two(own_ignore)
edit("${own_ignore}" CMakePresets.json "${linux_test_preset}"
     "${linux_test_preset} \"execution\": { \"noTestsAction\": \"ignore\" },")
check_two("a test preset that sets noTestsAction to ignore over a base that sets error" "${own_ignore}"
          "the test preset 'relwithdebinfo-linux-x86_64' ${empty_passes} (its noTestsAction is 'ignore', set by 'relwithdebinfo-linux-x86_64');${ways_out} (0 of 1 do)")
two(no_action)
edit("${no_action}" CMakePresets.json ", \"execution\": { \"timeout\": 120, \"noTestsAction\": \"error\" }" "")
check_two("no test preset of the chains that sets noTestsAction" "${no_action}"
          "the test preset 'relwithdebinfo-linux-x86_64' ${empty_passes} (no preset of its inherits sets noTestsAction);the test preset 'relwithdebinfo-macos-arm64' ${empty_passes}")
one(first_parent)
edit("${first_parent}" CMakePresets.json "\"output\": { \"outputOnFailure\": true }"
     "\"output\": { \"outputOnFailure\": true }, \"execution\": { \"noTestsAction\": \"ignore\" }")
check_one("a test preset whose first parent sets ignore and whose second sets error" "${first_parent}"
          "the test preset 'debug-linux-x86_64' ${empty_passes} (its noTestsAction is 'ignore', set by 'output')")
# A preset without a name, which CMake refuses, keeps the others at their places in testPresets.
two(unnamed_preset)
edit("${unnamed_preset}" CMakePresets.json "  \"testPresets\": [\n" "  \"testPresets\": [\n    { \"hidden\": true },\n")
check_two("a test preset without a name before the others" "${unnamed_preset}")
# The other way out, and runs that take it in part.
two(no_tests_error)
edit("${no_tests_error}" CMakePresets.json "\"noTestsAction\": \"error\"" "\"noTestsAction\": \"ignore\"")
edit("${no_tests_error}" "${workflow}" "-j \"$cores\"\n" "-j \"$cores\" --no-tests=error\n")
check_two("a test preset that ignores a run of no tests, and the run with --no-tests=error" "${no_tests_error}")
two(listing_error)
edit("${listing_error}" CMakePresets.json "\"noTestsAction\": \"error\"" "\"noTestsAction\": \"ignore\"")
edit("${listing_error}" "${workflow}" "-N -R '^clang_tidy_' | tail -1" "-N -R '^clang_tidy_' --no-tests=error | tail -1")
check_two("a test preset that ignores a run of no tests, and --no-tests=error on the ctest that lists the tests alone"
          "${listing_error}" "the test preset 'relwithdebinfo-linux-x86_64' ${empty_passes};(0 of 1 do)")
two(one_run_error)
edit("${one_run_error}" CMakePresets.json "\"noTestsAction\": \"error\"" "\"noTestsAction\": \"ignore\"")
edit("${one_run_error}" "${workflow}" "-j \"$cores\"\n"
     "-j \"$cores\" --no-tests=error\n        ctest --preset \${{ matrix.preset }} -R '^clang_tidy_' -j 1\n")
check_two("a test preset that ignores a run of no tests, and --no-tests=error on one run of two" "${one_run_error}"
          "the test preset 'relwithdebinfo-macos-arm64' ${empty_passes};(1 of 2 do)")
# A chain that CMake refuses, by name.
two(inherits_cycle)
edit("${inherits_cycle}" CMakePresets.json "{ \"name\": \"base\", \"hidden\": true, \"execution\""
     "{ \"name\": \"base\", \"hidden\": true, \"inherits\": \"macos-arm64\", \"execution\"")
check_two("a chain of inherits that comes back to a preset" "${inherits_cycle}"
          "the test preset 'relwithdebinfo-macos-arm64' cannot be read through its inherits: its inherits come back to 'macos-arm64' (relwithdebinfo-macos-arm64 -> macos-arm64 -> base -> macos-arm64)")
two(missing_parent)
edit("${missing_parent}" CMakePresets.json "{ \"name\": \"linux-x86_64\", \"hidden\": true, \"inherits\": \"base\" }"
     "{ \"name\": \"linux-x86_64\", \"hidden\": true, \"inherits\": \"gone\" }")
check_two("a chain of inherits with a preset that CMakePresets.json does not hold" "${missing_parent}"
          "the test preset 'relwithdebinfo-linux-x86_64' cannot be read through its inherits: 'linux-x86_64' inherits 'gone', and CMakePresets.json has no test preset of that name")
two(other_preset)
edit("${other_preset}" "${workflow}" "${list_line}" "        ctest --preset relwithdebinfo-linux-x86_64 -N -R '^clang_tidy_' | tail -1\n")
check_two("a --preset that is not the matrix's" "${other_preset}" "a --preset argument is not the matrix's preset")
two(no_preset)
edit("${no_preset}" "${workflow}" "run: cmake --preset \${{ matrix.preset }}" "run: cmake -S . -B build/tree")
edit("${no_preset}" "${workflow}" "${list_line}" "        ctest --test-dir build/tree -N -R '^clang_tidy_' | tail -1\n")
edit("${no_preset}" "${workflow}" "${run_line}" "        ctest --test-dir build/tree -R '^clang_tidy_' -j \"$cores\"\n")
check_two("no --preset" "${no_preset}" "the workflow never says --preset")

two(everything)
edit("${everything}" "${workflow}" "LLVM_MAJOR: \"23\"" "LLVM_MAJOR: \"22\"")
edit("${everything}" "${workflow}" "${apt_write}" [=[echo "CLANG_TIDY=clang-tidy-$LLVM_MAJOR-wrapper" >> "$GITHUB_ENV"]=])
edit("${everything}" "${workflow}" " -Werror=deprecated -DSTUB" " -DSTUB")
edit("${everything}" "${workflow}" "-j \"$cores\"\n" "-j \"$cores\" | tee ctest.log\n")
edit("${everything}" "${workflow}" "${macos_leg}" "")
check_two("every problem of a workflow" "${everything}"
          "LLVM_MAJOR is 22 and MAJOR is 23;sets CLANG_TIDY to 'clang-tidy-$LLVM_MAJOR-wrapper';does not pass -Werror=deprecated;${piped_run};has no leg macos-latest:relwithdebinfo-macos-arm64")

# ── refused: the parameters ──────────────────────────────────────────────────
two(parameters)
set(source "-DSOURCE_DIR=${parameters}")
set(path "-DWORKFLOW=${workflow}")
expect_fail("no SOURCE_DIR" "SOURCE_DIR is not set" "${path}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23 "-DLEGS=${two_legs}")
expect_fail("no WORKFLOW" "WORKFLOW is not set" "${source}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23 "-DLEGS=${two_legs}")
expect_fail("a WORKFLOW that is not there" "${parameters}/.github/workflows/lint.yml does not exist"
            "${source}" -DWORKFLOW=.github/workflows/lint.yml -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23 "-DLEGS=${two_legs}")
expect_fail("an absolute WORKFLOW" "it is the workflow's path relative to SOURCE_DIR"
            "${source}" "-DWORKFLOW=${parameters}/${workflow}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23 "-DLEGS=${two_legs}")
expect_fail("no OPTION_NAME" "OPTION_NAME is not set" "${source}" "${path}" -DMAJOR=23 "-DLEGS=${two_legs}")
expect_fail("an OPTION_NAME that is no name" "OPTION_NAME is '-DSTUB', not an option's name"
            "${source}" "${path}" -DOPTION_NAME=-DSTUB -DMAJOR=23 "-DLEGS=${two_legs}")
expect_fail("no MAJOR" "MAJOR is not set" "${source}" "${path}" -DOPTION_NAME=STUB_CLANG_TIDY "-DLEGS=${two_legs}")
expect_fail("a MAJOR that is no number" "MAJOR is '23.1', not a number"
            "${source}" "${path}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23.1 "-DLEGS=${two_legs}")
expect_fail("no LEGS" "LEGS is not set" "${source}" "${path}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23)
expect_fail("a leg that is not <runner>:<preset>" "'ubuntu-latest' is not <runner>:<preset>"
            "${source}" "${path}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23 "-DLEGS=ubuntu-latest")
expect_fail("a leg on a runner of no kind that the check knows" "'windows-latest:x' runs on windows-latest, which is neither"
            "${source}" "${path}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23 "-DLEGS=${two_legs};windows-latest:x")
expect_fail("a leg named twice" "'macos-latest:relwithdebinfo-macos-arm64' is named twice"
            "${source}" "${path}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23
            "-DLEGS=${two_legs};macos-latest:relwithdebinfo-macos-arm64")
expect_fail("a CONFIGURE_WITH argument with a space" "'-DA=a b' is not one word"
            "${source}" "${path}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23 "-DLEGS=${two_legs}" "-DCONFIGURE_WITH=-DA=a b")

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_clang_tidy_workflow_fixtures failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_clang_tidy_workflow_fixtures: ok (${cases} cases)")
