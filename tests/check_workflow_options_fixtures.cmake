# check_workflow_options_fixtures.cmake — test_workflow_options_fixtures: checks/check_workflow_options.cmake refuses each line of a
# workflow that names an option outside a comment, naming the file, the line and the option, and accepts every other line.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_workflow_options_fixtures.cmake
#
# It writes checkouts under SCRATCH_DIR, with workflows in .github/workflows, and runs SOURCE_DIR/checks/check_workflow_options.cmake
# over each.
#
# What it holds:
#
#   - accepts: workflows that name the option in comments only (a whole-line comment, at the top and indented, a comment after a
#     value, after a quoted scalar, after quotes that hold a # and after a tab, and a shell's comment in a run: | block, on a line of
#     its own and after a command) and longer names that start or end with the option's, with the option in a comment on their
#     line, pass; so do files that name it and are not workflows: a .yml beside .github/workflows and one in a directory below it, a
#     .md and a .yml.off in it. The status line names the two workflows that the check read, a .yml and a .yaml;
#   - rejects: a -D<option>=OFF on a run: line and on a line of a run: | block, the name as an env: key and in an env: value, at the
#     start of a line and at its end, -U<option>, -D <option>, -D<option>:BOOL, ${{ env.<option> }}, a # inside a word before the
#     name, the name after a # that a quote holds (a single-quoted and a double-quoted env: value, a double-quoted scalar with single
#     quotes in it and one with an escaped quote in it, a single-quoted scalar with double quotes in it, and a shell's quotes of each
#     kind in a run: | block) and after a quote that no quote closes on its line, the name in a .yaml file and in a .YML one: the
#     report is exactly the list of <file>:<line>: <option> that the checkout holds, in order, every one in one run, with no line for
#     a comment or for a longer name;
#   - two options: each is found, a line that names both is reported for each, in the order of OPTIONS, and an option given twice
#     is reported once;
#   - no workflow: a checkout with no .github/workflows, one whose .github/workflows holds no .yml or .yaml file directly, and two
#     whose .github or workflows directory is spelled in another case, are refused, saying that the check found no workflow;
#   - the usage: a missing or empty SOURCE_DIR, one that is not a directory, a missing or empty OPTIONS, an empty entry and entries
#     that are not names are refused, naming what is wrong and giving the usage;
#   - the projects: flywheel-dag's three workflows and cryptocogs' three, copied whole, pass with the project's option, and with the
#     option added to the configure step of one of them are refused, naming that line alone.
#
# The projects' workflows are copied from flywheel-dag de5ff88 and cryptocogs 91cc9b9. What build-tools' own checks refuse in a file
# of its own, the number of an issue after a # and the directory of the plans, is written here with <cut> between its parts, which
# goes when the file is written, and a phrase that names a repository that build-tools does not name is put in other words.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the script and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_workflow_options_fixtures.cmake")
    endif()
endforeach()
set(script "${SOURCE_DIR}/checks/check_workflow_options.cmake")
if(NOT EXISTS "${script}")
    message(FATAL_ERROR "test_workflow_options_fixtures: ${script} does not exist")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${SCRATCH_DIR}/run-${suffix}")
set(failures "")
set(cases 0)

# put(<checkout> <file> <text>): the file <scratch>/<checkout>/<file>, holding the text with each <cut> taken out and each <tab> a
# tab. The text is one argument, so a semicolon or a bracket in it stays where it is.
function(put checkout file text)
    string(REPLACE "<cut>" "" text "${text}")
    string(REPLACE "<tab>" "\t" text "${text}")
    get_filename_component(directory "${scratch}/${checkout}/${file}" DIRECTORY)
    file(MAKE_DIRECTORY "${directory}")
    file(WRITE "${scratch}/${checkout}/${file}" "${text}")
endfunction()

# run_check(<prefix> <checkout> <options>): the check over <scratch>/<checkout>, with OPTIONS=<options>, a list, as one argument.
# Sets <prefix>_rc, <prefix>_text, the output and the error output as they are, and <prefix>_flat, the same with each run of white
# space as one space.
function(run_check prefix checkout options)
    execute_process(COMMAND "${CMAKE_COMMAND}" "-DSOURCE_DIR=${scratch}/${checkout}" "-DOPTIONS=${options}" -P "${script}"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " flat "${out} ${err}")
    set(${prefix}_rc "${rc}" PARENT_SCOPE)
    set(${prefix}_text "${out}\n${err}" PARENT_SCOPE)
    set(${prefix}_flat "${flat}" PARENT_SCOPE)
endfunction()

# run_raw(<prefix> <arguments>...): the check with those arguments, each passed as one, so that the semicolons of a list stay in
# it. Sets <prefix>_rc and <prefix>_flat.
function(run_raw prefix)
    set(arguments "")
    if(ARGC GREATER 1)
        math(EXPR last "${ARGC} - 1")
        foreach(i RANGE 1 ${last})
            string(REPLACE ";" "\\;" argument "${ARGV${i}}")
            list(APPEND arguments "${argument}")
        endforeach()
    endif()
    execute_process(COMMAND "${CMAKE_COMMAND}" ${arguments} -P "${script}"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " flat "${out} ${err}")
    set(${prefix}_rc "${rc}" PARENT_SCOPE)
    set(${prefix}_flat "${flat}" PARENT_SCOPE)
endfunction()

# report_lines(<out> <text>): the lines of a refusal that name a problem, as "<file>:<line>: <option>", in order, as one list. The
# text is made a list with the characters that a list gives meaning to written as others, which that part of a line never holds.
function(report_lines out text)
    string(REPLACE "\\" "<backslash>" text "${text}")
    string(REPLACE ";" "<semicolon>" text "${text}")
    string(REPLACE "[" "<lbracket>" text "${text}")
    string(REPLACE "]" "<rbracket>" text "${text}")
    string(REPLACE "\n" ";" lines "${text}")
    set(found "")
    foreach(line IN LISTS lines)
        if(line MATCHES "^ +(\\.github/workflows/[^ :]+:[0-9]+: [A-Za-z0-9_]+):")
            list(APPEND found "${CMAKE_MATCH_1}")
        endif()
    endforeach()
    set(${out} "${found}" PARENT_SCOPE)
endfunction()

# expect_pass(<label> <checkout> <options> <status>): the check passes, and its status line says <status>.
function(expect_pass label checkout options status)
    run_check(r "${checkout}" "${options}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(NOT r_rc EQUAL 0)
        set(failures "${failures}\n  ${label}: refused, want a pass: ${r_flat}" PARENT_SCOPE)
        return()
    endif()
    string(FIND "${r_flat}" "${status}" at)
    if(at EQUAL -1)
        set(failures "${failures}\n  ${label}: the status line does not say '${status}': ${r_flat}" PARENT_SCOPE)
    endif()
endfunction()

# expect_report(<label> <checkout> <options> <line>...): the check refuses, and the lines of its report are exactly <line>..., in
# order.
function(expect_report label checkout options)
    run_check(r "${checkout}" "${options}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    report_lines(got "${r_text}")
    set(want ${ARGN})
    if(r_rc EQUAL 0)
        set(failures "${failures}\n  ${label}: passed, want a refusal" PARENT_SCOPE)
    elseif(NOT "${got}" STREQUAL "${want}")
        string(REPLACE ";" "\n      " want_text "${want}")
        string(REPLACE ";" "\n      " got_text "${got}")
        set(failures "${failures}\n  ${label}: the report is not the lines that the checkout holds.\n    want:\n      ${want_text}\n"
                     "    got:\n      ${got_text}" PARENT_SCOPE)
    endif()
endfunction()

# expect_refused(<label> <prefix> <needles>): the run whose results are <prefix>_rc and <prefix>_flat refused, saying each of
# <needles>, a list.
function(expect_refused label prefix needles)
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(${prefix}_rc EQUAL 0)
        set(failures "${failures}\n  ${label}: passed, want a refusal" PARENT_SCOPE)
        return()
    endif()
    set(missing "")
    foreach(needle IN LISTS needles)
        string(FIND "${${prefix}_flat}" "${needle}" at)
        if(at EQUAL -1)
            string(APPEND missing "\n  ${label}: the refusal does not say '${needle}': ${${prefix}_flat}")
        endif()
    endforeach()
    set(failures "${failures}${missing}" PARENT_SCOPE)
endfunction()

# ── accepts ──────────────────────────────────────────────────────────────────
# The option in comments only, and longer names beside it in a comment, so that the line is read.
put(accepts .github/workflows/ci.yml [=[
# FOO_WARNINGS_AS_ERRORS is not passed here: the project's default sets it.
name: CI

on:
  push:
    branches: [ "main" ]  # FOO_WARNINGS_AS_ERRORS stays at its default

env:
  PRESET: release-linux-x86_64 # -DFOO_WARNINGS_AS_ERRORS=OFF would relax it
  FOO_WARNINGS_AS_ERRORS_X: "a longer name" # beside FOO_WARNINGS_AS_ERRORS in a comment
  MY_FOO_WARNINGS_AS_ERRORS: '-DFOO_WARNINGS_AS_ERRORSX=1' # FOO_WARNINGS_AS_ERRORS

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
    - uses: actions/checkout@v6
      # An indented comment: -DFOO_WARNINGS_AS_ERRORS=OFF.
    - name: Configure
      run: cmake --preset x -DFOO_WARNINGS_AS_ERRORS_X=OFF -UMY_FOO_WARNINGS_AS_ERRORS # not -DFOO_WARNINGS_AS_ERRORS=OFF
    - name: Build
      run: "cmake --build --preset x" # FOO_WARNINGS_AS_ERRORS
    - name: Test
      run: ctest --preset x<tab># -UFOO_WARNINGS_AS_ERRORS
    - name: Shell
      run: |
        # FOO_WARNINGS_AS_ERRORS is the default's.
        cmake --preset x  # -DFOO_WARNINGS_AS_ERRORS=ON is what the default gives
        echo "a # b" 'c # d' # -DFOO_WARNINGS_AS_ERRORS=OFF
]=])
put(accepts .github/workflows/lint.yaml [=[
# A .yaml workflow, which names FOO_WARNINGS_AS_ERRORS in comments only.
on: [push]
jobs:
  lint:
    runs-on: ubuntu-latest
    steps:
    - run: echo lint # -DFOO_WARNINGS_AS_ERRORS=OFF
]=])
# Files that are not workflows: GitHub runs a file directly in .github/workflows, whose name ends in .yml or .yaml, and no other.
put(accepts ci.yml "jobs: { x: { steps: [ { run: cmake -DFOO_WARNINGS_AS_ERRORS=OFF } ] } }\n")
put(accepts .github/dependabot.yml "FOO_WARNINGS_AS_ERRORS: OFF\n")
put(accepts .github/workflows/old/ci.yml "    - run: cmake -DFOO_WARNINGS_AS_ERRORS=OFF\n")
put(accepts .github/workflows/README.md "A workflow never passes -DFOO_WARNINGS_AS_ERRORS=OFF.\n")
put(accepts .github/workflows/ci.yml.off "    - run: cmake -DFOO_WARNINGS_AS_ERRORS=OFF\n")
expect_pass("accepts" accepts FOO_WARNINGS_AS_ERRORS
            "no line of the 2 workflows (ci.yml, lint.yaml) names FOO_WARNINGS_AS_ERRORS, comments aside")

# ── rejects ──────────────────────────────────────────────────────────────────
# Line numbers are those of the texts below.
put(rejects .github/workflows/ci.yml [=[
name: CI
# FOO_WARNINGS_AS_ERRORS in a comment, which is not reported.
on: [push]
env:
  FOO_WARNINGS_AS_ERRORS: "OFF"
  CMAKE_ARGS: -DFOO_WARNINGS_AS_ERRORS=OFF -DFOO_WARNINGS_AS_ERRORS_X=ON
  SINGLE: '-DNOTE=a # b -DFOO_WARNINGS_AS_ERRORS=OFF'
  DOUBLE: "-DNOTE=a # b -DFOO_WARNINGS_AS_ERRORS=OFF"
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
    - run: cmake --preset x -DFOO_WARNINGS_AS_ERRORS=OFF
    - run: |
        cmake --preset x \
          -DFOO_WARNINGS_AS_ERRORS=OFF
    - run: cmake --preset x -UFOO_WARNINGS_AS_ERRORS
    - run: cmake --preset x -D FOO_WARNINGS_AS_ERRORS=OFF
    - run: echo ${{ env.FOO_WARNINGS_AS_ERRORS }}
    - run: cmake --preset x -DNOTE=a#b -DFOO_WARNINGS_AS_ERRORS=OFF
    - run: "cmake --preset x -DNOTE='a # b' -DFOO_WARNINGS_AS_ERRORS=OFF"
    - run: "cmake --preset x -DNOTE=\"a # b\" -DFOO_WARNINGS_AS_ERRORS=OFF"
    - run: 'cmake --preset x -DNOTE="a # b" -DFOO_WARNINGS_AS_ERRORS=OFF'
    - run: |
        cmake --preset x -DNOTE="a # b" -DFOO_WARNINGS_AS_ERRORS=OFF
        cmake --preset x -DNOTE='a # b' -DFOO_WARNINGS_AS_ERRORS=OFF
        echo "it's # -DFOO_WARNINGS_AS_ERRORS=OFF
        in a string"
    - run: ctest # -DFOO_WARNINGS_AS_ERRORS=OFF, in a comment
]=])
put(rejects .github/workflows/nightly.yaml [=[
# The name at the start of a line, and with a type.
FOO_WARNINGS_AS_ERRORS: "OFF"
jobs:
  nightly:
    steps:
    - run: cmake --preset x -DFOO_WARNINGS_AS_ERRORS:BOOL=OFF
]=])
put(rejects .github/workflows/upper.YML [=[
# An extension in upper case.
jobs: { x: { steps: [ { run: "cmake -DFOO_WARNINGS_AS_ERRORS=OFF" } ] } }
]=])
expect_report("rejects" rejects FOO_WARNINGS_AS_ERRORS
    ".github/workflows/ci.yml:5: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:6: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:7: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:8: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:13: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:16: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:17: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:18: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:19: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:20: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:21: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:22: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:23: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:25: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:26: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:27: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/nightly.yaml:2: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/nightly.yaml:6: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/upper.YML:2: FOO_WARNINGS_AS_ERRORS")
run_check(r rejects FOO_WARNINGS_AS_ERRORS)
expect_refused("rejects: what to do" r "a comment may name it")

# ── two options ──────────────────────────────────────────────────────────────
put(two .github/workflows/ci.yml [=[
on: [push]
jobs:
  x:
    steps:
    - run: cmake --preset x -DBAR_SANITIZE=address
    - run: cmake --preset x -DFOO_WARNINGS_AS_ERRORS=OFF -DBAR_SANITIZE=thread
    - run: ctest # BAR_SANITIZE and FOO_WARNINGS_AS_ERRORS, in a comment
]=])
expect_report("two options" two "FOO_WARNINGS_AS_ERRORS;BAR_SANITIZE"
    ".github/workflows/ci.yml:5: BAR_SANITIZE"
    ".github/workflows/ci.yml:6: FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:6: BAR_SANITIZE")
expect_report("two options, the other way round" two "BAR_SANITIZE;FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:5: BAR_SANITIZE"
    ".github/workflows/ci.yml:6: BAR_SANITIZE"
    ".github/workflows/ci.yml:6: FOO_WARNINGS_AS_ERRORS")
expect_report("an option given twice" two "FOO_WARNINGS_AS_ERRORS;FOO_WARNINGS_AS_ERRORS"
    ".github/workflows/ci.yml:6: FOO_WARNINGS_AS_ERRORS")

# ── no workflow ──────────────────────────────────────────────────────────────
put(bare README.md "A checkout with no workflow.\n")
put(bare ci.yml "    - run: cmake -DFOO_WARNINGS_AS_ERRORS=OFF\n")
put(bare .github/dependabot.yml "version: 2\n")
put(empty .github/workflows/README.md "No workflow here.\n")
put(empty .github/workflows/old/ci.yml "    - run: cmake -DFOO_WARNINGS_AS_ERRORS=OFF\n")
put(empty .github/workflows/ci.yml.off "    - run: cmake -DFOO_WARNINGS_AS_ERRORS=OFF\n")
# GitHub reads .github/workflows in exact case. Where the file system ignores case, these are the same directories as it to a path,
# and the check must still find no workflow.
put(other_case_github .GitHub/workflows/ci.yml "    - run: cmake --preset x\n")
put(other_case_workflows .github/Workflows/ci.yml "    - run: cmake --preset x\n")
foreach(checkout IN ITEMS bare empty other_case_github other_case_workflows)
    run_check(none ${checkout} FOO_WARNINGS_AS_ERRORS)
    expect_refused("no workflow: ${checkout}" none "found no workflow")
endforeach()

# ── the usage ────────────────────────────────────────────────────────────────
set(usage_text "usage: cmake -DSOURCE_DIR=<dir> -DOPTIONS=<name>")
set(here "-DSOURCE_DIR=${scratch}/accepts")
run_raw(u -DOPTIONS=FOO_WARNINGS_AS_ERRORS)
expect_refused("no SOURCE_DIR" u "SOURCE_DIR is not set;${usage_text}")
run_raw(u -DSOURCE_DIR= -DOPTIONS=FOO_WARNINGS_AS_ERRORS)
expect_refused("an empty SOURCE_DIR" u "SOURCE_DIR is not set;${usage_text}")
run_raw(u "-DSOURCE_DIR=${scratch}/gone" -DOPTIONS=FOO_WARNINGS_AS_ERRORS)
expect_refused("a SOURCE_DIR that is not there" u "SOURCE_DIR ${scratch}/gone is not a directory;${usage_text}")
run_raw(u "-DSOURCE_DIR=${scratch}/accepts/ci.yml" -DOPTIONS=FOO_WARNINGS_AS_ERRORS)
expect_refused("a SOURCE_DIR that is a file" u "accepts/ci.yml is not a directory;${usage_text}")
run_raw(u "${here}")
expect_refused("no OPTIONS" u "OPTIONS is not set;${usage_text}")
run_raw(u "${here}" -DOPTIONS=)
expect_refused("an empty OPTIONS" u "OPTIONS is not set;${usage_text}")
run_raw(u "${here}" "-DOPTIONS=FOO_WARNINGS_AS_ERRORS;")
expect_refused("an empty entry at the end of OPTIONS" u "these are not: '';${usage_text}")
run_raw(u "${here}" "-DOPTIONS=;FOO_WARNINGS_AS_ERRORS")
expect_refused("an empty entry at the start of OPTIONS" u "these are not: '';${usage_text}")
run_raw(u "${here}" "-DOPTIONS=;")
expect_refused("OPTIONS of empty entries" u "these are not: '' '';${usage_text}")
foreach(entry IN ITEMS "FOO-BAR" "-DFOO" "FOO=OFF" "FOO BAR" "FOO.BAR" "\${FOO}")
    run_raw(u "${here}" "-DOPTIONS=FOO_WARNINGS_AS_ERRORS;${entry}")
    expect_refused("an entry '${entry}'" u "these are not: '${entry}';${usage_text}")
endforeach()

# ── the projects ─────────────────────────────────────────────────────────────
# flywheel-dag's workflows and cryptocogs', copied whole, as the header says.

# with_option(<out> <text> <anchor> <option>): the text with -D<option>=OFF after <anchor>, which it holds once.
function(with_option out text anchor option)
    string(FIND "${text}" "${anchor}" first)
    string(FIND "${text}" "${anchor}" last REVERSE)
    if(first EQUAL -1 OR NOT first EQUAL last)
        message(FATAL_ERROR "test_workflow_options_fixtures: the copy does not hold '${anchor}' exactly once")
    endif()
    string(REPLACE "${anchor}" "${anchor} -D${option}=OFF" text "${text}")
    set(${out} "${text}" PARENT_SCOPE)
endfunction()

set(flywheel_dag_ci [=[
name: CI

# No paths-ignore: the suite reads CLAUDE.md, docs/engine_rules.md and README.md, so a change to any of them must start a run.
# The clang-tidy workflow ignores documentation; test_ci_paths holds both.
on:
  push:
    branches: [ "main" ]
  pull_request:
    branches: [ "main" ]
  workflow_dispatch:

# A newer run on the same ref cancels the one in flight.
concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true

jobs:
  build:
    strategy:
      fail-fast: false
      matrix:
        # The preset names the tree, build/<preset>, and the build type; the
        # same commands build it on a laptop (CMakePresets.json). The guard in
        # CMakeLists.txt stops a runner of another architecture at Configure.
        include:
          - os: ubuntu-latest
            preset: relwithdebinfo-linux-x86_64
          - os: macos-latest
            preset: relwithdebinfo-macos-arm64
    runs-on: ${{ matrix.os }}
    # Far above a normal run; the bound is for a hung test, which otherwise
    # runs until GitHub's six-hour job cap.
    timeout-minutes: 30

    steps:
    - uses: actions/checkout@v6

    - name: Tool versions
      run: |
        cmake --version | head -1
        c++ --version | head -1

    # cmake/shared/ is a copy of build-tools at a tag. test_build_tools_copy
    # holds it to its MANIFEST; this holds it, and the MANIFEST, to the tag.
    - name: The copy of build-tools
      run: cmake -DCOPY_DIR=cmake/shared -DSCRATCH_DIR="$RUNNER_TEMP" -P cmake/shared/checks/check_copy_tag.cmake

    # -Werror=author -Werror=deprecated: any CMake author or deprecation warning,
    # ours or a dependency's, fails the run. "author" is CMake 4.4's name for
    # "dev", whose old spelling prints a deprecation notice there. A CMake before
    # 4.4 would ignore -Werror=author without a word, so what makes it bite is the
    # runners' CMake, which Tool versions above prints; test_strict_flags holds
    # the spelling. A compiler warning in this project's own
    # code fails the run too, with no flag here: -Werror is the project's default,
    # and test_warning_option holds the default and that no workflow names the
    # option that relaxes it. The dependencies' sources keep their own flags. The
    # build type is the preset's: relwithdebinfo is RelWithDebInfo, the project's
    # own default, the configuration consumers get.
    - name: Configure
      run: cmake --preset ${{ matrix.preset }} -Werror=author -Werror=deprecated

    - name: Build
      run: cmake --build --preset ${{ matrix.preset }} --parallel 4

    # The test preset passes --output-on-failure and --timeout 120, which bounds
    # each test that does not set its own TIMEOUT, and fails a run that finds no
    # tests.
    - name: Test
      run: ctest --preset ${{ matrix.preset }}

    # The benchmark is EXCLUDE_FROM_ALL, so this step is what keeps it
    # compiling. Its timings are printed and never compared: a shared runner's
    # clock proves nothing. Its exact columns (allocs/cycle, callbacks and
    # checksum) must match the committed file. The output goes to a file first,
    # so a crash fails the step rather than feeding diff a short input.
    - name: Benchmark
      run: |
        cmake --build --preset ${{ matrix.preset }} --target bench_hot_path
        ./build/${{ matrix.preset }}/bin/bench_hot_path
        ./build/${{ matrix.preset }}/bin/bench_hot_path --invariants > bench_invariants.txt
        diff -u benchmarks/expected_invariants.txt bench_invariants.txt
]=])
set(flywheel_dag_clang_tidy [=[
# clang-tidy over this project's own sources, as a workflow of its own. The tests are the clang_tidy_ ones that
# FLYWHEEL_DAG_CLANG_TIDY registers (cmake/flywheel_dag_clang_tidy.cmake).
#
# What it runs. Nothing is built: clang-tidy reads <tree>/compile_commands.json, so each leg configures a tree with the gate on
# and runs the tests whose names begin clang_tidy_: one per translation unit that a target of the project compiles, through which
# the engine's headers are checked; clang_tidy_units, which holds that list to the tree's compile database;
# clang_tidy_headers_alone, which compiles each of the engine's headers as the only include of a unit; and the ones that prove
# the gate bites (the version, the checks, three canaries). The macOS leg is the only gate on what the macOS SDK adds, and on
# what LLVM's own libc++ shows: Homebrew's llvm carries it, and clang_tidy_headers_alone compiles against it there.
#
# A workflow of its own, so that a red lint run cannot mask whether the build in ci.yml is green. It has no cache and no
# concurrency group: nothing is built, and every push keeps its own result, so a red one names its commit.
#
# The LLVM major is written once, in the env below, and test_ci_clang_tidy holds it to the number beside the gate's registration
# in cmake/flywheel_dag_clang_tidy.cmake; clang_tidy_version fails a run on any other major. On Ubuntu the tool comes from
# apt.llvm.org, the LLVM project's own apt repository, one per major and Ubuntu codename. Its signing key is checked against the
# fingerprint LLVM publishes before apt is told to trust it, and if the repository has no source for a new codename, apt-get
# update fails and there is no fallback to another major. On macOS the tool is Homebrew's llvm, keg-only and the latest major: when that moves past
# LLVM_MAJOR, clang_tidy_version fails the leg on purpose, and the commit that moves the major moves LLVM_MAJOR with it.
#
# When it runs. For a push or a pull request to main that changes more than documentation, and on demand: Actions > clang-tidy >
# Run workflow, or `gh workflow run clang-tidy.yml --ref main`. A change to docs/** and CLAUDE.md alone starts no run, because
# nothing here reads either; ci.yml has no such list, since its suite reads both. test_ci_paths holds the lists to the files that
# the build and the lint read.
#
# The same locally:
#   cmake --preset relwithdebinfo-macos-arm64 -DFLYWHEEL_DAG_CLANG_TIDY=clang-tidy
#   ctest --preset relwithdebinfo-macos-arm64 -R '^clang_tidy_' -j8
name: clang-tidy

on:
  push:
    branches: [ "main" ]
    paths-ignore:
      - 'docs/**'
      - 'CLAUDE.md'
  pull_request:
    branches: [ "main" ]
    paths-ignore:
      - 'docs/**'
      - 'CLAUDE.md'
  workflow_dispatch:

permissions:
  contents: read

env:
  # The LLVM major of the tool, written here once: the Ubuntu leg's apt source, package and tool say $LLVM_MAJOR.
  LLVM_MAJOR: "23"

jobs:
  clang-tidy:
    strategy:
      fail-fast: false
      matrix:
        # The preset names the tree, build/<preset>, and the build type; the same commands build it on a laptop
        # (CMakePresets.json). The guard in CMakeLists.txt stops a runner of another architecture at Configure.
        include:
          - os: ubuntu-latest
            preset: relwithdebinfo-linux-x86_64
          - os: macos-latest
            preset: relwithdebinfo-macos-arm64
    runs-on: ${{ matrix.os }}
    # Far above a normal run; the bound is for a hung step, which otherwise runs until GitHub's six-hour job cap.
    timeout-minutes: 30

    steps:
    - uses: actions/checkout@v6

    # The key is fetched to the runner's temp directory and checked against the fingerprint before apt is told to trust it.
    - name: Install clang-tidy ${{ env.LLVM_MAJOR }} (Ubuntu)
      if: runner.os == 'Linux'
      run: |
        . /etc/os-release
        curl -fsSL -o "$RUNNER_TEMP/llvm.asc" https://apt.llvm.org/llvm-snapshot.gpg.key
        found=$(gpg --show-keys --with-colons "$RUNNER_TEMP/llvm.asc" | awk -F: '/^fpr/ { print $10; exit }')
        test "$found" = 6084F3CF814B57C1CF12EFD515CF4D18AF4F7421 || { echo "apt.llvm.org's key is $found" >&2; exit 1; }
        sudo install -D -m 0644 "$RUNNER_TEMP/llvm.asc" /etc/apt/keyrings/apt.llvm.org.asc
        echo "deb [signed-by=/etc/apt/keyrings/apt.llvm.org.asc] https://apt.llvm.org/$VERSION_CODENAME/ llvm-toolchain-$VERSION_CODENAME-$LLVM_MAJOR main" | sudo tee /etc/apt/sources.list.d/llvm.list
        sudo apt-get update
        sudo apt-get install -y --no-install-recommends "clang-tidy-$LLVM_MAJOR"
        echo "CLANG_TIDY=clang-tidy-$LLVM_MAJOR" >> "$GITHUB_ENV"

    # Homebrew's llvm is the latest major and keg-only, so the tool is found by its prefix.
    - name: Install clang-tidy (macOS)
      if: runner.os == 'macOS'
      run: |
        brew install llvm
        echo "CLANG_TIDY=$(brew --prefix llvm)/bin/clang-tidy" >> "$GITHUB_ENV"

    - name: Tool versions
      run: |
        cmake --version | head -1
        "$CLANG_TIDY" --version | head -1

    # -Werror=author -Werror=deprecated: any CMake author or deprecation warning fails the configure, as in ci.yml;
    # test_strict_flags holds the spelling, and test_ci_clang_tidy that this line carries them. The preset
    # names the tree and the build type.
    - name: Configure
      run: cmake --preset ${{ matrix.preset }} -Werror=author -Werror=deprecated -DFLYWHEEL_DAG_CLANG_TIDY="$CLANG_TIDY"

    # The test preset passes --output-on-failure, so a failing unit prints clang-tidy's findings, and noTestsAction: error fails
    # a run that selects no test. The first ctest only prints how many tests the run is (the Total Tests line); the runner's core
    # count is echoed so that it stays a measurement and not an assumption.
    - name: clang-tidy
      run: |
        cores=$(getconf _NPROCESSORS_ONLN)
        echo "runner cores: $cores"
        ctest --preset ${{ matrix.preset }} -N -R '^clang_tidy_' | tail -1
        ctest --preset ${{ matrix.preset }} -R '^clang_tidy_' -j "$cores"
]=])
set(flywheel_dag_sanitizers [=[
# The engine's own tests under a sanitizer, as a workflow of its own: AddressSanitizer with UndefinedBehaviorSanitizer (asan), and
# ThreadSanitizer (tsan). The option is FLYWHEEL_DAG_SANITIZE, whose modes are those of the copy of build-tools
# (cmake/shared/modules/build_tools_sanitizers.cmake), and the presets asan-* and tsan-* set it (CMakePresets.json).
#
# What it runs. The whole suite of a sanitizer tree, with no test selected out: every unit test, the canaries that prove the
# sanitizer is live (sanitizer_canary_*, which commit one deliberate violation each and must be caught), and
# test_sanitizer_coverage, which holds every compile unit and every executable of the tree, the fetched dependencies' included,
# to the mode's options. A finding is a failing test, and halt_on_error makes ThreadSanitizer stop at the first report.
#
# A workflow of its own, so that a red sanitizer run cannot mask whether the build in ci.yml is green, and so that the time of an
# instrumented build is not spent on every push.
#
# Linux only: LeakSanitizer exists only there (Apple's runtime answers "detect_leaks is not supported on this platform"), and the
# runner's GCC is the compiler that rejects what the others accept. The runtime options are in the Test step's env, and
# test_ci_sanitizers holds the ones that must hold. A local run on a Mac leaves out detect_leaks.
#
# No cache of any kind: a dependency tree restored from the other mode would be silent partial instrumentation, and
# test_sanitizer_coverage would be the only thing to say so.
#
# When it runs. Every night, both jobs, so that a finding is reported up to a day after the commit that caused it; and on
# demand, either job or both: Actions > Sanitizers > Run workflow, or `gh workflow run sanitizers.yml --ref main -f which=both` (or
# `which=asan`, or `which=tsan`).
#
# The same locally, on a Linux host (the presets are asan-linux-arm64 and tsan-linux-arm64 on an aarch64 one):
#   cmake --preset asan-linux-x86_64 -Werror=author -Werror=deprecated
#   cmake --build --preset asan-linux-x86_64 --parallel 4
#   ASAN_OPTIONS=detect_stack_use_after_return=1:strict_string_checks=1:detect_leaks=1 ctest --preset asan-linux-x86_64
name: Sanitizers

on:
  schedule:
    # An odd minute, since GitHub delays scheduled runs at the start of an hour. A scheduled run has no input, so it runs the
    # fallthrough of the matrix below.
    - cron: "17 3 * * *"
  workflow_dispatch:
    inputs:
      which:
        description: "Which sanitizer"
        type: choice
        options:
          - both
          - asan
          - tsan
        default: both

permissions:
  contents: read

# A newer run with the same `which` cancels the one in flight.
concurrency:
  group: ${{ github.workflow }}-${{ inputs.which }}
  cancel-in-progress: true

jobs:
  sanitize:
    name: ${{ matrix.kind }}
    strategy:
      fail-fast: false
      matrix:
        # The kinds to run: asan alone, tsan alone, or both, which is also what a run with no input gets.
        kind: ${{ fromJSON(inputs.which == 'asan' && '["asan"]' || inputs.which == 'tsan' && '["tsan"]' || '["asan","tsan"]') }}
    runs-on: ubuntu-latest
    # About twice what a cold run takes; the bound is for a hung test, which otherwise runs until GitHub's six-hour cap.
    timeout-minutes: 15
    env:
      # The preset names the tree, build/<preset>, the build type and the mode; the same commands build it on a laptop
      # (CMakePresets.json). The guard in CMakeLists.txt stops a runner of another architecture at Configure.
      PRESET: ${{ matrix.kind }}-linux-x86_64

    steps:
    - uses: actions/checkout@v6

    - name: Tool versions
      run: |
        cmake --version | head -1
        c++ --version | head -1
        uname -r
        echo "runner cores: $(getconf _NPROCESSORS_ONLN)"

    # ThreadSanitizer maps its shadow memory at fixed addresses, and a kernel with more address-space randomisation than the
    # mapping allows makes every instrumented program die at start-up. The value is logged before and after, so that a run says
    # whether the image needed it. The runner's user cannot read the sysctl, so every command on it goes through sudo.
    - name: Address-space randomisation (tsan)
      if: matrix.kind == 'tsan'
      run: |
        bits=$(sudo sysctl -n vm.mmap_rnd_bits)
        echo "vm.mmap_rnd_bits before: $bits"
        if [ "$bits" -gt 28 ]; then
          sudo sysctl -w vm.mmap_rnd_bits=28
        fi
        echo "vm.mmap_rnd_bits after: $(sudo sysctl -n vm.mmap_rnd_bits)"

    # -Werror=author -Werror=deprecated: any CMake author or deprecation warning fails the run, as in ci.yml;
    # test_strict_flags holds the spelling, and test_ci_sanitizers that this line carries them.
    # A compiler warning in this project's own code fails it too, with no flag here: -Werror is the project's default, and
    # test_warning_option holds that no workflow names the option that relaxes it. The build type and the mode are the
    # preset's, and nothing here sets them.
    - name: Configure
      run: cmake --preset ${{ env.PRESET }} -Werror=author -Werror=deprecated

    - name: Build
      run: cmake --build --preset ${{ env.PRESET }} --parallel 4

    # The whole suite: no -R, no -E. The test preset passes --output-on-failure and --timeout 120, and fails a run that finds no
    # tests. detect_leaks is the part macOS cannot do. halt_on_error makes ThreadSanitizer stop at its first report; UBSan stops
    # on its own, through -fno-sanitize-recover=undefined.
    - name: Test
      env:
        ASAN_OPTIONS: detect_stack_use_after_return=1:strict_string_checks=1:detect_leaks=1
        UBSAN_OPTIONS: print_stacktrace=1
        TSAN_OPTIONS: halt_on_error=1:second_deadlock_stack=1
      run: ctest --preset ${{ env.PRESET }}
]=])
set(cryptocogs_clang_tidy [=[
# clang-tidy over this project's own sources, as a CI job: the clang_tidy_ tests of plan clang-tidy-opt-in-test-step (#<cut>34). See
# docs/<cut>plans/clang-tidy-ci-job.md (#<cut>49).
#
# Why it exists. Plan clang-tidy-opt-in-test-step added the gate off by default and left CI out, because 72 of its 77 units were
# red and a job that is red gates nothing. Plan clear-clang-tidy-findings cleared the findings (#<cut>46), and since then nothing has
# stopped a new one from landing unseen except somebody turning the gate on by hand.
#
# What it runs. Nothing is built: clang-tidy reads <tree>/compile_commands.json, so the job configures a tree with
# CRYPTOCOGS_CLANG_TIDY set and runs the tests whose names begin clang_tidy_: one per translation unit, and the six that prove
# the gate bites (the version, the checks, the units, three canaries). CRYPTOCOGS_BUILD_BENCHMARKS is ON so that the benchmark
# units are held too: a tree without it does not compile them, so it has no test for them. The tree is the Debug one, the kind the
# gate was proven on (the Mac, the ubuntu-dev container) and the one the editor reads (.clangd).
#
# A workflow of its own, like sanitizers.yml, so that a red lint run cannot mask whether the normal gate is green. It has no
# caches on purpose (plan clang-tidy-ci-job, D1): a hit of the main workflow's would save about 23 s of a job of 3 to 4.5 minutes
# (three runs measured), and would force the Release tree and leave the benchmarks off. Shallow clones (#<cut>54) are the way to a
# shorter cold configure.
#
# The LLVM major is written once, in the env below, and test_ci_clang_tidy holds it to CRYPTOCOGS_CLANG_TIDY_MAJOR in
# cmake/cryptocogs_clang_tidy.cmake; clang_tidy_version fails the run on any other major. apt.llvm.org is the LLVM project's own
# apt repository, one per major and Ubuntu codename. Its signing key is checked against the fingerprint LLVM publishes before apt
# is told to trust it (the same value as in flywheel-dag's job and in a container's Dockerfile). If the repository has no
# source for a new codename, apt-get update fails and there is no fallback to another major.
#
# When it runs. For every push and pull request to main that changes more than documentation, and on demand: Actions >
# clang-tidy > Run workflow, or `gh workflow run clang-tidy.yml --ref main`. The ignore lists are the main workflow's, and
# test_ci_paths holds them equal to it, under both triggers (plan clang-tidy-ci-job, D2). It was run on demand alone first, twice,
# so that the toolchain's opinion was read before it could put a red mark on main.
#
# The same locally (the Mac's tree is debug-macos-arm64, and its clang-tidy is Homebrew's):
#   cmake --preset debug-linux-x86_64 -DCRYPTOCOGS_BUILD_BENCHMARKS=ON -DCRYPTOCOGS_CLANG_TIDY=clang-tidy-23
#   ctest --preset debug-linux-x86_64 -R '^clang_tidy_' -j4
name: clang-tidy

on:
  push:
    branches: [ "main" ]
    # Documentation builds nothing and tests nothing, so a change to only these paths does not run the job (plan
    # ci-skip-docs-only). A run starts unless every changed path matches. test_ci_paths holds this list equal to the main
    # workflow's, and the same under pull_request.
    paths-ignore:
      - 'docs/**'
      - 'CLAUDE.md'
  pull_request:
    branches: [ "main" ]
    paths-ignore:
      - 'docs/**'
      - 'CLAUDE.md'
  workflow_dispatch:

permissions:
  contents: read

env:
  # The LLVM major of the tool. Written here once: the apt source, the package and the command below say $LLVM_MAJOR.
  LLVM_MAJOR: "23"
  # The preset (CMakePresets.json) names the tree, build/debug-linux-x86_64, and sets its build type, Debug. A runner of another
  # architecture fails at the Configure step, and the build-tree guard in CMakeLists.txt says which preset to use.
  PRESET: debug-linux-x86_64

jobs:
  clang-tidy:
    runs-on: ubuntu-latest

    # Hard ceiling, so that a hung step cannot hold a runner for the default six hours. flywheel-dag's job on the same image
    # takes under two minutes, and this one has a cold configure and more units, so 15 minutes is several times what to expect.
    timeout-minutes: 15

    steps:
    - uses: actions/checkout@v6

    # The key is fetched to the runner's temp directory and checked against the fingerprint before apt is told to trust it.
    - name: Add apt.llvm.org
      run: |
        . /etc/os-release
        curl -fsSL -o "$RUNNER_TEMP/llvm.asc" https://apt.llvm.org/llvm-snapshot.gpg.key
        found=$(gpg --show-keys --with-colons "$RUNNER_TEMP/llvm.asc" | awk -F: '/^fpr/ { print $10; exit }')
        test "$found" = 6084F3CF814B57C1CF12EFD515CF4D18AF4F7421 || { echo "apt.llvm.org's key is $found" >&2; exit 1; }
        sudo install -D -m 0644 "$RUNNER_TEMP/llvm.asc" /etc/apt/keyrings/apt.llvm.org.asc
        echo "deb [signed-by=/etc/apt/keyrings/apt.llvm.org.asc] https://apt.llvm.org/$VERSION_CODENAME/ llvm-toolchain-$VERSION_CODENAME-$LLVM_MAJOR main" | sudo tee /etc/apt/sources.list.d/llvm.list

    # One apt-get update for both sources. libcurl4-openssl-dev only suggests the other two on Ubuntu, so all three are named, as
    # in the main workflow; nothing is compiled, so no ccache.
    - name: Install dependencies and clang-tidy
      run: |
        sudo apt-get update
        sudo apt-get install -y libcurl4-openssl-dev libssl-dev zlib1g-dev
        sudo apt-get install -y --no-install-recommends "clang-tidy-$LLVM_MAJOR"

    # What the runner is, in the log, because the compile database is GCC's and clang-tidy reads the headers that GCC would.
    - name: Tool versions
      run: |
        cmake --version | head -1
        c++ --version | head -1
        "clang-tidy-$LLVM_MAJOR" --version | head -2

    # Nothing is built: clang-tidy reads <tree>/compile_commands.json. The benchmarks are on so that their units are held too.
    - name: Configure CMake
      run: cmake --preset ${{env.PRESET}} -DCRYPTOCOGS_BUILD_BENCHMARKS=ON "-DCRYPTOCOGS_CLANG_TIDY=clang-tidy-$LLVM_MAJOR"

    # The test preset carries --output-on-failure, so a red unit prints clang-tidy's findings, and fails a run that selects no
    # test. The first command only prints how many tests the run is (the Total Tests line); nproc is echoed so that the runner's
    # core count stays a measurement and not an assumption.
    - name: clang-tidy
      run: |
        echo "runner cores: $(nproc)"
        ctest --preset ${{env.PRESET}} -N -R '^clang_tidy_' | tail -1
        ctest --preset ${{env.PRESET}} -R '^clang_tidy_' -j "$(nproc)"
]=])
set(cryptocogs_cmake_single_platform [=[
# This starter workflow is for a CMake project running on a single platform. There is a different starter workflow if you need cross-platform coverage.
# See: https://github.com/actions/starter-workflows/blob/main/ci/cmake-multi-platform.yml
name: CMake on a single platform

on:
  push:
    branches: [ "main" ]
    # Documentation builds nothing and tests nothing, so a change to only these paths does not run CI (plan ci-skip-docs-only,
    # #<cut>40). A run starts unless every changed path matches, so a path that is not named here runs CI. README.md is not named on
    # purpose: test_cmake_floor reads it. test_ci_paths holds this list, which must be the same under pull_request and in
    # clang-tidy.yml.
    paths-ignore:
      - 'docs/**'
      - 'CLAUDE.md'
  pull_request:
    branches: [ "main" ]
    paths-ignore:
      - 'docs/**'
      - 'CLAUDE.md'
  # Manual trigger: a cache can only be measured by a second run on an unchanged tree, and that should not cost a
  # junk commit (plan ci-cache).
  workflow_dispatch:

env:
  # CI's platform is Linux on x86_64, built as Release. The preset (CMakePresets.json) names the tree,
  # build/release-linux-x86_64, and sets its build type; a runner of another architecture fails at the
  # Configure step, and the build-tree guard in CMakeLists.txt says which preset to use (plan platform-build-dirs).
  PRESET: release-linux-x86_64
  # How much ccache may keep. Every run saves a snapshot of its directory (the commit is in the cache key below), so this
  # bounds what a run uploads and what the repository's 10 GB is divided by (plan ci-cache, D5).
  CCACHE_MAXSIZE: 500M

jobs:
  build:
    # The configure, build and test commands are the same on any platform, through the presets.
    # You can convert this to a matrix build if you need cross-platform coverage: one preset per leg.
    # See: https://docs.github.com/en/free-pro-team@latest/actions/learn-github-actions/managing-complex-workflows#using-a-build-matrix
    runs-on: ubuntu-latest

    steps:
    - uses: actions/checkout@v6

    # libcurl4-openssl-dev only suggests the other two on Ubuntu, so all three are named. ccache comes from plan ci-cache.
    - name: Install dependencies
      run: sudo apt-get update && sudo apt-get install -y libcurl4-openssl-dev libssl-dev zlib1g-dev ccache

    # Which CMake and which compiler the runner has. The floor (CMake 4.0) and the standard (C++23) of plan cmake4-cxx23 are only
    # as good as the image, so the log says what ran before Configure, which stops on either. The same two versions are the
    # toolchain in the cache keys below: a compile cached by another compiler must not be reused, and ubuntu-latest hands out
    # more than one CMake in the same afternoon (4.4.4 and 4.4.5 on 2026-11-04).
    - name: Tool versions
      id: toolchain
      run: |
        cmake --version | head -1
        c++ --version | head -1
        echo "id=$(c++ -dumpfullversion)-$(cmake --version | head -1 | tr ' ' '_')" >> "$GITHUB_OUTPUT"

    # cmake/shared/ is a copy of build-tools at a tag. test_build_tools_copy holds it to its MANIFEST; this holds it, and
    # the MANIFEST, to the tag.
    - name: The copy of build-tools
      run: cmake -DCOPY_DIR=cmake/shared -DSCRATCH_DIR="$RUNNER_TEMP" -P cmake/shared/checks/check_copy_tag.cmake

    # Cache the FetchContent trees: build/release-linux-x86_64/_deps holds the cloned sources and the dependencies' build
    # outputs. A hit removes the seven git clones, which are most of Configure (nlohmann_json's full history alone takes
    # 15 of its 25 s), and the dependencies' compiles.
    #
    # Two things set it apart from a plain cache of `_deps` (plan ci-cache):
    #  - Under CMake 4 (CMP0168 is NEW) FetchContent keeps its "already cloned" stamps in <tree>/CMakeFiles/fc-stamp and
    #    fc-tmp, not in _deps, so restoring _deps alone still clones all seven. A hit therefore configures with
    #    FETCHCONTENT_FULLY_DISCONNECTED=ON (below): nothing is downloaded or updated, and the restored sources are trusted.
    #  - The .git directories are left out of the saved entry. They are 436 of the 473 MB (405 of the compressed MB), and
    #    nothing reads them on a hit. The last step of the job deletes them, because a pattern in `path` cannot: the action
    #    hands tar the _deps directory itself, and tar takes everything under it (run 41879448286 saved 407 MB with a
    #    `!` pattern there).
    #
    # Because the restored sources are trusted, the key covers everything that can change what is in them: the toolchain
    # (the build outputs are in the tree too), and every file that pins a dependency. There are two, CMakeLists.txt and
    # tests/CMakeLists.txt. test_ci_cache_key fails when a file that declares a dependency is missing from the list, and
    # reads the key from its one line, so keep it on one line ending in hashFiles(...).
    #
    # Deliberately no restore-keys: a partial match would restore the sources of other pins. Assumes the fixed workspace
    # path of the ccache step.
    - name: Cache third-party dependencies
      id: deps
      uses: actions/cache@v6
      with:
        path: ${{github.workspace}}/build/${{env.PRESET}}/_deps
        key: deps-${{runner.os}}-${{runner.arch}}-${{env.PRESET}}-${{steps.toolchain.outputs.id}}-${{hashFiles('CMakeLists.txt', 'tests/CMakeLists.txt')}}

    # ccache covers what costs: 98% of the build is compiling (plan ci-cache). Its entries are content-addressed over the
    # compiler, its flags and the preprocessed source, so a stale or foreign entry just misses and cannot be wrong; that is
    # why restore-keys is safe here. The commit in the key makes every run save its own snapshot, and the restore-keys pick
    # up the most recent earlier one: the latest of the same toolchain first, and then, when a run lands on the other CMake
    # of the afternoon, the latest of any. Degrades to a no-op on a miss.
    #
    # This assumes a fixed workspace path, /home/runner/work/cryptocogs/cryptocogs, which ccache hashes into its entries.
    # It holds on hosted runners and would not under a container or a self-hosted runner.
    - name: Cache ccache
      uses: actions/cache@v6
      with:
        path: ~/.cache/ccache
        key: ccache-${{runner.os}}-${{env.PRESET}}-${{steps.toolchain.outputs.id}}-${{github.sha}}
        restore-keys: |
          ccache-${{runner.os}}-${{env.PRESET}}-${{steps.toolchain.outputs.id}}-
          ccache-${{runner.os}}-${{env.PRESET}}-

    - name: Configure CMake
      # Through the preset, which names the tree and sets CMAKE_BUILD_TYPE and nothing else, so the launcher is CI's own.
      # On a hit of the dependency cache it also stops FetchContent from downloading anything (see that step).
      run: >
        cmake --preset ${{env.PRESET}}
        -DCMAKE_CXX_COMPILER_LAUNCHER=ccache
        ${{ steps.deps.outputs.cache-hit == 'true' && '-DFETCHCONTENT_FULLY_DISCONNECTED=ON' || '' }}

    - name: Build
      # -j: the build is compile-bound. In run 41852041317, 401 of the 408 s were compiles and 6.5 s were links, and
      # building serially left every core but one idle. nproc is echoed so that the runner's core count stays a
      # measurement and not an assumption (plan ci-cache).
      #
      # ccache: the first line says where the cache lives and how large it may grow (never a failure if ccache words it
      # differently). -z zeroes the counters, so that -s after the build reports this build's hits and misses, and the size
      # of the cache that the post step of the Cache ccache step is about to save.
      run: |
        echo "runner cores: $(nproc)"
        ccache --show-config | grep -E 'cache_dir|max_size' || true
        ccache -z
        cmake --build --preset ${{env.PRESET}} -j $(nproc)
        ccache -s

    - name: Test
      # The test preset carries --output-on-failure, and fails a run that finds no tests.
      # See https://cmake.org/cmake/help/latest/manual/ctest.1.html for more detail
      run: ctest --preset ${{env.PRESET}}

    # The post action of Cache third-party dependencies saves _deps after this step, and only when the cache missed. Without
    # the .git directories the entry is tens of MB and not 407 (see that step). The tree is discarded with the job, and a
    # failed job saves nothing, so nothing is lost by deleting them last.
    - name: Drop the dependencies' .git directories
      if: steps.deps.outputs.cache-hit != 'true'
      run: rm -rf ${{github.workspace}}/build/${{env.PRESET}}/_deps/*-src/.git
]=])
set(cryptocogs_sanitizers [=[
# Sanitizer builds of the whole suite: AddressSanitizer + UndefinedBehaviorSanitizer ("asan") and ThreadSanitizer
# ("tsan"). See docs/<cut>plans/sanitizer-option-and-presets.md (#<cut>30).
#
# Why it exists. Plan platform-build-dirs built both trees by hand and found two data races in the tests (#<cut>27, #<cut>28) that nothing
# had ever looked for. Nothing ran a sanitizer in CI, so a bug of that kind shows itself only when a toolchain
# change happens to expose it, or when someone builds the tree by hand again.
#
# A separate workflow from cmake-single-platform.yml, so a red sanitizer run cannot mask whether the normal gate is
# green. It has no caches on purpose (plan sanitizer-option-and-presets, D7): a run is a few minutes of free time on a public
# repository, and a dependency tree restored from the wrong mode would be partial instrumentation with no error to say so.
#
# When it runs. Nightly at 03:41 UTC, both modes, and on demand (Actions > Sanitizers > Run workflow; `which` picks one job
# or both). tsan joined the nightly after #<cut>27 and #<cut>28 were fixed (plan tsan-races-in-the-tests) and five consecutive tsan dispatch
# runs were green (41903619210, 41904405730, 41905586543, 41906615392, 41907779281), because ThreadSanitizer reports a race only
# when it sees both accesses and a single green run proves little (plan sanitizer-option-and-presets, D7). Before that, the first
# dispatch of both (run 41895626568) had asan green and tsan red on exactly those two tests, `Execute.BlocksUntilResponse` and
# `WsReconnectSession.BackoffResetsAfterSuccessfulReconnect`, and nothing else.
#
# The same build locally, one tree per kind (the preset names it, build/asan-linux-x86_64, and sets
# CRYPTOCOGS_SANITIZE; on the Mac it is asan-macos-arm64, and cmake --list-presets shows the host's):
#   cmake --preset asan-linux-x86_64 && cmake --build --preset asan-linux-x86_64 -j
#   cmake --preset tsan-linux-x86_64 && cmake --build --preset tsan-linux-x86_64 -j
name: Sanitizers

on:
  schedule:
    # Off the top of the hour, when the hosted runners are busiest. Runs on the default branch. A scheduled run has no
    # `which`, so the matrix below gives it both modes.
    - cron: '41 3 * * *'
  workflow_dispatch:
    inputs:
      which:
        description: Which sanitizer job to run
        type: choice
        options: [both, asan, tsan]
        default: both

permissions:
  contents: read

# A newer dispatch of the same job set cancels the one in flight.
concurrency:
  group: sanitizers-${{ github.ref }}-${{ inputs.which || 'scheduled' }}
  cancel-in-progress: true

jobs:
  sanitize:
    name: ${{ matrix.kind }}
    runs-on: ubuntu-latest

    env:
      # The preset (CMakePresets.json) names the tree, build/asan-linux-x86_64, and sets its build type, RelWithDebInfo
      # (-O2 -g: speed, and the line numbers a sanitizer report needs), and CRYPTOCOGS_SANITIZE. The matrix key is the
      # kind, asan or tsan. A runner of another architecture fails at the Configure step, and the build-tree guard in
      # CMakeLists.txt says which preset to use.
      PRESET: ${{ matrix.kind }}-linux-x86_64

    # Hard ceiling, so that a hung test (a TSan deadlock, say) cannot hold a runner for the default six hours. Set from
    # the cold runs on the 4-core runner, which are all there are, since no cache makes a run warm: asan took 7 min 43 s,
    # 8 min 46 s and 10 min 2 s, and tsan 4 min 10 s to 7 min 6 s over seven runs. The apt step varies from 10 to 156 s
    # (#<cut>41), so 20 minutes is about 2 times the slowest seen. Raise it if a run ever gets near.
    timeout-minutes: 20

    strategy:
      # One mode red must not hide the other.
      fail-fast: false
      matrix:
        # A dispatch's `which` picks the modes (its default is both). A run with no `which`, the nightly, falls through
        # to both.
        kind: ${{ fromJSON(inputs.which == 'tsan' && '["tsan"]' || inputs.which == 'asan' && '["asan"]' || '["asan","tsan"]') }}

    steps:
    - uses: actions/checkout@v6

    # libcurl4-openssl-dev only suggests the other two on Ubuntu, so all three are named, as in the main workflow.
    - name: Install dependencies
      run: sudo apt-get update && sudo apt-get install -y libcurl4-openssl-dev libssl-dev zlib1g-dev

    # What the runner is, in the log, because the sanitizers' runtimes come with the compiler. And the one thing
    # ThreadSanitizer needs of the kernel: it maps its shadow memory at fixed addresses, and a kernel that randomises
    # mmap beyond 28 bits can place something in the way, so that the process dies at start-up with "FATAL:
    # ThreadSanitizer: unexpected memory mapping" before a single test runs. Recent Ubuntu images raise the default (32
    # on 6.x kernels), so this lowers it for the tsan job only when it is higher. The value before and after goes in the
    # log, so that the image's behaviour is recorded and not assumed.
    - name: Runner facts and the mmap entropy ThreadSanitizer needs
      run: |
        echo "kernel: $(uname -r)"
        echo "c++:    $(c++ --version | head -1)"
        echo "cmake:  $(cmake --version | head -1)"
        echo "cores:  $(nproc)"
        before="$(sysctl -n vm.mmap_rnd_bits 2>/dev/null || echo none)"
        echo "vm.mmap_rnd_bits before: ${before}"
        if [ "${{ matrix.kind }}" = "tsan" ] && [ "${before}" != "none" ] && [ "${before}" -gt 28 ]; then
          sudo sysctl -w vm.mmap_rnd_bits=28
          echo "vm.mmap_rnd_bits after:  $(sysctl -n vm.mmap_rnd_bits)"
        fi

    - name: Configure CMake
      run: cmake --preset ${{env.PRESET}}

    - name: Build
      run: |
        echo "runner cores: $(nproc)"
        cmake --build --preset ${{env.PRESET}} -j $(nproc)

    # The runtime options live here, and are repeated in CLAUDE.md for local runs (a local macOS run's differ on
    # purpose: LeakSanitizer is Linux-only).
    #
    # ASAN: detect_stack_use_after_return and strict_string_checks widen what ASan sees; detect_leaks gates the job, since
    # the Linux run of plan platform-build-dirs was clean.
    #
    # UBSAN: the build is -fno-sanitize-recover=undefined, so the first report aborts the test; print_stacktrace says where.
    #
    # TSAN: halt_on_error stops at the first race. ThreadSanitizer finds a race only when it sees both accesses, so a clean
    # run proves less than a clean ASan run does. There is no suppression file (plan sanitizer-option-and-presets, D6): one would
    # need Rob's OK and a comment naming its cause.
    #
    # The test preset carries --output-on-failure and fails a run that finds no tests. The sanitizer canaries run here:
    # sanitizer_canary_* prove the options are live and test_sanitizer_coverage proves every compile unit and executable
    # carries them.
    - name: Test
      env:
        ASAN_OPTIONS: detect_stack_use_after_return=1:strict_string_checks=1:detect_leaks=1
        UBSAN_OPTIONS: print_stacktrace=1
        TSAN_OPTIONS: halt_on_error=1:second_deadlock_stack=1
      run: ctest --preset ${{env.PRESET}}
]=])

foreach(checkout IN ITEMS flywheel-dag flywheel-dag-off)
    put(${checkout} .github/workflows/clang-tidy.yml "${flywheel_dag_clang_tidy}")
    put(${checkout} .github/workflows/sanitizers.yml "${flywheel_dag_sanitizers}")
endforeach()
put(flywheel-dag .github/workflows/ci.yml "${flywheel_dag_ci}")
with_option(ci_off "${flywheel_dag_ci}" "matrix.preset }} -Werror=author -Werror=deprecated" FLYWHEEL_DAG_WARNINGS_AS_ERRORS)
put(flywheel-dag-off .github/workflows/ci.yml "${ci_off}")
expect_pass("flywheel-dag's workflows" flywheel-dag FLYWHEEL_DAG_WARNINGS_AS_ERRORS
            "no line of the 3 workflows (ci.yml, clang-tidy.yml, sanitizers.yml) names FLYWHEEL_DAG_WARNINGS_AS_ERRORS")
expect_report("flywheel-dag's workflows, its configure step passing the option" flywheel-dag-off FLYWHEEL_DAG_WARNINGS_AS_ERRORS
    ".github/workflows/ci.yml:60: FLYWHEEL_DAG_WARNINGS_AS_ERRORS")

foreach(checkout IN ITEMS cryptocogs cryptocogs-off)
    put(${checkout} .github/workflows/clang-tidy.yml "${cryptocogs_clang_tidy}")
    put(${checkout} .github/workflows/sanitizers.yml "${cryptocogs_sanitizers}")
endforeach()
put(cryptocogs .github/workflows/cmake-single-platform.yml "${cryptocogs_cmake_single_platform}")
with_option(main_off "${cryptocogs_cmake_single_platform}" "-DCMAKE_CXX_COMPILER_LAUNCHER=ccache" CRYPTOCOGS_WARNINGS_AS_ERRORS)
put(cryptocogs-off .github/workflows/cmake-single-platform.yml "${main_off}")
expect_pass("cryptocogs' workflows" cryptocogs CRYPTOCOGS_WARNINGS_AS_ERRORS
            "no line of the 3 workflows (clang-tidy.yml, cmake-single-platform.yml, sanitizers.yml) names CRYPTOCOGS_WARNINGS_AS_ERRORS")
expect_report("cryptocogs' workflows, its configure step passing the option" cryptocogs-off CRYPTOCOGS_WARNINGS_AS_ERRORS
    ".github/workflows/cmake-single-platform.yml:112: CRYPTOCOGS_WARNINGS_AS_ERRORS")

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_workflow_options_fixtures failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_workflow_options_fixtures: ok (${cases} cases)")
