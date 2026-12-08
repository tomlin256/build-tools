# check_one_copy.cmake — test_one_copy: a configure holds one copy of build-tools, and a second one stops it with both copies named.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> -P check_one_copy.cmake
#
# It writes copies of SOURCE_DIR's modules/build_tools_copy.cmake under SCRATCH_DIR, each with a VERSION of its own, and configures
# stub projects that include them, with no language, so that none needs a compiler.
#
# Accepted: a parent that includes a copy and adds a subproject that includes the same copy; the same copy included twice in a
# directory, and under a path that is a link to it. Refused: a parent and a subproject with two copies, of one version and of two, and
# two copies in sibling directories, each with a message that names both directories and versions and says that only the top-level
# project includes build-tools; and a copy with no VERSION.
#
# Two plain modules that define one function show that the case the guard refuses is live on the running CMake: after a subproject
# includes the second, the parent's own call runs the second's function.
#
# Every other module of SOURCE_DIR/modules includes the guard before it does anything else.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the modules and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR GENERATOR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<dir> -DSCRATCH_DIR=<dir> -DGENERATOR=<name> -P check_one_copy.cmake")
    endif()
endforeach()
set(guard "${SOURCE_DIR}/modules/build_tools_copy.cmake")
if(NOT EXISTS "${guard}")
    message(FATAL_ERROR "test_one_copy: ${guard} does not exist")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
file(MAKE_DIRECTORY "${SCRATCH_DIR}/run-${suffix}")
file(REAL_PATH "${SCRATCH_DIR}/run-${suffix}" scratch)
set(failures "")
set(cases 0)

# make_copy(<name> <version>): a copy of build-tools that holds the guard and, unless <version> is empty, a VERSION.
function(make_copy name version)
    file(COPY "${guard}" DESTINATION "${scratch}/${name}/modules")
    if(NOT version STREQUAL "")
        file(WRITE "${scratch}/${name}/VERSION" "${version}\n")
    endif()
endfunction()
make_copy(copy_a 1.0.0)
make_copy(copy_b 1.0.0)
make_copy(copy_c 2.0.0)
make_copy(copy_none "")
file(CREATE_LINK "${scratch}/copy_a" "${scratch}/link_to_a" SYMBOLIC)

# include_of(<out> <copy>): the line that a project includes <copy> with.
function(include_of out copy)
    set(${out} "include(\"${scratch}/${copy}/modules/build_tools_copy.cmake\")\n" PARENT_SCOPE)
endfunction()

# configure(<name>): configures the stub in <scratch>/stubs/<name>; sets r_rc and r_text, the output and the error output with each run
# of whitespace as one space.
function(configure name)
    set(dir "${scratch}/stubs/${name}")
    execute_process(COMMAND "${CMAKE_COMMAND}" -G "${GENERATOR}" -S "${dir}" -B "${dir}/build"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
    set(r_rc "${rc}" PARENT_SCOPE)
    set(r_text "${text}" PARENT_SCOPE)
endfunction()

# stub(<name> <root lines> [<subdirectory> <lines>]...): a project <name> with no language whose subdirectories are projects too.
function(stub name root)
    set(dir "${scratch}/stubs/${name}")
    set(rest ${ARGN})
    while(NOT "${rest}" STREQUAL "")
        list(POP_FRONT rest sub lines)
        file(WRITE "${dir}/${sub}/CMakeLists.txt" "project(${sub} NONE)\n${lines}")
    endwhile()
    file(WRITE "${dir}/CMakeLists.txt" "cmake_minimum_required(VERSION 4.0)\nproject(${name} NONE)\n${root}")
endfunction()

# accepted(<name>) and refused(<name> <needle>...): judge the configure of <name>; each <needle> must be in a refusal.
macro(accepted name)
    configure(${name})
    math(EXPR cases "${cases} + 1")
    if(NOT r_rc EQUAL 0)
        string(APPEND failures "\n  ${name}: refused, and it must configure: ${r_text}")
    endif()
endmacro()
macro(refused name)
    configure(${name})
    math(EXPR cases "${cases} + 1")
    if(r_rc EQUAL 0)
        string(APPEND failures "\n  ${name}: configured, and it must be refused")
    else()
        foreach(needle IN ITEMS ${ARGN})
            string(FIND "${r_text}" "${needle}" at)
            if(at EQUAL -1)
                string(APPEND failures "\n  ${name}: the refusal does not say '${needle}': ${r_text}")
            endif()
        endforeach()
    endif()
endmacro()

include_of(a copy_a)
include_of(b copy_b)
include_of(c copy_c)
include_of(none copy_none)
include_of(link link_to_a)
set(rule "Only the top-level project includes build-tools")

stub(same_copy_in_a_subproject "${a}add_subdirectory(sub)\n" sub "${a}")
accepted(same_copy_in_a_subproject)

stub(same_copy_twice "${a}${a}")
accepted(same_copy_twice)

stub(a_link_to_the_same_copy "${a}add_subdirectory(sub)\n" sub "${link}")
accepted(a_link_to_the_same_copy)

stub(two_copies_of_one_version "${a}add_subdirectory(sub)\n" sub "${b}")
refused(two_copies_of_one_version "two copies of build-tools" "${scratch}/copy_a (version 1.0.0), included first"
        "${scratch}/copy_b (version 1.0.0), included now" "${rule}")

stub(two_versions "${a}add_subdirectory(sub)\n" sub "${c}")
refused(two_versions "${scratch}/copy_a (version 1.0.0), included first" "${scratch}/copy_c (version 2.0.0), included now" "${rule}")

stub(sibling_directories "add_subdirectory(x)\nadd_subdirectory(y)\n" x "${c}" y "${a}")
refused(sibling_directories "${scratch}/copy_c (version 2.0.0), included first" "${scratch}/copy_a (version 1.0.0), included now")

stub(no_version "${none}")
refused(no_version "${scratch}/copy_none has no VERSION")

# ── the case the guard refuses, on the running CMake ─────────────────────────
file(WRITE "${scratch}/plain/first.cmake" "function(f)\n    message(STATUS \"f of the first\")\nendfunction()\n")
file(WRITE "${scratch}/plain/second.cmake" "function(f)\n    message(STATUS \"f of the second\")\nendfunction()\n")
stub(without_the_guard "include(\"${scratch}/plain/first.cmake\")\nadd_subdirectory(sub)\nf()\n"
     sub "include(\"${scratch}/plain/second.cmake\")\n")
configure(without_the_guard)
math(EXPR cases "${cases} + 1")
string(FIND "${r_text}" "f of the second" at)
if(NOT r_rc EQUAL 0 OR at EQUAL -1)
    string(APPEND failures "\n  without_the_guard: the parent's call did not run the subproject's function, so the case the guard "
                           "covers has changed on CMake ${CMAKE_VERSION}: ${r_text}")
endif()

# ── every module includes the guard first ────────────────────────────────────
file(GLOB modules "${SOURCE_DIR}/modules/*.cmake")
list(REMOVE_ITEM modules "${guard}")
if(NOT modules)
    string(APPEND failures "\n  ${SOURCE_DIR}/modules holds no module beside the guard, so none was checked")
endif()
set(first_line [[include("${CMAKE_CURRENT_LIST_DIR}/build_tools_copy.cmake")]])
foreach(module IN LISTS modules)
    file(READ "${module}" text)
    string(REGEX REPLACE "(^|\n)[ \t]*#[^\n]*" "\\1" code "${text}")
    string(REGEX REPLACE "^[ \t\r\n]+" "" code "${code}")
    string(FIND "${code}" "${first_line}" at)
    math(EXPR cases "${cases} + 1")
    if(NOT at EQUAL 0)
        string(APPEND failures "\n  ${module}: its first command is not ${first_line}")
    endif()
endforeach()

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_one_copy failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_one_copy: ok (${cases} cases on CMake ${CMAKE_VERSION})")
