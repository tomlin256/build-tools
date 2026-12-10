# check_sanitizer_canary_fixtures.cmake — test_sanitizer_canary_fixtures: checks/check_sanitizer_canary.cmake accepts a canary that
# stops with the sanitizer's report, and refuses every other outcome, saying which.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_sanitizer_canary_fixtures.cmake
#
# It writes stand-ins for a canary, sh scripts that print and exit, under a new directory below SCRATCH_DIR each run, and runs
# SOURCE_DIR/checks/check_sanitizer_canary.cmake on each as a child, as a project's ctest runs it, with the header of an
# AddressSanitizer report as EXPECT where a case does not say otherwise. It needs no sanitizer, no compiler and no network, so the
# check is held in every tree, and not only in one whose canaries run.
#
# What it holds:
#
#   - accepts, saying that the canary stopped with a report: the report on standard error and an exit of 1; the report on standard
#     output; a stop by a signal; and an EXPECT that matches the report as a regular expression, and not as text;
#   - refuses, naming the reason and showing the output: the report and exit 0, which names the option that makes UBSan stop; no
#     report and exit 0, which names the runtime option that switches the leak detector off; a stop with no report; and a stop with
#     another sanitizer's report;
#   - the usage, each refusal naming the parameter and the usage: no arguments, which names both; an empty CANARY; an empty EXPECT,
#     with a canary that stops with the report; and an EXPECT that matches an empty output, with a canary that stops with none.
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
    message(FATAL_ERROR "test_sanitizer_canary_fixtures: ${script} does not exist")
endif()
if(NOT EXISTS /bin/sh)
    message(FATAL_ERROR "test_sanitizer_canary_fixtures: this host has no /bin/sh, and the stand-ins for a canary are sh scripts")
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
set(report "==4242==ERROR: AddressSanitizer: heap-use-after-free on address 0x602000000010")
set(other_report "WARNING: ThreadSanitizer: data race (pid=4242)")
set(crash "Segmentation fault")
set(usage "usage: cmake -DCANARY=<program> -DEXPECT=<regex> -P check_sanitizer_canary.cmake")

# stand_in(<name> <text> <stream> <end>): the sh script <scratch>/<name>.sh, which prints <text> and a line break on <stream>, 1 for
# standard output and 2 for standard error, and then runs <end>: an exit, or a signal that it sends itself. Sets <name> to its path.
function(stand_in name text stream end)
    set(path "${scratch}/${name}.sh")
    file(WRITE "${path}" "#!/bin/sh\nprintf '%s\\n' '${text}' >&${stream}\n${end}\n")
    file(CHMOD "${path}" PERMISSIONS OWNER_READ OWNER_WRITE OWNER_EXECUTE)
    set(${name} "${path}" PARENT_SCOPE)
endfunction()

stand_in(stops        "${report}"       2 "exit 1")
stand_in(stops_stdout "${report}"       1 "exit 1")
stand_in(stops_signal "${report}"       2 "kill -TERM $$")
stand_in(exits        "${report}"       2 "exit 0")
stand_in(exits_quiet  ""                2 "exit 0")
stand_in(crashes      "${crash}"        2 "exit 3")
stand_in(stops_other  "${other_report}" 2 "exit 1")

# run_case(<label> <want> <needles> [<arguments>...]): runs the script with <arguments>, each passed as one, and requires <want>,
# PASS for an exit of 0 or FAIL for any other, and an output that says each of <needles>, a list. The output and the error output
# are read as one, with each run of white space as one space, as CMake wraps the lines of an error.
function(run_case label want needles)
    set(arguments "")
    if(ARGC GREATER 3)
        math(EXPR last "${ARGC} - 1")
        foreach(i RANGE 3 ${last})
            string(REPLACE ";" "\\;" argument "${ARGV${i}}")
            list(APPEND arguments "${argument}")
        endforeach()
    endif()
    execute_process(COMMAND "${CMAKE_COMMAND}" ${arguments} -P "${script}"
                    RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(want STREQUAL "PASS" AND NOT rc EQUAL 0)
        string(APPEND failures "\n  ${label}: refused (${rc}), want a pass: ${text}")
    elseif(want STREQUAL "FAIL" AND rc EQUAL 0)
        string(APPEND failures "\n  ${label}: passed, want a refusal: ${text}")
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
run_case("a stop with the report" PASS "${stopped}" "-DCANARY=${stops}" "-DEXPECT=${header}")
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
run_case("no report and exit 0" FAIL "exited 0 with no report: the sanitizer caught nothing"
         "-DCANARY=${exits_quiet}" "-DEXPECT=${header}")
run_case("no report and exit 0 names the runtime option that switches a sanitizer off" FAIL "ASAN_OPTIONS=detect_leaks=0"
         "-DCANARY=${exits_quiet}" "-DEXPECT=${header}")
run_case("a stop with no report" FAIL
         "stopped (3) but its output has no match for '${header}';died of something other than the sanitizer;${crash}"
         "-DCANARY=${crashes}" "-DEXPECT=${header}")
run_case("a stop with another sanitizer's report" FAIL "died of something other than the sanitizer;${other_report}"
         "-DCANARY=${stops_other}" "-DEXPECT=${header}")

# ── the usage ────────────────────────────────────────────────────────────────
run_case("no arguments" FAIL "CANARY is not set;EXPECT is not set;${usage}")
run_case("an empty CANARY" FAIL "CANARY is empty;${usage}" "-DCANARY=" "-DEXPECT=${header}")
run_case("an empty EXPECT" FAIL "EXPECT is empty;${usage}" "-DCANARY=${stops}" "-DEXPECT=")
run_case("an EXPECT that matches an empty output" FAIL "EXPECT is '(${header})?', which matches an empty output;${usage}"
         "-DCANARY=${crashes}" "-DEXPECT=(${header})?")

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_sanitizer_canary_fixtures: some of ${cases} cases failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_sanitizer_canary_fixtures: ok (${cases} cases)")
