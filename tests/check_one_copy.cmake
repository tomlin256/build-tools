# check_one_copy.cmake — test_one_copy: a configure holds one version of each module of build-tools, and a second copy's module that is
# not the first's stops it with both copies named.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> -P check_one_copy.cmake
#
# It writes copies of SOURCE_DIR's modules/build_tools_copy.cmake under SCRATCH_DIR, each with a VERSION and stub modules of its own,
# and configures stub projects that include them, with no language, so that none needs a compiler.
#
# Accepted: a parent that includes a copy and adds a subproject that includes the same copy; the same copy included twice in a
# directory, and under a path that is a link to it; and a second copy's module that is byte for byte the first copy's, of one version
# or of another, in a subproject or in a sibling. Refused, each with a message that names both directories and versions and its own
# reason: a second copy's module that differs, of one version or of another, also when another of its modules was accepted; a module
# that the first copy does not have; an include of a second copy's guard that no module of that copy makes, whatever the including file
# is called. Refused too: a copy with no VERSION.
#
# The first copy is recorded in the global properties BUILD_TOOLS_COPY_DIR and BUILD_TOOLS_COPY_VERSION, which a guard of another
# release reads, so their names are held here.
#
# Two plain modules that define one function show that the case the guard refuses is live on the running CMake: after a subproject
# includes the second, the parent's own call runs the second's function.
#
# Every other module of SOURCE_DIR/modules includes the guard before it does anything else, and includes no other file of build-tools,
# which the guard would not compare. The guard defines no function or macro, since the guards of two releases can both run.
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

set(first_line [[include("${CMAKE_CURRENT_LIST_DIR}/build_tools_copy.cmake")]])

# make_copy(<name> <version> [<module> <text>]...): a copy of build-tools that holds the guard, a VERSION unless <version> is empty, and
# for each <module> a modules/build_tools_<module>.cmake that includes the guard and defines <module>_of, which says <text>.
function(make_copy name version)
    file(COPY "${guard}" DESTINATION "${scratch}/${name}/modules")
    if(NOT version STREQUAL "")
        file(WRITE "${scratch}/${name}/VERSION" "${version}\n")
    endif()
    set(rest ${ARGN})
    while(NOT "${rest}" STREQUAL "")
        list(POP_FRONT rest module text)
        file(WRITE "${scratch}/${name}/modules/build_tools_${module}.cmake"
            "${first_line}\nfunction(${module}_of)\n    message(STATUS \"${text}\")\nendfunction()\n")
    endwhile()
endfunction()
make_copy(copy_a 1.0.0 stub one other one)
make_copy(copy_b 1.0.0 stub one other two)      # one version: its stub is copy_a's, its other is not
make_copy(copy_c 2.0.0 stub one)                # another version: its stub is copy_a's, and it has no other
make_copy(copy_d 1.0.0 stub two)                # one version, and its stub is not copy_a's
make_copy(copy_none "" stub one)
file(CREATE_LINK "${scratch}/copy_a" "${scratch}/link_to_a" SYMBOLIC)

# include_of(<out> <copy> [<module>]): the line that a project includes <copy>'s module with, stub unless <module> names another.
function(include_of out copy)
    set(module stub)
    if(ARGC GREATER 2)
        set(module "${ARGV2}")
    endif()
    set(${out} "include(\"${scratch}/${copy}/modules/build_tools_${module}.cmake\")\n" PARENT_SCOPE)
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
# says(<name> <needle>): the last configure, of <name>, printed <needle>.
macro(says name needle)
    math(EXPR cases "${cases} + 1")
    string(FIND "${r_text}" "${needle}" at)
    if(at EQUAL -1)
        string(APPEND failures "\n  ${name}: the output does not say '${needle}': ${r_text}")
    endif()
endmacro()

include_of(a copy_a)
include_of(a_other copy_a other)
include_of(b copy_b)
include_of(b_other copy_b other)
include_of(c copy_c)
include_of(d copy_d)
include_of(none copy_none)
include_of(link link_to_a)
set(rule "include build-tools only where a project is the top-level one")

stub(same_copy_in_a_subproject "${a}add_subdirectory(sub)\n" sub "${a}")
accepted(same_copy_in_a_subproject)

stub(same_copy_twice "${a}${a}")
accepted(same_copy_twice)

stub(a_link_to_the_same_copy "${a}add_subdirectory(sub)\n" sub "${link}")
accepted(a_link_to_the_same_copy)

stub(the_same_module_of_one_version "${a}add_subdirectory(sub)\nstub_of()\n" sub "${b}")
accepted(the_same_module_of_one_version)
says(the_same_module_of_one_version "-- one")

stub(the_same_module_of_another_version "${a}add_subdirectory(sub)\n" sub "${c}")
accepted(the_same_module_of_another_version)

stub(the_same_module_in_siblings "add_subdirectory(x)\nadd_subdirectory(y)\n" x "${c}" y "${a}")
accepted(the_same_module_in_siblings)

stub(a_module_that_differs "${a}add_subdirectory(sub)\n" sub "${d}")
refused(a_module_that_differs "two copies of build-tools" "their modules/build_tools_stub.cmake differ"
        "${scratch}/copy_a (version 1.0.0), included first" "${scratch}/copy_d (version 1.0.0), included now" "${rule}")

stub(a_module_that_differs_and_another_version "${c}add_subdirectory(sub)\n" sub "${d}")
refused(a_module_that_differs_and_another_version "their modules/build_tools_stub.cmake differ"
        "${scratch}/copy_c (version 2.0.0), included first" "${scratch}/copy_d (version 1.0.0), included now")

stub(a_second_module_that_differs "${a}${a_other}add_subdirectory(sub)\n" sub "${b}${b_other}")
refused(a_second_module_that_differs "their modules/build_tools_other.cmake differ" "${scratch}/copy_b (version 1.0.0), included now")

stub(a_module_the_first_lacks "${c}add_subdirectory(sub)\n" sub "${a_other}")
refused(a_module_the_first_lacks "the first has no modules/build_tools_other.cmake"
        "${scratch}/copy_c (version 2.0.0), included first" "${scratch}/copy_a (version 1.0.0), included now")

set(guard_of_b "include(\"${scratch}/copy_b/modules/build_tools_copy.cmake\")\n")
stub(the_guard_included_by_no_module "${a}add_subdirectory(sub)\n" sub "${guard_of_b}")
refused(the_guard_included_by_no_module "this include of the second is by no module of it" "${rule}")

# A file of the project's own that is named like a module and includes the guard: it is no module of the second copy.
file(WRITE "${scratch}/stubs/a_file_named_like_a_module/sub/build_tools_stub.cmake" "${guard_of_b}")
stub(a_file_named_like_a_module "${a}add_subdirectory(sub)\n" sub "include(\${CMAKE_CURRENT_SOURCE_DIR}/build_tools_stub.cmake)\n")
refused(a_file_named_like_a_module "this include of the second is by no module of it")

stub(no_version "${none}")
refused(no_version "${scratch}/copy_none has no VERSION")

# ── what a guard of another release reads ────────────────────────────────────
string(CONCAT report "get_property(dir GLOBAL PROPERTY BUILD_TOOLS_COPY_DIR)\n"
                     "get_property(version GLOBAL PROPERTY BUILD_TOOLS_COPY_VERSION)\n"
                     "message(STATUS \"recorded \${dir} \${version}\")\n")
stub(what_is_recorded "${c}${report}")
accepted(what_is_recorded)
says(what_is_recorded "recorded ${scratch}/copy_c 2.0.0")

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

# ── what the comparison of one module relies on ──────────────────────────────
# code_of(<out> <file>): <file> without its comment lines.
function(code_of out file)
    file(READ "${file}" text)
    string(REGEX REPLACE "(^|\n)[ \t]*#[^\n]*" "\\1" code "${text}")
    set(${out} "${code}" PARENT_SCOPE)
endfunction()

code_of(code "${guard}")
math(EXPR cases "${cases} + 1")
if(code MATCHES "(^|\n)[ \t]*(function|macro)[ \t]*\\(")
    string(APPEND failures "\n  ${guard}: it defines a ${CMAKE_MATCH_2}, which a guard of another release would replace")
endif()

file(GLOB modules "${SOURCE_DIR}/modules/*.cmake")
list(REMOVE_ITEM modules "${guard}")
if(NOT modules)
    string(APPEND failures "\n  ${SOURCE_DIR}/modules holds no module beside the guard, so none was checked")
endif()
foreach(module IN LISTS modules)
    code_of(code "${module}")
    string(REGEX REPLACE "^[ \t\r\n]+" "" code "${code}")
    string(FIND "${code}" "${first_line}" at)
    math(EXPR cases "${cases} + 1")
    if(NOT at EQUAL 0)
        string(APPEND failures "\n  ${module}: its first command is not ${first_line}")
    endif()
    math(EXPR cases "${cases} + 1")
    string(REPLACE "${first_line}" "" rest "${code}")
    if(rest MATCHES "include[ \t]*\\([^)\n]*(CMAKE_CURRENT_LIST_DIR|build_tools)[^)\n]*\\)")
        string(APPEND failures "\n  ${module}: ${CMAKE_MATCH_0} reaches a file of build-tools that the guard does not compare")
    endif()
endforeach()

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_one_copy failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_one_copy: ok (${cases} cases on CMake ${CMAKE_VERSION})")
