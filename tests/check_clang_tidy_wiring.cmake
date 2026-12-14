# check_clang_tidy_wiring.cmake — test_clang_tidy_wiring: build_tools_add_clang_tidy_tests, given a tool, registers the clang-tidy
# gate's tests for the units that a project's targets compile and for no other file, each with its command and its properties, lays
# the canaries out below the tree, and refuses a project that it cannot serve.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> -DCXX=<compiler> -P check_clang_tidy_wiring.cmake
#
# It writes a stub project under a new directory of SCRATCH_DIR each run, in a directory whose name holds a space, with SOURCE_DIR's
# VERSION, modules/ and checks/ as its copy of build-tools in cmake/shared, and configures it with GENERATOR, CXX and the strict flags
# into trees below its root, so that a source generated into a tree is below the root too. Its root enables testing as STUB_TESTING
# says, by enable_testing() unless it says otherwise, includes the copy's module, calls build_tools_get_clang_tidy for its option
# STUB_CLANG_TIDY before its targets, and calls build_tools_add_clang_tidy_tests after them with MAJOR 21, an OWN_HEADER_DIR that
# holds each metacharacter of a regular expression, the three items of STUB_CLANG_TIDY_ARGS, the last of which holds a ;, two
# directories of EXCLUDE, one relative and one absolute, unless STUB_EXCLUDE is off, RESERVE clang_tidy_stub_own, and ARGS_OUT, unless
# STUB_ARGS_OUT is off, whose value it writes to <tree>/args_out.txt; it writes its CMAKE_CXX_SOURCE_FILE_EXTENSIONS to
# <tree>/extensions.txt. The tool is sh, as build_tools_get_clang_tidy gives it: the absolute path of a program that every host has,
# which no test here runs. What a tree registers is what ctest --show-only=json-v1 lists, and the one test that runs is
# clang_tidy_units, a cmake -P script. Nothing is compiled, and neither clang-tidy nor a network is needed.
#
# What it holds:
#
#   - the gate off, STUB_CLANG_TIDY empty: no test is registered, no canary is copied, and ARGS_OUT is empty; and the stub configures
#     so with testing not enabled;
#   - the gate on, a test for each unit, clang_tidy_<path>, and the gate's six, and no other test. The units are a source of each
#     kind of target that is built (an executable, and a static, a shared, a module and an object library), a .cc, a .c++ and a .CPP
#     file, a dotted name, a source of two targets, which is one unit, sources one and two directories down, the item of an interface
#     library's INTERFACE_SOURCES that an executable links, and a source that a custom command of the root generates into a source
#     directory one down, whose target names it relative and which the configure does not make. No unit is: a header listed with a
#     source; a source generated into the tree, named absolute, and one named relative; a source that configure_file makes in the
#     tree; two sources generated into the tree beside a file of their name in the source directory, the output of a custom command
#     and a file marked GENERATED; a .cpp file whose HEADER_FILE_ONLY is set, at the root and one directory down; a .c file, which no
#     enabled language compiles; Objective-C's .mm and .m files; the sources that only a custom target or an interface library lists;
#     an item of INTERFACE_SOURCES named relative, of an interface library that no target links; a source of a root's target below a
#     _deps of the root and one outside the root; the sources of the dependencies that add_subdirectory makes in the tree's _deps, in
#     another directory of the tree, in a _deps of the checkout and outside it, the last with a .c file whose LANGUAGE is CXX; and the
#     units below the two directories of EXCLUDE, beside a .c file whose LANGUAGE is CXX;
#   - each unit's command: the tool, -p and the tree, --quiet, the root's .clang-tidy, the gate's two arguments, the SDK as
#     --extra-arg-before where the target is Apple's and its sysroot empty, the items of STUB_CLANG_TIDY_ARGS, each whole, and the
#     unit. The fixed tests' commands: clang_tidy_units runs the copy's check with the root, the tree, the units, the extensions of
#     the units, the tree's CMAKE_CXX_SOURCE_FILE_EXTENSIONS less m, mm and M, and the directories of EXCLUDE, each list one argument;
#     clang_tidy_version the tool's --version; clang_tidy_checks the tool's --list-checks with the root's .clang-tidy; and the three
#     canaries one command, the tool with a unit's arguments on the copied canary.cpp, then --, -std=c++23, -isysroot and the tree's
#     CMAKE_OSX_SYSROOT where the target is Apple's and its sysroot set, and the -I of each copied header;
#   - which of the properties that decide a verdict each test has: none for a unit's test and clang_tidy_units, a
#     PASS_REGULAR_EXPRESSION for clang_tidy_version, and a PASS_REGULAR_EXPRESSION and a FAIL_REGULAR_EXPRESSION for
#     clang_tidy_checks and the three canaries;
#   - clang_tidy_version's PASS_REGULAR_EXPRESSION is exactly LLVM version 21\., and the regular expressions of the five fixed tests
#     that have them give each sample its verdict, as ctest reads them. A sample is an output that a fixed test could print, built
#     from what clang-tidy 23 prints, with this stub's paths and major. A canary's sample holds each finding with its source line and
#     its caret, the findings in the order of their paths, as a run prints them: where the gate bites, where a finding is missing,
#     where the outside header's or the dependency's finding is reported, the dependency's as a warning too, and where an error that
#     is no finding is. The list of checks is a real one, abridged. Each sample is a file of one directory, and each case a test of
#     that directory's CTestTestfile.cmake that prints its sample and has the regular expressions of the listing's test, so that one
#     ctest run gives every verdict;
#   - the canaries laid out byte for byte: canary.cpp, canary_own.hpp, canary_outside.hpp and canary_dep.hpp of the copy's
#     checks/clang_tidy_canary at <tree>/clang_tidy_canary/, at its include/<OWN_HEADER_DIR>/, its outside/ and its
#     _deps/canary-src/tests/, and no other file below it. Configured again: a canary that is the copy's is not written again, one
#     that the copy changed is copied again, and a file and a directory that are no canary's are removed;
#   - <tree>/CTestTestfile.cmake, read as ctest reads it, names the tool's absolute path for each test that runs it, and the
#     configure's cmake for clang_tidy_units: ctest finds a bare name on PATH, so its listing would show a path for one;
#   - ARGS_OUT holds a unit's arguments, the ; within an item written \;, and clang_tidy_units passes over the tree;
#   - a unit that goes away: the tree configured again with the target of one unit off registers no test for it, hands
#     clang_tidy_units the shorter list, and that passes;
#   - with STUB_EXCLUDE off, the units below the two directories are units, and clang_tidy_units is given no EXCLUDE and passes;
#   - testing enabled by include(CTest) registers as enable_testing() does; with the gate on, testing not enabled, and include(CTest)
#     with BUILD_TESTING off, are refused, saying how to enable it, with the call's form;
#   - refused, naming the file, the way out and the call's form: a .c file whose LANGUAGE is CXX one directory down, whose way out
#     may be EXCLUDE; one at the root, whose way out is to move it below the root; a unit at the root whose test would be
#     clang_tidy_version; and a unit whose test the call reserves;
#   - on an Apple host, a tree whose CMAKE_OSX_SYSROOT names the SDK gives no unit an SDK of the gate's, since its compile commands
#     name one, and gives the canaries -isysroot and the SDK, since they read no compile database;
#   - a target made after the call, which compiles a .c file whose LANGUAGE is CXX too, and a source inside a generator expression,
#     which the walk of the targets cannot read, an absolute path below the root with a unit's extension, which no file has: in a tree
#     of its own each, the units are the same and clang_tidy_units fails, naming the file, and the .c file as compiled as C++ with the
#     remedy; and a .mm file whose LANGUAGE is CXX: the stub configures, the units are the same, and clang_tidy_units fails, naming it;
#   - a root whose path opens a bracket, with ARGS_OUT off: the tests are the units' and the gate's, a unit's command, clang_tidy_units'
#     command and a canary's are as they are below any root, the canaries are laid out, and clang_tidy_units passes; a .c file at the
#     root whose LANGUAGE is CXX is refused with the root's way out; with ARGS_OUT, the call is refused, naming the root's
#     .clang-tidy, which an item of a list cannot hold.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of build-tools and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR GENERATOR CXX)
    if("${${var}}" STREQUAL "")
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> -DCXX=<compiler> "
                            "-P check_clang_tidy_wiring.cmake")
    endif()
endforeach()
set(canary_files canary.cpp canary_own.hpp canary_outside.hpp canary_dep.hpp)
foreach(file IN ITEMS VERSION modules/build_tools_clang_tidy.cmake checks/check_clang_tidy_units.cmake)
    if(NOT EXISTS "${SOURCE_DIR}/${file}")
        message(FATAL_ERROR "test_clang_tidy_wiring: ${SOURCE_DIR}/${file} does not exist")
    endif()
endforeach()
foreach(name IN LISTS canary_files)
    if(NOT EXISTS "${SOURCE_DIR}/checks/clang_tidy_canary/${name}")
        message(FATAL_ERROR "test_clang_tidy_wiring: ${SOURCE_DIR}/checks/clang_tidy_canary/${name} does not exist")
    endif()
endforeach()

# The tool that the stub's call of build_tools_get_clang_tidy finds for sh, from the same search.
find_program(tool NAMES sh NO_CACHE)
if(NOT tool)
    message(FATAL_ERROR "test_clang_tidy_wiring: no sh on this host, and the cases need a program that a test names and none runs")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
file(MAKE_DIRECTORY "${SCRATCH_DIR}/run-${suffix}")
file(REAL_PATH "${SCRATCH_DIR}/run-${suffix}" scratch)
set(root "${scratch}/the stub")
set(outside "${scratch}/elsewhere")
# The stub's OWN_HEADER_DIR: each metacharacter of a regular expression, so that the own header's expression must escape each.
set(own_name "st.u(b)|c++/x^y$z*?[q]")
cmake_path(GET own_name PARENT_PATH own_parent)

# The cases are counted and the failures kept in global properties, so that a function called from another records them too.
set_property(GLOBAL PROPERTY CASES 0)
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
# write_stub(): writes the stub below <root>, and the dependency outside it below <outside>. Each source is a function of its own;
# nothing compiles it.
function(write_stub)
    foreach(source IN ITEMS src/exe.cpp src/stat.cpp src/stat.hpp src/shared.cpp src/mod.cpp src/obj.cpp src/cc_unit.cc
                            src/dotted.name.cpp src/plus.c++ src/upper.CPP src/twice.cpp src/optional.cpp src/listed.cpp
                            src/interface.cpp src/late.cpp src/genex.cpp src/header_only.cpp src/plain.c src/objc.mm src/objc_plain.m
                            src/part.cpp src/loose.cpp src/bridge.mm src/late_as_cxx.c root_as_cxx.c
                            src/configured.cpp.in shadowed.cpp marked.cpp version.cc stub/own.cpp
                            sub/deep.cpp sub/header_only.cpp sub/c_as_cxx.c sub/nested/inner.cpp _deps/dep-src/dep.cpp
                            third_party/_deps/named-src/named.cpp tests/canaries/bad.cpp tests/fixtures/defect.cpp
                            tests/fixtures/deeper/worse.cpp tests/fixtures/as_cxx.c)
        string(MAKE_C_IDENTIFIER "${source}" function)
        file(WRITE "${root}/${source}" "int ${function}() { return 0; }\n")
    endforeach()
    file(WRITE "${outside}/other.cpp" "int other() { return 0; }\n")
    file(WRITE "${outside}/dependency/elsewhere.cpp" "int elsewhere() { return 0; }\n")
    file(WRITE "${outside}/dependency/as_cxx.c" "int as_cxx() { return 0; }\n")
    file(WRITE "${outside}/dependency/CMakeLists.txt" [=[
set_source_files_properties(as_cxx.c PROPERTIES LANGUAGE CXX)
add_library(stub_elsewhere STATIC elsewhere.cpp as_cxx.c)
]=])
    # sub/into_src.cpp is not written: a custom command of the root generates it.
    file(WRITE "${root}/sub/CMakeLists.txt" [=[
set_source_files_properties(header_only.cpp PROPERTIES HEADER_FILE_ONLY ON)
add_library(stub_deep STATIC deep.cpp header_only.cpp)
add_library(stub_into_src OBJECT into_src.cpp)
if(STUB_C_AS_CXX)
    set_source_files_properties(c_as_cxx.c PROPERTIES LANGUAGE CXX)
    add_library(stub_c_as_cxx OBJECT c_as_cxx.c)
endif()
add_subdirectory(nested)
]=])
    file(WRITE "${root}/sub/nested/CMakeLists.txt" "add_library(stub_inner STATIC inner.cpp)\n")
    file(WRITE "${root}/third_party/_deps/named-src/CMakeLists.txt" "add_library(stub_named STATIC named.cpp)\n")
    file(WRITE "${root}/tests/canaries/CMakeLists.txt" "add_library(stub_canaries OBJECT bad.cpp)\n")
    file(WRITE "${root}/tests/fixtures/CMakeLists.txt" [=[
if(STUB_EXCLUDE)
    set_source_files_properties(as_cxx.c PROPERTIES LANGUAGE CXX)
endif()
add_library(stub_fixtures OBJECT defect.cpp deeper/worse.cpp as_cxx.c)
]=])
    file(COPY "${SOURCE_DIR}/VERSION" "${SOURCE_DIR}/modules" "${SOURCE_DIR}/checks" DESTINATION "${root}/cmake/shared")

    set(OUTSIDE "${outside}")
    set(OWN_NAME "${own_name}")
    file(CONFIGURE OUTPUT "${root}/CMakeLists.txt" @ONLY CONTENT [=[
cmake_minimum_required(VERSION 4.0)
project(wiring_stub LANGUAGES CXX)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)
set(STUB_TESTING enable CACHE STRING "How the stub enables testing: enable, ctest or none")
if(STUB_TESTING STREQUAL "enable")
    enable_testing()
elseif(STUB_TESTING STREQUAL "ctest")
    include(CTest)
endif()
set(STUB_CLANG_TIDY "" CACHE STRING "clang-tidy for the clang_tidy_ tests; empty leaves them out")
set(STUB_CLANG_TIDY_ARGS "--extra-arg=-DSTUB_A;--extra-arg=-DSTUB_B;--extra-arg=-DSTUB_C=x\;y" CACHE STRING
    "Extra arguments for every clang-tidy run")
option(STUB_OPTIONAL "Make the target of src/optional.cpp" ON)
option(STUB_EXCLUDE "Leave the units of tests/canaries and tests/fixtures out" ON)
option(STUB_ARGS_OUT "Ask the call for a unit's arguments" ON)
option(STUB_LATE "Make a target after the call" OFF)
option(STUB_GENEX "Make a target whose source is inside a generator expression" OFF)
option(STUB_C_AS_CXX "Make a target of a .c file one directory down whose LANGUAGE is CXX" OFF)
option(STUB_ROOT_C_AS_CXX "Make a target of a .c file at the root whose LANGUAGE is CXX" OFF)
option(STUB_MM_AS_CXX "Make a target of a .mm file whose LANGUAGE is CXX" OFF)
option(STUB_ROOT_UNIT "Make a target of version.cc at the root" OFF)
option(STUB_RESERVED "Make a target of stub/own.cpp, whose test the call reserves" OFF)
include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/shared/modules/build_tools_clang_tidy.cmake")
build_tools_get_clang_tidy(stub_clang_tidy REQUESTED "${STUB_CLANG_TIDY}" GENERATOR "${CMAKE_GENERATOR}"
                           OPTION_NAME STUB_CLANG_TIDY)
file(WRITE "${CMAKE_BINARY_DIR}/extensions.txt" "${CMAKE_CXX_SOURCE_FILE_EXTENSIONS}")

# Units: a target of each kind that is built, a header listed with a source, one source of two targets, and directories below. A
# .cpp file whose HEADER_FILE_ONLY is set, a .c file, which no enabled language compiles, and Objective-C's are listed with them.
set_source_files_properties(src/header_only.cpp PROPERTIES HEADER_FILE_ONLY ON)
add_executable(stub_exe src/exe.cpp)
add_library(stub_static STATIC src/stat.cpp src/stat.hpp src/header_only.cpp src/plain.c src/objc.mm src/objc_plain.m)
add_library(stub_shared SHARED src/shared.cpp)
add_library(stub_module MODULE src/mod.cpp)
add_library(stub_object OBJECT src/obj.cpp src/cc_unit.cc src/dotted.name.cpp src/plus.c++ src/upper.CPP)
add_executable(stub_twice_a src/twice.cpp)
add_executable(stub_twice_b src/twice.cpp)
if(STUB_OPTIONAL)
    add_executable(stub_optional src/optional.cpp)
endif()
# The item of an interface library's INTERFACE_SOURCES, which the executable that links it compiles; and a source that a custom
# command of the root generates into sub's source directory, which sub's target names relative and CMake takes there, though the
# configure does not make it.
add_library(stub_part INTERFACE)
target_sources(stub_part INTERFACE "${CMAKE_CURRENT_SOURCE_DIR}/src/part.cpp")
target_link_libraries(stub_exe PRIVATE stub_part)
add_custom_command(OUTPUT "${CMAKE_CURRENT_SOURCE_DIR}/sub/into_src.cpp"
                   COMMAND "${CMAKE_COMMAND}" -E touch "${CMAKE_CURRENT_SOURCE_DIR}/sub/into_src.cpp")
add_subdirectory(sub)

# No units: sources generated into the tree, named absolute and relative, one that configure_file makes there, and two beside a file of
# their name in the source directory, which CMake does not compile, the output of a custom command and a file marked GENERATED;
# sources that nothing compiles, an interface library's own and an item of INTERFACE_SOURCES named relative, which CMake refuses on
# a target that a target links, of one that none links; a source below a _deps of the root and one outside it.
add_custom_command(OUTPUT "${CMAKE_BINARY_DIR}/generated/gen.cpp"
                   COMMAND "${CMAKE_COMMAND}" -E touch "${CMAKE_BINARY_DIR}/generated/gen.cpp")
add_library(stub_generated OBJECT "${CMAKE_BINARY_DIR}/generated/gen.cpp")
add_custom_command(OUTPUT gen_relative.cpp COMMAND "${CMAKE_COMMAND}" -E touch gen_relative.cpp)
add_library(stub_generated_relative OBJECT gen_relative.cpp)
configure_file(src/configured.cpp.in configured.cpp COPYONLY)
add_library(stub_configured OBJECT configured.cpp)
add_custom_command(OUTPUT shadowed.cpp COMMAND "${CMAKE_COMMAND}" -E touch shadowed.cpp)
add_library(stub_shadowed OBJECT shadowed.cpp)
file(WRITE "${CMAKE_BINARY_DIR}/marked.cpp" "int marked_in_the_tree() { return 0; }\n")
set_source_files_properties(marked.cpp PROPERTIES GENERATED ON)
add_library(stub_marked OBJECT marked.cpp)
add_custom_target(stub_listing SOURCES src/listed.cpp)
add_library(stub_interface INTERFACE src/interface.cpp)
add_library(stub_loose INTERFACE)
set_property(TARGET stub_loose PROPERTY INTERFACE_SOURCES src/loose.cpp)
add_library(stub_root_deps OBJECT _deps/dep-src/dep.cpp)
add_library(stub_outside OBJECT "@OUTSIDE@/other.cpp")

# What the call refuses, where an option asks for it: a .c file compiled as C++, one directory down by STUB_C_AS_CXX and at the
# root, a unit at the root whose test would be one of the gate's, and a unit whose test the call reserves. And what clang_tidy_units
# refuses: a .mm file compiled as C++ by its LANGUAGE, which the walk cannot tell from one that CMake compiles so by its extension.
if(STUB_ROOT_C_AS_CXX)
    set_source_files_properties(root_as_cxx.c PROPERTIES LANGUAGE CXX)
    add_library(stub_root_as_cxx OBJECT root_as_cxx.c)
endif()
if(STUB_MM_AS_CXX)
    set_source_files_properties(src/bridge.mm PROPERTIES LANGUAGE CXX)
    add_library(stub_bridge OBJECT src/bridge.mm)
endif()
if(STUB_ROOT_UNIT)
    add_library(stub_root_unit OBJECT version.cc)
endif()
if(STUB_RESERVED)
    add_library(stub_own OBJECT stub/own.cpp)
endif()

# Dependencies: one made the way FetchContent makes one, in the tree's _deps; one in another directory of the tree; one in a _deps of
# the checkout, outside the tree; and one outside the checkout, which compiles a .c file as C++ by its LANGUAGE.
file(WRITE "${CMAKE_BINARY_DIR}/_deps/fetched-src/fetched.cpp" "int fetched() { return 0; }\n")
file(WRITE "${CMAKE_BINARY_DIR}/_deps/fetched-src/CMakeLists.txt" "add_library(stub_fetched STATIC fetched.cpp)\n")
add_subdirectory("${CMAKE_BINARY_DIR}/_deps/fetched-src" "${CMAKE_BINARY_DIR}/_deps/fetched-build")
file(WRITE "${CMAKE_BINARY_DIR}/vendored/made-src/made.cpp" "int made() { return 0; }\n")
file(WRITE "${CMAKE_BINARY_DIR}/vendored/made-src/CMakeLists.txt" "add_library(stub_made STATIC made.cpp)\n")
add_subdirectory("${CMAKE_BINARY_DIR}/vendored/made-src" "${CMAKE_BINARY_DIR}/vendored/made-build")
add_subdirectory(third_party/_deps/named-src)
add_subdirectory("@OUTSIDE@/dependency" elsewhere)

# The directories that the call leaves out, where STUB_EXCLUDE is on; tests/fixtures then compiles a .c file as C++ by its LANGUAGE.
add_subdirectory(tests/canaries)
add_subdirectory(tests/fixtures)
set(stub_exclude "")
if(STUB_EXCLUDE)
    set(stub_exclude EXCLUDE tests/canaries "${CMAKE_CURRENT_SOURCE_DIR}/tests/fixtures")
endif()

# A source inside a generator expression, given as an absolute path, is a path below the root with a unit's extension that no file
# has, and the walk must leave it out. A relative one would be taken in the binary directory, and dropped as the tree's.
if(STUB_GENEX)
    add_executable(stub_genex "${CMAKE_CURRENT_SOURCE_DIR}/src/$<1:genex>.cpp")
endif()
set(stub_args_out "")
if(STUB_ARGS_OUT)
    set(stub_args_out ARGS_OUT stub_clang_tidy_args)
endif()
set(stub_clang_tidy_args "the value before the call")
build_tools_add_clang_tidy_tests(TOOL "${stub_clang_tidy}" MAJOR 21 OWN_HEADER_DIR "@OWN_NAME@" ARGS ${STUB_CLANG_TIDY_ARGS}
                                 ${stub_exclude} RESERVE clang_tidy_stub_own ${stub_args_out})
file(WRITE "${CMAKE_BINARY_DIR}/args_out.txt" "${stub_clang_tidy_args}")
if(STUB_LATE)
    set_source_files_properties(src/late_as_cxx.c PROPERTIES LANGUAGE CXX)
    add_executable(stub_late src/late.cpp src/late_as_cxx.c)
endif()
]=])
endfunction()
write_stub()

# The units of the stub, each with its test's name, as <path below the root>:<name>, in the order of their paths. The last three are
# below the directories of EXCLUDE.
set(unit_table
    src/cc_unit.cc:clang_tidy_src_cc_unit
    src/dotted.name.cpp:clang_tidy_src_dotted.name
    src/exe.cpp:clang_tidy_src_exe
    src/mod.cpp:clang_tidy_src_mod
    src/obj.cpp:clang_tidy_src_obj
    src/optional.cpp:clang_tidy_src_optional
    src/part.cpp:clang_tidy_src_part
    src/plus.c++:clang_tidy_src_plus
    src/shared.cpp:clang_tidy_src_shared
    src/stat.cpp:clang_tidy_src_stat
    src/twice.cpp:clang_tidy_src_twice
    src/upper.CPP:clang_tidy_src_upper
    sub/deep.cpp:clang_tidy_sub_deep
    sub/into_src.cpp:clang_tidy_sub_into_src
    sub/nested/inner.cpp:clang_tidy_sub_nested_inner
    tests/canaries/bad.cpp:clang_tidy_tests_canaries_bad
    tests/fixtures/deeper/worse.cpp:clang_tidy_tests_fixtures_deeper_worse
    tests/fixtures/defect.cpp:clang_tidy_tests_fixtures_defect)
set(fixture_units tests/canaries/bad.cpp tests/fixtures/deeper/worse.cpp tests/fixtures/defect.cpp)
set(stub_units "")
foreach(entry IN LISTS unit_table)
    string(REGEX REPLACE ":.*$" "" path "${entry}")
    if(NOT path IN_LIST fixture_units)
        list(APPEND stub_units "${path}")
    endif()
endforeach()
set(fixed_names clang_tidy_units clang_tidy_version clang_tidy_checks clang_tidy_canary_source clang_tidy_canary_own_header
                clang_tidy_canary_dependency_header)
set(excluded "${root}/tests/canaries" "${root}/tests/fixtures")
set(check "${root}/cmake/shared/checks/check_clang_tidy_units.cmake")
set(form "build_tools_add_clang_tidy_tests(TOOL <path> MAJOR <n> OWN_HEADER_DIR <dir> [ARGS <arg>...]")

# ── a tree ───────────────────────────────────────────────────────────────────
# configure(<tree> [<argument>...]): configures the stub into <tree> with GENERATOR, CXX, the strict flags and the arguments. Sets r_rc,
# and r_text, its output and error output with each run of white space as one space, as CMake wraps a long message.
function(configure tree)
    execute_process(COMMAND "${CMAKE_COMMAND}" -S "${root}" -B "${tree}" -G "${GENERATOR}" "-DCMAKE_CXX_COMPILER=${CXX}"
                            -Werror=author -Werror=deprecated ${ARGN}
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
    set(r_rc "${rc}" PARENT_SCOPE)
    set(r_text "${text}" PARENT_SCOPE)
endfunction()

# expect_configured(<label> <tree> [<argument>...]): configuring the stub into <tree> with the arguments succeeds. Sets r_ok.
function(expect_configured label tree)
    configure("${tree}" ${ARGN})
    count_case()
    set(r_ok TRUE PARENT_SCOPE)
    if(NOT r_rc EQUAL 0)
        fail("${label}" "the stub did not configure: ${r_text}")
        set(r_ok FALSE PARENT_SCOPE)
    endif()
endfunction()

# expect_refused(<label> <tree> <needles> [<argument>...]): configuring the stub into <tree> with the arguments is refused, and the
# refusal says each of <needles>, a list.
function(expect_refused label tree needles)
    configure("${tree}" ${ARGN})
    count_case()
    if(r_rc EQUAL 0)
        fail("${label}" "the stub configured, and it must be refused")
        return()
    endif()
    foreach(needle IN LISTS needles)
        string(FIND "${r_text}" "${needle}" at)
        if(at EQUAL -1)
            fail("${label}" "the refusal does not say '${needle}': ${r_text}")
        endif()
    endforeach()
endfunction()

# listing(<out> <label> <tree>): sets <out> to the tests array that ctest --show-only=json-v1 prints in <tree>, or, where ctest fails or
# prints no such array, to empty, and records the failure.
function(listing out label tree)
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
    set(${out} "${tests}" PARENT_SCOPE)
endfunction()

# listed_names(<out> <tests>): the names of the tests of the listing, sorted.
function(listed_names out tests)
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

# test_index(<out> <tests> <name>): the index of the test called <name> in the listing, or -1.
function(test_index out tests name)
    set(${out} -1 PARENT_SCOPE)
    string(JSON count LENGTH "${tests}")
    if(count GREATER 0)
        math(EXPR last "${count} - 1")
        foreach(i RANGE ${last})
            string(JSON candidate GET "${tests}" ${i} name)
            if(candidate STREQUAL name)
                set(${out} ${i} PARENT_SCOPE)
                return()
            endif()
        endforeach()
    endif()
endfunction()

# test_property(<has-out> <value-out> <tests> <name> <property>): whether the test called <name> has <property>, and its value: the items
# of a list, as the listing gives one, joined by ;, as the property holds them.
function(test_property has_out value_out tests name property)
    set(${has_out} FALSE PARENT_SCOPE)
    set(${value_out} "" PARENT_SCOPE)
    test_index(at "${tests}" "${name}")
    if(at EQUAL -1)
        return()
    endif()
    string(JSON count ERROR_VARIABLE problem LENGTH "${tests}" ${at} properties)
    if(NOT problem STREQUAL "NOTFOUND" OR count EQUAL 0)
        return()
    endif()
    math(EXPR last "${count} - 1")
    foreach(j RANGE ${last})
        string(JSON candidate GET "${tests}" ${at} properties ${j} name)
        if(NOT candidate STREQUAL property)
            continue()
        endif()
        string(JSON type TYPE "${tests}" ${at} properties ${j} value)
        set(value "")
        if(type STREQUAL "ARRAY")
            string(JSON items LENGTH "${tests}" ${at} properties ${j} value)
            if(items GREATER 0)
                math(EXPR last_item "${items} - 1")
                set(separator "")
                foreach(k RANGE ${last_item})
                    string(JSON item GET "${tests}" ${at} properties ${j} value ${k})
                    string(APPEND value "${separator}${item}")
                    set(separator ";")
                endforeach()
            endif()
        else()
            string(JSON value GET "${tests}" ${at} properties ${j} value)
        endif()
        set(${has_out} TRUE PARENT_SCOPE)
        set(${value_out} "${value}" PARENT_SCOPE)
        return()
    endforeach()
endfunction()

# command_problem(<out> <tests> <name> <argument>...): empty where the command of the test called <name> is the arguments, each read as
# it was passed, so that an argument that holds a ; or a [ is one argument, as add_test keeps it; otherwise what differs.
function(command_problem out tests name)
    set(${out} "" PARENT_SCOPE)
    test_index(at "${tests}" "${name}")
    if(at EQUAL -1)
        set(${out} "no test is called ${name}" PARENT_SCOPE)
        return()
    endif()
    string(JSON have LENGTH "${tests}" ${at} command)
    math(EXPR want "${ARGC} - 3")
    set(i 0)
    while(i LESS have AND i LESS want)
        string(JSON got GET "${tests}" ${at} command ${i})
        math(EXPR argument "${i} + 3")
        if(NOT "${got}" STREQUAL "${ARGV${argument}}")
            set(${out} "argument ${i} of the command of ${name} is '${got}', want '${ARGV${argument}}'" PARENT_SCOPE)
            return()
        endif()
        math(EXPR i "${i} + 1")
    endwhile()
    if(NOT have EQUAL want)
        set(${out} "the command of ${name} has ${have} arguments, want ${want}" PARENT_SCOPE)
    endif()
endfunction()

# expect_no_problem(<label> <problem>): a case, which fails where <problem> is not empty.
function(expect_no_problem label problem)
    count_case()
    if(NOT "${problem}" STREQUAL "")
        fail("${label}" "${problem}")
    endif()
endfunction()

# ── what each tree must hold ─────────────────────────────────────────────────
# units_of(<paths-out> <names-out> <path>...): the absolute paths of the units of the table at the paths below the root, sorted, and
# their tests' names, in the same order.
function(units_of paths_out names_out)
    set(paths "")
    set(names "")
    foreach(entry IN LISTS unit_table)
        string(REPLACE ":" ";" entry "${entry}")
        list(GET entry 0 path)
        list(GET entry 1 name)
        if(path IN_LIST ARGN)
            list(APPEND paths "${root}/${path}")
            list(APPEND names "${name}")
        endif()
    endforeach()
    set(${paths_out} "${paths}" PARENT_SCOPE)
    set(${names_out} "${names}" PARENT_SCOPE)
endfunction()

# tree_sdk(<sdk-out> <sysroot-out> <tree>): the SDK that a unit's run must be given in <tree>, the one that xcrun names, on an Apple
# host whose tree has an empty CMAKE_OSX_SYSROOT, and none elsewhere; and the tree's CMAKE_OSX_SYSROOT on an Apple host, which the
# canaries must be given where it is set.
function(tree_sdk sdk_out sysroot_out tree)
    set(sdk "")
    set(sysroot "")
    if(CMAKE_HOST_APPLE)
        file(STRINGS "${tree}/CMakeCache.txt" sysroot REGEX "^CMAKE_OSX_SYSROOT:[A-Z]+=")
        string(REGEX REPLACE "^CMAKE_OSX_SYSROOT:[A-Z]+=" "" sysroot "${sysroot}")
        if(sysroot STREQUAL "")
            execute_process(COMMAND xcrun --show-sdk-path OUTPUT_VARIABLE sdk OUTPUT_STRIP_TRAILING_WHITESPACE)
        endif()
    endif()
    set(${sdk_out} "${sdk}" PARENT_SCOPE)
    set(${sysroot_out} "${sysroot}" PARENT_SCOPE)
endfunction()

# unit_args(<out> <sdk>): a unit's arguments in the stub: the root's .clang-tidy, the gate's two, the SDK where <sdk> is not empty, as
# --extra-arg-before, so that a compile command's own -isysroot comes after it and wins, and the items of STUB_CLANG_TIDY_ARGS, as a
# list, the ; within the last item written \;.
function(unit_args out sdk)
    set(args "--config-file=${root}/.clang-tidy" "--warnings-as-errors=*" --extra-arg=-Wno-error=deprecated-declarations)
    if(NOT sdk STREQUAL "")
        list(APPEND args --extra-arg-before=-isysroot "--extra-arg-before=${sdk}")
    endif()
    list(APPEND args --extra-arg=-DSTUB_A --extra-arg=-DSTUB_B "--extra-arg=-DSTUB_C=x\\;y")
    set(${out} "${args}" PARENT_SCOPE)
endfunction()

# unit_extensions(<out> <tree>): the extensions that the call must pass clang_tidy_units: the tree's CMAKE_CXX_SOURCE_FILE_EXTENSIONS,
# as the stub wrote it, less Objective-C's m, mm and M.
function(unit_extensions out tree)
    file(READ "${tree}/extensions.txt" extensions)
    list(REMOVE_ITEM extensions m mm M)
    set(${out} "${extensions}" PARENT_SCOPE)
endfunction()

# expect_listing(<label> <tests> <paths> <names>): the tests of the listing are the units' and the gate's six, and no other.
function(expect_listing label tests paths names)
    count_case()
    set(want ${names} ${fixed_names})
    list(SORT want)
    listed_names(got "${tests}")
    set(lacking "")
    foreach(name IN LISTS want)
        if(NOT name IN_LIST got)
            list(FIND names "${name}" at)
            if(at EQUAL -1)
                list(APPEND lacking "${name}")
            else()
                list(GET paths ${at} path)
                list(APPEND lacking "${name} (${path})")
            endif()
        endif()
    endforeach()
    set(surplus "")
    foreach(name IN LISTS got)
        if(NOT name IN_LIST want)
            list(APPEND surplus "${name}")
        endif()
    endforeach()
    if(NOT lacking STREQUAL "")
        list(JOIN lacking ", " shown)
        fail("${label}" "the gate lacks the tests ${shown}")
    endif()
    if(NOT surplus STREQUAL "")
        list(JOIN surplus ", " shown)
        fail("${label}" "the gate has tests that it must not have: ${shown}")
    endif()
endfunction()

# expect_unit_commands(<label> <tests> <tree> <paths> <names> <args>): each unit's command, with <args> as a unit's arguments, and one
# failure for the tree that names the first that is wrong, since one slip in the call makes every unit's wrong.
function(expect_unit_commands label tests tree paths names args)
    count_case()
    set(wrong 0)
    set(first "")
    foreach(path name IN ZIP_LISTS paths names)
        command_problem(problem "${tests}" "${name}" "${tool}" -p "${tree}" --quiet ${args} "${path}")
        if(NOT problem STREQUAL "")
            math(EXPR wrong "${wrong} + 1")
            if(first STREQUAL "")
                set(first "${problem}")
            endif()
        endif()
    endforeach()
    if(wrong GREATER 0)
        list(LENGTH paths total)
        fail("${label}" "${wrong} of the ${total} units' commands are wrong; the first: ${first}")
    endif()
endfunction()

# expect_fixed_commands(<label> <tests> <tree> <paths> <excluded> <args> <sysroot>): the commands of the gate's six, for the units
# <paths>, the directories <excluded>, which may be none, a unit's arguments <args>, and the canaries' <sysroot>, which may be none.
function(expect_fixed_commands label tests tree paths excluded args sysroot)
    unit_extensions(extensions "${tree}")
    if(excluded STREQUAL "")
        command_problem(problem "${tests}" clang_tidy_units "${CMAKE_COMMAND}" "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${tree}"
                        "-DREGISTERED=${paths}" "-DEXTENSIONS=${extensions}" -P "${check}")
    else()
        command_problem(problem "${tests}" clang_tidy_units "${CMAKE_COMMAND}" "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${tree}"
                        "-DREGISTERED=${paths}" "-DEXTENSIONS=${extensions}" "-DEXCLUDE=${excluded}" -P "${check}")
    endif()
    expect_no_problem("${label}" "${problem}")
    command_problem(problem "${tests}" clang_tidy_version "${tool}" --version)
    expect_no_problem("${label}" "${problem}")
    command_problem(problem "${tests}" clang_tidy_checks "${tool}" "--config-file=${root}/.clang-tidy" --list-checks)
    expect_no_problem("${label}" "${problem}")
    set(canary "${tree}/clang_tidy_canary")
    set(sysroot_args "")
    if(NOT sysroot STREQUAL "")
        set(sysroot_args -isysroot "${sysroot}")
    endif()
    foreach(name IN ITEMS clang_tidy_canary_source clang_tidy_canary_own_header clang_tidy_canary_dependency_header)
        command_problem(problem "${tests}" ${name} "${tool}" ${args} "${canary}/canary.cpp" -- -std=c++23 ${sysroot_args}
                        "-I${canary}/include/${own_name}" "-I${canary}/outside" "-I${canary}/_deps/canary-src/tests")
        expect_no_problem("${label}" "${problem}")
    endforeach()
endfunction()

# expect_decisive(<label> <tests> <names>): of the properties that decide a test's verdict, a unit's test and clang_tidy_units have
# none, and each other fixed test its regular expressions, so that no test passes on what it is not looking for.
function(expect_decisive label tests names)
    count_case()
    set(decisive PASS_REGULAR_EXPRESSION FAIL_REGULAR_EXPRESSION SKIP_REGULAR_EXPRESSION SKIP_RETURN_CODE WILL_FAIL DISABLED)
    set(pass_only clang_tidy_version)
    set(pass_and_fail clang_tidy_checks clang_tidy_canary_source clang_tidy_canary_own_header clang_tidy_canary_dependency_header)
    foreach(name IN LISTS names fixed_names)
        set(want "")
        if(name IN_LIST pass_only)
            set(want PASS_REGULAR_EXPRESSION)
        elseif(name IN_LIST pass_and_fail)
            set(want PASS_REGULAR_EXPRESSION FAIL_REGULAR_EXPRESSION)
        endif()
        set(got "")
        foreach(property IN LISTS decisive)
            test_property(has value "${tests}" "${name}" ${property})
            if(has)
                list(APPEND got ${property})
            endif()
        endforeach()
        if(NOT "${got}" STREQUAL "${want}")
            fail("${label}" "${name} has the properties '${got}' of those that decide a verdict, want '${want}'")
        endif()
    endforeach()
endfunction()

# expect_layout(<label> <tree> <from>): the canaries are those of <from>, the stub's copy of checks/clang_tidy_canary or SOURCE_DIR's,
# byte for byte, at their places below the tree, and nothing else is. The glob reads [, ], * and ? of the tree's path as themselves.
function(expect_layout label tree from)
    count_case()
    set(canary "${tree}/clang_tidy_canary")
    set(places canary.cpp "include/${own_name}/canary_own.hpp" outside/canary_outside.hpp _deps/canary-src/tests/canary_dep.hpp)
    foreach(name place IN ZIP_LISTS canary_files places)
        if(NOT EXISTS "${canary}/${place}")
            fail("${label}" "${name} was not copied to ${canary}/${place}")
            continue()
        endif()
        file(SHA256 "${from}/${name}" want)
        file(SHA256 "${canary}/${place}" got)
        if(NOT got STREQUAL want)
            fail("${label}" "${canary}/${place} is not a copy of ${from}/${name}")
        endif()
    endforeach()
    string(REGEX REPLACE "([][*?])" "[\\1]" pattern "${canary}")
    file(GLOB_RECURSE found LIST_DIRECTORIES true RELATIVE "${canary}" "${pattern}/*")
    list(SORT found)
    set(want_found canary.cpp include "include/${own_parent}" "include/${own_name}" "include/${own_name}/canary_own.hpp" outside
                   outside/canary_outside.hpp _deps _deps/canary-src _deps/canary-src/tests _deps/canary-src/tests/canary_dep.hpp)
    list(SORT want_found)
    if(NOT "${found}" STREQUAL "${want_found}")
        fail("${label}" "${canary} holds '${found}', want '${want_found}'")
    endif()
endfunction()

# The stand-ins for the commands of a CTestTestfile.cmake, so that a cmake -P reads the file as ctest does: add_test writes its test's
# name and the first word of its command to OUT.
set(reader "${scratch}/read_testfile.cmake")
file(WRITE "${reader}" [=[
function(add_test name command)
    file(APPEND "${OUT}" "${name}=${command}\n")
endfunction()
function(set_tests_properties)
endfunction()
function(subdirs)
endfunction()
include("${TESTFILE}")
]=])

# expect_absolute_tool(<label> <tree> <tests>): <tree>/CTestTestfile.cmake registers the listing's tests, each that runs the tool with
# its absolute path, and clang_tidy_units with the configure's cmake.
function(expect_absolute_tool label tree tests)
    count_case()
    set(words "${scratch}/words.txt")
    file(REMOVE "${words}")
    file(TOUCH "${words}")
    execute_process(COMMAND "${CMAKE_COMMAND}" "-DOUT=${words}" "-DTESTFILE=${tree}/CTestTestfile.cmake" -P "${reader}"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    if(NOT rc EQUAL 0)
        fail("${label}" "${tree}/CTestTestfile.cmake could not be read (${rc}): ${out} ${err}")
        return()
    endif()
    file(STRINGS "${words}" lines)
    set(registered "")
    set(wrong 0)
    set(first "")
    foreach(line IN LISTS lines)
        string(REGEX REPLACE "=.*$" "" test "${line}")
        string(REGEX REPLACE "^[^=]*=" "" word "${line}")
        list(APPEND registered "${test}")
        set(want "${tool}")
        if(test STREQUAL "clang_tidy_units")
            set(want "${CMAKE_COMMAND}")
        endif()
        if(NOT word STREQUAL want)
            math(EXPR wrong "${wrong} + 1")
            if(first STREQUAL "")
                set(first "it runs '${word}' for ${test}, want the absolute path ${want}")
            endif()
        endif()
    endforeach()
    if(wrong GREATER 0)
        fail("${label}" "${tree}/CTestTestfile.cmake runs another command for ${wrong} tests; the first: ${first}")
    endif()
    list(SORT registered)
    listed_names(listed "${tests}")
    if(NOT "${registered}" STREQUAL "${listed}")
        fail("${label}" "${tree}/CTestTestfile.cmake registers '${registered}', and ctest lists '${listed}'")
    endif()
endfunction()

# expect_args_out(<label> <tree> <want>): the value that the call gave ARGS_OUT, as the stub wrote it.
function(expect_args_out label tree want)
    count_case()
    file(READ "${tree}/args_out.txt" got)
    if(NOT "${got}" STREQUAL "${want}")
        fail("${label}" "ARGS_OUT is '${got}', want '${want}'")
    endif()
endfunction()

# expect_units_test(<label> <tree> <want> [<needle>...]): the tree's clang_tidy_units, run by ctest, passes where <want> is PASS, or
# fails where it is FAIL and its output says each needle.
function(expect_units_test label tree want)
    count_case()
    execute_process(COMMAND "${CMAKE_CTEST_COMMAND}" --test-dir "${tree}" -R "^clang_tidy_units$" --no-tests=error --output-on-failure
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
    if(want STREQUAL "PASS" AND NOT rc EQUAL 0)
        fail("${label}" "clang_tidy_units failed (${rc}): ${text}")
    elseif(want STREQUAL "FAIL")
        if(rc EQUAL 0)
            fail("${label}" "clang_tidy_units passed, want it to fail: ${text}")
            return()
        endif()
        foreach(needle IN LISTS ARGN)
            string(FIND "${text}" "${needle}" at)
            if(at EQUAL -1)
                fail("${label}" "clang_tidy_units failed without saying '${needle}': ${text}")
            endif()
        endforeach()
    endif()
endfunction()

# expect_tree(<label> <tree> <excluded> <args> <sysroot> <path>...): what every tree with the gate on holds, for the units at the paths
# below the root, the directories <excluded>, a unit's arguments <args> and the canaries' <sysroot>: the listing, the commands, the
# properties that decide a verdict, CTestTestfile.cmake, ARGS_OUT and a pass of clang_tidy_units. Sets r_tests to the listing, empty
# where there is none.
function(expect_tree label tree excluded args sysroot)
    set(r_tests "" PARENT_SCOPE)
    units_of(paths names ${ARGN})
    listing(tests "${label}" "${tree}")
    if(tests STREQUAL "")
        return()
    endif()
    expect_listing("${label}: the tests are the units' and the gate's" "${tests}" "${paths}" "${names}")
    expect_unit_commands("${label}: a unit's command" "${tests}" "${tree}" "${paths}" "${names}" "${args}")
    expect_fixed_commands("${label}: the fixed tests' commands" "${tests}" "${tree}" "${paths}" "${excluded}" "${args}"
                          "${sysroot}")
    expect_decisive("${label}: the properties that decide a verdict" "${tests}" "${names}")
    expect_absolute_tool("${label}: CTestTestfile.cmake" "${tree}" "${tests}")
    expect_args_out("${label}: ARGS_OUT" "${tree}" "${args}")
    expect_units_test("${label}: clang_tidy_units" "${tree}" PASS)
    set(r_tests "${tests}" PARENT_SCOPE)
endfunction()

# ── what the regular expressions say ─────────────────────────────────────────
# expect_verdicts(<label> <tests> <dir> <case>...): each case is <test>|<sample>|<want>, and becomes a test of <dir>/CTestTestfile.cmake
# that prints <dir>/<sample>.txt and has the PASS_REGULAR_EXPRESSION and the FAIL_REGULAR_EXPRESSION of the listing's <test>, each that
# it has, as one bracket argument, as CMake writes a property. One ctest run over <dir> gives each its verdict, PASS or FAIL, which
# must be <want>.
function(expect_verdicts label tests dir)
    set(testfile "")
    set(n 0)
    foreach(case IN LISTS ARGN)
        string(REPLACE "|" ";" parts "${case}")
        list(GET parts 0 test)
        list(GET parts 1 sample)
        math(EXPR n "${n} + 1")
        string(APPEND testfile "add_test(case_${n} [==[${CMAKE_COMMAND}]==] -E cat [==[${dir}/${sample}.txt]==])\n")
        set(properties "")
        foreach(property IN ITEMS PASS_REGULAR_EXPRESSION FAIL_REGULAR_EXPRESSION)
            test_property(has value "${tests}" "${test}" ${property})
            if(has)
                string(APPEND properties " ${property} [====[${value}]====]")
            endif()
        endforeach()
        if(NOT properties STREQUAL "")
            string(APPEND testfile "set_tests_properties(case_${n} PROPERTIES${properties})\n")
        endif()
    endforeach()
    file(WRITE "${dir}/CTestTestfile.cmake" "${testfile}")
    execute_process(COMMAND "${CMAKE_CTEST_COMMAND}" --test-dir "${dir}" RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    count_case()
    if(NOT out MATCHES "out of ([0-9]+)" OR NOT CMAKE_MATCH_1 EQUAL n)
        fail("${label}" "ctest did not run the ${n} samples' tests of ${dir} (${rc}): ${out} ${err}")
        return()
    endif()
    set(failed "")
    if(EXISTS "${dir}/Testing/Temporary/LastTestsFailed.log")
        file(STRINGS "${dir}/Testing/Temporary/LastTestsFailed.log" lines)
        foreach(line IN LISTS lines)
            string(REGEX REPLACE "^[0-9]+:" "" line "${line}")
            list(APPEND failed "${line}")
        endforeach()
    endif()
    set(n 0)
    foreach(case IN LISTS ARGN)
        string(REPLACE "|" ";" parts "${case}")
        list(GET parts 0 test)
        list(GET parts 1 sample)
        list(GET parts 2 want)
        math(EXPR n "${n} + 1")
        count_case()
        set(verdict PASS)
        if("case_${n}" IN_LIST failed)
            set(verdict FAIL)
        endif()
        if(NOT verdict STREQUAL want)
            fail("${label}" "${test} gives the output '${sample}' the verdict ${verdict}, want ${want}")
        endif()
    endforeach()
endfunction()

# write_samples(<dir> <tree>): the samples, each <dir>/<name>.txt: outputs that a fixed test could print, built from what clang-tidy
# 23 prints, with this stub's paths and major. A canary's sample holds each finding with its source line and its caret, the findings
# in the order of their paths, as a run prints them. bites is a clean run: the unit's use after a move and the own header's copied
# parameter, each an error. The others report the outside header's or the dependency's copied parameter too, the dependency's also
# as a warning; report an error that is no finding beside the two, as where canary.cpp cannot see a function; take a finding away;
# turn the errors into warnings, as without --warnings-as-errors; put an error of another check on the line before each warning; give
# each check a longer name; put a finding in another file, or the own header in another directory below include/ or outside it; or
# print nothing. The list of checks is what clang-tidy 23 lists for bugprone-* less the two that clang_tidy_checks refuses,
# performance-* and cppcoreguidelines-pro-type-member-init, abridged to 13 of its 130 names: sorted, and ending with an empty line.
function(write_samples dir tree)
    set(canary "${tree}/clang_tidy_canary")
    set(own "${canary}/include/${own_name}/canary_own.hpp")
    string(CONCAT call_line "   43 |     return s.size() + t.size() + canary_own_size(\"o\") + canary_outside_size(\"u\") + "
                            "canary_dep_size(\"d\");\n")
    string(CONCAT moved "${canary}/canary.cpp:43:12: error: 's' used after it was moved [bugprone-use-after-move,-warnings-as-errors]\n"
                        "${call_line}"
                        "      |            ^\n"
                        "${canary}/canary.cpp:42:21: note: move occurred here\n"
                        "   42 |     std::string t = std::move(s);\n"
                        "      |                     ^\n")
    string(CONCAT copied ": error: the parameter 's' of type 'std::string' (aka 'basic_string<char>') is copied for each "
                         "invocation but only used as a const reference; consider making it a const reference "
                         "[performance-unnecessary-value-param,-warnings-as-errors]\n")
    string(CONCAT own_finding "${own}:22:48${copied}"
                              "   22 | inline std::size_t canary_own_size(std::string s) { return s.size(); }\n"
                              "      |                                                ^\n"
                              "      |                                    const      &\n")
    string(CONCAT outside_finding "${canary}/outside/canary_outside.hpp:22:52${copied}"
                                  "   22 | inline std::size_t canary_outside_size(std::string s) { return s.size(); } // reported "
                                  "only where the filter admits the whole tree\n"
                                  "      |                                                    ^\n"
                                  "      |                                        const      &\n")
    string(CONCAT dependency_finding "${canary}/_deps/canary-src/tests/canary_dep.hpp:22:48${copied}"
                                     "   22 | inline std::size_t canary_dep_size(std::string s) { return s.size(); }\n"
                                     "      |                                                ^\n"
                                     "      |                                    const      &\n")
    string(CONCAT hint "Use -header-filter=.* or leave it as default to display errors from all non-system headers. Use "
                       "-system-headers to display errors from system headers as well.\n")
    set(samples "")
    string(CONCAT bites "302 warnings generated.\n${moved}${own_finding}Suppressed 300 warnings (300 in non-user code).\n${hint}"
                        "2 warnings treated as errors\n")
    list(APPEND samples bites)
    string(CONCAT outside_reported "302 warnings generated.\n${moved}${own_finding}${outside_finding}"
                                   "Suppressed 299 warnings (299 in non-user code).\n${hint}3 warnings treated as errors\n")
    list(APPEND samples outside_reported)
    string(CONCAT dependency_reported "302 warnings generated.\n${dependency_finding}${moved}${own_finding}"
                                      "Suppressed 299 warnings (299 in non-user code).\n${hint}3 warnings treated as errors\n")
    list(APPEND samples dependency_reported)
    string(CONCAT diagnostic_error "301 warnings and 1 error generated.\nError while processing ${canary}/canary.cpp.\n${moved}"
                                   "${canary}/canary.cpp:43:84: error: use of undeclared identifier 'canary_dep_size'; did you "
                                   "mean 'canary_own_size'? [clang-diagnostic-error]\n"
                                   "${call_line}"
                                   "      |                                                                                    "
                                   "^~~~~~~~~~~~~~~\n"
                                   "      |                                                                                    "
                                   "canary_own_size\n"
                                   "${own}:22:20: note: 'canary_own_size' declared here\n"
                                   "   22 | inline std::size_t canary_own_size(std::string s) { return s.size(); }\n"
                                   "      |                    ^\n"
                                   "${own_finding}Suppressed 299 warnings (299 in non-user code).\n${hint}"
                                   "2 warnings treated as errors\n")
    list(APPEND samples diagnostic_error)
    string(CONCAT own_only "302 warnings generated.\n${own_finding}Suppressed 301 warnings (301 in non-user code).\n${hint}"
                           "1 warning treated as error\n")
    list(APPEND samples own_only)
    string(CONCAT moved_only "302 warnings generated.\n${moved}Suppressed 301 warnings (301 in non-user code).\n${hint}"
                             "1 warning treated as error\n")
    list(APPEND samples moved_only)
    string(REPLACE "${canary}/canary.cpp:" "${own}:" moved_elsewhere "${moved_only}")
    list(APPEND samples moved_elsewhere)
    foreach(finding IN ITEMS moved own_finding dependency_finding)
        string(REPLACE ": error: " ": warning: " ${finding}_warning "${${finding}}")
        string(REPLACE ",-warnings-as-errors]" "]" ${finding}_warning "${${finding}_warning}")
    endforeach()
    string(CONCAT warnings "302 warnings generated.\n${moved_warning}${own_finding_warning}"
                           "Suppressed 300 warnings (300 in non-user code).\n${hint}")
    list(APPEND samples warnings)
    # The dependency's finding as a warning, beside the unit's error: a caller's --warnings-as-errors=bugprone-* in ARGS comes after
    # the gate's --warnings-as-errors=*, and the last one wins.
    string(CONCAT dependency_warned "302 warnings generated.\n${dependency_finding_warning}${moved}${own_finding_warning}"
                                    "Suppressed 299 warnings (299 in non-user code).\n${hint}1 warning treated as error\n")
    list(APPEND samples dependency_warned)
    # The warnings, each after an error of another check on the line before it in its file: an expression that reads past the end of
    # a line joins the error to the warning.
    string(CONCAT split "304 warnings generated.\n"
                        "${canary}/canary.cpp:42:5: error: a finding of another check [bugprone-other,-warnings-as-errors]\n"
                        "   42 |     std::string t = std::move(s);\n"
                        "      |     ^\n"
                        "${moved_warning}"
                        "${own}:20:1: error: a finding of another check [bugprone-other,-warnings-as-errors]\n"
                        "   20 | #include <string>\n"
                        "      | ^\n"
                        "${own_finding_warning}"
                        "Suppressed 300 warnings (300 in non-user code).\n${hint}2 warnings treated as errors\n")
    list(APPEND samples split)
    string(REPLACE "[bugprone-use-after-move," "[bugprone-use-after-move-longer," longer_names "${bites}")
    string(REPLACE "[performance-unnecessary-value-param," "[performance-unnecessary-value-param-longer," longer_names
                   "${longer_names}")
    list(APPEND samples longer_names)
    string(REPLACE "/include/${own_name}/" "/include/other/" own_elsewhere "${bites}")
    string(REPLACE "/include/${own_name}/" "/${own_name}/" own_outside_include "${bites}")
    list(APPEND samples own_elsewhere own_outside_include)
    set(nothing "")
    list(APPEND samples nothing)

    set(version "Homebrew LLVM version 21.1.7\n  Optimized build.\n")
    set(version_other "Homebrew LLVM version 23.1.7\n  Optimized build.\n")
    set(version_longer "Ubuntu LLVM version 211.0.0\n  Optimized build.\n")
    set(version_ending "Ubuntu LLVM version 121.0.0\n  Optimized build.\n")
    list(APPEND samples version version_other version_longer version_ending)

    string(CONCAT checks "Enabled checks:\n"
                         "    bugprone-argument-comment\n    bugprone-assert-side-effect\n    bugprone-branch-clone\n"
                         "    bugprone-dangling-handle\n    bugprone-infinite-loop\n    bugprone-use-after-move\n"
                         "    bugprone-virtual-near-miss\n    cppcoreguidelines-pro-type-member-init\n"
                         "    performance-avoid-endl\n    performance-for-range-copy\n    performance-move-const-arg\n"
                         "    performance-unnecessary-value-param\n    performance-use-std-move\n\n")
    string(REPLACE "    bugprone-use-after-move\n" "" checks_no_move "${checks}")
    string(REPLACE "    cppcoreguidelines-pro-type-member-init\n" "" checks_no_member_init "${checks}")
    string(REPLACE "    performance-unnecessary-value-param\n" "" checks_no_value_param "${checks}")
    string(REPLACE "    bugprone-infinite-loop\n" "    bugprone-easily-swappable-parameters\n    bugprone-infinite-loop\n"
                   checks_swappable "${checks}")
    string(REPLACE "    bugprone-use-after-move\n" "    bugprone-narrowing-conversions\n    bugprone-use-after-move\n"
                   checks_narrowing "${checks}")
    string(REPLACE "    performance-avoid-endl\n" "    modernize-use-auto\n    performance-avoid-endl\n" checks_modernize "${checks}")
    string(REPLACE "    performance-avoid-endl\n" "    modernize-avoid-c-arrays\n    performance-avoid-endl\n" checks_modernize_other
                   "${checks}")
    string(REPLACE "    performance-use-std-move\n" "    performance-use-std-move\n    readability-identifier-naming\n"
                   checks_readability "${checks}")
    string(REPLACE "    performance-use-std-move\n" "    performance-use-std-move\n    readability-braces-around-statements\n"
                   checks_readability_other "${checks}")
    list(APPEND samples checks checks_no_move checks_no_member_init checks_no_value_param checks_swappable checks_narrowing
                        checks_modernize checks_modernize_other checks_readability checks_readability_other)

    foreach(sample IN LISTS samples)
        file(WRITE "${dir}/${sample}.txt" "${${sample}}")
    endforeach()
endfunction()

set(verdict_cases
    clang_tidy_canary_source|bites|PASS
    clang_tidy_canary_source|outside_reported|PASS
    clang_tidy_canary_source|dependency_reported|PASS
    clang_tidy_canary_source|diagnostic_error|FAIL
    clang_tidy_canary_source|own_only|FAIL
    clang_tidy_canary_source|moved_elsewhere|FAIL
    clang_tidy_canary_source|warnings|FAIL
    clang_tidy_canary_source|dependency_warned|PASS
    clang_tidy_canary_source|split|FAIL
    clang_tidy_canary_source|longer_names|FAIL
    clang_tidy_canary_source|nothing|FAIL
    clang_tidy_canary_own_header|bites|PASS
    clang_tidy_canary_own_header|dependency_reported|PASS
    clang_tidy_canary_own_header|outside_reported|FAIL
    clang_tidy_canary_own_header|diagnostic_error|FAIL
    clang_tidy_canary_own_header|moved_only|FAIL
    clang_tidy_canary_own_header|moved_elsewhere|FAIL
    clang_tidy_canary_own_header|warnings|FAIL
    clang_tidy_canary_own_header|split|FAIL
    clang_tidy_canary_own_header|longer_names|FAIL
    clang_tidy_canary_own_header|own_elsewhere|FAIL
    clang_tidy_canary_own_header|own_outside_include|FAIL
    clang_tidy_canary_own_header|nothing|FAIL
    clang_tidy_canary_dependency_header|bites|PASS
    clang_tidy_canary_dependency_header|outside_reported|PASS
    clang_tidy_canary_dependency_header|dependency_reported|FAIL
    clang_tidy_canary_dependency_header|dependency_warned|FAIL
    clang_tidy_canary_dependency_header|diagnostic_error|FAIL
    clang_tidy_canary_dependency_header|own_only|FAIL
    clang_tidy_canary_dependency_header|split|FAIL
    clang_tidy_canary_dependency_header|nothing|FAIL
    clang_tidy_version|version|PASS
    clang_tidy_version|version_other|FAIL
    clang_tidy_version|version_longer|FAIL
    clang_tidy_version|version_ending|FAIL
    clang_tidy_checks|checks|PASS
    clang_tidy_checks|checks_no_move|FAIL
    clang_tidy_checks|checks_no_member_init|FAIL
    clang_tidy_checks|checks_no_value_param|FAIL
    clang_tidy_checks|checks_swappable|FAIL
    clang_tidy_checks|checks_narrowing|FAIL
    clang_tidy_checks|checks_modernize|FAIL
    clang_tidy_checks|checks_modernize_other|FAIL
    clang_tidy_checks|checks_readability|FAIL
    clang_tidy_checks|checks_readability_other|FAIL)

# ── the gate off ─────────────────────────────────────────────────────────────
set(tree "${root}/build/off")
expect_configured("the gate off" "${tree}")
if(r_ok)
    listing(tests "the gate off" "${tree}")
    if(NOT tests STREQUAL "")
        listed_names(names "${tests}")
        if(NOT names STREQUAL "")
            fail("the gate off" "an empty STUB_CLANG_TIDY registered the tests ${names}")
        endif()
    endif()
    if(EXISTS "${tree}/clang_tidy_canary")
        fail("the gate off" "an empty STUB_CLANG_TIDY copied the canaries to ${tree}/clang_tidy_canary")
    endif()
    expect_args_out("the gate off" "${tree}" "")
endif()
expect_configured("the gate off, with testing not enabled" "${tree}" -DSTUB_TESTING=none)

# ── the gate on ──────────────────────────────────────────────────────────────
set(tree "${root}/build/on")
set(payload "${root}/cmake/shared/checks/clang_tidy_canary")
expect_configured("the gate on" "${tree}" -DSTUB_CLANG_TIDY=sh)
if(r_ok)
    tree_sdk(sdk sysroot "${tree}")
    unit_args(args "${sdk}")
    expect_tree("the gate on" "${tree}" "${excluded}" "${args}" "${sysroot}" ${stub_units})
    if(NOT r_tests STREQUAL "")
        count_case()
        test_property(has version_pass "${r_tests}" clang_tidy_version PASS_REGULAR_EXPRESSION)
        if(NOT "${version_pass}" STREQUAL "LLVM version 21\\.")
            fail("the gate on: clang_tidy_version" "its PASS_REGULAR_EXPRESSION is '${version_pass}', want 'LLVM version 21\\.'")
        endif()
        set(dir "${scratch}/verdicts")
        write_samples("${dir}" "${tree}")
        expect_verdicts("the gate on: the fixed tests' regular expressions" "${r_tests}" "${dir}" ${verdict_cases})
        expect_layout("the gate on: the canaries" "${tree}" "${SOURCE_DIR}/checks/clang_tidy_canary")
    endif()

    # The canaries, configured again: a copy that is the copy's canary is not written again, so its time stays; one that the copy
    # changed is copied again; and a file and a directory that are no canary's are removed.
    set(aged "${tree}/clang_tidy_canary/outside/canary_outside.hpp")
    execute_process(COMMAND touch -t 200006150000 "${aged}" RESULT_VARIABLE touched)
    expect_configured("the canaries configured again" "${tree}")
    file(TIMESTAMP "${aged}" year "%Y")
    count_case()
    if(NOT touched EQUAL 0 OR NOT year STREQUAL "2000")
        fail("the canaries configured again"
             "${aged}, the copy's canary and dated 2000 (${touched}), was written again: it dates from ${year}")
    endif()
    file(APPEND "${payload}/canary_dep.hpp" "// a line that the copy adds\n")
    expect_configured("a canary that the copy changed" "${tree}")
    if(r_ok)
        expect_layout("a canary that the copy changed" "${tree}" "${payload}")
    endif()
    file(WRITE "${tree}/clang_tidy_canary/stray.txt" "")
    file(WRITE "${tree}/clang_tidy_canary/include/old/canary_own.hpp" "")
    expect_configured("a file and a directory that are no canary's" "${tree}")
    if(r_ok)
        expect_layout("a file and a directory that are no canary's" "${tree}" "${payload}")
    endif()
    file(COPY_FILE "${SOURCE_DIR}/checks/clang_tidy_canary/canary_dep.hpp" "${payload}/canary_dep.hpp")

    # A unit that goes away: the same tree, configured again with the target of src/optional.cpp off.
    expect_configured("a unit that goes away" "${tree}" -DSTUB_OPTIONAL=OFF)
    if(r_ok)
        set(kept "${stub_units}")
        list(REMOVE_ITEM kept src/optional.cpp)
        expect_tree("a unit that goes away" "${tree}" "${excluded}" "${args}" "${sysroot}" ${kept})
    endif()
endif()

# ── no EXCLUDE ───────────────────────────────────────────────────────────────
set(tree "${root}/build/no_exclude")
expect_configured("no EXCLUDE" "${tree}" -DSTUB_CLANG_TIDY=sh -DSTUB_EXCLUDE=OFF)
if(r_ok)
    tree_sdk(sdk sysroot "${tree}")
    unit_args(args "${sdk}")
    expect_tree("no EXCLUDE" "${tree}" "" "${args}" "${sysroot}" ${stub_units} ${fixture_units})
endif()

# ── how the testing is enabled ───────────────────────────────────────────────
# With the gate on, testing not enabled, and include(CTest) with BUILD_TESTING off, would leave ctest none of the gate's tests, and
# are refused; include(CTest) with BUILD_TESTING on registers as enable_testing() does. One tree, configured with each.
set(tree "${root}/build/testing")
set(testing_needles "testing is not enabled at the top level of ${root}, so ctest would see none of the gate's tests"
                    "call enable_testing(), or include(CTest) with BUILD_TESTING on, in ${root}/CMakeLists.txt before this call"
                    "${form}")
expect_refused("testing not enabled" "${tree}" "${testing_needles}" -DSTUB_CLANG_TIDY=sh -DSTUB_TESTING=none)
expect_refused("include(CTest) with BUILD_TESTING off" "${tree}" "${testing_needles}" -DSTUB_TESTING=ctest -DBUILD_TESTING=OFF)
expect_configured("include(CTest)" "${tree}" -DSTUB_TESTING=ctest -DBUILD_TESTING=ON)
if(r_ok)
    tree_sdk(sdk sysroot "${tree}")
    unit_args(args "${sdk}")
    expect_tree("include(CTest)" "${tree}" "${excluded}" "${args}" "${sysroot}" ${stub_units})
endif()

# ── what the call refuses ────────────────────────────────────────────────────
# One tree, configured with each option that asks for a refusal and the others off.
set(tree "${root}/build/refused")
set(variants -DSTUB_C_AS_CXX=OFF -DSTUB_ROOT_C_AS_CXX=OFF -DSTUB_ROOT_UNIT=OFF -DSTUB_RESERVED=OFF)
string(CONCAT c_as_cxx "${root}/sub/c_as_cxx.c, a source of the target stub_c_as_cxx, is compiled as C++, since its LANGUAGE is "
                       "CXX, and its extension is none of .C, .c++, .cc, .cpp, .cxx")
expect_refused("a .c file one directory down whose LANGUAGE is CXX" "${tree}"
    "${c_as_cxx};give it one of those extensions, or leave its directory out with EXCLUDE;${form}"
    -DSTUB_CLANG_TIDY=sh ${variants} -DSTUB_C_AS_CXX=ON)
string(CONCAT root_as_cxx "${root}/root_as_cxx.c, a source of the target stub_root_as_cxx, is compiled as C++, since its LANGUAGE "
                          "is CXX, and its extension is none of .C, .c++, .cc, .cpp, .cxx")
string(CONCAT root_as_cxx_remedy "give it one of those extensions, or move it into a directory below the root that EXCLUDE leaves "
                                 "out, since EXCLUDE cannot leave out the root")
expect_refused("a .c file at the root whose LANGUAGE is CXX" "${tree}" "${root_as_cxx};${root_as_cxx_remedy};${form}"
    ${variants} -DSTUB_ROOT_C_AS_CXX=ON)
string(CONCAT root_unit "the clang-tidy gate cannot list its units: ${root}/version.cc would be the test clang_tidy_version, which "
                        "the gate registers for itself: move or rename the file, since EXCLUDE cannot leave out the root")
expect_refused("a unit at the root named as a test of the gate's" "${tree}" "${root_unit};${form}" ${variants} -DSTUB_ROOT_UNIT=ON)
string(CONCAT reserved "the clang-tidy gate cannot list its units: ${root}/stub/own.cpp would be the test clang_tidy_stub_own, which "
                       "the project registers for itself, as RESERVE says: rename the file, or leave its directory out with EXCLUDE")
expect_refused("a unit whose test the call reserves" "${tree}" "${reserved};${form}" ${variants} -DSTUB_RESERVED=ON)

# ── a sysroot of the tree's own ──────────────────────────────────────────────
if(CMAKE_HOST_APPLE)
    execute_process(COMMAND xcrun --show-sdk-path OUTPUT_VARIABLE named_sdk OUTPUT_STRIP_TRAILING_WHITESPACE)
    set(tree "${root}/build/sysroot")
    expect_configured("CMAKE_OSX_SYSROOT set" "${tree}" -DSTUB_CLANG_TIDY=sh "-DCMAKE_OSX_SYSROOT=${named_sdk}")
    if(r_ok)
        unit_args(args "")
        expect_tree("CMAKE_OSX_SYSROOT set" "${tree}" "${excluded}" "${args}" "${named_sdk}" ${stub_units})
    endif()
endif()

# ── what clang_tidy_units is for ─────────────────────────────────────────────
# A target made after the call, and a source inside a generator expression: units that the compile database lists and that the walk
# of the targets did not register. The target made after the call compiles a .c file as C++ by its LANGUAGE too, which the walk
# would refuse, and clang_tidy_units names it.
set(as_cxx_text "the compile database compiles files as C++ by the explicit language option")
set(as_cxx_remedy "the gate takes C++ sources by their extension, so each of them wants one of those")
set(late_needles "${as_cxx_text}" "${as_cxx_remedy}" "${root}/src/late_as_cxx.c")
set(genex_needles "")
foreach(variant IN ITEMS late genex)
    string(TOUPPER "${variant}" option)
    set(tree "${root}/build/${variant}")
    expect_configured("STUB_${option}" "${tree}" -DSTUB_CLANG_TIDY=sh -DSTUB_${option}=ON)
    if(NOT r_ok)
        continue()
    endif()
    units_of(paths names ${stub_units})
    listing(tests "STUB_${option}" "${tree}")
    if(NOT tests STREQUAL "")
        expect_listing("STUB_${option}: the units are those of the targets that the walk reads" "${tests}" "${paths}" "${names}")
        expect_units_test("STUB_${option}: clang_tidy_units names the unit that is built and not checked" "${tree}" FAIL
                          "the compile database lists units that were not registered" "${root}/src/${variant}.cpp"
                          ${${variant}_needles})
    endif()
endforeach()
# A .mm file whose LANGUAGE is CXX: the stub configures, no test checks the file, and clang_tidy_units names it.
set(tree "${root}/build/mm_as_cxx")
expect_configured("STUB_MM_AS_CXX" "${tree}" -DSTUB_CLANG_TIDY=sh -DSTUB_MM_AS_CXX=ON)
if(r_ok)
    units_of(paths names ${stub_units})
    listing(tests "STUB_MM_AS_CXX" "${tree}")
    if(NOT tests STREQUAL "")
        expect_listing("STUB_MM_AS_CXX: the units are the stub's" "${tests}" "${paths}" "${names}")
        expect_units_test("STUB_MM_AS_CXX: clang_tidy_units names the file compiled as C++" "${tree}" FAIL
                          "${as_cxx_text}" "${as_cxx_remedy}" "${root}/src/bridge.mm")
    endif()
endif()

# ── a root that opens a bracket ──────────────────────────────────────────────
# Every path of this stub opens a bracket that no ] closes, so no list of this test holds one: each is an argument of its own.
set(plain_root "${root}")
set(root "${scratch}/the [stub")
write_stub()
set(label "a root that opens a bracket")
set(tree "${root}/build/brackets")
expect_configured("${label}" "${tree}" -DSTUB_CLANG_TIDY=sh -DSTUB_ARGS_OUT=OFF)
if(r_ok)
    tree_sdk(sdk sysroot "${tree}")
    set(sdk_args "")
    if(NOT sdk STREQUAL "")
        set(sdk_args --extra-arg-before=-isysroot "--extra-arg-before=${sdk}")
    endif()
    set(sysroot_args "")
    if(NOT sysroot STREQUAL "")
        set(sysroot_args -isysroot "${sysroot}")
    endif()
    set(names "")
    set(registered "")
    set(separator "")
    foreach(entry IN LISTS unit_table)
        string(REPLACE ":" ";" entry "${entry}")
        list(GET entry 0 path)
        list(GET entry 1 name)
        if(path IN_LIST stub_units)
            list(APPEND names "${name}")
            string(APPEND registered "${separator}${root}/${path}")
            set(separator ";")
        endif()
    endforeach()
    listing(tests "${label}" "${tree}")
    if(NOT tests STREQUAL "")
        count_case()
        set(want ${names} ${fixed_names})
        list(SORT want)
        listed_names(got "${tests}")
        if(NOT "${got}" STREQUAL "${want}")
            fail("${label}: the tests are the units' and the gate's" "'${got}', want '${want}'")
        endif()
        command_problem(problem "${tests}" clang_tidy_src_exe "${tool}" -p "${tree}" --quiet "--config-file=${root}/.clang-tidy"
                        "--warnings-as-errors=*" --extra-arg=-Wno-error=deprecated-declarations ${sdk_args} --extra-arg=-DSTUB_A
                        --extra-arg=-DSTUB_B "--extra-arg=-DSTUB_C=x;y" "${root}/src/exe.cpp")
        expect_no_problem("${label}: a unit's command" "${problem}")
        unit_extensions(extensions "${tree}")
        command_problem(problem "${tests}" clang_tidy_units "${CMAKE_COMMAND}" "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${tree}"
                        "-DREGISTERED=${registered}" "-DEXTENSIONS=${extensions}"
                        "-DEXCLUDE=${root}/tests/canaries;${root}/tests/fixtures" -P
                        "${root}/cmake/shared/checks/check_clang_tidy_units.cmake")
        expect_no_problem("${label}: clang_tidy_units' command" "${problem}")
        set(canary "${tree}/clang_tidy_canary")
        command_problem(problem "${tests}" clang_tidy_canary_own_header "${tool}" "--config-file=${root}/.clang-tidy"
                        "--warnings-as-errors=*" --extra-arg=-Wno-error=deprecated-declarations ${sdk_args} --extra-arg=-DSTUB_A
                        --extra-arg=-DSTUB_B "--extra-arg=-DSTUB_C=x;y" "${canary}/canary.cpp" -- -std=c++23 ${sysroot_args}
                        "-I${canary}/include/${own_name}" "-I${canary}/outside" "-I${canary}/_deps/canary-src/tests")
        expect_no_problem("${label}: a canary's command" "${problem}")
        expect_layout("${label}: the canaries" "${tree}" "${SOURCE_DIR}/checks/clang_tidy_canary")
        expect_units_test("${label}: clang_tidy_units" "${tree}" PASS)
    endif()
endif()
# The needle that holds the root, which opens a bracket, is the last, so that the list of needles splits before it.
expect_refused("${label}: a .c file at the root whose LANGUAGE is CXX" "${root}/build/brackets_root_as_cxx"
    "${root_as_cxx_remedy};${root}/root_as_cxx.c, a source of the target stub_root_as_cxx"
    -DSTUB_CLANG_TIDY=sh -DSTUB_ARGS_OUT=OFF -DSTUB_ROOT_C_AS_CXX=ON)
expect_refused("${label}, with ARGS_OUT" "${root}/build/brackets_args_out"
    "ARGS_OUT cannot hold the argument '--config-file=${root}/.clang-tidy' as an item of a list: it holds 1 [ and 0 ]"
    -DSTUB_CLANG_TIDY=sh)
set(root "${plain_root}")

get_property(cases GLOBAL PROPERTY CASES)
get_property(failures GLOBAL PROPERTY FAILURES)
if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_clang_tidy_wiring failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_clang_tidy_wiring: ok (${cases} cases)")
