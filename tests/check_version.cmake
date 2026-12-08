# check_version.cmake — test_version: VERSION holds one version, X.Y.Z, and it is the one the build knows.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DPROJECT_VERSION=<version> -DSCRATCH_DIR=<dir> -P check_version.cmake
#
# VERSION is part of what a project copies: the copy's modules name themselves by it, and a copy is written from a tag only when the
# tag's name is "v" followed by it. So it is one line, three numbers with dots between them and nothing else, and it equals the version
# that project() read from it. The same rule then runs over files written under SCRATCH_DIR: it must accept a good one, with and
# without the line's end, and refuse two numbers, a "v" before them, a second line, a trailing space, an empty file, a missing file and
# a version that is not the build's, each with a message that names the file.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the repo and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR PROJECT_VERSION SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<dir> -DPROJECT_VERSION=<version> -DSCRATCH_DIR=<dir> -P check_version.cmake")
    endif()
endforeach()

# version_problem(<out> <file> <expected>): <out> is empty when <file> is one line X.Y.Z that says <expected>, and otherwise says what is
# wrong, naming the file.
function(version_problem out file expected)
    set(problem "")
    if(NOT EXISTS "${file}")
        set(problem "${file} does not exist")
    else()
        file(READ "${file}" text)
        if(NOT text MATCHES "^([0-9]+\\.[0-9]+\\.[0-9]+)\n?$")
            set(problem "${file} must be one line X.Y.Z and nothing else, and it is '${text}'")
        elseif(NOT CMAKE_MATCH_1 STREQUAL expected)
            set(problem "${file} says ${CMAKE_MATCH_1} and the build's version is ${expected}")
        endif()
    endif()
    set(${out} "${problem}" PARENT_SCOPE)
endfunction()

set(failures "")
set(cases 0)

# ── the repository's own file ────────────────────────────────────────────────
version_problem(problem "${SOURCE_DIR}/VERSION" "${PROJECT_VERSION}")
math(EXPR cases "${cases} + 1")
if(NOT problem STREQUAL "")
    string(APPEND failures "\n  ${problem}")
endif()

# ── the rule itself ──────────────────────────────────────────────────────────
file(REMOVE_RECURSE "${SCRATCH_DIR}")

# accepts(<name> <text>): a file that holds <text> is a version file for 1.2.3.
function(accepts name text)
    set(file "${SCRATCH_DIR}/${name}/VERSION")
    file(WRITE "${file}" "${text}")
    version_problem(problem "${file}" "1.2.3")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(NOT problem STREQUAL "")
        string(APPEND failures "\n  ${name}: refused, and it is a good file: ${problem}")
        set(failures "${failures}" PARENT_SCOPE)
    endif()
endfunction()

# refuses(<name> <file> <expected> <needle>): the rule refuses <file>, with a message that names it and says <needle>.
function(refuses name file expected needle)
    version_problem(problem "${file}" "${expected}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    string(FIND "${problem}" "${file}" at_file)
    string(FIND "${problem}" "${needle}" at_needle)
    if(problem STREQUAL "")
        string(APPEND failures "\n  ${name}: accepted")
    elseif(at_file EQUAL -1)
        string(APPEND failures "\n  ${name}: the refusal does not name the file: ${problem}")
    elseif(at_needle EQUAL -1)
        string(APPEND failures "\n  ${name}: the refusal does not say '${needle}': ${problem}")
    endif()
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

accepts(with_end "1.2.3\n")
accepts(without_end "1.2.3")

file(WRITE "${SCRATCH_DIR}/two_numbers/VERSION" "1.2\n")
refuses(two_numbers "${SCRATCH_DIR}/two_numbers/VERSION" "1.2" "one line X.Y.Z")
file(WRITE "${SCRATCH_DIR}/v_before/VERSION" "v1.2.3\n")
refuses(v_before "${SCRATCH_DIR}/v_before/VERSION" "1.2.3" "one line X.Y.Z")
file(WRITE "${SCRATCH_DIR}/second_line/VERSION" "1.2.3\n1.2.4\n")
refuses(second_line "${SCRATCH_DIR}/second_line/VERSION" "1.2.3" "one line X.Y.Z")
file(WRITE "${SCRATCH_DIR}/empty_second_line/VERSION" "1.2.3\n\n")
refuses(empty_second_line "${SCRATCH_DIR}/empty_second_line/VERSION" "1.2.3" "one line X.Y.Z")
file(WRITE "${SCRATCH_DIR}/trailing_space/VERSION" "1.2.3 \n")
refuses(trailing_space "${SCRATCH_DIR}/trailing_space/VERSION" "1.2.3" "one line X.Y.Z")
file(WRITE "${SCRATCH_DIR}/empty/VERSION" "")
refuses(empty "${SCRATCH_DIR}/empty/VERSION" "1.2.3" "one line X.Y.Z")
refuses(missing "${SCRATCH_DIR}/missing/VERSION" "1.2.3" "does not exist")
file(WRITE "${SCRATCH_DIR}/another/VERSION" "1.2.4\n")
refuses(another "${SCRATCH_DIR}/another/VERSION" "1.2.3" "the build's version is 1.2.3")

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_version failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_version: ok (${cases} cases; VERSION is ${PROJECT_VERSION})")
