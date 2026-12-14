# check_clang_tidy_option.cmake — test_clang_tidy_option: build-tools' root refuses BUILD_TOOLS_CLANG_TIDY that names a tool where
# BUILD_TESTING is off, since clang_tidy_gate, the test that runs the tool, is one of the tests; it takes the tool with the tests on,
# and the option empty with them off.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> -DCXX=<compiler> -P check_clang_tidy_option.cmake
#
# It configures SOURCE_DIR's root with GENERATOR, CXX and the strict flags into one tree, under a new directory of SCRATCH_DIR each
# run, once for each case, in this order:
#
#   - the option sh and BUILD_TESTING off: refused, saying that clang_tidy_gate is one of the tests and naming both ways out,
#     BUILD_TESTING on and the option empty;
#   - the option empty and BUILD_TESTING off: configured;
#   - the option sh and BUILD_TESTING on: configured, and ctest lists clang_tidy_gate, whose command names the tool that the root
#     finds for sh, the absolute path of a program that every host has.
#
# No case runs the tool: nothing is compiled, and neither clang-tidy nor a network is needed.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of build-tools and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR GENERATOR CXX)
    if("${${var}}" STREQUAL "")
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> -DCXX=<compiler> "
                            "-P check_clang_tidy_option.cmake")
    endif()
endforeach()
if(NOT EXISTS "${SOURCE_DIR}/CMakeLists.txt")
    message(FATAL_ERROR "test_clang_tidy_option: ${SOURCE_DIR}/CMakeLists.txt does not exist")
endif()

# The tool that the root's call of build_tools_get_clang_tidy finds for sh, from the same search.
find_program(tool NAMES sh NO_CACHE)
if(NOT tool)
    message(FATAL_ERROR "test_clang_tidy_option: no sh on this host, and the cases need a program that a test names and none runs")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(tree "${SCRATCH_DIR}/run-${suffix}/tree")

set(cases 0)
set(failures "")

# configure(<argument>...): configures SOURCE_DIR's root into the tree with GENERATOR, CXX, the strict flags and the arguments, and
# counts a case. Sets r_rc, and r_text, its output and error output with each run of white space as one space, as CMake wraps a long
# message.
function(configure)
    execute_process(COMMAND "${CMAKE_COMMAND}" -S "${SOURCE_DIR}" -B "${tree}" -G "${GENERATOR}" "-DCMAKE_CXX_COMPILER=${CXX}"
                            -Werror=author -Werror=deprecated ${ARGN}
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    set(r_rc "${rc}" PARENT_SCOPE)
    set(r_text "${text}" PARENT_SCOPE)
endfunction()

# ── a tool with the tests off: refused ───────────────────────────────────────
set(label "the option sh, BUILD_TESTING off")
configure(-DBUILD_TOOLS_CLANG_TIDY=sh -DBUILD_TESTING=OFF)
if(r_rc EQUAL 0)
    string(APPEND failures "\n  ${label}: the root configured, and it must be refused")
else()
    foreach(needle IN ITEMS "clang_tidy_gate, which is one of the tests" "turn BUILD_TESTING on"
                            "leave BUILD_TOOLS_CLANG_TIDY empty")
        string(FIND "${r_text}" "${needle}" at)
        if(at EQUAL -1)
            string(APPEND failures "\n  ${label}: the refusal does not say '${needle}': ${r_text}")
        endif()
    endforeach()
endif()

# ── the option empty with the tests off: configured ──────────────────────────
set(label "the option empty, BUILD_TESTING off")
configure(-DBUILD_TOOLS_CLANG_TIDY= -DBUILD_TESTING=OFF)
if(NOT r_rc EQUAL 0)
    string(APPEND failures "\n  ${label}: the root did not configure (${r_rc}): ${r_text}")
endif()

# ── a tool with the tests on: configured, and clang_tidy_gate runs it ────────
set(label "the option sh, BUILD_TESTING on")
configure(-DBUILD_TOOLS_CLANG_TIDY=sh -DBUILD_TESTING=ON)
if(NOT r_rc EQUAL 0)
    string(APPEND failures "\n  ${label}: the root did not configure (${r_rc}): ${r_text}")
else()
    execute_process(COMMAND "${CMAKE_CTEST_COMMAND}" --test-dir "${tree}" --show-only=json-v1
        RESULT_VARIABLE rc OUTPUT_VARIABLE json ERROR_VARIABLE err)
    set(command "")
    if(NOT rc EQUAL 0)
        string(APPEND failures "\n  ${label}: ctest could not list the tests of ${tree} (${rc}): ${err}")
    else()
        string(JSON count ERROR_VARIABLE problem LENGTH "${json}" tests)
        if(NOT problem STREQUAL "NOTFOUND")
            string(APPEND failures "\n  ${label}: ctest printed no list of the tests of ${tree}: ${problem}")
        elseif(count GREATER 0)
            math(EXPR last "${count} - 1")
            foreach(i RANGE ${last})
                string(JSON name GET "${json}" tests ${i} name)
                if(name STREQUAL "clang_tidy_gate")
                    string(JSON command GET "${json}" tests ${i} command)
                endif()
            endforeach()
        endif()
        if(command STREQUAL "")
            string(APPEND failures "\n  ${label}: ctest lists no clang_tidy_gate in ${tree}")
        else()
            set(named FALSE)
            string(JSON words LENGTH "${command}")
            math(EXPR last "${words} - 1")
            foreach(i RANGE ${last})
                string(JSON word GET "${command}" ${i})
                if(word STREQUAL "-DCLANG_TIDY=${tool}")
                    set(named TRUE)
                endif()
            endforeach()
            if(NOT named)
                string(APPEND failures "\n  ${label}: clang_tidy_gate's command does not name -DCLANG_TIDY=${tool}: ${command}")
            endif()
        endif()
    endif()
endif()

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_clang_tidy_option failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_clang_tidy_option: ok (${cases} cases, with ${tool} as the tool)")
