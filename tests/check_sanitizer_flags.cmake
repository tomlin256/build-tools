# check_sanitizer_flags.cmake — test_sanitizer_flags: build_tools_get_sanitizer_flags() (modules/build_tools_sanitizers.cmake) gives
# each sanitizer mode its compile and link options, in their order, and refuses any other mode, a call without OPTION_NAME and a
# name, and an argument that it does not know, saying what is wrong.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_sanitizer_flags.cmake
#
# A refusal is a FATAL_ERROR, which ends the process that meets it, so each case is a script of its own, written under SCRATCH_DIR
# and run as a child cmake -P: it includes SOURCE_DIR's module, as a project does, gives the two variables that its call names values
# of their own, makes the call, and then writes the two variables to files that this reads. A list is compared as a string, so that
# the order of its options counts as well as their presence. A refusal's output is read with each run of white space as one space,
# since CMake wraps a long message.
#
# What it holds:
#
#   - the table: "" and OFF set both variables to empty lists, over the values they had, and asan and tsan set them to their compile
#     and link options, exactly and in order;
#   - the modes: thirteen near misses and plausible wrong guesses, a mode in another case among them, are each refused, and the
#     script goes no further than the call; the refusal says <name>='<mode>' is not a sanitizer mode. Use one of: OFF, asan, tsan.
#   - the call: no OPTION_NAME, with each mode of the table, an empty name and OPTION_NAME with no name are refused, naming
#     OPTION_NAME and the call's form; an argument that the function does not know, after the name, before OPTION_NAME, empty, or
#     the name that an unquoted empty mode leaves over, is refused, naming it.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the module and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_sanitizer_flags.cmake")
    endif()
endforeach()
set(module "${SOURCE_DIR}/modules/build_tools_sanitizers.cmake")
if(NOT EXISTS "${module}")
    message(FATAL_ERROR "test_sanitizer_flags: ${module} does not exist")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${SCRATCH_DIR}/run-${suffix}")
set(failures "")
set(cases 0)

# The script of a case: @ARGUMENTS@ is its call's arguments, as CMake source, and MODULE and OUT come from its command line. The
# variables have values before the call, so that a mode which must empty them is seen to.
set(case_script [=[
cmake_minimum_required(VERSION 4.0)
include("${MODULE}")
set(sanitize_compile -fearlier-compile)
set(sanitize_link -fearlier-link)
build_tools_get_sanitizer_flags(@ARGUMENTS@)
file(WRITE "${OUT}/compile" "${sanitize_compile}")
file(WRITE "${OUT}/link" "${sanitize_link}")
]=])

# run_call(<arguments>): writes and runs the script of a case whose call is build_tools_get_sanitizer_flags(<arguments>). Sets r_rc,
# its exit status; r_text, its output and error output with each run of white space as one space; r_wrote, whether it went on past
# the call; and r_compile and r_link, the two variables as it wrote them.
function(run_call arguments)
    math(EXPR n "${cases} + 1")
    set(dir "${scratch}/case-${n}")
    string(REPLACE "@ARGUMENTS@" "${arguments}" text "${case_script}")
    file(WRITE "${dir}/case.cmake" "${text}")
    execute_process(COMMAND "${CMAKE_COMMAND}" "-DMODULE=${module}" "-DOUT=${dir}" -P "${dir}/case.cmake"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " flat "${out} ${err}")
    set(wrote FALSE)
    set(compile "")
    set(link "")
    if(EXISTS "${dir}/compile")
        set(wrote TRUE)
        file(READ "${dir}/compile" compile)
    endif()
    if(EXISTS "${dir}/link")
        file(READ "${dir}/link" link)
    endif()
    set(r_rc "${rc}" PARENT_SCOPE)
    set(r_text "${flat}" PARENT_SCOPE)
    set(r_wrote ${wrote} PARENT_SCOPE)
    set(r_compile "${compile}" PARENT_SCOPE)
    set(r_link "${link}" PARENT_SCOPE)
endfunction()

# accepted(<mode> <compile> <link>): the call with the mode, quoted, and a name passes and sets exactly these lists.
function(accepted mode want_compile want_link)
    run_call("sanitize_compile sanitize_link \"${mode}\" OPTION_NAME EXAMPLE_SANITIZE")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(NOT r_rc EQUAL 0 OR NOT r_wrote)
        string(APPEND failures "\n  '${mode}': refused, want its options: ${r_text}")
    else()
        if(NOT "${r_compile}" STREQUAL "${want_compile}")
            string(APPEND failures "\n  '${mode}': compile options '${r_compile}', want '${want_compile}'")
        endif()
        if(NOT "${r_link}" STREQUAL "${want_link}")
            string(APPEND failures "\n  '${mode}': link options '${r_link}', want '${want_link}'")
        endif()
    endif()
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

# refused(<label> <arguments> <needle>...): the call build_tools_get_sanitizer_flags(<arguments>) stops the script, and the refusal
# says each needle.
function(refused label arguments)
    run_call("${arguments}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(r_rc EQUAL 0)
        string(APPEND failures "\n  ${label}: passed, with compile options '${r_compile}' and link options '${r_link}', "
                               "want a refusal")
    else()
        if(r_wrote)
            string(APPEND failures "\n  ${label}: the script went on past the call, which must stop it: ${r_text}")
        endif()
        foreach(needle IN LISTS ARGN)
            string(FIND "${r_text}" "${needle}" at)
            if(at EQUAL -1)
                string(APPEND failures "\n  ${label}: the refusal does not say '${needle}': ${r_text}")
            endif()
        endforeach()
    endif()
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

# ── the table ────────────────────────────────────────────────────────────────
accepted("" "" "")
accepted(OFF "" "")
accepted(asan "-fsanitize=address,undefined;-fno-omit-frame-pointer;-fno-sanitize-recover=undefined" "-fsanitize=address,undefined")
accepted(tsan "-fsanitize=thread;-fno-omit-frame-pointer" "-fsanitize=thread")

# ── the modes ────────────────────────────────────────────────────────────────
# Near misses and plausible wrong guesses. None may quietly mean no sanitizer, or a sanitizer that it does not name: a mode is
# matched exactly, in its case.
foreach(mode IN ITEMS address ASAN Asan thread TSAN msan adress ON off asan,tsan -fsanitize=address ubsan lsan)
    refused("'${mode}'" "sanitize_compile sanitize_link \"${mode}\" OPTION_NAME EXAMPLE_SANITIZE"
            "EXAMPLE_SANITIZE='${mode}' is not a sanitizer mode. Use one of: OFF, asan, tsan.")
endforeach()

# ── the call ─────────────────────────────────────────────────────────────────
set(form "build_tools_get_sanitizer_flags(<compile-out> <link-out> <mode> OPTION_NAME <name>)")
set(needs "build_tools_get_sanitizer_flags: needs OPTION_NAME <name>")
foreach(mode IN ITEMS "" OFF asan tsan)
    refused("no OPTION_NAME, '${mode}'" "sanitize_compile sanitize_link \"${mode}\"" "${needs}" "${form}")
endforeach()
refused("an empty name" [[sanitize_compile sanitize_link "OFF" OPTION_NAME ""]] "${needs}" "${form}")
refused("OPTION_NAME with no name" [[sanitize_compile sanitize_link "OFF" OPTION_NAME]] "${needs}" "${form}")

set(unknown "build_tools_get_sanitizer_flags: unknown argument")
refused("an argument after the name" [[sanitize_compile sanitize_link "asan" OPTION_NAME EXAMPLE_SANITIZE EXTRA]]
        "${unknown} 'EXTRA'" "${form}")
refused("an argument before OPTION_NAME" [[sanitize_compile sanitize_link "OFF" EXTRA OPTION_NAME EXAMPLE_SANITIZE]]
        "${unknown} 'EXTRA'" "${form}")
refused("an empty argument" [[sanitize_compile sanitize_link "asan" OPTION_NAME EXAMPLE_SANITIZE ""]] "${unknown} ''" "${form}")
# An empty mode, unquoted, is no argument: OPTION_NAME is taken for the mode, and the name is left over.
refused("an unquoted empty mode" [[sanitize_compile sanitize_link OPTION_NAME EXAMPLE_SANITIZE]]
        "${unknown} 'EXAMPLE_SANITIZE'" "${form}, with the mode quoted")

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_sanitizer_flags failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_sanitizer_flags: ok (${cases} cases)")
