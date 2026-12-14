# check_clang_tidy_wiring.cmake — test_clang_tidy_wiring: build_tools_clang_tidy_add_tests, given a tool, registers the clang-tidy
# gate's tests for the units that a project's targets compile and for no other file, each with its command and its properties, and
# lays the canaries out below the tree.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> -DCXX=<compiler> -P check_clang_tidy_wiring.cmake
#
# It writes a stub project under a new directory of SCRATCH_DIR each run, in a directory whose name holds a space, with SOURCE_DIR's
# VERSION, modules/ and checks/ as its copy of build-tools in cmake/shared, and configures it with GENERATOR, CXX and the strict flags
# into trees below its root, so that a source generated into a tree is below the root too. Its root includes the copy's module, calls
# build_tools_clang_tidy_tool for its option STUB_CLANG_TIDY before its targets, and calls build_tools_clang_tidy_add_tests after them
# with MAJOR 21, OWN_HEADER_DIR stub/c++, whose + is a metacharacter of a regular expression, the two items of STUB_CLANG_TIDY_ARGS,
# two directories of EXCLUDE, one relative and one absolute, unless STUB_EXCLUDE is off, and ARGS_OUT, whose value it writes to
# <tree>/args_out.txt. The tool is sh, as build_tools_clang_tidy_tool gives it: the absolute path of a program that every host has,
# which no test here runs. What a tree registers is what ctest --show-only=json-v1 lists, and the one test that runs is
# clang_tidy_units, a cmake -P script. Nothing is compiled, and neither clang-tidy nor a network is needed.
#
# What it holds:
#
#   - the gate off, STUB_CLANG_TIDY empty: no test is registered, no canary is copied, and ARGS_OUT is empty;
#   - the gate on, a test for each unit, clang_tidy_<path>, and the gate's six, and no other test. The units are a source of each
#     kind of target that is built (an executable, and a static, a shared, a module and an object library), a .cc file, a dotted
#     name, a source of two targets, which is one unit, and sources one and two directories down. No unit is: a header listed with
#     a source, a source generated into the tree, the sources that only a custom target or an interface library lists, a source of a
#     root's target below a _deps of the root and one outside the root, the sources of the dependencies that add_subdirectory makes
#     in the tree's _deps, in another directory of the tree, in a _deps of the checkout and outside it, and the units below the two
#     directories of EXCLUDE;
#   - each unit's command: the tool, -p and the tree, --quiet, the root's .clang-tidy, the gate's two arguments, the SDK where the
#     target is Apple's and its sysroot empty, STUB_CLANG_TIDY_ARGS and the unit. The fixed tests' commands: clang_tidy_units runs
#     the copy's check with the root, the tree, the units and the directories of EXCLUDE, each list one argument; clang_tidy_version
#     the tool's --version; clang_tidy_checks the tool's --list-checks with the root's .clang-tidy; and the three canaries one
#     command, the tool with a unit's arguments on the copied canary.cpp, then --, -std=c++23 and the -I of each copied header;
#   - which of the properties that decide a verdict each test has: none for a unit's test and clang_tidy_units, a
#     PASS_REGULAR_EXPRESSION for clang_tidy_version and the canaries of the source and of the own header, and a
#     PASS_REGULAR_EXPRESSION and a FAIL_REGULAR_EXPRESSION for clang_tidy_checks and the dependency's canary;
#   - clang_tidy_version's PASS_REGULAR_EXPRESSION is exactly LLVM version 21\., and the regular expressions of the five fixed tests
#     that have them give each sample output its verdict, as ctest reads them: the samples are what clang-tidy 23 prints for each
#     test, with this stub's paths and major, where the gate bites and where it does not, and each is the output of a test, in a
#     directory of its own, that has the regular expressions of the listing's test, so that one ctest run gives every verdict;
#   - the canaries laid out byte for byte: canary.cpp, canary_own.hpp and canary_dep.hpp of SOURCE_DIR's checks/clang_tidy_canary
#     at <tree>/clang_tidy_canary/, at its include/stub/c++/ and at its _deps/canary-src/tests/, and no other file below it;
#   - <tree>/CTestTestfile.cmake, read as ctest reads it, names the tool's absolute path for each test that runs it, and the
#     configure's cmake for clang_tidy_units: ctest finds a bare name on PATH, so its listing would show a path for one;
#   - ARGS_OUT holds a unit's arguments, and clang_tidy_units passes over the tree;
#   - a unit that goes away: the tree configured again with the target of one unit off registers no test for it, hands
#     clang_tidy_units the shorter list, and that passes;
#   - with STUB_EXCLUDE off, the units below the two directories are units, and clang_tidy_units is given no EXCLUDE and passes;
#   - on an Apple host, a tree whose CMAKE_OSX_SYSROOT names the SDK gives no unit an SDK of the gate's, since its compile commands
#     name one;
#   - a target made after the call, and a source inside a generator expression, which the walk of the targets cannot read: in a
#     tree of its own each, the units are the same and clang_tidy_units fails, naming the file.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of build-tools and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR GENERATOR CXX)
    if("${${var}}" STREQUAL "")
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> -DCXX=<compiler> "
                            "-P check_clang_tidy_wiring.cmake")
    endif()
endforeach()
set(canary_files canary.cpp canary_own.hpp canary_dep.hpp)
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

# The tool that the stub's call of build_tools_clang_tidy_tool finds for sh, from the same search.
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
# Each source is a function of its own; nothing compiles it.
foreach(source IN ITEMS src/exe.cpp src/stat.cpp src/stat.hpp src/shared.cpp src/mod.cpp src/obj.cpp src/cc_unit.cc
                        src/dotted.name.cpp src/twice.cpp src/optional.cpp src/listed.cpp src/interface.cpp src/late.cpp src/genex.cpp
                        sub/deep.cpp sub/nested/inner.cpp _deps/dep-src/dep.cpp third_party/_deps/named-src/named.cpp
                        tests/canaries/bad.cpp tests/fixtures/defect.cpp tests/fixtures/deeper/worse.cpp)
    string(MAKE_C_IDENTIFIER "${source}" function)
    file(WRITE "${root}/${source}" "int ${function}() { return 0; }\n")
endforeach()
file(WRITE "${outside}/other.cpp" "int other() { return 0; }\n")
file(WRITE "${outside}/dependency/elsewhere.cpp" "int elsewhere() { return 0; }\n")
file(WRITE "${outside}/dependency/CMakeLists.txt" "add_library(stub_elsewhere STATIC elsewhere.cpp)\n")
file(WRITE "${root}/sub/CMakeLists.txt" "add_library(stub_deep STATIC deep.cpp)\nadd_subdirectory(nested)\n")
file(WRITE "${root}/sub/nested/CMakeLists.txt" "add_library(stub_inner STATIC inner.cpp)\n")
file(WRITE "${root}/third_party/_deps/named-src/CMakeLists.txt" "add_library(stub_named STATIC named.cpp)\n")
file(WRITE "${root}/tests/canaries/CMakeLists.txt" "add_library(stub_canaries OBJECT bad.cpp)\n")
file(WRITE "${root}/tests/fixtures/CMakeLists.txt" "add_library(stub_fixtures OBJECT defect.cpp deeper/worse.cpp)\n")
file(COPY "${SOURCE_DIR}/VERSION" "${SOURCE_DIR}/modules" "${SOURCE_DIR}/checks" DESTINATION "${root}/cmake/shared")

set(OUTSIDE "${outside}")
file(CONFIGURE OUTPUT "${root}/CMakeLists.txt" @ONLY CONTENT [=[
cmake_minimum_required(VERSION 4.0)
project(wiring_stub LANGUAGES CXX)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)
enable_testing()
set(STUB_CLANG_TIDY "" CACHE STRING "clang-tidy for the clang_tidy_ tests; empty leaves them out")
set(STUB_CLANG_TIDY_ARGS "--extra-arg=-DSTUB_A;--extra-arg=-DSTUB_B" CACHE STRING "Extra arguments for every clang-tidy run")
option(STUB_OPTIONAL "Make the target of src/optional.cpp" ON)
option(STUB_EXCLUDE "Leave the units of tests/canaries and tests/fixtures out" ON)
option(STUB_LATE "Make a target after the call" OFF)
option(STUB_GENEX "Make a target whose source is inside a generator expression" OFF)
include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/shared/modules/build_tools_clang_tidy.cmake")
build_tools_clang_tidy_tool(stub_clang_tidy REQUESTED "${STUB_CLANG_TIDY}" GENERATOR "${CMAKE_GENERATOR}"
                            OPTION_NAME STUB_CLANG_TIDY)

# Units: a target of each kind that is built, a header listed with a source, one source of two targets, and directories below.
add_executable(stub_exe src/exe.cpp)
add_library(stub_static STATIC src/stat.cpp src/stat.hpp)
add_library(stub_shared SHARED src/shared.cpp)
add_library(stub_module MODULE src/mod.cpp)
add_library(stub_object OBJECT src/obj.cpp src/cc_unit.cc src/dotted.name.cpp)
add_executable(stub_twice_a src/twice.cpp)
add_executable(stub_twice_b src/twice.cpp)
if(STUB_OPTIONAL)
    add_executable(stub_optional src/optional.cpp)
endif()
add_subdirectory(sub)

# No units: a source generated into the tree, sources that nothing compiles, a source below a _deps of the root and one outside it.
add_custom_command(OUTPUT "${CMAKE_BINARY_DIR}/generated/gen.cpp"
                   COMMAND "${CMAKE_COMMAND}" -E touch "${CMAKE_BINARY_DIR}/generated/gen.cpp")
add_library(stub_generated OBJECT "${CMAKE_BINARY_DIR}/generated/gen.cpp")
add_custom_target(stub_listing SOURCES src/listed.cpp)
add_library(stub_interface INTERFACE src/interface.cpp)
add_library(stub_root_deps OBJECT _deps/dep-src/dep.cpp)
add_library(stub_outside OBJECT "@OUTSIDE@/other.cpp")

# Dependencies: one made the way FetchContent makes one, in the tree's _deps; one in another directory of the tree; one in a _deps of
# the checkout, outside the tree; and one outside the checkout.
file(WRITE "${CMAKE_BINARY_DIR}/_deps/fetched-src/fetched.cpp" "int fetched() { return 0; }\n")
file(WRITE "${CMAKE_BINARY_DIR}/_deps/fetched-src/CMakeLists.txt" "add_library(stub_fetched STATIC fetched.cpp)\n")
add_subdirectory("${CMAKE_BINARY_DIR}/_deps/fetched-src" "${CMAKE_BINARY_DIR}/_deps/fetched-build")
file(WRITE "${CMAKE_BINARY_DIR}/vendored/made-src/made.cpp" "int made() { return 0; }\n")
file(WRITE "${CMAKE_BINARY_DIR}/vendored/made-src/CMakeLists.txt" "add_library(stub_made STATIC made.cpp)\n")
add_subdirectory("${CMAKE_BINARY_DIR}/vendored/made-src" "${CMAKE_BINARY_DIR}/vendored/made-build")
add_subdirectory(third_party/_deps/named-src)
add_subdirectory("@OUTSIDE@/dependency" elsewhere)

# The directories that the call leaves out, where STUB_EXCLUDE is on.
add_subdirectory(tests/canaries)
add_subdirectory(tests/fixtures)
set(stub_exclude "")
if(STUB_EXCLUDE)
    set(stub_exclude EXCLUDE tests/canaries "${CMAKE_CURRENT_SOURCE_DIR}/tests/fixtures")
endif()

if(STUB_GENEX)
    add_executable(stub_genex "src/$<1:genex>.cpp")
endif()
set(stub_clang_tidy_args "the value before the call")
build_tools_clang_tidy_add_tests(TOOL "${stub_clang_tidy}" MAJOR 21 OWN_HEADER_DIR stub/c++ ARGS ${STUB_CLANG_TIDY_ARGS}
                                 ${stub_exclude} ARGS_OUT stub_clang_tidy_args)
file(WRITE "${CMAKE_BINARY_DIR}/args_out.txt" "${stub_clang_tidy_args}")
if(STUB_LATE)
    add_executable(stub_late src/late.cpp)
endif()
]=])

# The units of the stub, each with its test's name, as <path below the root>:<name>, in the order of their paths. The last three are
# below the directories of EXCLUDE.
set(unit_table
    src/cc_unit.cc:clang_tidy_src_cc_unit
    src/dotted.name.cpp:clang_tidy_src_dotted.name
    src/exe.cpp:clang_tidy_src_exe
    src/mod.cpp:clang_tidy_src_mod
    src/obj.cpp:clang_tidy_src_obj
    src/optional.cpp:clang_tidy_src_optional
    src/shared.cpp:clang_tidy_src_shared
    src/stat.cpp:clang_tidy_src_stat
    src/twice.cpp:clang_tidy_src_twice
    sub/deep.cpp:clang_tidy_sub_deep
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

# command_problem(<out> <tests> <name> <argument>...): empty where the command of the test called <name> is the arguments, each passed
# whole, so that an argument that holds a list is one argument, as add_test keeps it; otherwise what differs.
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

# tree_sdk(<out> <tree>): the SDK that a unit's run must be given in <tree>: the one that xcrun names, on an Apple host whose tree has an
# empty CMAKE_OSX_SYSROOT, and none elsewhere.
function(tree_sdk out tree)
    set(sdk "")
    if(CMAKE_HOST_APPLE)
        file(STRINGS "${tree}/CMakeCache.txt" sysroot REGEX "^CMAKE_OSX_SYSROOT:[A-Z]+=")
        string(REGEX REPLACE "^CMAKE_OSX_SYSROOT:[A-Z]+=" "" sysroot "${sysroot}")
        if(sysroot STREQUAL "")
            execute_process(COMMAND xcrun --show-sdk-path OUTPUT_VARIABLE sdk OUTPUT_STRIP_TRAILING_WHITESPACE)
        endif()
    endif()
    set(${out} "${sdk}" PARENT_SCOPE)
endfunction()

# unit_args(<out> <sdk>): a unit's arguments in the stub: the root's .clang-tidy, the gate's two, the SDK where <sdk> is not empty, and
# the items of STUB_CLANG_TIDY_ARGS.
function(unit_args out sdk)
    set(args "--config-file=${root}/.clang-tidy" "--warnings-as-errors=*" --extra-arg=-Wno-error=deprecated-declarations)
    if(NOT sdk STREQUAL "")
        list(APPEND args --extra-arg=-isysroot "--extra-arg=${sdk}")
    endif()
    list(APPEND args --extra-arg=-DSTUB_A --extra-arg=-DSTUB_B)
    set(${out} "${args}" PARENT_SCOPE)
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

# expect_fixed_commands(<label> <tests> <tree> <paths> <excluded> <args>): the commands of the gate's six, for the units <paths>, the
# directories <excluded>, which may be none, and a unit's arguments <args>.
function(expect_fixed_commands label tests tree paths excluded args)
    if(excluded STREQUAL "")
        command_problem(problem "${tests}" clang_tidy_units "${CMAKE_COMMAND}" "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${tree}"
                        "-DREGISTERED=${paths}" -P "${check}")
    else()
        command_problem(problem "${tests}" clang_tidy_units "${CMAKE_COMMAND}" "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${tree}"
                        "-DREGISTERED=${paths}" "-DEXCLUDE=${excluded}" -P "${check}")
    endif()
    expect_no_problem("${label}" "${problem}")
    command_problem(problem "${tests}" clang_tidy_version "${tool}" --version)
    expect_no_problem("${label}" "${problem}")
    command_problem(problem "${tests}" clang_tidy_checks "${tool}" "--config-file=${root}/.clang-tidy" --list-checks)
    expect_no_problem("${label}" "${problem}")
    set(canary "${tree}/clang_tidy_canary")
    foreach(name IN ITEMS clang_tidy_canary_source clang_tidy_canary_own_header clang_tidy_canary_dependency_header)
        command_problem(problem "${tests}" ${name} "${tool}" ${args} "${canary}/canary.cpp" -- -std=c++23
                        "-I${canary}/include/stub/c++" "-I${canary}/_deps/canary-src/tests")
        expect_no_problem("${label}" "${problem}")
    endforeach()
endfunction()

# expect_decisive(<label> <tests> <names>): of the properties that decide a test's verdict, a unit's test and clang_tidy_units have
# none, and each other fixed test its regular expressions, so that no test passes on what it is not looking for.
function(expect_decisive label tests names)
    count_case()
    set(decisive PASS_REGULAR_EXPRESSION FAIL_REGULAR_EXPRESSION SKIP_REGULAR_EXPRESSION SKIP_RETURN_CODE WILL_FAIL DISABLED)
    set(pass_only clang_tidy_version clang_tidy_canary_source clang_tidy_canary_own_header)
    set(pass_and_fail clang_tidy_checks clang_tidy_canary_dependency_header)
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

# expect_layout(<label> <tree>): the canaries are SOURCE_DIR's, byte for byte, at their places below the tree, and nothing else is.
function(expect_layout label tree)
    count_case()
    set(canary "${tree}/clang_tidy_canary")
    set(places canary.cpp include/stub/c++/canary_own.hpp _deps/canary-src/tests/canary_dep.hpp)
    foreach(name place IN ZIP_LISTS canary_files places)
        if(NOT EXISTS "${canary}/${place}")
            fail("${label}" "${name} was not copied to ${canary}/${place}")
            continue()
        endif()
        file(SHA256 "${SOURCE_DIR}/checks/clang_tidy_canary/${name}" want)
        file(SHA256 "${canary}/${place}" got)
        if(NOT got STREQUAL want)
            fail("${label}" "${canary}/${place} is not a copy of checks/clang_tidy_canary/${name}")
        endif()
    endforeach()
    file(GLOB_RECURSE found LIST_DIRECTORIES false RELATIVE "${canary}" "${canary}/*")
    list(SORT found)
    set(want_found ${places})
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

# expect_tree(<label> <tree> <excluded> <args> <path>...): what every tree with the gate on holds, for the units at the paths below
# the root, the directories <excluded> and a unit's arguments <args>: the listing, the commands, the properties that decide a verdict,
# CTestTestfile.cmake, ARGS_OUT and a pass of clang_tidy_units. Sets r_tests to the listing, empty where there is none.
function(expect_tree label tree excluded args)
    set(r_tests "" PARENT_SCOPE)
    units_of(paths names ${ARGN})
    listing(tests "${label}" "${tree}")
    if(tests STREQUAL "")
        return()
    endif()
    expect_listing("${label}: the tests are the units' and the gate's" "${tests}" "${paths}" "${names}")
    expect_unit_commands("${label}: a unit's command" "${tests}" "${tree}" "${paths}" "${names}" "${args}")
    expect_fixed_commands("${label}: the fixed tests' commands" "${tests}" "${tree}" "${paths}" "${excluded}" "${args}")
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

# write_samples(<dir> <tree>): the samples, each <dir>/<name>.txt: what clang-tidy 23 prints for each fixed test, with this stub's paths
# and major. A canary's run where the gate bites reports the unit's use after a move and the own header's copied parameter, each as an
# error; the others take a finding away, turn the errors into warnings, as without --warnings-as-errors, give a check a longer name,
# put a finding in another file or the own header in another directory, report the dependency's header, or print nothing. The list of
# checks, abridged as the samples need, is sorted, as clang-tidy prints it.
function(write_samples dir tree)
    set(canary "${tree}/clang_tidy_canary")
    string(CONCAT moved "${canary}/canary.cpp:38:12: error: 's' used after it was moved [bugprone-use-after-move,-warnings-as-errors]\n"
                        "${canary}/canary.cpp:37:21: note: move occurred here\n")
    string(CONCAT copied "error: the parameter 's' of type 'std::string' (aka 'basic_string<char>') is copied for each invocation but "
                         "only used as a const reference; consider making it a const reference "
                         "[performance-unnecessary-value-param,-warnings-as-errors]\n")
    set(own "${canary}/include/stub/c++/canary_own.hpp:22:48: ${copied}")
    set(dependency "${canary}/_deps/canary-src/tests/canary_dep.hpp:22:48: ${copied}")
    string(CONCAT suppressed "Suppressed 299 warnings (299 in non-user code).\n"
                             "Use -header-filter=.* or leave it as default to display errors from all non-system headers. Use "
                             "-system-headers to display errors from system headers as well.\n")
    set(samples "")
    set(bites "301 warnings generated.\n${moved}${own}${suppressed}2 warnings treated as errors\n")
    list(APPEND samples bites)
    set(dependency_reported "301 warnings generated.\n${moved}${own}${dependency}${suppressed}3 warnings treated as errors\n")
    list(APPEND samples dependency_reported)
    set(own_only "301 warnings generated.\n${own}${suppressed}1 warning treated as error\n")
    list(APPEND samples own_only)
    set(moved_only "301 warnings generated.\n${moved}${suppressed}1 warning treated as error\n")
    list(APPEND samples moved_only)
    string(REPLACE "${canary}/canary.cpp:" "${canary}/include/stub/c++/canary_own.hpp:" moved_elsewhere "${moved_only}")
    list(APPEND samples moved_elsewhere)
    string(REPLACE ": error: " ": warning: " warnings "${bites}")
    string(REPLACE ",-warnings-as-errors]" "]" warnings "${warnings}")
    string(REPLACE "2 warnings treated as errors\n" "" warnings "${warnings}")
    list(APPEND samples warnings)
    string(REPLACE "[bugprone-use-after-move," "[bugprone-use-after-move-longer," longer_names "${bites}")
    string(REPLACE "[performance-unnecessary-value-param," "[performance-unnecessary-value-param-longer," longer_names
                   "${longer_names}")
    list(APPEND samples longer_names)
    string(REPLACE "/include/stub/c++/" "/include/stub/other/" own_elsewhere "${bites}")
    list(APPEND samples own_elsewhere)
    set(nothing "")
    list(APPEND samples nothing)

    set(version "Homebrew LLVM version 21.1.7\n  Optimized build.\n")
    set(version_other "Homebrew LLVM version 23.1.7\n  Optimized build.\n")
    set(version_longer "Ubuntu LLVM version 211.0.0\n  Optimized build.\n")
    set(version_ending "Ubuntu LLVM version 121.0.0\n  Optimized build.\n")
    list(APPEND samples version version_other version_longer version_ending)

    string(CONCAT checks "Enabled checks:\n    bugprone-argument-comment\n    bugprone-use-after-move\n"
                         "    bugprone-virtual-near-miss\n    cppcoreguidelines-pro-type-member-init\n"
                         "    performance-avoid-endl\n    performance-unnecessary-value-param\n\n")
    string(REPLACE "    bugprone-use-after-move\n" "" checks_no_move "${checks}")
    string(REPLACE "    cppcoreguidelines-pro-type-member-init\n" "" checks_no_member_init "${checks}")
    string(REPLACE "    performance-unnecessary-value-param\n" "" checks_no_value_param "${checks}")
    string(REPLACE "    bugprone-use-after-move\n" "    bugprone-easily-swappable-parameters\n    bugprone-use-after-move\n"
                   checks_swappable "${checks}")
    string(REPLACE "    bugprone-use-after-move\n" "    bugprone-narrowing-conversions\n    bugprone-use-after-move\n"
                   checks_narrowing "${checks}")
    string(REPLACE "    performance-avoid-endl\n" "    modernize-use-auto\n    performance-avoid-endl\n" checks_modernize "${checks}")
    string(REPLACE "    performance-unnecessary-value-param\n"
                   "    performance-unnecessary-value-param\n    readability-identifier-naming\n" checks_readability "${checks}")
    list(APPEND samples checks checks_no_move checks_no_member_init checks_no_value_param checks_swappable checks_narrowing
                        checks_modernize checks_readability)

    foreach(sample IN LISTS samples)
        file(WRITE "${dir}/${sample}.txt" "${${sample}}")
    endforeach()
endfunction()

set(verdict_cases
    clang_tidy_canary_source|bites|PASS
    clang_tidy_canary_source|own_only|FAIL
    clang_tidy_canary_source|moved_elsewhere|FAIL
    clang_tidy_canary_source|warnings|FAIL
    clang_tidy_canary_source|longer_names|FAIL
    clang_tidy_canary_source|nothing|FAIL
    clang_tidy_canary_own_header|bites|PASS
    clang_tidy_canary_own_header|moved_only|FAIL
    clang_tidy_canary_own_header|warnings|FAIL
    clang_tidy_canary_own_header|longer_names|FAIL
    clang_tidy_canary_own_header|own_elsewhere|FAIL
    clang_tidy_canary_dependency_header|bites|PASS
    clang_tidy_canary_dependency_header|dependency_reported|FAIL
    clang_tidy_canary_dependency_header|own_only|FAIL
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
    clang_tidy_checks|checks_readability|FAIL)

# ── the gate off ─────────────────────────────────────────────────────────────
set(tree "${root}/build/off")
configure("${tree}")
count_case()
if(NOT r_rc EQUAL 0)
    fail("the gate off" "the stub did not configure: ${r_text}")
else()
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

# ── the gate on ──────────────────────────────────────────────────────────────
set(tree "${root}/build/on")
configure("${tree}" -DSTUB_CLANG_TIDY=sh)
count_case()
if(NOT r_rc EQUAL 0)
    fail("the gate on" "the stub did not configure: ${r_text}")
else()
    tree_sdk(sdk "${tree}")
    unit_args(args "${sdk}")
    expect_tree("the gate on" "${tree}" "${excluded}" "${args}" ${stub_units})
    if(NOT r_tests STREQUAL "")
        count_case()
        test_property(has version_pass "${r_tests}" clang_tidy_version PASS_REGULAR_EXPRESSION)
        if(NOT "${version_pass}" STREQUAL "LLVM version 21\\.")
            fail("the gate on: clang_tidy_version" "its PASS_REGULAR_EXPRESSION is '${version_pass}', want 'LLVM version 21\\.'")
        endif()
        set(dir "${scratch}/verdicts")
        write_samples("${dir}" "${tree}")
        expect_verdicts("the gate on: the fixed tests' regular expressions" "${r_tests}" "${dir}" ${verdict_cases})
        expect_layout("the gate on: the canaries" "${tree}")
    endif()

    # A unit that goes away: the same tree, configured again with the target of src/optional.cpp off.
    configure("${tree}" -DSTUB_OPTIONAL=OFF)
    count_case()
    if(NOT r_rc EQUAL 0)
        fail("a unit that goes away" "the stub did not configure again: ${r_text}")
    else()
        set(kept "${stub_units}")
        list(REMOVE_ITEM kept src/optional.cpp)
        expect_tree("a unit that goes away" "${tree}" "${excluded}" "${args}" ${kept})
    endif()
endif()

# ── no EXCLUDE ───────────────────────────────────────────────────────────────
set(tree "${root}/build/no_exclude")
configure("${tree}" -DSTUB_CLANG_TIDY=sh -DSTUB_EXCLUDE=OFF)
count_case()
if(NOT r_rc EQUAL 0)
    fail("no EXCLUDE" "the stub did not configure: ${r_text}")
else()
    tree_sdk(sdk "${tree}")
    unit_args(args "${sdk}")
    expect_tree("no EXCLUDE" "${tree}" "" "${args}" ${stub_units} ${fixture_units})
endif()

# ── a sysroot of the tree's own ──────────────────────────────────────────────
if(CMAKE_HOST_APPLE)
    execute_process(COMMAND xcrun --show-sdk-path OUTPUT_VARIABLE named_sdk OUTPUT_STRIP_TRAILING_WHITESPACE)
    set(tree "${root}/build/sysroot")
    configure("${tree}" -DSTUB_CLANG_TIDY=sh "-DCMAKE_OSX_SYSROOT=${named_sdk}")
    count_case()
    if(NOT r_rc EQUAL 0)
        fail("CMAKE_OSX_SYSROOT set" "the stub did not configure: ${r_text}")
    else()
        unit_args(args "")
        expect_tree("CMAKE_OSX_SYSROOT set" "${tree}" "${excluded}" "${args}" ${stub_units})
    endif()
endif()

# ── what clang_tidy_units is for ─────────────────────────────────────────────
# A target made after the call, and a source inside a generator expression: units that the compile database lists and that the walk
# of the targets did not register.
foreach(variant IN ITEMS late genex)
    string(TOUPPER "${variant}" option)
    set(tree "${root}/build/${variant}")
    configure("${tree}" -DSTUB_CLANG_TIDY=sh -DSTUB_${option}=ON)
    count_case()
    if(NOT r_rc EQUAL 0)
        fail("STUB_${option}" "the stub did not configure: ${r_text}")
        continue()
    endif()
    units_of(paths names ${stub_units})
    listing(tests "STUB_${option}" "${tree}")
    if(NOT tests STREQUAL "")
        expect_listing("STUB_${option}: the units are those of the targets that the walk reads" "${tests}" "${paths}" "${names}")
        expect_units_test("STUB_${option}: clang_tidy_units names the unit that is built and not checked" "${tree}" FAIL
                          "the compile database lists units that were not registered" "${root}/src/${variant}.cpp")
    endif()
endforeach()

get_property(cases GLOBAL PROPERTY CASES)
get_property(failures GLOBAL PROPERTY FAILURES)
if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_clang_tidy_wiring failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_clang_tidy_wiring: ok (${cases} cases)")
