# check_sanitizer_canary_fixtures.cmake — test_sanitizer_canary: checks/check_sanitizer_canary.cmake accepts a canary that stops with
# the sanitizer's report, and refuses every other outcome and a canary that it cannot start, saying which.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_sanitizer_canary_fixtures.cmake
#
# It writes stand-ins for a canary, sh scripts that leave a mark, print and exit, under a new directory below SCRATCH_DIR each run,
# and runs SOURCE_DIR/checks/check_sanitizer_canary.cmake on each as a child, from that directory, as a project's ctest runs it, with
# the header of an AddressSanitizer report as EXPECT where a case does not say otherwise. The mark is a file that each stand-in writes
# before anything else, so a case sees whether the check ran the canary. It needs no sanitizer, no compiler and no network, so the
# check is held in every tree, and not only in one whose canaries run.
#
# What it holds:
#
#   - accepts, after running the canary, saying that it stopped with a report: the report on standard error, after a line on standard
#     output and the separator line that a sanitizer prints before its report, and an exit of 1; the report on standard output; a
#     stop by a signal; and an EXPECT that matches the report as a regular expression, and not as text;
#   - refuses, after running the canary, naming the reason and showing the output: the report and exit 0, which names the option that
#     makes UBSan stop; no report and exit 0, which names the runtime option that switches the leak detector off; a stop with no
#     report, by an exit and by a signal; and a stop with another sanitizer's report;
#   - the usage, refused before the canary is run, naming the parameter and the usage: no arguments, which names both; an empty
#     CANARY, one that is not a full path, one that does not exist, which says to build the tree, a directory and a file that is not
#     executable; no EXPECT and an empty EXPECT, with a canary that stops with the report; and an EXPECT that matches an empty output,
#     with a canary that stops with none.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the script and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_sanitizer_canary_fixtures.cmake")
    endif()
endforeach()
set(script "${SOURCE_DIR}/checks/check_sanitizer_canary.cmake")
if(NOT EXISTS "${script}")
    message(FATAL_ERROR "test_sanitizer_canary: ${script} does not exist")
endif()
if(NOT EXISTS /bin/sh)
    message(FATAL_ERROR "test_sanitizer_canary: this host has no /bin/sh, and the stand-ins for a canary are sh scripts")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${SCRATCH_DIR}/run-${suffix}")
file(MAKE_DIRECTORY "${scratch}")
set(failures "")
set(cases 0)

set(header "AddressSanitizer: heap-use-after-free")
set(separator "=================================================================")
set(report "==4242==ERROR: AddressSanitizer: heap-use-after-free on address 0x602000000010")
set(other_report "WARNING: ThreadSanitizer: data race (pid=4242)")
set(crash "Segmentation fault")
set(usage "usage: cmake -DCANARY=<program> -DEXPECT=<regex> -P check_sanitizer_canary.cmake")
set(mark "${scratch}/canary-ran")

# stand_in(<name> <end> [<stream> <line>]...): the sh script <scratch>/<name>.sh, which leaves the mark, then prints each <line> and a
# line break on its <stream>, 1 for standard output and 2 for standard error, in order, and then runs <end>: an exit, or a signal that
# it sends itself. Sets <name> to its path.
function(stand_in name end)
    set(path "${scratch}/${name}.sh")
    set(text "#!/bin/sh\n: > '${mark}'\n")
    set(rest "${ARGN}")
    while(NOT "${rest}" STREQUAL "")
        list(POP_FRONT rest stream line)
        string(APPEND text "printf '%s\\n' '${line}' >&${stream}\n")
    endwhile()
    file(WRITE "${path}" "${text}${end}\n")
    file(CHMOD "${path}" PERMISSIONS OWNER_READ OWNER_WRITE OWNER_EXECUTE)
    set(${name} "${path}" PARENT_SCOPE)
endfunction()

stand_in(stops          "exit 1"        1 "canary: start" 2 "${separator}" 2 "${report}")
stand_in(stops_stdout   "exit 1"        1 "${report}")
stand_in(stops_signal   "kill -TERM $$" 2 "${report}")
stand_in(exits          "exit 0"        2 "${report}")
stand_in(exits_quiet    "exit 0"        1 "canary: done")
stand_in(crashes        "exit 3"        2 "${crash}")
stand_in(crashes_signal "kill -TERM $$" 2 "${crash}")
stand_in(stops_other    "exit 1"        2 "${other_report}")
# The stand-in that stops with the report, as a file that may not be executed.
stand_in(not_executable "exit 1"        2 "${report}")
file(CHMOD "${not_executable}" PERMISSIONS OWNER_READ OWNER_WRITE)

# run_case(<label> <want> <needles> [<arguments>...]): runs the script from <scratch> with <arguments>, each passed as one, and
# requires <want>: PASS, an exit of 0 after the canary ran; FAIL, a refusal after it ran; or USAGE, a refusal before it ran, which the
# absence of the mark shows. The output must say each of <needles>, a list. The output and the error output are read as one, with each
# run of white space as one space, as CMake wraps the lines of an error.
function(run_case label want needles)
    set(arguments "")
    if(ARGC GREATER 3)
        math(EXPR last "${ARGC} - 1")
        foreach(i RANGE 3 ${last})
            string(REPLACE ";" "\\;" argument "${ARGV${i}}")
            list(APPEND arguments "${argument}")
        endforeach()
    endif()
    file(REMOVE "${mark}")
    execute_process(COMMAND "${CMAKE_COMMAND}" ${arguments} -P "${script}" WORKING_DIRECTORY "${scratch}"
                    RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(want STREQUAL "PASS" AND NOT rc EQUAL 0)
        string(APPEND failures "\n  ${label}: refused (${rc}), want a pass: ${text}")
    elseif(NOT want STREQUAL "PASS" AND rc EQUAL 0)
        string(APPEND failures "\n  ${label}: passed, want a refusal: ${text}")
    endif()
    if(want STREQUAL "USAGE" AND EXISTS "${mark}")
        string(APPEND failures "\n  ${label}: the check ran the canary, want the refusal before it runs it: ${text}")
    elseif(NOT want STREQUAL "USAGE" AND NOT EXISTS "${mark}")
        string(APPEND failures "\n  ${label}: the check did not run the canary: ${text}")
    endif()
    foreach(needle IN LISTS needles)
        string(FIND "${text}" "${needle}" at)
        if(at EQUAL -1)
            string(APPEND failures "\n  ${label}: the output does not say '${needle}': ${text}")
        endif()
    endforeach()
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

# ── accepts ──────────────────────────────────────────────────────────────────
set(stopped "stopped (1) with a report matching '${header}'")
run_case("a stop with the report after other output" PASS "${stopped}" "-DCANARY=${stops}" "-DEXPECT=${header}")
run_case("a stop with the report on standard output" PASS "${stopped}" "-DCANARY=${stops_stdout}" "-DEXPECT=${header}")
# The status of a stop by a signal is CMake's text for the signal, not a number: the needles are what is around it.
run_case("a stop by a signal" PASS "stopped (;) with a report matching '${header}'"
         "-DCANARY=${stops_signal}" "-DEXPECT=${header}")
set(regex "(Address|Thread)Sanitizer: heap-use-after-free on address 0x[0-9a-f]+")
run_case("an EXPECT that matches as a regular expression" PASS "stopped (1) with a report matching '${regex}'"
         "-DCANARY=${stops}" "-DEXPECT=${regex}")

# ── refuses ──────────────────────────────────────────────────────────────────
run_case("the report and exit 0" FAIL
         "printed the sanitizer's report and exited 0;UBSan needs -fno-sanitize-recover=undefined;${report}"
         "-DCANARY=${exits}" "-DEXPECT=${header}")
run_case("no report and exit 0" FAIL "exited 0 with no report: the sanitizer caught nothing;canary: done"
         "-DCANARY=${exits_quiet}" "-DEXPECT=${header}")
run_case("no report and exit 0 names the runtime option that switches a sanitizer off" FAIL "ASAN_OPTIONS=detect_leaks=0"
         "-DCANARY=${exits_quiet}" "-DEXPECT=${header}")
run_case("a stop with no report" FAIL
         "stopped (3) but its output has no match for '${header}';died of something other than the sanitizer;${crash}"
         "-DCANARY=${crashes}" "-DEXPECT=${header}")
run_case("a stop by a signal with no report" FAIL
         "stopped (;) but its output has no match for '${header}';died of something other than the sanitizer;${crash}"
         "-DCANARY=${crashes_signal}" "-DEXPECT=${header}")
run_case("a stop with another sanitizer's report" FAIL "died of something other than the sanitizer;${other_report}"
         "-DCANARY=${stops_other}" "-DEXPECT=${header}")

# ── the usage ────────────────────────────────────────────────────────────────
run_case("no arguments" USAGE "CANARY is not set;EXPECT is not set;${usage}")
run_case("an empty CANARY" USAGE "CANARY is empty;${usage}" "-DCANARY=" "-DEXPECT=${header}")
# The check runs from the scratch directory, where ./stops.sh is the stand-in that stops with the report.
run_case("a CANARY that is not a full path" USAGE "CANARY is './stops.sh', which is not a full path;${usage}"
         "-DCANARY=./stops.sh" "-DEXPECT=${header}")
run_case("a CANARY that does not exist" USAGE
         "CANARY is '${scratch}/missing.sh', which does not exist: build the tree first;${usage}"
         "-DCANARY=${scratch}/missing.sh" "-DEXPECT=${header}")
run_case("a CANARY that is a directory" USAGE "CANARY is '${scratch}', which is a directory, not a program;${usage}"
         "-DCANARY=${scratch}" "-DEXPECT=${header}")
run_case("a CANARY that is not executable" USAGE "CANARY is '${not_executable}', which is not executable;${usage}"
         "-DCANARY=${not_executable}" "-DEXPECT=${header}")
run_case("no EXPECT" USAGE "EXPECT is not set;${usage}" "-DCANARY=${stops}")
run_case("an empty EXPECT" USAGE "EXPECT is empty;${usage}" "-DCANARY=${stops}" "-DEXPECT=")
run_case("an EXPECT that matches an empty output" USAGE "EXPECT is '(${header})?', which matches an empty output;${usage}"
         "-DCANARY=${crashes}" "-DEXPECT=(${header})?")

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_sanitizer_canary: some of ${cases} cases failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_sanitizer_canary: ok (${cases} cases)")
