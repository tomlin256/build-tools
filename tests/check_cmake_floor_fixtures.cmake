# check_cmake_floor_fixtures.cmake — test_cmake_floor_fixtures: checks/check_cmake_floor.cmake holds every minimum of a checkout, and
# its README, to the floor that its root states, and names each one that differs.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_cmake_floor_fixtures.cmake
#
# It writes small checkouts under SCRATCH_DIR and runs SOURCE_DIR/checks/check_cmake_floor.cmake over each. Their floor is 4.2, which
# is not build-tools' own, so that a check that knows one floor fails. test_cmake_floor reads this file, so every call that it writes
# is made from parts and this file states no floor but its own: in a text that put() writes, @call@ is the command, @CALL@ the command
# in upper case, @floor@ the floor of the checkouts, and @old@ and @other@ two other versions.
#
# What it holds:
#
#   - accepts: a root, a module, a script, a package template, a call in a string and one in a comment, a call in upper case with a
#     space before its parenthesis and one with a tab that spans lines, all of which state the floor, with a README.md that says it,
#     pass, and the pass says how many calls and files it read; another version below each of build*/, cmake-build-*/, .git, .claude,
#     .cache and node_modules, and below an exempt directory and in an exempt file, is not read;
#   - rejects: another version in a module, in a package template in upper case, at the top, in a comment, in a string, below a
#     directory under the top whose name starts with build, after a space and after a tab before the parenthesis, over several lines,
#     and twice in one file beside the floor; the floor with a patch number; a range in a script; FATAL_ERROR after and before VERSION;
#     and a README.md that says another floor: the refusal is exactly those, each as file:line, in order;
#   - the root: two calls, a range, none, and no root, are each refused, naming the root;
#   - the files read: a file at the top whose name starts with build is read, and a directory build-x/ beside it is not; CMake files
#     named in another case, at the top and below it, are read, and the same on every system, and a name that only holds .cmake is
#     not; a SOURCE_DIR relative to the working directory is read whole;
#   - the README: no README.md is refused, naming it;
#   - EXEMPT: without it the exempt files are read and named; a file whose path only starts with an exempt directory is read;
#     overlapping entries and a trailing slash pass; an entry that is not a relative path without . and .., and one that would exempt
#     no file, are refused, naming EXEMPT and the entry;
#   - the usage: no SOURCE_DIR, and an empty one, are refused, naming it.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the script and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if("${${var}}" STREQUAL "")
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_cmake_floor_fixtures.cmake")
    endif()
endforeach()
set(script "${SOURCE_DIR}/checks/check_cmake_floor.cmake")
if(NOT EXISTS "${script}")
    message(FATAL_ERROR "test_cmake_floor_fixtures: ${script} does not exist")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${SCRATCH_DIR}/run-${suffix}")
set(failures "")
set(cases 0)

# The parts of the texts that the checkouts hold.
set(call cmake_minimum_required)
string(TOUPPER "${call}" CALL)
set(floor 4.2)
set(old 3.20)
set(other 4.0)

# put(<tree> <file> <text>): the file <scratch>/<tree>/<file>, holding the text with its @name@ parts filled in.
function(put tree file text)
    string(CONFIGURE "${text}" filled @ONLY)
    get_filename_component(directory "${scratch}/${tree}/${file}" DIRECTORY)
    file(MAKE_DIRECTORY "${directory}")
    file(WRITE "${scratch}/${tree}/${file}" "${filled}")
endfunction()

# check(<tree> <exempt>): the script over <scratch>/<tree>, given EXEMPT=<exempt> unless that is empty. Sets r_rc, r_text, the output
# and the error output, and r_flat, the same with each run of white space as one space.
function(check tree exempt)
    set(arguments "-DSOURCE_DIR=${scratch}/${tree}")
    if(NOT exempt STREQUAL "")
        string(REPLACE ";" "\\;" exempt "${exempt}")
        list(APPEND arguments "-DEXEMPT=${exempt}")
    endif()
    execute_process(COMMAND "${CMAKE_COMMAND}" ${arguments} -P "${script}"
                    RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " flat "${out} ${err}")
    set(r_rc "${rc}" PARENT_SCOPE)
    set(r_text "${out}\n${err}" PARENT_SCOPE)
    set(r_flat "${flat}" PARENT_SCOPE)
endfunction()

# report_lines(<out> <text>): the lines of a refusal's report, "<file>:<line> says ..." and "README.md ...", in order, as one list.
function(report_lines out text)
    string(REPLACE ";" "<semicolon>" text "${text}")
    string(REPLACE "\n" ";" lines "${text}")
    set(found "")
    foreach(line IN LISTS lines)
        if(line MATCHES "^ +([^ ]+:[0-9]+ says .+)$")
            list(APPEND found "${CMAKE_MATCH_1}")
        elseif(line MATCHES "^ +(README\\.md .+)$")
            list(APPEND found "${CMAKE_MATCH_1}")
        endif()
    endforeach()
    set(${out} "${found}" PARENT_SCOPE)
endfunction()

# expect_pass(<label> <tree> <exempt> <needle>): the script passes the tree, and says the needle.
function(expect_pass label tree exempt needle)
    check("${tree}" "${exempt}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(NOT r_rc EQUAL 0)
        set(failures "${failures}\n  ${label}: refused, want a pass: ${r_flat}" PARENT_SCOPE)
        return()
    endif()
    string(FIND "${r_flat}" "${needle}" at)
    if(at EQUAL -1)
        set(failures "${failures}\n  ${label}: the pass does not say '${needle}': ${r_flat}" PARENT_SCOPE)
    endif()
endfunction()

# expect_fail(<label> <tree> <exempt> <needles>): the script refuses the tree, and the refusal says each needle of the list.
function(expect_fail label tree exempt needles)
    check("${tree}" "${exempt}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(r_rc EQUAL 0)
        set(failures "${failures}\n  ${label}: passed, want a refusal" PARENT_SCOPE)
        return()
    endif()
    set(missing "")
    foreach(needle IN LISTS needles)
        string(FIND "${r_flat}" "${needle}" at)
        if(at EQUAL -1)
            string(APPEND missing "\n  ${label}: the refusal does not say '${needle}': ${r_flat}")
        endif()
    endforeach()
    set(failures "${failures}${missing}" PARENT_SCOPE)
endfunction()

# expect_report(<label> <tree> <exempt> <want>): the script refuses the tree, and its report is exactly the lines of the list <want>,
# in order.
function(expect_report label tree exempt want)
    check("${tree}" "${exempt}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(r_rc EQUAL 0)
        set(failures "${failures}\n  ${label}: passed, want a refusal" PARENT_SCOPE)
        return()
    endif()
    report_lines(got "${r_text}")
    if(NOT "${got}" STREQUAL "${want}")
        string(REPLACE ";" "\n      " want_text "${want}")
        string(REPLACE ";" "\n      " got_text "${got}")
        string(APPEND failures "\n  ${label}: the report is not what the tree holds.\n    want:\n      ${want_text}\n    got:\n"
                               "      ${got_text}\n    output: ${r_flat}")
        set(failures "${failures}" PARENT_SCOPE)
    endif()
endfunction()

# ── accepts ──────────────────────────────────────────────────────────────────
# accepting(<tree>): a checkout whose every minimum states the floor, besides other versions where the check reads nothing.
function(accepting tree)
    put(${tree} CMakeLists.txt [=[
@call@(VERSION @floor@)
project(fixture NONE)
add_subdirectory(tests)
]=])
    put(${tree} top.cmake "@call@(VERSION @floor@)\n")
    put(${tree} cmake/module.cmake [=[
include_guard(GLOBAL)
@call@(VERSION @floor@)
function(fixture_setup)
endfunction()
]=])
    put(${tree} cmake/fixtureConfig.cmake.in [=[
@call@(VERSION @floor@)
include(CMakeFindDependencyMacro)
]=])
    put(${tree} tests/CMakeLists.txt "add_test(NAME fixture COMMAND fixture)\n")
    put(${tree} tests/script.cmake [=[
@call@(VERSION @floor@)
file(WRITE "${dir}/CMakeLists.txt" "@call@(VERSION @floor@)\nproject(stub NONE)\n")
]=])
    put(${tree} tests/spelled.cmake [=[
# A comment that states it: @call@(VERSION @floor@)
@CALL@ (VERSION @floor@)
]=])
    put(${tree} tests/tabbed.cmake "@call@\t(\n    VERSION\n    @floor@\n)\n")
    put(${tree} README.md "# fixture\n\nCMake @floor@ or later. Its tests need CMake 4.4 or later.\n")
    # A build tree, .git, a worktree under .claude, an editor's cache and node_modules hold other projects' files or copies of this
    # one.
    foreach(skipped IN ITEMS build/debug-macos-arm64/_deps/dep-src build-release cmake-build-debug .git/hooks .claude/worktrees/copy
                             .cache/clangd node_modules/package)
        put(${tree} ${skipped}/CMakeLists.txt "@call@(VERSION @old@)\n")
    endforeach()
    put(${tree} cmake/shared/checks/check_copy.cmake "@call@(VERSION @old@)\n")
    put(${tree} tests/other_floor.cmake "@call@(VERSION @old@)\n")
    # What no EXEMPT entry may name: a directory with no CMake file, and a file that is none.
    file(MAKE_DIRECTORY "${scratch}/${tree}/empty")
    put(${tree} notes.txt "no CMake file\n")
endfunction()

accepting(accepts)
set(exempt "cmake/shared;tests/other_floor.cmake")
expect_pass("accepts" accepts "${exempt}"
            "the CMake floor is ${floor}: 9 calls state it in 8 CMake files, 2 exempt, and README.md says so")

# ── rejects ──────────────────────────────────────────────────────────────────
put(rejects CMakeLists.txt "@call@(VERSION @floor@)\nproject(fixture NONE)\n")
put(rejects README.md "# fixture\n\nCMake @old@ or later.\n")
put(rejects top.cmake "@call@(VERSION @other@)\n")
put(rejects cmake/module.cmake [=[
function(fixture_setup)
endfunction()
@call@(VERSION @old@)
]=])
put(rejects cmake/fixtureConfig.cmake.in "@CALL@(VERSION @old@)\n")
put(rejects nested/deeper/CMakeLists.txt "@call@(VERSION @old@)\n@call@(VERSION @floor@)\n@call@(VERSION @floor@.0)\n")
put(rejects tests/CMakeLists.txt "add_test(NAME fixture COMMAND fixture)\n")
put(rejects tests/build_checks/check.cmake "@call@(VERSION @old@)\n")
put(rejects tests/comment.cmake "# @call@(VERSION @old@)\n")
put(rejects tests/fatal.cmake "@call@(VERSION @floor@ FATAL_ERROR)\n@call@(FATAL_ERROR VERSION @floor@)\n")
put(rejects tests/range.cmake "@call@(VERSION @floor@...4.4)\n")
put(rejects tests/spaced.cmake "# A space, then a tab.\n@call@ (VERSION @old@)\n@call@\t(VERSION @old@)\n")
put(rejects tests/split.cmake "message(STATUS split)\n@call@(\n    VERSION\n    @old@\n)\n")
put(rejects tests/writes.cmake [=[
file(WRITE "${dir}/CMakeLists.txt" "project(stub NONE)\n@call@(VERSION @old@)\n")
]=])
set(want
    "cmake/fixtureConfig.cmake.in:1 says VERSION ${old}, not VERSION ${floor}"
    "cmake/module.cmake:3 says VERSION ${old}, not VERSION ${floor}"
    "nested/deeper/CMakeLists.txt:1 says VERSION ${old}, not VERSION ${floor}"
    "nested/deeper/CMakeLists.txt:3 says VERSION ${floor}.0, not VERSION ${floor}"
    "tests/build_checks/check.cmake:1 says VERSION ${old}, not VERSION ${floor}"
    "tests/comment.cmake:1 says VERSION ${old}, not VERSION ${floor}"
    "tests/fatal.cmake:1 says VERSION ${floor} FATAL_ERROR, not VERSION ${floor}"
    "tests/fatal.cmake:2 says FATAL_ERROR VERSION ${floor}, not VERSION ${floor}"
    "tests/range.cmake:1 says VERSION ${floor}...4.4, a range, not VERSION ${floor}"
    "tests/spaced.cmake:2 says VERSION ${old}, not VERSION ${floor}"
    "tests/spaced.cmake:3 says VERSION ${old}, not VERSION ${floor}"
    "tests/split.cmake:2 says VERSION ${old}, not VERSION ${floor}"
    "tests/writes.cmake:1 says VERSION ${old}, not VERSION ${floor}"
    "top.cmake:1 says VERSION ${other}, not VERSION ${floor}"
    "README.md does not say \"CMake ${floor} or later\"")
expect_report("rejects" rejects "" "${want}")

# ── the root ─────────────────────────────────────────────────────────────────
foreach(tree IN ITEMS root_two root_range root_none root_missing)
    put(${tree} README.md "CMake @floor@ or later.\n")
    put(${tree} cmake/module.cmake "@call@(VERSION @floor@)\n")
endforeach()
put(root_two CMakeLists.txt "@call@(VERSION @floor@)\nproject(fixture NONE)\n@call@(VERSION @floor@)\n")
expect_fail("two calls in the root" root_two ""
            "found 2 calls that set a minimum version in;root_two/CMakeLists.txt, at lines 1, 3; the floor is its one")
put(root_range CMakeLists.txt "project(fixture NONE)\n@call@(VERSION @floor@...4.4)\n")
expect_fail("a range in the root" root_range ""
            "root_range/CMakeLists.txt:2, says VERSION ${floor}...4.4: it must be VERSION and one plain version")
put(root_none CMakeLists.txt "project(fixture NONE)\n")
expect_fail("no call in the root" root_none ""
            "found 0 calls that set a minimum version in;root_none/CMakeLists.txt; the floor is its one")
expect_fail("no root" root_missing "" "root_missing/CMakeLists.txt is not there")

# ── the files read ───────────────────────────────────────────────────────────
# A file at the top whose name starts with build is the checkout's own, and is read: only a directory there is a build tree.
put(build_file CMakeLists.txt "@call@(VERSION @floor@)\nproject(fixture NONE)\n")
put(build_file README.md "CMake @floor@ or later.\n")
put(build_file build_options.cmake "@call@(VERSION @old@)\n")
put(build_file build-x/CMakeLists.txt "@call@(VERSION @old@)\n")
expect_report("a file at the top whose name starts with build" build_file ""
              "build_options.cmake:1 says VERSION ${old}, not VERSION ${floor}")

# A CMake file is known by its name in any case, at the top and below it, on every system; a name that only holds one is not.
put(any_case CMakeLists.txt "@call@(VERSION @floor@)\nproject(fixture NONE)\n")
put(any_case README.md "CMake @floor@ or later.\n")
foreach(file IN ITEMS Top.CMAKE sub/Upper.CMAKE sub/Config.CMake.In sub/deeper/CMAKELISTS.TXT sub/notes.cmake.txt)
    put(any_case ${file} "@call@(VERSION @old@)\n")
endforeach()
set(want
    "Top.CMAKE:1 says VERSION ${old}, not VERSION ${floor}"
    "sub/Config.CMake.In:1 says VERSION ${old}, not VERSION ${floor}"
    "sub/Upper.CMAKE:1 says VERSION ${old}, not VERSION ${floor}"
    "sub/deeper/CMAKELISTS.TXT:1 says VERSION ${old}, not VERSION ${floor}")
expect_report("CMake files named in another case" any_case "" "${want}")

# A SOURCE_DIR relative to the working directory names the checkout there, every file of it read.
put(relative CMakeLists.txt "@call@(VERSION @floor@)\nproject(fixture NONE)\n")
put(relative README.md "CMake @floor@ or later.\n")
put(relative cmake/module.cmake "@call@(VERSION @old@)\n")
execute_process(COMMAND "${CMAKE_COMMAND}" -DSOURCE_DIR=relative -P "${script}" WORKING_DIRECTORY "${scratch}"
                RESULT_VARIABLE relative_rc OUTPUT_VARIABLE relative_out ERROR_VARIABLE relative_err)
math(EXPR cases "${cases} + 1")
report_lines(got "${relative_out}\n${relative_err}")
set(want "cmake/module.cmake:1 says VERSION ${old}, not VERSION ${floor}")
if(relative_rc EQUAL 0 OR NOT "${got}" STREQUAL "${want}")
    string(REGEX REPLACE "[ \t\r\n]+" " " flat "${relative_out} ${relative_err}")
    string(APPEND failures "\n  a relative SOURCE_DIR: want a refusal that names exactly '${want}': ${flat}")
endif()

# ── the README ───────────────────────────────────────────────────────────────
put(readme_none CMakeLists.txt "@call@(VERSION @floor@)\nproject(fixture NONE)\n")
put(readme_none cmake/module.cmake "@call@(VERSION @floor@)\n")
expect_report("no README.md" readme_none "" "README.md is not there, and it must say \"CMake ${floor} or later\"")

# ── EXEMPT ───────────────────────────────────────────────────────────────────
set(want
    "cmake/shared/checks/check_copy.cmake:1 says VERSION ${old}, not VERSION ${floor}"
    "tests/other_floor.cmake:1 says VERSION ${old}, not VERSION ${floor}")
expect_report("nothing exempt" accepts "" "${want}")
foreach(entries IN ITEMS "cmake/shared/;tests/other_floor.cmake"
                         "tests/other_floor.cmake;cmake/shared;cmake/shared/checks;cmake/shared/checks/check_copy.cmake")
    expect_pass("EXEMPT ${entries}" accepts "${entries}" "9 calls state it in 8 CMake files, 2 exempt")
endforeach()
# A path that only starts with an exempt one is not exempt.
accepting(beside)
put(beside cmake/shared_other/x.cmake "# beside the copy\n@call@(VERSION @old@)\n")
expect_report("a file beside an exempt directory" beside "${exempt}"
              "cmake/shared_other/x.cmake:2 says VERSION ${old}, not VERSION ${floor}")
# An entry that would exempt nothing, and one that is not a relative path without . and .., name themselves.
foreach(entry IN ITEMS cmake/gone empty notes.txt build /cmake ./cmake cmake/../cmake "cmake//shared" . ..)
    expect_fail("EXEMPT ${entry}" accepts "${exempt};${entry}" "EXEMPT ${entry}: it exempts nothing")
endforeach()

# ── the usage ────────────────────────────────────────────────────────────────
foreach(given IN ITEMS unset empty)
    if(given STREQUAL "unset")
        execute_process(COMMAND "${CMAKE_COMMAND}" -P "${script}"
                        RESULT_VARIABLE usage_rc OUTPUT_VARIABLE usage_out ERROR_VARIABLE usage_err)
    else()
        execute_process(COMMAND "${CMAKE_COMMAND}" -DSOURCE_DIR= -P "${script}"
                        RESULT_VARIABLE usage_rc OUTPUT_VARIABLE usage_out ERROR_VARIABLE usage_err)
    endif()
    math(EXPR cases "${cases} + 1")
    string(REGEX REPLACE "[ \t\r\n]+" " " usage_flat "${usage_out} ${usage_err}")
    string(FIND "${usage_flat}" "SOURCE_DIR is not set usage: cmake -DSOURCE_DIR=<dir>" at)
    if(usage_rc EQUAL 0)
        string(APPEND failures "\n  SOURCE_DIR ${given}: passed, want a refusal")
    elseif(at EQUAL -1)
        string(APPEND failures "\n  SOURCE_DIR ${given}: the refusal does not name SOURCE_DIR and the usage: ${usage_flat}")
    endif()
endforeach()

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_cmake_floor_fixtures failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_cmake_floor_fixtures: ok (${cases} cases)")
