# check_warnings.cmake — test_warnings: build_tools_get_warning_flags() (modules/build_tools_warnings.cmake) gives the four
# warning flags, and -Werror after them where the option is true, to exactly GNU, Clang and AppleClang, and an empty list to any
# other compiler id; sets no other variable; refuses each call that it cannot use, naming the call's form; and the example of the
# module's header works as written.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> -DCXX=<compiler> -P check_warnings.cmake
#
# The table calls the function here, as a configure does, and compares each list as one string, so that the order of the flags
# counts as well as their presence. A FATAL_ERROR ends the process that meets it, so each case that must meet one, and each that
# reads what a call or an include set, is a script of its own, written under SCRATCH_DIR and run as a child cmake -P: it includes
# SOURCE_DIR's module, as a project does, and writes what it saw to files that this reads. A refusal's output is read with each run
# of white space as one space, since CMake wraps a long message.
#
# What it holds:
#
#   - the three ids: GNU, Clang and AppleClang get -Wall -Wextra -Wpedantic -Werror=deprecated-declarations, and -Werror after
#     them where <as-errors> is true as if() reads a variable that holds it. ON, YES, TRUE and Y in any case and numbers other than
#     0 are true; OFF, NO, FALSE, N and IGNORE in any case, 0, NOTFOUND, a word that ends in -NOTFOUND and the empty string are
#     false. A value that is none of these is true, as a project's own if(<option>) reads it: a zero spelt otherwise, a word, and
#     OFF with a space after it, which if() would read as false if the value itself were its condition;
#   - every other id, with <as-errors> true and false, gets an empty list: CMake's ids for other compilers, those built on Clang
#     among them, and near misses of the three, in another case, with a space before or after, inside a longer word, and NOTFOUND,
#     which if() reads as false;
#   - the calls: none, one and two arguments, and an unquoted empty id or <as-errors>, which leaves two, are refused, naming the
#     count, the call's form and the quotes; a fourth argument and more, an empty one and one that holds a semicolon among them, are
#     refused, naming each as it was given; an empty <out>, and an empty id with <as-errors> true, false and empty, are refused,
#     naming what is empty; each refusal names the call's form, and the script goes no further than the call;
#   - what a call sets: <out> alone, to the list over the value it had, and to an empty list over one;
#   - what an include does: it defines the function, prints nothing, and sets no variable but the CMAKE_MATCH_ ones, which the
#     guard's file(STRINGS) resets;
#   - the header's example, the run of indented lines that ends the module's header: as the root CMakeLists.txt of a project after
#     its project(), with directories src and tests that each make a target, and a copy of build-tools in cmake/shared that is
#     SOURCE_DIR's VERSION and modules, it configures with GENERATOR, CXX and the strict flags, and each of the two targets gets the
#     list of the compiler that the configure found, with the option on, its default, and off.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the module and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR GENERATOR CXX)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> -DCXX=<compiler> "
                            "-P check_warnings.cmake")
    endif()
endforeach()
set(module "${SOURCE_DIR}/modules/build_tools_warnings.cmake")
if(NOT EXISTS "${module}")
    message(FATAL_ERROR "test_warnings: ${module} does not exist")
endif()
include("${module}")

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${SCRATCH_DIR}/run-${suffix}")
set(failures "")
set(cases 0)

# The two lists, written here and not taken from the module.
set(four "-Wall;-Wextra;-Wpedantic;-Werror=deprecated-declarations")
set(five "${four};-Werror")

# ── the table ────────────────────────────────────────────────────────────────
# expect(<compiler-id> <as-errors> <want>): the call with the two, quoted, sets its <out> to <want>, compared as one string. <out>
# holds a value before the call, so that a call that sets nothing is seen.
function(expect id as_errors want)
    set(got "unset by the call")
    build_tools_get_warning_flags(got "${id}" "${as_errors}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(NOT "${got}" STREQUAL "${want}")
        set(failures "${failures}\n  id '${id}', <as-errors> '${as_errors}': '${got}', want '${want}'" PARENT_SCOPE)
    endif()
endfunction()

foreach(id IN ITEMS GNU Clang AppleClang)
    # True and false as if() reads them, in any case, and numbers.
    foreach(value IN ITEMS ON On on YES Yes yes TRUE True true Y y 1 2 -1 0.5 10)
        expect(${id} "${value}" "${five}")
    endforeach()
    foreach(value IN ITEMS OFF Off off NO No no FALSE False false N n 0 IGNORE ignore NOTFOUND foo-NOTFOUND -NOTFOUND "")
        expect(${id} "${value}" "${four}")
    endforeach()
    # A value that is no false constant is true, as a project's own if(<option>) reads it, so that the list and the project agree on
    # it; if() given the value itself as its condition would read each of these as false.
    foreach(value IN ITEMS 00 0.0 foo "OFF ")
        expect(${id} "${value}" "${five}")
    endforeach()
endforeach()

# Every other id gets an empty list, with the option true and false. CMake's ids for other compilers, those built on Clang among
# them; then near misses of the three: in another case, with a space before or after, inside a longer word, and NOTFOUND, which
# if() reads as false.
foreach(id IN ITEMS MSVC Intel IntelLLVM NVHPC NVIDIA PGI XL Cray LCC ARMClang FujitsuClang TIClang XLClang IBMClang CrayClang
                    gnu GNUX clang CLANG appleclang "Apple Clang" "GNU Clang" " GNU" "Clang " AppleClang2 NOTFOUND)
    expect("${id}" ON "")
    expect("${id}" OFF "")
endforeach()

# ── the child cases ──────────────────────────────────────────────────────────
# The script of a call: @CALL@ is the call, as CMake source, and MODULE and OUT come from its command line. flags, the <out> of the
# calls that have one, holds a value before the call, so that a call that must empty it is seen to. Each variable that the script
# sees is copied to before_<name> just before the call, and after it the script writes flags and the names of the variables that the
# call set, changed or removed. The comparison matches no regular expression, which would set CMAKE_MATCH_COUNT and the
# CMAKE_MATCH_<n> as it reads them.
set(call_script [=[
cmake_minimum_required(VERSION 4.0)
include("${MODULE}")
set(flags -fearlier)
get_cmake_property(before_names VARIABLES)
foreach(name IN LISTS before_names)
    set("before_${name}" "${${name}}")
endforeach()
@CALL@
file(WRITE "${OUT}/flags" "${flags}")
get_cmake_property(after_names VARIABLES)
set(changed "")
foreach(name IN LISTS before_names after_names)
    string(FIND "${name}" "before_" at)
    if(NOT at EQUAL 0 AND (NOT DEFINED "before_${name}" OR NOT DEFINED "${name}"
                           OR NOT "${${name}}" STREQUAL "${before_${name}}"))
        list(APPEND changed "${name}")
    endif()
endforeach()
list(REMOVE_DUPLICATES changed)
file(WRITE "${OUT}/changed" "${changed}")
]=])

# run_call(<call>): writes and runs the script of a call. Sets r_rc, its exit status; r_text, its output and error output with each
# run of white space as one space; r_went_on, whether it went on past the call; r_flags, flags as it wrote it; and r_changed, the
# variables that the call set, changed or removed.
function(run_call call)
    math(EXPR n "${cases} + 1")
    set(dir "${scratch}/case-${n}")
    string(REPLACE "@CALL@" "${call}" text "${call_script}")
    file(WRITE "${dir}/case.cmake" "${text}")
    execute_process(COMMAND "${CMAKE_COMMAND}" "-DMODULE=${module}" "-DOUT=${dir}" -P "${dir}/case.cmake"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " flat "${out} ${err}")
    set(went_on FALSE)
    set(flags "")
    set(changed "")
    if(EXISTS "${dir}/flags")
        set(went_on TRUE)
        file(READ "${dir}/flags" flags)
    endif()
    if(EXISTS "${dir}/changed")
        file(READ "${dir}/changed" changed)
    endif()
    set(r_rc "${rc}" PARENT_SCOPE)
    set(r_text "${flat}" PARENT_SCOPE)
    set(r_went_on ${went_on} PARENT_SCOPE)
    set(r_flags "${flags}" PARENT_SCOPE)
    set(r_changed "${changed}" PARENT_SCOPE)
endfunction()

# refused(<label> <call> <needle>...): the call stops the script, which goes no further, and the refusal says each needle. The
# arguments are read with PARSE_ARGV, so that a needle that holds a semicolon is one needle.
function(refused label call)
    cmake_parse_arguments(PARSE_ARGV 2 arg "" "" "")
    run_call("${call}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(r_rc EQUAL 0)
        string(APPEND failures "\n  ${label}: passed, with flags '${r_flags}', want a refusal")
    else()
        if(r_went_on)
            string(APPEND failures "\n  ${label}: the script went on past the call, which must stop it: ${r_text}")
        endif()
        foreach(needle IN LISTS arg_UNPARSED_ARGUMENTS)
            string(FIND "${r_text}" "${needle}" at)
            if(at EQUAL -1)
                string(APPEND failures "\n  ${label}: the refusal does not say '${needle}': ${r_text}")
            endif()
        endforeach()
    endif()
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

# sets_out_alone(<label> <call> <want>): the call passes, sets flags to <want>, and sets, changes or removes no other variable.
function(sets_out_alone label call want)
    run_call("${call}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(NOT r_rc EQUAL 0 OR NOT r_went_on)
        string(APPEND failures "\n  ${label}: stopped at the call, want it to go on: ${r_text}")
    else()
        if(NOT "${r_flags}" STREQUAL "${want}")
            string(APPEND failures "\n  ${label}: flags is '${r_flags}', want '${want}'")
        endif()
        if(NOT "${r_changed}" STREQUAL "flags")
            string(APPEND failures "\n  ${label}: the call set, changed or removed '${r_changed}', want only flags")
        endif()
    endif()
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

# ── the calls ────────────────────────────────────────────────────────────────
set(form "build_tools_get_warning_flags(<out> <compiler-id> <as-errors>)")
set(prefix "build_tools_get_warning_flags:")
# count(<out> <n>): sets <out> to the whole refusal of a call with <n> arguments, fewer than three.
function(count out n)
    string(CONCAT text "${prefix} takes three arguments, and was given ${n}; the call is ${form}, with the id and <as-errors> "
                       "quoted, so that an empty one is an argument")
    set(${out} "${text}" PARENT_SCOPE)
endfunction()

count(want 0)
refused("no argument" "build_tools_get_warning_flags()" "${want}")
count(want 1)
refused("one argument" "build_tools_get_warning_flags(flags)" "${want}")
count(want 2)
refused("two arguments" "build_tools_get_warning_flags(flags GNU)" "${want}")
# An empty value, unquoted, is no argument, and leaves two.
refused("an unquoted empty id" [[build_tools_get_warning_flags(flags ${EXAMPLE_ID} ON)]] "${want}")
refused("an unquoted empty <as-errors>" [[build_tools_get_warning_flags(flags GNU ${EXAMPLE_WARNINGS_AS_ERRORS})]] "${want}")

refused("a fourth argument" "build_tools_get_warning_flags(flags GNU ON EXTRA)"
        "${prefix} unknown argument 'EXTRA'; the call is ${form}")
refused("a fourth and a fifth argument" "build_tools_get_warning_flags(flags GNU ON A B)"
        "${prefix} unknown argument 'A' 'B'; the call is ${form}")
refused("an empty fourth argument" [[build_tools_get_warning_flags(flags GNU ON "")]]
        "${prefix} unknown argument ''; the call is ${form}")
refused("a fourth argument that holds a semicolon" [[build_tools_get_warning_flags(flags GNU ON "A;B")]]
        "${prefix} unknown argument 'A;B'; the call is ${form}")

set(empty_out "${prefix} <out> is empty; it names the variable that gets the list: ${form}")
refused("an empty <out>" [[build_tools_get_warning_flags("" GNU ON)]] "${empty_out}")
string(CONCAT empty_id "${prefix} <compiler-id> is empty, and names no compiler; pass CMAKE_CXX_COMPILER_ID once project() has "
                       "enabled CXX and identified the compiler: ${form}")
refused("an empty id, <as-errors> true" [[build_tools_get_warning_flags(flags "" ON)]] "${empty_id}")
refused("an empty id, <as-errors> false" [[build_tools_get_warning_flags(flags "" OFF)]] "${empty_id}")
refused("an empty id and an empty <as-errors>" [[build_tools_get_warning_flags(flags "" "")]] "${empty_id}")

# ── what a call sets ─────────────────────────────────────────────────────────
sets_out_alone("the list, over the value that <out> had" [[build_tools_get_warning_flags(flags AppleClang "ON")]] "${five}")
sets_out_alone("the list without -Werror, over the value that <out> had" [[build_tools_get_warning_flags(flags GNU "OFF")]]
               "${four}")
sets_out_alone("an empty list, over the value that <out> had" [[build_tools_get_warning_flags(flags MSVC "ON")]] "")

# ── what an include does ─────────────────────────────────────────────────────
# The script copies each variable that it sees to before_<name> before the include, and after it writes the names of those that the
# include set, changed or removed, the CMAKE_MATCH_ ones aside, which the guard's file(STRINGS) resets, and whether the function is
# defined.
math(EXPR cases "${cases} + 1")
set(dir "${scratch}/include")
file(WRITE "${dir}/case.cmake" [=[
cmake_minimum_required(VERSION 4.0)
get_cmake_property(before_names VARIABLES)
foreach(name IN LISTS before_names)
    set("before_${name}" "${${name}}")
endforeach()
include("${MODULE}")
get_cmake_property(after_names VARIABLES)
set(changed "")
foreach(name IN LISTS before_names after_names)
    string(FIND "${name}" "before_" at)
    string(FIND "${name}" "CMAKE_MATCH_" match_at)
    if(NOT at EQUAL 0 AND NOT match_at EQUAL 0 AND (NOT DEFINED "before_${name}" OR NOT DEFINED "${name}"
                                                     OR NOT "${${name}}" STREQUAL "${before_${name}}"))
        list(APPEND changed "${name}")
    endif()
endforeach()
list(REMOVE_DUPLICATES changed)
set(defined FALSE)
if(COMMAND build_tools_get_warning_flags)
    set(defined TRUE)
endif()
file(WRITE "${OUT}/changed" "${changed}")
file(WRITE "${OUT}/defined" "${defined}")
]=])
execute_process(COMMAND "${CMAKE_COMMAND}" "-DMODULE=${module}" "-DOUT=${dir}" -P "${dir}/case.cmake"
    RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
string(REGEX REPLACE "[ \t\r\n]+" " " flat "${out} ${err}")
string(STRIP "${flat}" flat)
set(label "an include of the module")
if(NOT rc EQUAL 0 OR NOT EXISTS "${dir}/defined")
    string(APPEND failures "\n  ${label}: it stopped the script: ${flat}")
else()
    file(READ "${dir}/changed" changed)
    file(READ "${dir}/defined" defined)
    if(NOT defined)
        string(APPEND failures "\n  ${label}: build_tools_get_warning_flags is not defined after it")
    endif()
    if(NOT "${changed}" STREQUAL "")
        string(APPEND failures "\n  ${label}: it set, changed or removed '${changed}', want nothing")
    endif()
    if(NOT "${flat}" STREQUAL "")
        string(APPEND failures "\n  ${label}: it printed '${flat}', want nothing")
    endif()
endif()

# ── the header's example ─────────────────────────────────────────────────────
# The example is the run of lines that the header indents by five spaces and that ends it, just before the module's first command.
# The stub's root is the example after project(), then lines that write, to the directory that EXAMPLE_REPORT names, the id of the
# compiler that the configure found and the compile options of the target of each of the two directories that the example names.
# The list that each must get is worked out here, not by the module.
file(READ "${module}" module_text)
if(NOT module_text MATCHES "\n((#     [^\n]*\n)+)\n[^#\n]")
    math(EXPR cases "${cases} + 1")
    string(APPEND failures "\n  the header's example: the module's header does not end with one, a run of lines indented by five "
                           "spaces")
else()
    string(REGEX REPLACE "(^|\n)#     " "\\1" example "${CMAKE_MATCH_1}")
    set(example_dir "${scratch}/example")
    file(COPY "${SOURCE_DIR}/VERSION" "${SOURCE_DIR}/modules" DESTINATION "${example_dir}/cmake/shared")
    file(WRITE "${example_dir}/src/CMakeLists.txt" "add_library(example_lib STATIC lib.cpp)\n")
    file(WRITE "${example_dir}/src/lib.cpp" "int example_lib() { return 0; }\n")
    file(WRITE "${example_dir}/tests/CMakeLists.txt" "add_executable(example_test test.cpp)\n")
    file(WRITE "${example_dir}/tests/test.cpp" "int main() { return 0; }\n")
    string(CONCAT report
        "get_property(src_options TARGET example_lib PROPERTY COMPILE_OPTIONS)\n"
        "get_property(tests_options TARGET example_test PROPERTY COMPILE_OPTIONS)\n"
        "file(WRITE \"\${EXAMPLE_REPORT}/id\" \"\${CMAKE_CXX_COMPILER_ID}\")\n"
        "file(WRITE \"\${EXAMPLE_REPORT}/src\" \"\${src_options}\")\n"
        "file(WRITE \"\${EXAMPLE_REPORT}/tests\" \"\${tests_options}\")\n")
    file(WRITE "${example_dir}/CMakeLists.txt"
        "cmake_minimum_required(VERSION 4.0)\nproject(example LANGUAGES CXX)\n${example}${report}")
    # The first configure takes the option's default; the second sets it off in the same tree. Each writes its own report.
    foreach(run IN ITEMS default off)
        math(EXPR cases "${cases} + 1")
        set(label "the header's example, MY_WARNINGS_AS_ERRORS ${run}")
        set(reported "${example_dir}/report-${run}")
        set(arguments "")
        if(run STREQUAL "off")
            set(arguments -DMY_WARNINGS_AS_ERRORS=OFF)
        endif()
        execute_process(COMMAND "${CMAKE_COMMAND}" -S "${example_dir}" -B "${example_dir}/tree" -G "${GENERATOR}"
                                "-DCMAKE_CXX_COMPILER=${CXX}" "-DEXAMPLE_REPORT=${reported}" -Werror=author -Werror=deprecated
                                ${arguments}
            RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
        if(NOT rc EQUAL 0 OR NOT EXISTS "${reported}/tests")
            string(REGEX REPLACE "[ \t\r\n]+" " " flat "${out} ${err}")
            string(APPEND failures "\n  ${label}: a project whose root it is does not configure: ${flat}")
            break()
        endif()
        file(READ "${reported}/id" id)
        set(want "")
        if(id STREQUAL "GNU" OR id STREQUAL "Clang" OR id STREQUAL "AppleClang")
            set(want "${five}")
            if(run STREQUAL "off")
                set(want "${four}")
            endif()
        endif()
        foreach(directory IN ITEMS src tests)
            file(READ "${reported}/${directory}" got)
            if(NOT "${got}" STREQUAL "${want}")
                string(APPEND failures "\n  ${label}: the target of ${directory} has the compile options '${got}', want '${want}' "
                                       "for the compiler id '${id}'")
            endif()
        endforeach()
    endforeach()
endif()

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_warnings failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_warnings: ok (${cases} cases)")
