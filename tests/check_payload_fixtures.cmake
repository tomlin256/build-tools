# check_payload_fixtures.cmake — test_payload_fixtures: tests/check_payload.cmake accepts a payload that keeps its four rules, and
# refuses each way of breaking one, naming the file, the line and the rule.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_payload_fixtures.cmake
#
# It writes payloads under a new directory below SCRATCH_DIR each run, each a tools/vendor.cmake with its payload line and the files
# that the line names, and runs SOURCE_DIR/tests/check_payload.cmake over each, with FLOOR=4.0 where a case says no other.
#
# What it holds:
#
#   - accepts: a payload that keeps the rules passes, and says how many files, scripts and modules it read. It has a script whose
#     call is written over three lines, a script that spells a reference [#] and the plans docs/[p]lans, a module that names both
#     commands and calls neither, a # that no digit follows and an address that names no issue, a .cpp file and a .cmake file of a
#     check's data, in a directory below checks/, that make no call, and a .DS_Store in checks/ and in modules/ that holds what the
#     rules refuse;
#   - rejects: a payload that breaks every rule is refused, and the report is exactly the <path>:<line>: <rule> of each problem that
#     it holds, in nine files: a reference of build-tools, in LICENSE, and one of another repository; a # and a number with nothing
#     before them; an address under /issues/ and one under /pull/; a path into the plans in lower case and one in upper case; a
#     FetchContent declaration as CMake documents it, one in lower case with a space before its parenthesis, one in a comment, one
#     in a comment after code, and one whose parenthesis is on the next line; a call of cmake_minimum_required with another version,
#     with a range, with FATAL_ERROR, in upper case with a space before its parenthesis, with another version in a check's data, and
#     with the floor in a module; a script with no call; a reference in a dotfile, .clang-tidy, in a directory below checks/, beside
#     a .DS_Store that holds what every rule refuses and is not read. A refusal shows each text as it is written, and names the
#     floor;
#   - the floor is FLOOR: the payload that passes with 4.0 is refused with 4.1, each of its scripts named;
#   - the payload line: an entry that is not there, and a directory that holds nothing but a .DS_Store, are refused, naming the
#     entry and the line of tools/vendor.cmake, beside a problem of a file that is there; a vendor.cmake whose payload line is in a
#     comment only, one with two payload lines, and none at all are refused, naming what is missing;
#   - the usage: no SOURCE_DIR, no FLOOR and FLOOR=4 are refused, naming the parameter.
#
# Each text that the rules refuse is written from parts, the plans as "docs/" and "plans", so that this file, which build-tools' own
# checks read, holds none of them.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the test and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_payload_fixtures.cmake")
    endif()
endforeach()
set(script "${SOURCE_DIR}/tests/check_payload.cmake")
if(NOT EXISTS "${script}")
    message(FATAL_ERROR "test_payload_fixtures: ${script} does not exist")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${SCRATCH_DIR}/run-${suffix}")
set(failures "")
set(cases 0)

# The texts that the rules refuse, from parts: put() writes each where a payload says @<name>@.
set(hash "#")
string(CONCAT plans "docs/" "plans")
string(TOUPPER "${plans}" PLANS)
set(declare "FetchContent_Declare")
string(TOLOWER "${declare}" declare_lower)
set(minimum "cmake_minimum_required")
string(TOUPPER "${minimum}" MINIMUM)
set(issues "/issues/")
set(pull "/pull/")

# ── helpers ──────────────────────────────────────────────────────────────────
# put(<tree> <file> <text>): the file <scratch>/<tree>/<file>, holding the text with each @<name>@ replaced by that variable's value.
function(put tree file text)
    string(CONFIGURE "${text}" text @ONLY)
    get_filename_component(directory "${scratch}/${tree}/${file}" DIRECTORY)
    file(MAKE_DIRECTORY "${directory}")
    file(WRITE "${scratch}/${tree}/${file}" "${text}")
endfunction()

set(vendor_text [=[
# vendor.cmake — copies the payload into a project.
set(payload VERSION LICENSE modules checks)
]=])

# clean_payload(<tree>): VERSION, LICENSE, a module and a script, which keep the rules, and no tools/vendor.cmake.
function(clean_payload tree)
    put(${tree} VERSION "1.2.3\n")
    put(${tree} LICENSE "MIT License\n")
    put(${tree} modules/build_tools_tool.cmake "# build_tools_tool.cmake — a module.\n")
    put(${tree} checks/check_tool.cmake "# check_tool.cmake — a script.\ncmake_minimum_required(VERSION 4.0)\n")
endfunction()

# run_check(<prefix> <tree> <floor>): the test over <scratch>/<tree>, with FLOOR=<floor>, or with no FLOOR where <floor> is "none".
# Sets <prefix>_rc, and <prefix>_text, the output and the error output.
function(run_check prefix tree floor)
    set(arguments "-DSOURCE_DIR=${scratch}/${tree}")
    if(NOT floor STREQUAL "none")
        list(APPEND arguments "-DFLOOR=${floor}")
    endif()
    execute_process(COMMAND "${CMAKE_COMMAND}" ${arguments} -P "${script}"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    set(${prefix}_rc "${rc}" PARENT_SCOPE)
    set(${prefix}_text "${out}\n${err}" PARENT_SCOPE)
endfunction()

# report_lines(<out> <text>): the report of a refusal, as a list of "<path>:<line>: <rule>" and "<path>: <rule>", in order.
function(report_lines out text)
    string(REPLACE ";" "<semicolon>" text "${text}")
    string(REPLACE "[" "<lbracket>" text "${text}")
    string(REPLACE "]" "<rbracket>" text "${text}")
    string(REPLACE "\n" ";" lines "${text}")
    set(found "")
    foreach(line IN LISTS lines)
        if(line MATCHES "^ +([^ :]+(:[0-9]+)?): (an issue|the plans|a FetchContent declaration|the floor|the payload): ")
            list(APPEND found "${CMAKE_MATCH_1}: ${CMAKE_MATCH_3}")
        endif()
    endforeach()
    set(${out} "${found}" PARENT_SCOPE)
endfunction()

# expect_report(<label> <prefix> <line>|<case>...): the run <prefix> ends in a refusal whose report names each <line> once and nothing
# else. Each <line> is a case of its own, and a line that is missing is named with its case.
function(expect_report label prefix)
    report_lines(got "${${prefix}_text}")
    string(REGEX REPLACE "[ \t\r\n]+" " " flat "${${prefix}_text}")
    set(before "${failures}")
    set(wanted "")
    foreach(want IN LISTS ARGN)
        math(EXPR cases "${cases} + 1")
        string(REGEX REPLACE "\\|.*$" "" line "${want}")
        string(REGEX REPLACE "^[^|]*\\|" "" case "${want}")
        list(APPEND wanted "${line}")
        if(NOT ${prefix}_rc EQUAL 0 AND NOT line IN_LIST got)
            string(APPEND failures "\n  ${label}, ${case}: the report does not name '${line}'")
        endif()
    endforeach()
    if(${prefix}_rc EQUAL 0)
        string(APPEND failures "\n  ${label}: passed, want a refusal")
    else()
        foreach(line IN LISTS got)
            if(NOT line IN_LIST wanted)
                string(APPEND failures "\n  ${label}: the report names '${line}', which is no problem of the payload")
            endif()
        endforeach()
        list(LENGTH got got_count)
        list(LENGTH wanted want_count)
        if(NOT got_count EQUAL want_count)
            string(APPEND failures "\n  ${label}: the report has ${got_count} lines, and the payload ${want_count} problems")
        endif()
    endif()
    if(NOT failures STREQUAL before)
        string(APPEND failures "\n    the output of ${label}: ${flat}")
    endif()
    set(cases ${cases} PARENT_SCOPE)
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

# expect_refusal(<label> <prefix> <needle>...) and expect_pass(<label> <prefix> <needle>...): the run <prefix> ends in a refusal, or
# in a pass, and its output, with each run of white space as one space, says each needle.
function(expect_refusal label prefix)
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    string(REGEX REPLACE "[ \t\r\n]+" " " flat "${${prefix}_text}")
    if(${prefix}_rc EQUAL 0)
        string(APPEND failures "\n  ${label}: passed, want a refusal: ${flat}")
    endif()
    foreach(needle IN LISTS ARGN)
        string(FIND "${flat}" "${needle}" at)
        if(at EQUAL -1)
            string(APPEND failures "\n  ${label}: the output does not say '${needle}': ${flat}")
        endif()
    endforeach()
    set(failures "${failures}" PARENT_SCOPE)
endfunction()
function(expect_pass label prefix)
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    string(REGEX REPLACE "[ \t\r\n]+" " " flat "${${prefix}_text}")
    if(NOT ${prefix}_rc EQUAL 0)
        string(APPEND failures "\n  ${label}: refused, want a pass: ${flat}")
    endif()
    foreach(needle IN LISTS ARGN)
        string(FIND "${flat}" "${needle}" at)
        if(at EQUAL -1)
            string(APPEND failures "\n  ${label}: the output does not say '${needle}': ${flat}")
        endif()
    endforeach()
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

# ── accepts ──────────────────────────────────────────────────────────────────
put(accepts tools/vendor.cmake "${vendor_text}")
put(accepts VERSION "1.2.3\n")
put(accepts LICENSE "MIT License\n\nCopyright (c) 2026 the authors of this payload\n")
put(accepts modules/build_tools_tool.cmake [=[
# build_tools_tool.cmake — a module. It calls neither cmake_minimum_required, which would reset the policies of the project that
# includes it, nor FetchContent_Declare. A # with no digit after it, as in #x and in the bracket comment below, cites nothing, and
# neither does https://github.com/o/r@issues@new.
#[[ build_tools_tool() takes no argument. ]]
function(build_tools_tool)
endfunction()
]=])
put(accepts checks/check_tool.cmake [=[
# check_tool.cmake — a script that matches a reference as [#][0-9]+ and a path into the plans as docs/[p]lans, and holds neither.
cmake_minimum_required(VERSION 4.0)
set(reference_regex "[a-z-]+[#][0-9]+")
set(plans_regex "docs/[p]lans")
]=])
put(accepts checks/check_split.cmake [=[
# check_split.cmake — a script whose call is written over three lines.
cmake_minimum_required(
    VERSION 4.0
)
]=])
put(accepts checks/canary/canary.cpp [=[
// canary.cpp — a check's data. It makes no call of cmake_minimum_required, and need not.
int main() { return 0; }
]=])
put(accepts checks/canary/stub.cmake [=[
# stub.cmake — a check's data in CMake, which need not make the call either.
set(stub TRUE)
]=])
# Git leaves a .DS_Store out of a commit, so it is no file of a release.
put(accepts checks/.DS_Store "@hash@1 @plans@ @declare@(x) @minimum@(VERSION 3.5)\n")
put(accepts modules/.DS_Store "@minimum@(VERSION 4.0)\n")
run_check(accepts accepts 4.0)
expect_pass("accepts" accepts
    "payload: 7 files of VERSION LICENSE modules checks"
    "scripts requiring VERSION 4.0: 2"
    "modules requiring none: 1")

# ── the floor is FLOOR ───────────────────────────────────────────────────────
run_check(raised accepts 4.1)
expect_report("FLOOR=4.1" raised
    "checks/check_split.cmake:2: the floor|a script whose call is over three lines"
    "checks/check_tool.cmake:2: the floor|a script")
expect_refusal("FLOOR=4.1" raised "the floor: ${minimum}(VERSION 4.0), not VERSION 4.1")

# ── rejects ──────────────────────────────────────────────────────────────────
put(rejects tools/vendor.cmake "${vendor_text}")
put(rejects VERSION "1.2.3\n")
put(rejects LICENSE "MIT License\n\nCopyright (c) 2026 the authors, as build-tools@hash@2 says\n")
put(rejects modules/build_tools_tool.cmake [=[
# build_tools_tool.cmake — a module that calls cmake_minimum_required, with the floor.
@minimum@(VERSION 4.0)
]=])
put(rejects checks/check_fetch.cmake [=[
# check_fetch.cmake — a script that declares what it fetches.
cmake_minimum_required(VERSION 4.0)
@declare@(one SOURCE_DIR a)
@declare_lower@ (two SOURCE_DIR b)
# @declare@(three SOURCE_DIR c)
set(four @declare@
    (d))
set(five e) # @declare@(five SOURCE_DIR e)
]=])
put(rejects checks/check_floor.cmake [=[
# check_floor.cmake — a script that says other floors.
@minimum@(VERSION 3.20)
@minimum@(VERSION 4.0...4.5)
@minimum@(VERSION 4.0 FATAL_ERROR)
@MINIMUM@ (VERSION 3.5)
]=])
put(rejects checks/check_issues.cmake [=[
# check_issues.cmake — a script that cites issues.
cmake_minimum_required(VERSION 4.0)
# As other-repo@hash@12 says.
set(bare "@hash@3")
# https://github.com/o/r@issues@4
# https://github.com/o/r@pull@5
]=])
put(rejects checks/check_none.cmake [=[
# check_none.cmake — a script that requires no version.
message(STATUS "no floor")
]=])
put(rejects checks/check_plans.cmake [=[
# check_plans.cmake — a script that points into the plans.
cmake_minimum_required(VERSION 4.0)
# See @plans@/x.md.
set(where "@PLANS@")
]=])
put(rejects checks/data/CMakeLists.txt [=[
@minimum@(VERSION 3.20)
project(stub NONE)
]=])
# git archive ships a dotfile, and a project's checks read it: one below an entry is read, and a .DS_Store beside it is not.
put(rejects checks/data/.clang-tidy "Checks: '-*'\n# As other-repo@hash@9 says.\n")
put(rejects checks/data/.DS_Store "@hash@1 @plans@ @declare@(x) @minimum@(VERSION 3.5)\n")
run_check(rejects rejects 4.0)
expect_report("rejects" rejects
    "LICENSE:3: an issue|a reference of build-tools, in LICENSE"
    "modules/build_tools_tool.cmake:2: the floor|a module that calls it with the floor"
    "checks/check_fetch.cmake:3: a FetchContent declaration|as CMake documents it"
    "checks/check_fetch.cmake:4: a FetchContent declaration|in lower case, with a space before its parenthesis"
    "checks/check_fetch.cmake:5: a FetchContent declaration|in a comment"
    "checks/check_fetch.cmake:6: a FetchContent declaration|with its parenthesis on the next line"
    "checks/check_fetch.cmake:8: a FetchContent declaration|in a comment after code"
    "checks/check_floor.cmake:2: the floor|another version"
    "checks/check_floor.cmake:3: the floor|a range"
    "checks/check_floor.cmake:4: the floor|FATAL_ERROR"
    "checks/check_floor.cmake:5: the floor|in upper case, with a space before its parenthesis"
    "checks/check_issues.cmake:3: an issue|a reference of another repository"
    "checks/check_issues.cmake:4: an issue|a number after a hash with nothing before it"
    "checks/check_issues.cmake:5: an issue|an address under issues"
    "checks/check_issues.cmake:6: an issue|an address under pull"
    "checks/check_none.cmake: the floor|a script with no call"
    "checks/check_plans.cmake:3: the plans|a path into them"
    "checks/check_plans.cmake:4: the plans|in upper case"
    "checks/data/CMakeLists.txt:1: the floor|another version in a check's data"
    "checks/data/.clang-tidy:2: an issue|a dotfile below an entry, beside a .DS_Store that is not read")
expect_refusal("rejects, each text as it is written" rejects
    "an issue: build-tools${hash}2"
    "the plans: ${PLANS}"
    "a FetchContent declaration: ${declare} ("
    "the floor: ${MINIMUM} (VERSION 3.5), not VERSION 4.0"
    "the floor: ${minimum}(VERSION 4.0), in a module"
    "the floor: no call of ${minimum}, in a script")

# ── the payload line ─────────────────────────────────────────────────────────
clean_payload(missing_entry)
put(missing_entry tools/vendor.cmake [=[
# vendor.cmake — copies the payload into a project.
set(payload VERSION LICENSE gone modules checks)
]=])
put(missing_entry checks/check_cited.cmake "cmake_minimum_required(VERSION 4.0)\n# As @hash@7 says.\n")
run_check(missing missing_entry 4.0)
expect_report("an entry that is not there" missing
    "tools/vendor.cmake:2: the payload|the entry"
    "checks/check_cited.cmake:2: an issue|a problem of a file that is there")
expect_refusal("an entry that is not there" missing "the payload: gone is not there")

clean_payload(empty_entry)
put(empty_entry tools/vendor.cmake "${vendor_text}")
file(REMOVE "${scratch}/empty_entry/modules/build_tools_tool.cmake")
put(empty_entry modules/.DS_Store "")
run_check(empty empty_entry 4.0)
expect_report("a directory that holds nothing but a .DS_Store" empty
    "tools/vendor.cmake:2: the payload|the entry")
expect_refusal("a directory that holds nothing but a .DS_Store" empty "the payload: modules holds no file")

clean_payload(commented_line)
put(commented_line tools/vendor.cmake [=[
# vendor.cmake — its payload line is in this comment only:
#   set(payload VERSION LICENSE modules checks)
set(files VERSION LICENSE modules checks)
]=])
run_check(commented commented_line 4.0)
expect_refusal("a payload line in a comment only" commented "tools/vendor.cmake has no line set(payload <entry>...)")

clean_payload(two_lines)
put(two_lines tools/vendor.cmake [=[
# vendor.cmake — two payload lines.
set(payload VERSION LICENSE modules checks)
if(TRUE)
    set(payload VERSION LICENSE)
endif()
]=])
run_check(two two_lines 4.0)
expect_refusal("two payload lines" two "tools/vendor.cmake has 2 lines set(payload <entry>...), at lines 2, 4")

clean_payload(no_vendor)
run_check(no_vendor no_vendor 4.0)
expect_refusal("no tools/vendor.cmake" no_vendor "has no tools/vendor.cmake")

# ── the usage ────────────────────────────────────────────────────────────────
execute_process(COMMAND "${CMAKE_COMMAND}" -DFLOOR=4.0 -P "${script}"
                RESULT_VARIABLE no_source_rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
set(no_source_text "${out}\n${err}")
expect_refusal("no SOURCE_DIR" no_source "SOURCE_DIR is not set" "usage:")
run_check(no_floor accepts none)
expect_refusal("no FLOOR" no_floor "FLOOR is not set" "usage:")
run_check(short_floor accepts 4)
expect_refusal("FLOOR=4" short_floor "FLOOR is '4', not a version" "usage:")

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_payload_fixtures failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_payload_fixtures: ok (${cases} cases)")
