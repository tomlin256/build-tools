# check_ci_paths_fixtures.cmake — test_ci_paths_fixtures: checks/check_ci_paths.cmake accepts workflows that ignore only files
# that no run of theirs reads, and refuses the others, naming each with its file and line.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_ci_paths_fixtures.cmake
#
# It writes a small project under SCRATCH_DIR, copies it for each case and writes the case's workflows into the copy, and runs
# SOURCE_DIR/checks/check_ci_paths.cmake over it. The project's scripts name the files that they read as ${SOURCE_DIR} and a
# name; this file writes that reference from parts, so that build-tools' own test_ci_paths finds no such name in it.
#
# What it holds:
#
#   - accepts: one list under both triggers, in another order, quoted, and with comments, some of which name a key; a workflow
#     with no list beside one with a list, and one with neither trigger, which is skipped; a .yaml file; a lint workflow that
#     ignores files that a check reads, its tests selected by -R and LINT_TESTS in each spelling, beside a comment that names
#     ctest, and selected by an expression that holds a | in quotes, before && and a command that runs no ctest; a file that only
#     a script outside CHECK_DIRS names, or only as a directory; a directory of CHECK_DIRS written with a slash at its end; a path
#     that only INPUTS or READS would protect, when it is not given; an entry that names a file at the top whose name starts with
#     build; under SAME_LISTS every list the same, and without it lists that differ between workflows;
#   - refuses, each named: no workflow; none that a push or a pull request starts; a workflow in .GitHub/workflows, which is no
#     workflow on any system; one whose extension is in capitals, which is read; the triggers on the line of 'on:', a quoted
#     'on', triggers at another indentation; an entry that is a pattern; one that matches no file, one in another case, and one
#     under a directory that the check skips; one that covers each kind of build input, and a file and a directory of INPUTS; one
#     that covers a file that a script names, in each directory of CHECK_DIRS and below it, and a file and a directory of READS;
#     a lint workflow run without LINT_TESTS, or with a ctest command that selects its tests otherwise, or that follows the
#     lint's on its line after &&, ||, ;, | or &, or with none; two lists in one workflow that differ, and a list under one
#     trigger only; a paths filter, a list on the line of its key or of its trigger, a quoted key, a key at another indentation,
#     a key with no entry, and an empty entry; no workflow with a list, and no file that a check reads; under SAME_LISTS a
#     workflow with one trigger, one with no list, an empty list (refused without SAME_LISTS too), and lists that differ between
#     workflows; and every problem of a tree in one run;
#   - the parameters: an entry of CHECK_DIRS, READS or INPUTS that is not there, or is written another way, or is under a
#     directory that the check skips, a directory of CHECK_DIRS that holds no script, each named and all in one run; no
#     SOURCE_DIR, one that is not a directory, no CHECK_DIRS, and a SAME_LISTS that is not a switch.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the script and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_ci_paths_fixtures.cmake")
    endif()
endforeach()
set(script "${SOURCE_DIR}/checks/check_ci_paths.cmake")
if(NOT EXISTS "${script}")
    message(FATAL_ERROR "test_ci_paths_fixtures: ${script} does not exist")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${SCRATCH_DIR}/run-${suffix}")
set(failures "")
set(cases 0)

# ── the project ──────────────────────────────────────────────────────────────
# put(<file> <text>): <scratch>/project/<file>, holding the text.
function(put file text)
    get_filename_component(directory "${scratch}/project/${file}" DIRECTORY)
    file(MAKE_DIRECTORY "${directory}")
    file(WRITE "${scratch}/project/${file}" "${text}")
endfunction()

# The build inputs, one of each kind.
put(CMakeLists.txt "project(fixture LANGUAGES CXX)\nadd_subdirectory(src)\n")
put(CMakePresets.json "{ \"version\": 6 }\n")
put(.clang-tidy "Checks: '-*'\n")
put(cmake/fixture.cmake "set(FIXTURE_ON ON)\n")
put(cmake/fixture-config.cmake.in "set(FIXTURE_VERSION @PROJECT_VERSION@)\n")
put(src/CMakeLists.txt "add_library(fixture a.cpp)\n")
put(src/a.cpp "int a() { return 1; }\n")
put(include/fixture/a.hpp "int a();\n")
put(include/fixture/a.inl "inline int b() { return 2; }\n")
put(.github/labels.txt "fixture\n")
# Files that only INPUTS makes build inputs.
put(tools/canary/probe.txt "a probe\n")
put(data/input.txt "an input\n")
# Documentation, and files that the checks read.
put(README.md "A project.\n")
put(CLAUDE.md "Rules.\n")
put(docs/guide.md "A guide.\n")
put(docs/more/deep.md "Deeper.\n")
put(notes/read.txt "Read by checks/check_notes.cmake.\n")
put(notes/todo.txt "Read by nothing.\n")
put(notes/deep/read.txt "Read by tests/sub/check_deep.cmake.\n")
put(misc/unread.txt "Named by a script outside CHECK_DIRS, and below a directory that a script in it names.\n")
# What a checkout holds at its top that is not its own.
put(.cache/clangd/index.txt "an editor's cache\n")
put(build/debug/notes.txt "a build tree\n")
# The scripts. Each names what it reads as ${SOURCE_DIR}/<name>, written here from parts.
set(root "\${SOURCE_DIR}")
put(tests/check_readme.cmake "file(READ \"${root}/README.md\" text)\n")
put(tests/sub/check_deep.cmake "file(READ \"${root}/notes/deep/read.txt\" text)\n")
put(tests/check_misc.cmake "file(GLOB found \"${root}/misc/\" \"*.txt\")\n")
put(checks/check_notes.cmake "file(READ \"${root}/notes/read.txt\" text)\n")
put(scripts/check_other.cmake "file(READ \"${root}/misc/unread.txt\" text)\n")

# tree(<case>): a copy of the project, as <scratch>/<case>.
function(tree case)
    file(COPY "${scratch}/project/" DESTINATION "${scratch}/${case}")
endfunction()

# workflow(<case> <file> <text>): the workflow <file> of the case.
function(workflow case file text)
    file(WRITE "${scratch}/${case}/.github/workflows/${file}" "${text}")
endfunction()

# listed(<case> <file> <entries> [<steps>]): a workflow that a push and a pull request start, with <entries> under both triggers,
# each quoted on a line of its own, and <steps>, by default a ctest command that selects no test. The push list's key is on line
# 4 and its entries from line 5; the pull_request list's key is on line 7 + <count> and its entries from the line after. So a
# workflow of one entry has it on lines 5 and 9.
function(listed case file entries)
    set(steps "    - run: ctest --preset fixture\n")
    if(ARGC GREATER 3)
        set(steps "${ARGV3}")
    endif()
    set(lines "")
    foreach(entry IN LISTS entries)
        string(APPEND lines "      - '${entry}'\n")
    endforeach()
    string(CONCAT text "on:\n  push:\n    branches: [ main ]\n    paths-ignore:\n${lines}"
                       "  pull_request:\n    branches: [ main ]\n    paths-ignore:\n${lines}"
                       "  workflow_dispatch:\n\njobs:\n  test:\n    runs-on: ubuntu-latest\n    steps:\n${steps}")
    workflow("${case}" "${file}" "${text}")
endfunction()

# expect(<label> <PASS|FAIL> <needles> <arguments>...): runs the script with the arguments, each passed as one, and records a
# failure unless it passes, or is refused, as <want> says, and its output, each run of whitespace as one space, says each of
# <needles>, a list.
function(expect label want needles)
    set(arguments "")
    if(ARGC GREATER 3)
        math(EXPR last "${ARGC} - 1")
        foreach(i RANGE 3 ${last})
            string(REPLACE ";" "\\;" argument "${ARGV${i}}")
            list(APPEND arguments "${argument}")
        endforeach()
    endif()
    execute_process(COMMAND "${CMAKE_COMMAND}" ${arguments} -P "${script}"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(want STREQUAL "PASS" AND NOT rc EQUAL 0)
        set(failures "${failures}\n  ${label}: refused, want a pass: ${text}" PARENT_SCOPE)
        return()
    elseif(want STREQUAL "FAIL" AND rc EQUAL 0)
        set(failures "${failures}\n  ${label}: passed, want a refusal: ${text}" PARENT_SCOPE)
        return()
    endif()
    set(missing "")
    foreach(needle IN LISTS needles)
        string(FIND "${text}" "${needle}" at)
        if(at EQUAL -1)
            string(APPEND missing "\n  ${label}: the output does not say '${needle}': ${text}")
        endif()
    endforeach()
    set(failures "${failures}${missing}" PARENT_SCOPE)
endfunction()

set(dirs "-DCHECK_DIRS=tests;checks")
set(wf ".github/workflows")

# ── accepts ──────────────────────────────────────────────────────────────────
tree(same)
workflow(same ci.yml [=[
name: CI

on:
  push:    # a comment that says paths: is no key
    branches: [ "main" ]    # nor is paths-ignore: here
    paths-ignore:    # documentation, and a file that nothing reads
      - 'docs/**'
      # A comment between two entries.
      - 'notes/todo.txt'
  pull_request:
    branches: [ "main" ]
    # The same list, in another order.
    paths-ignore:
      - notes/todo.txt    # read by nothing
      - "docs/**"
  workflow_dispatch:

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
    - run: ctest --preset fixture
]=])
set(same "-DSOURCE_DIR=${scratch}/same")
set(needles "ci.yml ignores docs/**, notes/todo.txt (3 files)" "no list: none" "skipped, with neither trigger: none")
expect("one list under both triggers" PASS "${needles}" "${same}" "${dirs}")
expect("a directory of CHECK_DIRS with a slash at its end" PASS "ci.yml ignores" "${same}" "-DCHECK_DIRS=tests/;checks//")

tree(kinds)
listed(kinds ci.yml "docs/**")
workflow(kinds build.yml "on:\n  push:\n  pull_request:\n\njobs:\n  build:\n    steps:\n    - run: ctest --preset fixture\n")
workflow(kinds nightly.yml "on:\n  schedule:\n    - cron: '17 3 * * *'\n  workflow_dispatch:\n")
set(needles "ci.yml ignores docs/** (2 files)" "no list: build.yml" "skipped, with neither trigger: nightly.yml")
expect("a workflow with no list, and one with neither trigger" PASS "${needles}" "-DSOURCE_DIR=${scratch}/kinds" "${dirs}")

tree(yaml)
listed(yaml ci.yaml "docs/**")
expect("a .yaml workflow" PASS "ci.yaml ignores docs/** (2 files)" "-DSOURCE_DIR=${scratch}/yaml" "${dirs}")

# The lint: every ctest command selects its tests with -R and LINT_TESTS.
set(lint_entries "docs/**;README.md;CLAUDE.md;notes/read.txt")
string(CONCAT lint_steps "    - run: cmake --preset fixture    # a comment that names ctest runs nothing\n"
                         "    - run: |\n"
                         "        ctest --preset fixture -N -R '^lint_' | tail -1\n"
                         "        ctest --preset fixture -R '^lint_' -j 4\n")
set(lint_parameters "-DREADS=CLAUDE.md" "-DLINT_TESTS=^lint_")
tree(lint)
listed(lint ci.yml "docs/**")
listed(lint lint.yml "${lint_entries}" "${lint_steps}")
expect("a lint workflow that ignores files that the checks read" PASS
       "lint.yml ignores docs/**, README.md, CLAUDE.md, notes/read.txt (5 files, and runs only the lint)"
       "-DSOURCE_DIR=${scratch}/lint" "${dirs}" ${lint_parameters})
tree(lint_spellings)
listed(lint_spellings ci.yml "docs/**")
listed(lint_spellings lint.yml "${lint_entries}"
       "    - run: ctest --preset fixture -R \"^lint_\"\n    - run: ctest --preset fixture --tests-regex ^lint_ -j 4\n")
expect("the lint's tests selected in each spelling" PASS "runs only the lint"
       "-DSOURCE_DIR=${scratch}/lint_spellings" "${dirs}" ${lint_parameters})
# An operator inside quotes joins no commands: the expression is one argument, and the command after && runs no ctest.
tree(lint_quoted)
listed(lint_quoted ci.yml "docs/**")
listed(lint_quoted lint.yml "${lint_entries}" "    - run: ctest --preset fixture -R '^(lint_|format_)' && echo done\n")
expect("the lint's tests selected by an expression that holds a |" PASS "runs only the lint"
       "-DSOURCE_DIR=${scratch}/lint_quoted" "${dirs}" "-DREADS=CLAUDE.md" "-DLINT_TESTS=^(lint_|format_)")

# misc/unread.txt is named by a script outside CHECK_DIRS, and below a directory that a script in it names.
tree(outside)
listed(outside ci.yml "misc/**")
expect("a file that no script of CHECK_DIRS names" PASS "ci.yml ignores misc/** (1 file)"
       "-DSOURCE_DIR=${scratch}/outside" "${dirs}")

# ── the entries ──────────────────────────────────────────────────────────────
tree(pattern)
listed(pattern ci.yml "**.md")
expect("an entry that is a pattern" FAIL "${wf}/ci.yml:5,9: '**.md' is neither a file name nor <dir>/**"
       "-DSOURCE_DIR=${scratch}/pattern" "${dirs}")

tree(no_match)
listed(no_match ci.yml "doc/**;READ.md")
set(needles "${wf}/ci.yml:5,10: doc/** matches no file of the checkout" "${wf}/ci.yml:6,11: READ.md matches no file")
expect("entries that match no file" FAIL "${needles}" "-DSOURCE_DIR=${scratch}/no_match" "${dirs}")

tree(skipped_dirs)
listed(skipped_dirs ci.yml ".cache/**;build/**")
set(needles "${wf}/ci.yml:5,10: .cache/** matches no file of the checkout" "${wf}/ci.yml:6,11: build/** matches no file")
expect("entries under directories that the check skips" FAIL "${needles}" "-DSOURCE_DIR=${scratch}/skipped_dirs" "${dirs}")

# Only a directory at the top is a build tree: a file there whose name starts with build is the checkout's own.
tree(build_file)
file(WRITE "${scratch}/build_file/build_notes.txt" "Notes.\n")
listed(build_file ci.yml "build_notes.txt")
expect("an entry that names a file at the top whose name starts with build" PASS "ci.yml ignores build_notes.txt (1 file)"
       "-DSOURCE_DIR=${scratch}/build_file" "${dirs}")

# An entry matches a path in exact case, as GitHub matches it, on every system.
tree(entry_case)
listed(entry_case ci.yml "DOCS/**;readme.md")
set(needles "${wf}/ci.yml:5,10: DOCS/** matches no file of the checkout" "${wf}/ci.yml:6,11: readme.md matches no file")
expect("entries in another case" FAIL "${needles}" "-DSOURCE_DIR=${scratch}/entry_case" "${dirs}")

# Each kind of build input, and the INPUTS of a project.
foreach(input IN ITEMS CMakeLists.txt src/CMakeLists.txt CMakePresets.json cmake/fixture.cmake cmake/fixture-config.cmake.in
                       src/a.cpp include/fixture/a.hpp include/fixture/a.inl .clang-tidy)
    string(MAKE_C_IDENTIFIER "input_${input}" case)
    tree(${case})
    listed(${case} ci.yml "${input}")
    expect("an entry that covers ${input}" FAIL "${wf}/ci.yml:5,9: ${input} covers the build input ${input}"
           "-DSOURCE_DIR=${scratch}/${case}" "${dirs}")
endforeach()
tree(input_tree)
listed(input_tree ci.yml "src/**")
expect("an entry that covers a tree of build inputs" FAIL
       "${wf}/ci.yml:5,9: src/** covers 2 build inputs, such as src/CMakeLists.txt" "-DSOURCE_DIR=${scratch}/input_tree" "${dirs}")
tree(input_github)
listed(input_github ci.yml ".github/**")
expect("an entry that covers .github/" FAIL "${wf}/ci.yml:5,9: .github/** covers 2 build inputs, such as .github/labels.txt"
       "-DSOURCE_DIR=${scratch}/input_github" "${dirs}")
tree(inputs)
listed(inputs ci.yml "tools/**;data/input.txt")
set(needles "${wf}/ci.yml:5,10: tools/** covers the build input tools/canary/probe.txt"
            "${wf}/ci.yml:6,11: data/input.txt covers the build input data/input.txt")
expect("entries that cover a directory and a file of INPUTS" FAIL "${needles}"
       "-DSOURCE_DIR=${scratch}/inputs" "${dirs}" "-DINPUTS=tools/canary;data/input.txt")
expect("the same entries with no INPUTS" PASS "ci.yml ignores tools/**, data/input.txt (2 files)"
       "-DSOURCE_DIR=${scratch}/inputs" "${dirs}")

# The files that the checks read.
tree(reads_tests)
listed(reads_tests ci.yml "README.md;notes/deep/**")
set(needles "${wf}/ci.yml:5,10: README.md covers README.md, which tests/check_readme.cmake reads, and ${wf}/ci.yml runs the checks"
            "${wf}/ci.yml:6,11: notes/deep/** covers notes/deep/read.txt, which tests/sub/check_deep.cmake reads")
expect("entries that cover files named by scripts in tests/ and below it" FAIL "${needles}"
       "-DSOURCE_DIR=${scratch}/reads_tests" "${dirs}")
tree(reads_checks)
listed(reads_checks ci.yml "notes/read.txt")
expect("an entry that covers a file named by a script in the second directory of CHECK_DIRS" FAIL
       "${wf}/ci.yml:5,9: notes/read.txt covers notes/read.txt, which checks/check_notes.cmake reads"
       "-DSOURCE_DIR=${scratch}/reads_checks" "${dirs}")
expect("the same entry, its script's directory not in CHECK_DIRS" PASS "ci.yml ignores notes/read.txt (1 file)"
       "-DSOURCE_DIR=${scratch}/reads_checks" "-DCHECK_DIRS=tests")
tree(reads_given)
listed(reads_given ci.yml "CLAUDE.md;docs/**")
set(needles "${wf}/ci.yml:5,10: CLAUDE.md covers CLAUDE.md, which READS names"
            "${wf}/ci.yml:6,11: docs/** covers docs/more/deep.md, which READS names")
expect("entries that cover a file and a directory of READS" FAIL "${needles}"
       "-DSOURCE_DIR=${scratch}/reads_given" "${dirs}" "-DREADS=CLAUDE.md;docs/more")
expect("the same entries with no READS" PASS "ci.yml ignores CLAUDE.md, docs/** (3 files)"
       "-DSOURCE_DIR=${scratch}/reads_given" "${dirs}")

# A workflow that runs more than the lint's tests runs the checks.
set(needles "${wf}/lint.yml:6,13: README.md covers README.md, which tests/check_readme.cmake reads"
            "${wf}/lint.yml:7,14: CLAUDE.md covers CLAUDE.md, which READS names"
            "${wf}/lint.yml:8,15: notes/read.txt covers notes/read.txt, which checks/check_notes.cmake reads")
expect("a lint workflow, with no LINT_TESTS" FAIL "${needles}" "-DSOURCE_DIR=${scratch}/lint" "${dirs}" "-DREADS=CLAUDE.md")
# A ctest command that selects otherwise makes the workflow run the checks, and so does one that follows the lint's on its line,
# whatever joins the two.
foreach(steps IN ITEMS "    - run: ctest --preset fixture -R '^lint_'\n    - run: ctest --preset fixture\n"
                       "    - run: ctest --preset fixture -R '^lint_units'\n"
                       "    - run: ctest --preset fixture -R '^lint_' -R '^unit_'\n"
                       "    - run: ctest --preset fixture -E '^lint_'\n"
                       "    - run: cmake --build --preset fixture\n"
                       "    - run: ctest --preset fixture -R '^lint_' && ctest --preset fixture\n"
                       "    - run: ctest --preset fixture -R '^lint_' || ctest --preset fixture\n"
                       "    - run: ctest --preset fixture -R '^lint_'; ctest --preset fixture\n"
                       "    - run: ctest --preset fixture -R '^lint_' | ctest --preset fixture\n"
                       "    - run: ctest --preset fixture -R '^lint_' & ctest --preset fixture\n")
    string(MD5 hash "${steps}")
    string(SUBSTRING "${hash}" 0 8 hash)
    tree(lint_${hash})
    listed(lint_${hash} ci.yml "docs/**")
    listed(lint_${hash} lint.yml "${lint_entries}" "${steps}")
    string(STRIP "${steps}" shown)
    expect("a workflow whose ctest selects otherwise: ${shown}" FAIL
           "${wf}/lint.yml:6,13: README.md covers README.md, which tests/check_readme.cmake reads"
           "-DSOURCE_DIR=${scratch}/lint_${hash}" "${dirs}" ${lint_parameters})
endforeach()

# ── the lists of a workflow ──────────────────────────────────────────────────
tree(differ)
workflow(differ ci.yml [=[
on:
  push:
    paths-ignore:
      - 'docs/**'
      - 'notes/todo.txt'
  pull_request:
    paths-ignore:
      - 'docs/**'
jobs:
  test:
    steps:
    - run: ctest --preset fixture
]=])
set(needles "${wf}/ci.yml:3,7: the lists under push and pull_request differ" "push: docs/**, notes/todo.txt pull_request: docs/**")
expect("two lists in one workflow that differ" FAIL "${needles}" "-DSOURCE_DIR=${scratch}/differ" "${dirs}")

tree(one_list)
workflow(one_list ci.yml [=[
on:
  push:
    paths-ignore:
      - 'docs/**'
  pull_request:
    branches: [ main ]
jobs:
  test:
    steps:
    - run: ctest --preset fixture
]=])
expect("a list under one trigger only" FAIL
       "${wf}/ci.yml:5: found no paths-ignore list under the pull_request trigger, which has one under the other"
       "-DSOURCE_DIR=${scratch}/one_list" "${dirs}")

# ── the layout ───────────────────────────────────────────────────────────────
tree(inline)
workflow(inline ci.yml "name: CI\non: [ push, pull_request ]\njobs:\n  test:\n    steps:\n    - run: ctest --preset fixture\n")
expect("the triggers on the line of 'on:'" FAIL "${wf}/ci.yml:2: the triggers are on the line of 'on:'"
       "-DSOURCE_DIR=${scratch}/inline" "${dirs}")
tree(quoted_on)
workflow(quoted_on ci.yml "\"on\":\n  push:\n    paths-ignore:\n      - 'docs/**'\njobs:\n  test:\n    steps:\n    - run: ctest\n")
expect("a quoted 'on'" FAIL "${wf}/ci.yml: no top-level 'on:' key" "-DSOURCE_DIR=${scratch}/quoted_on" "${dirs}")
tree(deep_triggers)
workflow(deep_triggers ci.yml
         "on:\n    push:\n        paths-ignore:\n            - 'docs/**'\njobs:\n  test:\n    steps:\n    - run: ctest\n")
expect("triggers at another indentation" FAIL "${wf}/ci.yml:1: no trigger under 'on:' that this check can read"
       "-DSOURCE_DIR=${scratch}/deep_triggers" "${dirs}")

# A list that this check cannot read is never read as no list. Beside it, ci.yml has a list, so that the refusal is the layout's.
# flawed(<case> <triggers> <refusal>): flawed.yml, with <triggers> under its 'on:', is refused, and the refusal names its line.
function(flawed case triggers refusal)
    tree(layout_${case})
    listed(layout_${case} ci.yml "docs/**")
    workflow(layout_${case} flawed.yml "on:\n${triggers}jobs:\n  test:\n    steps:\n    - run: ctest --preset fixture\n")
    expect("a list in another layout: ${case}" FAIL "${wf}/flawed.yml:${refusal}"
           "-DSOURCE_DIR=${scratch}/layout_${case}" "${dirs}")
    set(cases ${cases} PARENT_SCOPE)
    set(failures "${failures}" PARENT_SCOPE)
endfunction()
flawed(paths_filter "  push:\n    paths:\n      - 'src/**'\n"
       "3: a paths filter under push, which runs the workflow only for the files that it names")
flawed(flow_list "  push:\n    paths-ignore: [ 'docs/**' ]\n"
       "3: a paths-ignore list on the line of its key, or a quoted key: this check reads a bare key")
flawed(quoted_key "  push:\n    'paths-ignore':\n      - 'docs/**'\n"
       "3: a paths-ignore list on the line of its key, or a quoted key")
flawed(flow_trigger "  push: { paths-ignore: [ 'docs/**' ] }\n"
       "2: a paths key on the line of the push trigger, which this check cannot read")
flawed(deep_key "  push:\n      paths-ignore:\n        - 'docs/**'\n"
       "3: a paths-ignore key at another indentation: this check reads it at four spaces")
flawed(shallow_entries "  push:\n    paths-ignore:\n    - 'docs/**'\n"
       "3: the paths-ignore of push has no entry that this check can read: it reads each")
flawed(empty_entry "  push:\n    paths-ignore:\n      - 'docs/**'\n      - ''\n"
       "5: an empty entry, which ignores nothing")

# ── nothing to hold ──────────────────────────────────────────────────────────
tree(no_workflow)
expect("no workflow" FAIL "found no workflow (*.yml or *.yaml) in .github/workflows"
       "-DSOURCE_DIR=${scratch}/no_workflow" "${dirs}")
# GitHub reads the workflows in .github/workflows, spelled so: on every system, one in .GitHub/workflows is no workflow.
tree(upper_directory)
file(REMOVE_RECURSE "${scratch}/upper_directory/.github")
file(WRITE "${scratch}/upper_directory/.GitHub/workflows/ci.yml"
     "on:\n  push:\n    paths-ignore:\n      - 'docs/**'\n  pull_request:\n    paths-ignore:\n      - 'docs/**'\n"
     "jobs:\n  test:\n    steps:\n    - run: ctest --preset fixture\n")
expect("a workflow in .GitHub/workflows" FAIL "found no workflow (*.yml or *.yaml) in .github/workflows"
       "-DSOURCE_DIR=${scratch}/upper_directory" "${dirs}")
# A workflow's extension is read in any case, so that no file that GitHub might run goes unread.
tree(upper_extension)
listed(upper_extension ci.yml "docs/**")
listed(upper_extension lint.YAML "src/a.cpp")
expect("a workflow whose extension is in capitals" FAIL "${wf}/lint.YAML:5,9: src/a.cpp covers the build input src/a.cpp"
       "-DSOURCE_DIR=${scratch}/upper_extension" "${dirs}")
tree(no_trigger)
workflow(no_trigger nightly.yml "on:\n  schedule:\n    - cron: '17 3 * * *'\n")
expect("no workflow that a push or a pull request starts" FAIL "found no workflow with a push or a pull_request trigger"
       "-DSOURCE_DIR=${scratch}/no_trigger" "${dirs}")
tree(no_list)
workflow(no_list ci.yml "on:\n  push:\n  pull_request:\njobs:\n  test:\n    steps:\n    - run: ctest --preset fixture\n")
expect("no workflow with a list" FAIL "found no workflow with a paths-ignore list" "-DSOURCE_DIR=${scratch}/no_list" "${dirs}")
expect("no file that a check reads" FAIL "found no file that a check reads" "${same}" "-DCHECK_DIRS=cmake")

# ── SAME_LISTS ───────────────────────────────────────────────────────────────
tree(same_lists)
workflow(same_lists ci.yml [=[
on:
  push:
    paths-ignore:
      - 'docs/**'
      - 'notes/todo.txt'
  pull_request:
    paths-ignore:
      - 'notes/todo.txt'
      - 'docs/**'
jobs:
  test:
    steps:
    - run: ctest --preset fixture
]=])
listed(same_lists other.yml "notes/todo.txt;docs/**")
expect("SAME_LISTS, every list the same" PASS "every list the same"
       "-DSOURCE_DIR=${scratch}/same_lists" "${dirs}" "-DSAME_LISTS=ON")

tree(same_differ)
listed(same_differ ci.yml "docs/**")
listed(same_differ other.yml "docs/**;notes/todo.txt")
expect("lists that differ between workflows, without SAME_LISTS" PASS "other.yml ignores docs/**, notes/todo.txt"
       "-DSOURCE_DIR=${scratch}/same_differ" "${dirs}")
set(needles "the lists differ, and with SAME_LISTS every one must be the same" "${wf}/ci.yml:4, push: docs/**"
            "${wf}/other.yml:4, push: docs/**, notes/todo.txt")
expect("lists that differ between workflows, under SAME_LISTS" FAIL "${needles}"
       "-DSOURCE_DIR=${scratch}/same_differ" "${dirs}" "-DSAME_LISTS=ON")

tree(same_one_trigger)
listed(same_one_trigger ci.yml "docs/**")
workflow(same_one_trigger push.yml
         "on:\n  push:\n    paths-ignore:\n      - 'docs/**'\njobs:\n  test:\n    steps:\n    - run: ctest\n")
expect("a workflow with one trigger, without SAME_LISTS" PASS "push.yml ignores docs/**"
       "-DSOURCE_DIR=${scratch}/same_one_trigger" "${dirs}")
expect("a workflow with one trigger, under SAME_LISTS" FAIL "${wf}/push.yml:1: no pull_request trigger under 'on:'; with SAME_LISTS"
       "-DSOURCE_DIR=${scratch}/same_one_trigger" "${dirs}" "-DSAME_LISTS=ON")

set(needles "${wf}/build.yml:2: found no paths-ignore list under the push trigger; with SAME_LISTS"
            "${wf}/build.yml:3: found no paths-ignore list under the pull_request trigger")
expect("a workflow with no list, under SAME_LISTS" FAIL "${needles}" "-DSOURCE_DIR=${scratch}/kinds" "${dirs}" "-DSAME_LISTS=ON")

# An empty list is a key with nothing below it, which is refused with or without SAME_LISTS.
tree(same_empty)
listed(same_empty ci.yml "docs/**")
workflow(same_empty empty.yml
         "on:\n  push:\n    paths-ignore:\n  pull_request:\n    paths-ignore:\n      - 'docs/**'\njobs:\n  test:\n    steps:\n")
set(needles "${wf}/empty.yml:3: the paths-ignore of push has no entry that this check can read")
expect("an empty list, under SAME_LISTS" FAIL "${needles}" "-DSOURCE_DIR=${scratch}/same_empty" "${dirs}" "-DSAME_LISTS=ON")
expect("an empty list, without SAME_LISTS" FAIL "${needles}" "-DSOURCE_DIR=${scratch}/same_empty" "${dirs}")

# ── every problem in one run ─────────────────────────────────────────────────
tree(every)
listed(every ci.yml "**.md;doc/**;src/a.cpp;README.md")
workflow(every inline.yml "on: push\n")
set(needles "${wf}/ci.yml:5,12: '**.md' is neither"
            "${wf}/ci.yml:6,13: doc/** matches no file"
            "${wf}/ci.yml:7,14: src/a.cpp covers the build input src/a.cpp"
            "${wf}/ci.yml:8,15: README.md covers README.md, which tests/check_readme.cmake reads"
            "${wf}/inline.yml:1: the triggers are on the line of 'on:'")
expect("every problem of a tree" FAIL "${needles}" "-DSOURCE_DIR=${scratch}/every" "${dirs}")

# ── the parameters ───────────────────────────────────────────────────────────
expect("a directory of CHECK_DIRS that is not there" FAIL "CHECK_DIRS gone: the checkout holds no script (*.cmake)"
       "${same}" "-DCHECK_DIRS=tests;gone")
expect("a directory of CHECK_DIRS that holds no script" FAIL "CHECK_DIRS docs: the checkout holds no script"
       "${same}" "-DCHECK_DIRS=tests;docs")
foreach(entry IN ITEMS ./tests tests/../checks /tests tests/check_readme.cmake)
    expect("CHECK_DIRS written another way, or a file: ${entry}" FAIL "CHECK_DIRS ${entry}: the checkout holds no script"
           "${same}" "-DCHECK_DIRS=${entry}")
endforeach()
foreach(entry IN ITEMS CLAUD.md ./CLAUDE.md /CLAUDE.md .cache/clangd/index.txt)
    expect("a path of READS that names nothing: ${entry}" FAIL
           "READS ${entry}: the checkout holds no file at that path, nor below it" "${same}" "${dirs}" "-DREADS=${entry}")
endforeach()
foreach(entry IN ITEMS tools/canry ./tools/canary)
    expect("a path of INPUTS that names nothing: ${entry}" FAIL "INPUTS ${entry}: the checkout holds no file"
           "${same}" "${dirs}" "-DINPUTS=${entry}")
endforeach()
expect("every path of the parameters that names nothing" FAIL "CHECK_DIRS gone:;READS CLAUD.md:;INPUTS tools/canry:"
       "${same}" "-DCHECK_DIRS=tests;gone" "-DREADS=CLAUD.md" "-DINPUTS=tools/canry")

expect("no SOURCE_DIR" FAIL "SOURCE_DIR is not set" "${dirs}")
expect("a SOURCE_DIR that is not a directory" FAIL "is not a directory" "-DSOURCE_DIR=${scratch}/same/README.md" "${dirs}")
expect("no CHECK_DIRS" FAIL "CHECK_DIRS is not set" "${same}")
expect("a CHECK_DIRS that names nothing" FAIL "CHECK_DIRS is not set" "${same}" "-DCHECK_DIRS=;")
expect("a SAME_LISTS that is not a switch" FAIL "SAME_LISTS is 'maybe', not ON or OFF" "${same}" "${dirs}" "-DSAME_LISTS=maybe")
expect("SAME_LISTS=OFF" PASS "ci.yml ignores" "${same}" "${dirs}" "-DSAME_LISTS=OFF")

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_ci_paths_fixtures failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_ci_paths_fixtures: ok (${cases} cases)")
