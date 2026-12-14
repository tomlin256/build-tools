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
# which the guard would not compare. It reads CMAKE_CURRENT_LIST_DIR and CMAKE_CURRENT_LIST_FILE in that first command only, and
# CMAKE_CURRENT_FUNCTION_LIST_DIR and CMAKE_CURRENT_FUNCTION_LIST_FILE never, since each can be a second copy's: a module finds its
# copy's files below BUILD_TOOLS_COPY_DIR. Fixture modules hold those rules to a case of each variable, a second include of the guard
# among them, and to a module that names the four in a comment only; and a stub shows on the running CMake that a function's
# directory is the second copy's once a subproject includes that copy's module. The guard defines no function or macro, since the
# guards of two releases can both run.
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

# module_problems(<out> <module>): sets <out> to the problems of one module, each as a line "  <module>: <problem>" after a line
# break, or to empty. There are four rules, each of the module's code, comments dropped: its first command is the include of the
# guard; no other include reaches a file of build-tools; it reads CMAKE_CURRENT_LIST_DIR and CMAKE_CURRENT_LIST_FILE in that command
# only; and it reads CMAKE_CURRENT_FUNCTION_LIST_DIR and CMAKE_CURRENT_FUNCTION_LIST_FILE never. A second copy whose module is the
# first's byte for byte defines its functions again: from then on a function's own directory is the second copy's, and while that
# copy's module is included, so is the list directory. A module that found a file of its copy by either would find the second
# copy's, which the guard never compared, so a module finds its copy's files below BUILD_TOOLS_COPY_DIR.
set(own_rule "it finds its copy's files below BUILD_TOOLS_COPY_DIR, which is the first copy's")
function(module_problems out module)
    code_of(code "${module}")
    string(REGEX REPLACE "^[ \t\r\n]+" "" code "${code}")
    set(problems "")
    string(FIND "${code}" "${first_line}" at)
    if(NOT at EQUAL 0)
        string(APPEND problems "\n  ${module}: its first command is not ${first_line}")
    endif()
    # The rest is the code without the first include of the guard, wherever that is.
    set(rest "${code}")
    if(NOT at EQUAL -1)
        string(LENGTH "${first_line}" length)
        math(EXPR after "${at} + ${length}")
        string(SUBSTRING "${code}" 0 ${at} head)
        string(SUBSTRING "${code}" ${after} -1 tail)
        set(rest "${head}${tail}")
    endif()
    if(rest MATCHES "include[ \t]*\\([^)\n]*(CMAKE_CURRENT_LIST_DIR|build_tools)[^)\n]*\\)")
        string(APPEND problems "\n  ${module}: ${CMAKE_MATCH_0} reaches a file of build-tools that the guard does not compare")
    endif()
    if(rest MATCHES "CMAKE_CURRENT_LIST_(DIR|FILE)")
        string(APPEND problems "\n  ${module}: it reads ${CMAKE_MATCH_0} after its first command, where it can be a second copy's: "
                               "${own_rule}")
    endif()
    if(code MATCHES "CMAKE_CURRENT_FUNCTION_LIST_(DIR|FILE)")
        string(APPEND problems "\n  ${module}: it reads ${CMAKE_MATCH_0}, which is a second copy's once that copy defines the "
                               "function again: ${own_rule}")
    endif()
    set(${out} "${problems}" PARENT_SCOPE)
endfunction()

file(GLOB modules "${SOURCE_DIR}/modules/*.cmake")
list(REMOVE_ITEM modules "${guard}")
if(NOT modules)
    string(APPEND failures "\n  ${SOURCE_DIR}/modules holds no module beside the guard, so none was checked")
endif()
foreach(module IN LISTS modules)
    module_problems(problems "${module}")
    math(EXPR cases "${cases} + 4")
    string(APPEND failures "${problems}")
endforeach()

# The rules over fixtures: a module that names the four variables in a comment only and finds its checks below BUILD_TOOLS_COPY_DIR
# passes, and each of the others is refused for the variable that it reads after the first command or in a function, a second
# include of the guard among them.
set(rules "${scratch}/rules")
file(WRITE "${rules}/build_tools_clean.cmake" "${first_line}\n" [[
# CMAKE_CURRENT_LIST_DIR, CMAKE_CURRENT_LIST_FILE, CMAKE_CURRENT_FUNCTION_LIST_DIR and CMAKE_CURRENT_FUNCTION_LIST_FILE, in a comment.
function(clean_of)
    get_property(copy GLOBAL PROPERTY BUILD_TOOLS_COPY_DIR)
    message(STATUS "${copy}/checks")
endfunction()
]])
file(WRITE "${rules}/build_tools_list_dir.cmake" "${first_line}\n" [[
set(_build_tools_checks "${CMAKE_CURRENT_LIST_DIR}/../checks")
]])
file(WRITE "${rules}/build_tools_list_file.cmake" "${first_line}\n" [[
get_filename_component(_build_tools_modules "${CMAKE_CURRENT_LIST_FILE}" DIRECTORY)
]])
file(WRITE "${rules}/build_tools_function_list_dir.cmake" "${first_line}\n" [[
function(function_list_dir_of)
    message(STATUS "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/../checks")
endfunction()
]])
file(WRITE "${rules}/build_tools_function_list_file.cmake" "${first_line}\n" [[
function(function_list_file_of)
    message(STATUS "${CMAKE_CURRENT_FUNCTION_LIST_FILE}")
endfunction()
]])
file(WRITE "${rules}/build_tools_guard_twice.cmake" "${first_line}\n${first_line}\n")
module_problems(problems "${rules}/build_tools_clean.cmake")
math(EXPR cases "${cases} + 1")
if(NOT problems STREQUAL "")
    string(APPEND failures "\n  the rules' fixture clean: refused, and it must pass:${problems}")
endif()
foreach(fixture IN ITEMS list_dir:CMAKE_CURRENT_LIST_DIR list_file:CMAKE_CURRENT_LIST_FILE
                         function_list_dir:CMAKE_CURRENT_FUNCTION_LIST_DIR function_list_file:CMAKE_CURRENT_FUNCTION_LIST_FILE
                         guard_twice:CMAKE_CURRENT_LIST_DIR)
    string(REPLACE ":" ";" fixture "${fixture}")
    list(GET fixture 0 name)
    list(GET fixture 1 variable)
    module_problems(problems "${rules}/build_tools_${name}.cmake")
    math(EXPR cases "${cases} + 1")
    string(FIND "${problems}" ": it reads ${variable}" found)
    if(found EQUAL -1)
        string(APPEND failures "\n  the rules' fixture ${name}: its problems do not say that it reads ${variable}: '${problems}'")
    endif()
endforeach()

# What the rules rely on, on the running CMake: after a subproject includes a second copy's module that is the first's byte for byte,
# the parent's call of the module's function runs in the second copy's directory, and BUILD_TOOLS_COPY_DIR is the first copy's.
make_copy(copy_e 1.0.0 where "where \${CMAKE_CURRENT_FUNCTION_LIST_DIR}")
make_copy(copy_f 1.0.0 where "where \${CMAKE_CURRENT_FUNCTION_LIST_DIR}")
include_of(e copy_e where)
include_of(f copy_f where)
stub(a_function_s_directory_after_a_second_copy "${e}add_subdirectory(sub)\nwhere_of()\n${report}" sub "${f}")
accepted(a_function_s_directory_after_a_second_copy)
says(a_function_s_directory_after_a_second_copy "-- where ${scratch}/copy_f/modules")
says(a_function_s_directory_after_a_second_copy "recorded ${scratch}/copy_e 1.0.0")

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_one_copy failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_one_copy: ok (${cases} cases on CMake ${CMAKE_VERSION})")
