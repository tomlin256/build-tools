# check_clang_tidy_gate.cmake — clang_tidy_gate: the clang-tidy gate of modules/build_tools_clang_tidy.cmake bites when a real
# clang-tidy runs it. In stub projects that take this checkout's payload, each clang_tidy_ test passes or fails as its stub says.
#
# Run by ctest, where BUILD_TOOLS_CLANG_TIDY of build-tools' root names a clang-tidy, as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> -DCXX=<compiler> -DCLANG_TIDY=<tool> -DMAJOR=<n>
#         -P check_clang_tidy_gate.cmake
#
# CLANG_TIDY is the tool's absolute path, as build_tools_get_clang_tidy gives it, and MAJOR the LLVM major that each stub registers
# its gate with, so that a tool of another major fails each stub's clang_tidy_version. It writes stub projects under a new directory
# of SCRATCH_DIR each run, each with SOURCE_DIR's VERSION, modules/ and checks/ as its copy of build-tools in cmake/shared, configures
# each once, with GENERATOR, CXX, the strict flags and the tool, into build/ below its root, and runs its tests whose names begin
# clang_tidy_ with one ctest, in parallel. It holds each test by its name: a stub's tests are its three units' and the gate's six, and
# each passes or fails as the stub says. Nothing is built, since clang-tidy reads each tree's compile database.
#
# A stub has the shape of flywheel-dag and cryptocogs. Its units are src/alpha.cpp and src/net/beta.cc, of a static library whose
# header is include/stub/stub.hpp, and tests/stub_test.cpp, of an executable. A dependency sits where FetchContent puts one,
# <tree>/_deps/dep-src, written there before the configure, and its source and its header, which src/alpha.cpp includes, each hold a
# defect that the gate must not report: the one is no unit, and the other no header of the stub's. The root calls
# build_tools_get_clang_tidy for its option STUB_CLANG_TIDY before its directories and build_tools_add_clang_tidy_tests after the
# last of them, with MAJOR and OWN_HEADER_DIR stub; .clang-tidy holds both projects' checks, HeaderFilterRegex
# '/(include/stub|tests)/' and ExcludeHeaderFilterRegex '/_deps/'; and .clangd names the tree as its CompilationDatabase. What it
# holds, each stub configured once:
#
#   - the stub as it is: checks/check_clang_tidy_config.cmake passes over it, with HEADER_DIRS include and tests, and every test
#     passes;
#   - a use after a move in src/net/beta.cc: clang_tidy_src_net_beta fails, and no other test;
#   - HeaderFilterRegex '/tests/', which does not admit the own header: clang_tidy_canary_own_header fails, and no other;
#   - no ExcludeHeaderFilterRegex: clang_tidy_canary_dependency_header fails, and no other;
#   - cppcoreguidelines-pro-type-member-init turned off in .clang-tidy, a check that clang_tidy_checks needs and no canary does:
#     clang_tidy_checks fails, and no other;
#   - a canary copied without its defect, from the stub's own copy of checks/clang_tidy_canary: canary.cpp without its use after a
#     move fails clang_tidy_canary_source and clang_tidy_canary_dependency_header, whose run must report the unit's finding too, and
#     no other; canary_own.hpp that takes its string by const reference fails clang_tidy_canary_own_header, and no other;
#   - the stub as it is, below a directory called tests: the filter then admits every header of its tree, the canary outside the
#     stub's headers among them, so clang_tidy_canary_own_header fails, and no other;
#   - a SCRATCH_DIR below a directory that the stubs' filter names is refused before anything is made, saying why: this script, run
#     with one, stops and makes nothing.
#
# canary_outside.hpp and canary_dep.hpp hold the defect that must not be reported, so a copy of either without it passes its own
# test: the stub below tests holds canary_outside.hpp to its defect, and the stub without the exclusion holds canary_dep.hpp to its
# own, since the test that fails in each passes where that header has none.
#
# The stubs' place. clang-tidy matches a filter against a header's whole path, so a filter that names a directory above a tree admits
# every header of that tree, and clang_tidy_canary_own_header fails by the outside canary, whatever the module does. Every other test
# of build-tools that writes a scratch writes it below build/<preset>/tests/, so this one's SCRATCH_DIR is <tree>/clang_tidy_gate,
# and a SCRATCH_DIR below a directory that the filter names is refused before any stub is written: its path first, with SCRATCH_DIR
# the only parameter read before it, and its real path once it is made.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of build-tools and must fail here.

cmake_minimum_required(VERSION 4.0)

string(CONCAT usage "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> -DCXX=<compiler> "
                    "-DCLANG_TIDY=<tool> -DMAJOR=<n> -P check_clang_tidy_gate.cmake")

# ── where the stubs may be ───────────────────────────────────────────────────
# The stubs' HeaderFilterRegex, which their .clang-tidy states.
set(filter "/(include/stub|tests)/")

# refuse_scratch(<path>): stops where <path>, a directory that holds the stubs, is below a directory that the filter names.
function(refuse_scratch path)
    if("${path}/" MATCHES "${filter}")
        message(FATAL_ERROR "clang_tidy_gate: the scratch ${path} is below a directory that the stubs' HeaderFilterRegex "
                            "'${filter}' names. clang-tidy matches the filter against a header's whole path, so it would admit every "
                            "header of a stub's tree, the canary outside the stub's headers among them, and "
                            "clang_tidy_canary_own_header would fail in every stub, whatever the module does: give a SCRATCH_DIR "
                            "below no directory called tests or include/stub, as tests/CMakeLists.txt of build-tools does with "
                            "<tree>/clang_tidy_gate\n${usage}")
    endif()
endfunction()

if("${SCRATCH_DIR}" STREQUAL "")
    message(FATAL_ERROR "clang_tidy_gate: SCRATCH_DIR is not set\n${usage}")
endif()
get_filename_component(given_scratch "${SCRATCH_DIR}" ABSOLUTE)
refuse_scratch("${given_scratch}")

# ── the other parameters ─────────────────────────────────────────────────────
foreach(var IN ITEMS SOURCE_DIR GENERATOR CXX CLANG_TIDY MAJOR)
    if("${${var}}" STREQUAL "")
        message(FATAL_ERROR "clang_tidy_gate: ${var} is not set\n${usage}")
    endif()
endforeach()
if(NOT IS_ABSOLUTE "${CLANG_TIDY}" OR IS_DIRECTORY "${CLANG_TIDY}" OR NOT IS_EXECUTABLE "${CLANG_TIDY}")
    message(FATAL_ERROR "clang_tidy_gate: CLANG_TIDY is '${CLANG_TIDY}', which is not the absolute path of a program: pass the tool "
                        "that build_tools_get_clang_tidy gives for BUILD_TOOLS_CLANG_TIDY\n${usage}")
endif()
if(NOT MAJOR MATCHES "^[1-9][0-9]*$")
    message(FATAL_ERROR "clang_tidy_gate: MAJOR is '${MAJOR}', and it is an LLVM major, a whole number such as 23\n${usage}")
endif()
foreach(file IN ITEMS VERSION modules/build_tools_clang_tidy.cmake checks/check_clang_tidy_units.cmake
                      checks/check_clang_tidy_config.cmake checks/clang_tidy_canary/canary.cpp
                      checks/clang_tidy_canary/canary_own.hpp checks/clang_tidy_canary/canary_outside.hpp
                      checks/clang_tidy_canary/canary_dep.hpp)
    if(NOT EXISTS "${SOURCE_DIR}/${file}")
        message(FATAL_ERROR "clang_tidy_gate: ${SOURCE_DIR}/${file} does not exist")
    endif()
endforeach()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
file(MAKE_DIRECTORY "${SCRATCH_DIR}/run-${suffix}")
file(REAL_PATH "${SCRATCH_DIR}/run-${suffix}" scratch)
refuse_scratch("${scratch}")
cmake_host_system_information(RESULT jobs QUERY NUMBER_OF_LOGICAL_CORES)

# The cases and the stubs are counted and the failures kept in global properties, so that a function called from another records
# them too.
set_property(GLOBAL PROPERTY CASES 0)
set_property(GLOBAL PROPERTY STUBS 0)
set_property(GLOBAL PROPERTY FAILURES "")

function(count_case)
    get_property(n GLOBAL PROPERTY CASES)
    math(EXPR n "${n} + 1")
    set_property(GLOBAL PROPERTY CASES ${n})
endfunction()

function(fail label detail)
    set_property(GLOBAL APPEND_STRING PROPERTY FAILURES "\n  ${label}: ${detail}")
endfunction()

# ── the stub ─────────────────────────────────────────────────────────────────
# write_stub(<root>): writes the stub below <root>, its copy of build-tools in <root>/cmake/shared, and its dependency in
# <root>/build/_deps/dep-src, the tree's.
function(write_stub root)
    file(COPY "${SOURCE_DIR}/VERSION" "${SOURCE_DIR}/modules" "${SOURCE_DIR}/checks" DESTINATION "${root}/cmake/shared")
    file(CONFIGURE OUTPUT "${root}/CMakeLists.txt" @ONLY CONTENT [=[
cmake_minimum_required(VERSION 4.0)
project(stub LANGUAGES CXX)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)
enable_testing()

# The gate's tool, resolved before any directory is added; empty leaves the clang_tidy_ tests out.
set(STUB_CLANG_TIDY "" CACHE STRING "clang-tidy for the clang_tidy_ tests; empty leaves them out")
include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/shared/modules/build_tools_clang_tidy.cmake")
build_tools_get_clang_tidy(stub_clang_tidy REQUESTED "${STUB_CLANG_TIDY}" GENERATOR "${CMAKE_GENERATOR}"
                           OPTION_NAME STUB_CLANG_TIDY)
set(STUB_LLVM_MAJOR @MAJOR@)

# A dependency where FetchContent puts one, then the stub's own directories.
add_subdirectory("${CMAKE_BINARY_DIR}/_deps/dep-src" "${CMAKE_BINARY_DIR}/_deps/dep-build")
add_subdirectory(src)
add_subdirectory(tests)

# The gate, after the last add_subdirectory: its units are the sources of the targets made above.
build_tools_add_clang_tidy_tests(TOOL "${stub_clang_tidy}" MAJOR ${STUB_LLVM_MAJOR} OWN_HEADER_DIR stub)
]=])
    set(FILTER "${filter}")
    file(CONFIGURE OUTPUT "${root}/.clang-tidy" @ONLY CONTENT [=[
# The one list of checks, which the editor reads too.
Checks: >-
  -*,
  bugprone-*,
  -bugprone-easily-swappable-parameters,
  -bugprone-narrowing-conversions,
  performance-*,
  cppcoreguidelines-pro-type-member-init

# The stub's own headers and its tests'; every dependency's sit under _deps, which the exclusion keeps out.
HeaderFilterRegex: '@FILTER@'
ExcludeHeaderFilterRegex: '/_deps/'
]=])
    file(WRITE "${root}/.clangd" [=[
CompileFlags:
  # The stub's tree.
  CompilationDatabase: build
]=])
    file(WRITE "${root}/include/stub/stub.hpp" [=[
#pragma once

int stub_alpha();
int stub_beta();
]=])
    file(WRITE "${root}/src/CMakeLists.txt" [=[
add_library(stub STATIC alpha.cpp net/beta.cc)
target_include_directories(stub PUBLIC "${PROJECT_SOURCE_DIR}/include")
target_link_libraries(stub PRIVATE stub_dep)
]=])
    file(WRITE "${root}/src/alpha.cpp" [=[
#include "stub/stub.hpp"

#include "dep/dep.hpp"

int stub_alpha() { return static_cast<int>(dep_size("a")); }
]=])
    file(WRITE "${root}/src/net/beta.cc" [=[
#include "stub/stub.hpp"

#include <string>
#include <utility>

int stub_beta() {
    std::string s = "b";
    std::string t = std::move(s);
    return static_cast<int>(t.size());
}
]=])
    file(WRITE "${root}/tests/CMakeLists.txt" [=[
add_executable(stub_test stub_test.cpp)
target_link_libraries(stub_test PRIVATE stub)
]=])
    file(WRITE "${root}/tests/stub_test.cpp" [=[
#include "stub/stub.hpp"

int main() { return stub_alpha() + stub_beta() == 2 ? 0 : 1; }
]=])
    set(dependency "${root}/build/_deps/dep-src")
    file(WRITE "${dependency}/CMakeLists.txt" [=[
add_library(stub_dep STATIC dep.cpp)
target_include_directories(stub_dep PUBLIC include)
]=])
    file(WRITE "${dependency}/include/dep/dep.hpp" [=[
#pragma once

#include <cstddef>
#include <string>

// A string copied for each call and only read, which the gate must not report: the header is the dependency's.
inline std::size_t dep_size(std::string s) { return s.size(); }
]=])
    file(WRITE "${dependency}/dep.cpp" [=[
#include "dep/dep.hpp"

#include <string>
#include <utility>

// A string read after a move, which the gate must not report: the file is no unit of the stub's.
std::size_t dep_moved() {
    std::string s = "d";
    std::string t = std::move(s);
    return s.size() + t.size();
}
]=])
endfunction()

# edit(<label> <file> <old> <new>): <new> in place of <old>, which <file> must hold once. Sets r_edited, and where the file does not
# hold <old> once, records the failure of the stub <label>, which then cannot be made.
function(edit label file old new)
    set(r_edited FALSE PARENT_SCOPE)
    file(READ "${file}" text)
    string(FIND "${text}" "${old}" first)
    string(FIND "${text}" "${old}" last REVERSE)
    count_case()
    if(first EQUAL -1 OR NOT first EQUAL last)
        fail("${label}" "${file} does not hold this once, so the stub cannot be made:\n${old}")
        return()
    endif()
    string(REPLACE "${old}" "${new}" text "${text}")
    file(WRITE "${file}" "${text}")
    set(r_edited TRUE PARENT_SCOPE)
endfunction()

# The tests of every stub: its units' and the gate's six, sorted.
set(stub_tests clang_tidy_src_alpha clang_tidy_src_net_beta clang_tidy_tests_stub_test clang_tidy_units clang_tidy_version
               clang_tidy_checks clang_tidy_canary_source clang_tidy_canary_own_header clang_tidy_canary_dependency_header)
list(SORT stub_tests)

# listed_names(<out> <label> <tree>): sets <out> to the names of the tests that ctest --show-only=json-v1 lists in <tree>, sorted, or,
# where ctest fails or prints no list, to empty, and records the failure.
function(listed_names out label tree)
    set(${out} "" PARENT_SCOPE)
    execute_process(COMMAND "${CMAKE_CTEST_COMMAND}" --test-dir "${tree}" --show-only=json-v1
        RESULT_VARIABLE rc OUTPUT_VARIABLE json ERROR_VARIABLE err)
    if(NOT rc EQUAL 0)
        fail("${label}" "ctest could not list the tests of ${tree} (${rc}): ${err}")
        return()
    endif()
    string(JSON tests ERROR_VARIABLE problem GET "${json}" tests)
    if(NOT problem STREQUAL "NOTFOUND")
        fail("${label}" "ctest printed no list of the tests of ${tree}: ${problem}")
        return()
    endif()
    string(JSON count LENGTH "${tests}")
    set(names "")
    if(count GREATER 0)
        math(EXPR last "${count} - 1")
        foreach(i RANGE ${last})
            string(JSON name GET "${tests}" ${i} name)
            list(APPEND names "${name}")
        endforeach()
    endif()
    list(SORT names)
    set(${out} "${names}" PARENT_SCOPE)
endfunction()

# expect_stub(<label> <root> [<failing>...]): the stub at <root>, configured once into <root>/build with the tool, registers the tests
# of stub_tests and no other, and one ctest run of them in parallel fails each test of <failing> and passes every other. Where a test's
# verdict is not its own, the failure holds the output of a run of it alone.
function(expect_stub label root)
    get_property(n GLOBAL PROPERTY STUBS)
    math(EXPR n "${n} + 1")
    set_property(GLOBAL PROPERTY STUBS ${n})
    set(tree "${root}/build")
    execute_process(COMMAND "${CMAKE_COMMAND}" -S "${root}" -B "${tree}" -G "${GENERATOR}" "-DCMAKE_CXX_COMPILER=${CXX}"
                            -Werror=author -Werror=deprecated "-DSTUB_CLANG_TIDY=${CLANG_TIDY}"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    count_case()
    if(NOT rc EQUAL 0)
        string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
        fail("${label}" "the stub did not configure: ${text}")
        return()
    endif()

    listed_names(names "${label}" "${tree}")
    count_case()
    if(NOT "${names}" STREQUAL "${stub_tests}")
        fail("${label}" "the stub's tests are '${names}', want '${stub_tests}'")
        return()
    endif()

    # A failed test is a line <number>:<name> of LastTestsFailed.log, which is removed before the run, so that it names this run's
    # failures only.
    set(log "${tree}/Testing/Temporary/LastTestsFailed.log")
    file(REMOVE "${log}")
    execute_process(COMMAND "${CMAKE_CTEST_COMMAND}" --test-dir "${tree}" -R "^clang_tidy_" --no-tests=error -j ${jobs}
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    set(failed "")
    if(EXISTS "${log}")
        file(STRINGS "${log}" lines)
        foreach(line IN LISTS lines)
            string(REGEX REPLACE "^[0-9]+:" "" line "${line}")
            list(APPEND failed "${line}")
        endforeach()
    endif()
    # ctest fails where a test fails, so its status and its log agree, or the run is not what this reads.
    count_case()
    if(rc EQUAL 0 AND NOT "${failed}" STREQUAL "")
        fail("${label}" "ctest passed and logged the failed tests '${failed}': ${out} ${err}")
        return()
    elseif(NOT rc EQUAL 0 AND "${failed}" STREQUAL "")
        fail("${label}" "ctest failed (${rc}) and logged no failed test: ${out} ${err}")
        return()
    endif()
    foreach(name IN LISTS stub_tests)
        count_case()
        set(verdict pass)
        if(name IN_LIST failed)
            set(verdict fail)
        endif()
        set(want pass)
        if(name IN_LIST ARGN)
            set(want fail)
        endif()
        if(NOT verdict STREQUAL want)
            execute_process(COMMAND "${CMAKE_CTEST_COMMAND}" --test-dir "${tree}" -R "^${name}$" -V
                OUTPUT_VARIABLE detail ERROR_VARIABLE detail_err)
            string(REPLACE "\n" "\n      " detail "${detail}${detail_err}")
            fail("${label}: ${name}" "it must ${want}, and it does not; a run of it alone:\n      ${detail}")
        endif()
    endforeach()
endfunction()

# ── the refusal of a scratch below a directory that the filter names ─────────
# This script, run with SCRATCH_DIR alone, refuses it before it reads another parameter, so that a run that does not refuse it stops
# at the next one and runs no stub.
set(refused "${scratch}/tests/refused")
execute_process(COMMAND "${CMAKE_COMMAND}" "-DSCRATCH_DIR=${refused}" -P "${CMAKE_CURRENT_LIST_FILE}"
    RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
count_case()
set(needle "the scratch ${refused} is below a directory that the stubs' HeaderFilterRegex '${filter}' names")
string(FIND "${text}" "${needle}" at)
if(rc EQUAL 0 OR at EQUAL -1)
    fail("a SCRATCH_DIR below a directory called tests" "the run (${rc}) does not say '${needle}': ${text}")
elseif(EXISTS "${refused}")
    fail("a SCRATCH_DIR below a directory called tests" "the run made ${refused}, and it refuses it before it makes anything")
endif()

# ── the stubs ────────────────────────────────────────────────────────────────
set(label "the stub as it is")
set(root "${scratch}/as_it_is")
write_stub("${root}")
execute_process(COMMAND "${CMAKE_COMMAND}" "-DSOURCE_DIR=${root}" "-DHEADER_DIRS=include;tests" -DOWN_HEADER_DIR=stub
                        -P "${SOURCE_DIR}/checks/check_clang_tidy_config.cmake"
    RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
count_case()
if(NOT rc EQUAL 0)
    string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
    fail("${label}: checks/check_clang_tidy_config.cmake" "it refuses the stub's configuration: ${text}")
endif()
expect_stub("${label}" "${root}")

set(label "a use after a move in src/net/beta.cc")
set(root "${scratch}/unit_defect")
write_stub("${root}")
edit("${label}" "${root}/src/net/beta.cc" "return static_cast<int>(t.size());" "return static_cast<int>(s.size() + t.size());")
if(r_edited)
    expect_stub("${label}" "${root}" clang_tidy_src_net_beta)
endif()

set(label "a filter that does not admit the own header")
set(root "${scratch}/filter_without_own")
write_stub("${root}")
edit("${label}" "${root}/.clang-tidy" "HeaderFilterRegex: '${filter}'" "HeaderFilterRegex: '/tests/'")
if(r_edited)
    expect_stub("${label}" "${root}" clang_tidy_canary_own_header)
endif()

set(label "no ExcludeHeaderFilterRegex")
set(root "${scratch}/no_exclusion")
write_stub("${root}")
edit("${label}" "${root}/.clang-tidy" "ExcludeHeaderFilterRegex: '/_deps/'\n" "")
if(r_edited)
    expect_stub("${label}" "${root}" clang_tidy_canary_dependency_header)
endif()

set(label "cppcoreguidelines-pro-type-member-init turned off")
set(root "${scratch}/check_off")
write_stub("${root}")
edit("${label}" "${root}/.clang-tidy" "  cppcoreguidelines-pro-type-member-init\n"
     "  cppcoreguidelines-pro-type-member-init,\n  -cppcoreguidelines-pro-type-member-init\n")
if(r_edited)
    expect_stub("${label}" "${root}" clang_tidy_checks)
endif()

set(label "canary.cpp without its use after a move")
set(root "${scratch}/source_canary_without_defect")
write_stub("${root}")
edit("${label}" "${root}/cmake/shared/checks/clang_tidy_canary/canary.cpp" "return s.size() + t.size() +" "return t.size() +")
if(r_edited)
    expect_stub("${label}" "${root}" clang_tidy_canary_source clang_tidy_canary_dependency_header)
endif()

set(label "canary_own.hpp without its copied string")
set(root "${scratch}/own_canary_without_defect")
write_stub("${root}")
edit("${label}" "${root}/cmake/shared/checks/clang_tidy_canary/canary_own.hpp" "canary_own_size(std::string s)"
     "canary_own_size(const std::string& s)")
if(r_edited)
    expect_stub("${label}" "${root}" clang_tidy_canary_own_header)
endif()

set(label "the stub below a directory called tests")
set(root "${scratch}/tests/below_tests")
write_stub("${root}")
expect_stub("${label}" "${root}" clang_tidy_canary_own_header)

get_property(cases GLOBAL PROPERTY CASES)
get_property(stubs GLOBAL PROPERTY STUBS)
get_property(failures GLOBAL PROPERTY FAILURES)
if(NOT failures STREQUAL "")
    message(FATAL_ERROR "clang_tidy_gate failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "clang_tidy_gate: ok (${cases} cases in ${stubs} stubs, with ${CLANG_TIDY})")
