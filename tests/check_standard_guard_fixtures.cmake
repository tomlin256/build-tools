# check_standard_guard_fixtures.cmake — test_standard_guard: checks/check_standard_guard.cmake accepts headers whose #error guard
# refuses each C++ standard before the one they require, and refuses the others, naming each header and standard.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DCXX=<compiler> -P check_standard_guard_fixtures.cmake
#
# It writes headers under SCRATCH_DIR and runs SOURCE_DIR/checks/check_standard_guard.cmake over them with CXX, the tree's compiler,
# which preprocesses them and compiles nothing.
#
# What it holds:
#
#   - accepts: headers with the guard, one of them through a header that it includes; two of one file name in two directories; a
#     header whose guard follows includes found through INCLUDE_DIRS, a list of two; every glob at once, with a header that two of
#     them find; STANDARD=26, at which C++23 is refused too, and STANDARD=20, at which C++17 alone is; globs with * and ? that match
#     a header's name in exact case, beside a file that a . matching any character would find. It says how many headers it held,
#     and leaves no unit behind;
#   - rejects, each header named with the standard: a header with no guard, one whose guard says another standard, one that fails on
#     a missing include before its guard, one guarded by a static_assert, which preprocessing does not reach, one whose guard lets
#     C++20 through, one whose dependencies are not on the include path, and of two headers of one file name the one without a guard,
#     and not the other; at STANDARD=26, a guard that lets C++23 through; every problem of a run in one refusal. A refusal keeps the
#     units below WORK_DIR, each named for its header's whole path, and says where they are;
#   - the usage, each named: a glob that finds no header, globs that name a header's directory, name or extension in another case,
#     which find none on every system, and one outside INCLUDE_DIR; an INCLUDE_DIR, and an INCLUDE_DIRS entry, that is not a
#     directory, a "|" between two directories included; a STANDARD that is not a number, or not above 17; a CXX that cannot
#     preprocess; HEADERS that names no glob; and a CXX, INCLUDE_DIR, HEADERS, STANDARD or WORK_DIR that is missing or empty.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the script and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR CXX)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DCXX=<compiler> "
                            "-P check_standard_guard_fixtures.cmake")
    endif()
endforeach()
set(script "${SOURCE_DIR}/checks/check_standard_guard.cmake")
if(NOT EXISTS "${script}")
    message(FATAL_ERROR "test_standard_guard: ${script} does not exist")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${SCRATCH_DIR}/run-${suffix}")
set(failures "")
set(cases 0)

# ── the headers ──────────────────────────────────────────────────────────────
# put(<path> <text>): the file <scratch>/<path>, holding the text.
function(put path text)
    file(WRITE "${scratch}/${path}" "${text}")
endfunction()

# A guard as a project writes it: an #error behind a test of __cplusplus. GCC and Clang say 202002L for -std=c++20, and for
# -std=c++23 they say 202302L, or 202100L in GCC 13, so "<= 202002L" refuses C++20 and below and lets C++23 through.
set(guard_23 [=[
#if __cplusplus <= 202002L
#error "fixture requires C++23"
#endif
]=])

put(include/guarded/direct.hpp "#pragma once\n${guard_23}inline int direct() { return 1; }\n")
put(include/guarded/through.hpp "#pragma once\n#include <guarded/direct.hpp>\ninline int through() { return direct(); }\n")
put(include/one/same.hpp "#pragma once\n${guard_23}")
put(include/two/same.hpp "#pragma once\n${guard_23}")
put(include/with_deps/uses.hpp "#pragma once\n#include <dep_one/one.hpp>\n#include <dep_two/two.hpp>\n${guard_23}")
put(deps/a/dep_one/one.hpp "#pragma once\ninline int one() { return 1; }\n")
put(deps/b/dep_two/two.hpp "#pragma once\ninline int two() { return 2; }\n")
put(include/unguarded/none.hpp "#pragma once\ninline int none() { return 0; }\n")
put(include/cxx26/later.hpp [=[
#pragma once
#if __cplusplus <= 202302L
#error "fixture requires C++26"
#endif
]=])
put(include/cxx20/earlier.hpp [=[
#pragma once
#if __cplusplus < 202002L
#error "fixture requires C++20"
#endif
]=])
put(include/lets_20/older.hpp [=[
#pragma once
#if __cplusplus < 202002L
#error "fixture requires C++23"
#endif
]=])
put(include/lets_23/older.hpp [=[
#pragma once
#if __cplusplus <= 202002L
#error "fixture requires C++26"
#endif
]=])
put(include/missing_first/needs.hpp "#pragma once\n#include <missing/nothing.hpp>\n${guard_23}")
put(include/asserted/asserted.hpp "#pragma once\nstatic_assert(__cplusplus > 202002L, \"fixture requires C++23\");\n")
put(include/mixed/a/same.hpp "#pragma once\ninline int same() { return 0; }\n")
put(include/mixed/b/same.hpp "#pragma once\n${guard_23}")
# A header with a capital in its name, and beside it a file without a guard that a glob whose . matched any character would find.
put(include/cased/Guarded.hpp "#pragma once\n${guard_23}")
put(include/cased/Gxhpp "#pragma once\n")
put(not_a_directory "a file\n")

# ── the runs ─────────────────────────────────────────────────────────────────
# expect(<label> PASS|FAIL <needles> <arguments>...): runs the script with the arguments, each passed as one, and wants it to pass or
# to fail, saying each of <needles>, a list, in its output and error output, read with each run of whitespace as one space. Sets
# last_text to that output.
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
    set(last_text "${text}" PARENT_SCOPE)
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    set(wrong "")
    if(want STREQUAL "PASS" AND NOT rc EQUAL 0)
        set(wrong "refused, want a pass")
    elseif(want STREQUAL "FAIL" AND rc EQUAL 0)
        set(wrong "passed, want a refusal")
    else()
        foreach(needle IN LISTS needles)
            string(FIND "${text}" "${needle}" at)
            if(at EQUAL -1)
                string(APPEND wrong "does not say '${needle}'; ")
            endif()
        endforeach()
    endif()
    if(NOT wrong STREQUAL "")
        set(failures "${failures}\n  ${label}: ${wrong}: ${text}" PARENT_SCOPE)
    endif()
endfunction()

# not_said(<label> <text>): the last run did not say <text>.
function(not_said label unwanted)
    string(FIND "${last_text}" "${unwanted}" at)
    if(NOT at EQUAL -1)
        set(failures "${failures}\n  ${label}: says '${unwanted}', and must not: ${last_text}" PARENT_SCOPE)
    endif()
endfunction()

# note(<text>): one more case, which failed with <text>; count_case(): one more case.
function(note text)
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    set(failures "${failures}\n  ${text}" PARENT_SCOPE)
endfunction()
function(count_case)
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
endfunction()

set(common "-DCXX=${CXX}" "-DINCLUDE_DIR=${scratch}/include" "-DWORK_DIR=${scratch}/work")
set(deps "-DINCLUDE_DIRS=${scratch}/deps/a;${scratch}/deps/b")
set(refuse_23 "refuse -std=c++17 and -std=c++20 with 'requires C++23'")

# ── accepts ──────────────────────────────────────────────────────────────────
# Its own WORK_DIR, which a pass leaves empty.
expect("headers with the guard, one through a header that it includes" PASS "2 headers ${refuse_23}"
       "-DCXX=${CXX}" "-DINCLUDE_DIR=${scratch}/include" "-DWORK_DIR=${scratch}/work-pass" -DSTANDARD=23 "-DHEADERS=guarded/*.hpp")
file(GLOB left LIST_DIRECTORIES true "${scratch}/work-pass/*")
count_case()
if(NOT left STREQUAL "")
    note("a pass leaves its units behind: ${left}")
endif()
expect("two of one file name in two directories" PASS "2 headers ${refuse_23}"
       ${common} -DSTANDARD=23 "-DHEADERS=one/same.hpp;two/same.hpp")
expect("a guard after includes found through INCLUDE_DIRS" PASS "1 header refuses -std=c++17 and -std=c++20 with 'requires C++23'"
       ${common} -DSTANDARD=23 "-DHEADERS=with_deps/*.hpp" "${deps}")
expect("every glob at once, one header found by two" PASS "5 headers ${refuse_23}"
       ${common} -DSTANDARD=23 "-DHEADERS=guarded/*.hpp;one/same.hpp;two/same.hpp;with_deps/*.hpp;guarded/direct.hpp" "${deps}")
expect("STANDARD=26, at which C++23 is refused too" PASS
       "1 header refuses -std=c++17, -std=c++20 and -std=c++23 with 'requires C++26'"
       ${common} -DSTANDARD=26 "-DHEADERS=cxx26/*.hpp")
expect("STANDARD=20, at which C++17 alone is refused" PASS "1 header refuses -std=c++17 with 'requires C++20'"
       ${common} -DSTANDARD=20 "-DHEADERS=cxx20/*.hpp")
# A glob's * and ? match a header's name in exact case, and its . is a dot.
expect("globs that match a header's path in exact case" PASS "1 header refuses -std=c++17 and -std=c++20 with 'requires C++23'"
       ${common} -DSTANDARD=23 "-DHEADERS=cased/G*.hpp;cased/Guarde?.hpp")

# ── rejects ──────────────────────────────────────────────────────────────────
expect("a header with no guard" FAIL
       "unguarded/none.hpp: preprocesses at -std=c++17 with no error;unguarded/none.hpp: preprocesses at -std=c++20 with no error"
       ${common} -DSTANDARD=23 "-DHEADERS=unguarded/*.hpp")
expect("a guard that says another standard" FAIL
       "cxx26/later.hpp: fails at -std=c++17, but not with 'requires C++23';fixture requires C++26"
       ${common} -DSTANDARD=23 "-DHEADERS=cxx26/*.hpp")
expect("a missing include before the guard" FAIL
       "missing_first/needs.hpp: fails at -std=c++17, but not with 'requires C++23';missing/nothing.hpp"
       ${common} -DSTANDARD=23 "-DHEADERS=missing_first/*.hpp")
expect("a static_assert guard, which preprocessing does not reach" FAIL
       "asserted/asserted.hpp: preprocesses at -std=c++17 with no error"
       ${common} -DSTANDARD=23 "-DHEADERS=asserted/*.hpp")
expect("a guard that lets C++20 through" FAIL "lets_20/older.hpp: preprocesses at -std=c++20 with no error"
       ${common} -DSTANDARD=23 "-DHEADERS=lets_20/*.hpp")
not_said("a guard that lets C++20 through" "lets_20/older.hpp: preprocesses at -std=c++17")
expect("STANDARD=26, a guard that lets C++23 through" FAIL "lets_23/older.hpp: preprocesses at -std=c++23 with no error"
       ${common} -DSTANDARD=26 "-DHEADERS=lets_23/*.hpp")
expect("dependencies that are not on the include path" FAIL
       "with_deps/uses.hpp: fails at -std=c++17, but not with 'requires C++23';dep_one/one.hpp"
       ${common} -DSTANDARD=23 "-DHEADERS=with_deps/*.hpp")
set(every "unguarded/none.hpp: preprocesses" "cxx26/later.hpp: fails" "asserted/asserted.hpp: preprocesses"
          "missing_first/needs.hpp: fails" "HEADERS nowhere/*.hpp finds no header")
expect("every problem in one run" FAIL "${every}"
       ${common} -DSTANDARD=23 "-DHEADERS=unguarded/*.hpp;cxx26/*.hpp;guarded/*.hpp;asserted/*.hpp;missing_first/*.hpp;nowhere/*.hpp")
not_said("every problem in one run" "guarded/direct.hpp:")

# Two headers of one file name: the one without a guard is named, and not the other, so each has a unit of its own. The refusal keeps
# the units in a directory of its own below WORK_DIR, each named for its header's whole path, and says where.
set(label "two of one file name, the first without a guard")
expect("${label}" FAIL "mixed/a/same.hpp: preprocesses at -std=c++17 with no error"
       "-DCXX=${CXX}" "-DINCLUDE_DIR=${scratch}/include" "-DWORK_DIR=${scratch}/work-kept" -DSTANDARD=23 "-DHEADERS=mixed/*/same.hpp")
not_said("${label}" "mixed/b/same.hpp:")
file(GLOB kept LIST_DIRECTORIES true "${scratch}/work-kept/check_standard_guard-*")
list(LENGTH kept kept_count)
count_case()
if(NOT kept_count EQUAL 1)
    note("${label}: want one directory check_standard_guard-* below WORK_DIR, with the units, and found '${kept}'")
else()
    string(FIND "${last_text}" "The units are in ${kept}/units" at)
    if(at EQUAL -1)
        note("${label}: the refusal does not say 'The units are in ${kept}/units': ${last_text}")
    endif()
    foreach(header IN ITEMS mixed/a/same.hpp mixed/b/same.hpp)
        set(text "")
        if(EXISTS "${kept}/units/${header}.cpp")
            file(READ "${kept}/units/${header}.cpp" text)
        endif()
        if(NOT text STREQUAL "#include <${header}>\n")
            note("${label}: the unit ${kept}/units/${header}.cpp does not include ${header} alone: '${text}'")
        endif()
    endforeach()
endif()

# ── the usage ────────────────────────────────────────────────────────────────
expect("a glob that finds no header" FAIL "HEADERS nowhere/*.hpp finds no header below ${scratch}/include"
       ${common} -DSTANDARD=23 "-DHEADERS=guarded/*.hpp;nowhere/*.hpp")
# A glob that names a header's directory or name in another case finds nothing, on every system: on a case-sensitive file system the
# header could not be included by that name.
set(needles "HEADERS CASED/*.hpp finds no header" "HEADERS cased/*.HPP finds no header" "HEADERS cased/guarded.hpp finds no header")
expect("globs that match a header's path in another case" FAIL "${needles}"
       ${common} -DSTANDARD=23 "-DHEADERS=CASED/*.hpp;cased/*.HPP;cased/guarded.hpp")
foreach(glob IN ITEMS "../include/guarded/*.hpp" "/guarded/*.hpp" "./guarded/*.hpp" "guarded/../guarded/*.hpp")
    expect("a glob outside INCLUDE_DIR, ${glob}" FAIL "HEADERS ${glob} is not a glob relative to INCLUDE_DIR"
           ${common} -DSTANDARD=23 "-DHEADERS=guarded/*.hpp;${glob}")
endforeach()
expect("HEADERS that names no glob" FAIL "HEADERS names no glob" ${common} -DSTANDARD=23 "-DHEADERS=;")
foreach(dir IN ITEMS "${scratch}/nowhere" "${scratch}/not_a_directory")
    expect("an INCLUDE_DIR that is not a directory, ${dir}" FAIL "INCLUDE_DIR ${dir} is not a directory"
           "-DCXX=${CXX}" "-DINCLUDE_DIR=${dir}" "-DWORK_DIR=${scratch}/work" -DSTANDARD=23 "-DHEADERS=guarded/*.hpp")
endforeach()
expect("an INCLUDE_DIRS entry that is not a directory" FAIL "INCLUDE_DIRS ${scratch}/deps/gone is not a directory"
       ${common} -DSTANDARD=23 "-DHEADERS=with_deps/*.hpp" "-DINCLUDE_DIRS=${scratch}/deps/a;${scratch}/deps/gone")
expect("INCLUDE_DIRS with a | between two directories" FAIL
       "INCLUDE_DIRS ${scratch}/deps/a|${scratch}/deps/b is not a directory"
       ${common} -DSTANDARD=23 "-DHEADERS=with_deps/*.hpp" "-DINCLUDE_DIRS=${scratch}/deps/a|${scratch}/deps/b")
foreach(standard IN ITEMS twenty-three c++23 23.0 2023 023 17 14)
    expect("STANDARD=${standard}" FAIL "STANDARD is '${standard}', not the number of a C++ standard after C++17"
           ${common} "-DSTANDARD=${standard}" "-DHEADERS=guarded/*.hpp")
endforeach()
expect("a CXX that cannot preprocess" FAIL
       "CXX ${scratch}/no_compiler cannot preprocess a unit that includes nothing at -std=c++17"
       "-DCXX=${scratch}/no_compiler" "-DINCLUDE_DIR=${scratch}/include" "-DWORK_DIR=${scratch}/work" -DSTANDARD=23
       "-DHEADERS=guarded/*.hpp")
set(all "-DCXX=${CXX}" "-DINCLUDE_DIR=${scratch}/include" "-DHEADERS=guarded/*.hpp" "-DSTANDARD=23" "-DWORK_DIR=${scratch}/work")
foreach(var IN ITEMS CXX INCLUDE_DIR HEADERS STANDARD WORK_DIR)
    set(others ${all})
    list(FILTER others EXCLUDE REGEX "^-D${var}=")
    expect("no ${var}" FAIL "${var} is not set" ${others})
    expect("an empty ${var}" FAIL "${var} is not set" ${others} "-D${var}=")
endforeach()

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_standard_guard failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_standard_guard: ok (${cases} cases)")
