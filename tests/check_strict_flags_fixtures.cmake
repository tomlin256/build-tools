# check_strict_flags_fixtures.cmake — test_strict_flags: checks/check_strict_flags.cmake accepts files that state
# -Werror=author -Werror=deprecated and refuses the others, naming each.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_strict_flags_fixtures.cmake
#
# It writes a tree under SCRATCH_DIR and runs SOURCE_DIR/checks/check_strict_flags.cmake over it with the files named.
#
# What it holds: files that say the flags, in a workflow and in a document, pass; a file without them, with only one of them, with
# them in the other order or split over two lines, or that also says -Werror=dev, a file that is not there and a directory are
# refused, each named, and a refusal names every wrong file; a missing SOURCE_DIR or FILES is refused, naming it.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the script and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_strict_flags_fixtures.cmake")
    endif()
endforeach()
set(script "${SOURCE_DIR}/checks/check_strict_flags.cmake")
if(NOT EXISTS "${script}")
    message(FATAL_ERROR "test_strict_flags: ${script} does not exist")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(tree "${SCRATCH_DIR}/run-${suffix}")
set(failures "")
set(cases 0)

file(WRITE "${tree}/ci.yml" "      - run: cmake --preset x -Werror=author -Werror=deprecated\n")
file(WRITE "${tree}/README.md" "CI configures with `-Werror=author -Werror=deprecated`.\n")
file(WRITE "${tree}/none.md" "CI configures strictly.\n")
file(WRITE "${tree}/author_only.md" "cmake -Werror=author -S .\n")
file(WRITE "${tree}/swapped.md" "cmake -Werror=deprecated -Werror=author\n")
file(WRITE "${tree}/split.yml" "cmake -Werror=author\n      -Werror=deprecated\n")
file(WRITE "${tree}/stale.yml" "cmake -Werror=author -Werror=deprecated\ncmake -Werror=dev\n")
file(MAKE_DIRECTORY "${tree}/directory")

# run(<arguments>...): the script with those arguments, each passed as one. Sets r_rc and r_text, the output and the error output
# with each run of whitespace as one space.
function(run)
    set(arguments "")
    if(ARGC GREATER 0)
        math(EXPR last "${ARGC} - 1")
        foreach(i RANGE 0 ${last})
            string(REPLACE ";" "\\;" argument "${ARGV${i}}")
            list(APPEND arguments "${argument}")
        endforeach()
    endif()
    execute_process(COMMAND "${CMAKE_COMMAND}" ${arguments} -P "${script}"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
    set(r_rc "${rc}" PARENT_SCOPE)
    set(r_text "${text}" PARENT_SCOPE)
endfunction()

# expect_pass(<label> <arguments>...) and expect_fail(<label> <needles> <arguments>...): <needles> is a list, each of which the
# refusal must say.
function(expect_pass label)
    run(${ARGN})
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(NOT r_rc EQUAL 0)
        set(failures "${failures}\n  ${label}: refused, want a pass: ${r_text}" PARENT_SCOPE)
    endif()
endfunction()
function(expect_fail label needles)
    set(arguments "")
    math(EXPR last "${ARGC} - 1")
    foreach(i RANGE 2 ${last})
        string(REPLACE ";" "\\;" argument "${ARGV${i}}")
        list(APPEND arguments "${argument}")
    endforeach()
    run(${arguments})
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(r_rc EQUAL 0)
        set(failures "${failures}\n  ${label}: passed, want a refusal" PARENT_SCOPE)
        return()
    endif()
    foreach(needle IN LISTS needles)
        string(FIND "${r_text}" "${needle}" at)
        if(at EQUAL -1)
            set(failures "${failures}\n  ${label}: the refusal does not say '${needle}': ${r_text}" PARENT_SCOPE)
        endif()
    endforeach()
endfunction()

set(source "-DSOURCE_DIR=${tree}")
expect_pass("a workflow and a document that say the flags" "${source}" "-DFILES=ci.yml;README.md")
expect_pass("one file" "${source}" "-DFILES=ci.yml")
expect_fail("no flags" "none.md does not say -Werror=author -Werror=deprecated" "${source}" "-DFILES=ci.yml;none.md")
expect_fail("one flag only" "author_only.md does not say" "${source}" "-DFILES=author_only.md")
expect_fail("the other order" "swapped.md does not say" "${source}" "-DFILES=swapped.md")
expect_fail("split over two lines" "split.yml does not say" "${source}" "-DFILES=split.yml")
expect_fail("the deprecated spelling besides" "stale.yml says -Werror=dev" "${source}" "-DFILES=stale.yml")
expect_fail("a file that is not there" "gone.yml cannot be read" "${source}" "-DFILES=ci.yml;gone.yml")
expect_fail("a directory" "directory cannot be read" "${source}" "-DFILES=directory")
expect_fail("every wrong file is named" "none.md does not say;stale.yml says -Werror=dev;gone.yml cannot be read"
            "${source}" "-DFILES=none.md;ci.yml;stale.yml;gone.yml")
expect_fail("no FILES" "FILES is not set" "${source}")
expect_fail("FILES that names no file" "FILES names no file" "${source}" "-DFILES=;")
expect_fail("no SOURCE_DIR" "SOURCE_DIR is not set" "-DFILES=ci.yml")

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_strict_flags failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_strict_flags: ok (${cases} cases)")
