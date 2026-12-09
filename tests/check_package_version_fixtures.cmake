# check_package_version_fixtures.cmake — test_package_version: checks/check_package_version.cmake accepts the version files that
# write_basic_package_version_file writes for SameMajorVersion and refuses the others, naming each request that a file answers wrongly.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_package_version_fixtures.cmake
#
# It writes version files under SCRATCH_DIR with write_basic_package_version_file, as a project's configure writes the one it installs,
# and runs SOURCE_DIR/checks/check_package_version.cmake over them.
#
# What it holds:
#
#   - accepts: SameMajorVersion files for 1.4.0 and 5.0.1, with and without ARCH_INDEPENDENT, for 0.4.2, which has no major release
#     before it, and for 1.4.0 written by hand to read the request's numbers, pass, and so do they with REFUSED, whose empty entries
#     are skipped; a SameMinorVersion file for 1.0.3, which accepts a request for 1 (minor 0, as find_package gives it), passes too;
#     each pass names exactly the requests of the table derived from the version, then those of REFUSED, each once;
#   - rejects: AnyNewerVersion files, SameMinorVersion files for 1.4.0, and for 1.0.3 asked as 1.1.0, ExactVersion files,
#     SameMajorVersion files for another version, and a REFUSED request that the file accepts, are refused; each refusal names the
#     file, and exactly the requests that the file answers wrongly, in order;
#   - the usage: a missing or empty VERSION_FILE or PROJECT_VERSION, a PROJECT_VERSION that is not major.minor.patch, a VERSION_FILE
#     that is not there or is a directory, and a REFUSED entry that is not a request, are refused, each named, all of them in one run.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the script and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_package_version_fixtures.cmake")
    endif()
endforeach()
set(script "${SOURCE_DIR}/checks/check_package_version.cmake")
if(NOT EXISTS "${script}")
    message(FATAL_ERROR "test_package_version: ${script} does not exist")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(tree "${SCRATCH_DIR}/run-${suffix}")
set(failures "")
set(cases 0)

include(CMakePackageConfigHelpers)

# version_file(<name> <version> <compatibility> [ARCH_INDEPENDENT]): <tree>/<name>/FixtureConfigVersion.cmake, as a configure on a
# 64-bit host writes it. A file without ARCH_INDEPENDENT holds the package's CMAKE_SIZEOF_VOID_P, to compare with a consumer's, and a
# script has none, so this sets it.
function(version_file name version compatibility)
    set(CMAKE_SIZEOF_VOID_P 8)
    write_basic_package_version_file("${tree}/${name}/FixtureConfigVersion.cmake"
        VERSION ${version} COMPATIBILITY ${compatibility} ${ARGN})
endfunction()

version_file(major-1.4.0-arch 1.4.0 SameMajorVersion ARCH_INDEPENDENT)
version_file(major-1.4.0 1.4.0 SameMajorVersion)
version_file(major-5.0.1-arch 5.0.1 SameMajorVersion ARCH_INDEPENDENT)
version_file(major-5.0.1 5.0.1 SameMajorVersion)
version_file(major-0.4.2 0.4.2 SameMajorVersion)
version_file(any-newer-1.4.0 1.4.0 AnyNewerVersion)
version_file(any-newer-5.0.1 5.0.1 AnyNewerVersion)
version_file(same-minor-1.4.0 1.4.0 SameMinorVersion)
version_file(same-minor-1.0.3 1.0.3 SameMinorVersion)
# ExactVersion is the exact mode that every CMake from 4.0 knows; from 4.4 it is SamePatchVersion by another name.
version_file(exact-1.4.0 1.4.0 ExactVersion)
version_file(exact-5.0.1 5.0.1 ExactVersion)
version_file(major-1.3.0 1.3.0 SameMajorVersion)
version_file(major-1.4.1 1.4.1 SameMajorVersion)
version_file(major-1.5.0 1.5.0 SameMajorVersion)
version_file(major-2.4.0 2.4.0 SameMajorVersion)
# A SameMajorVersion file for 1.4.0 written by hand, which reads the request's numbers: it accepts a request for 1, and one for 1.4,
# only when a number that the request leaves out is 0, as find_package gives it. No file that CMake writes reads the variable
# PACKAGE_FIND_VERSION_PATCH: an ExactVersion file reads the request's patch from PACKAGE_FIND_VERSION.
file(WRITE "${tree}/hand-1.4.0/FixtureConfigVersion.cmake" [=[
set(PACKAGE_VERSION 1.4.0)
set(PACKAGE_VERSION_COMPATIBLE FALSE)
if(PACKAGE_FIND_VERSION_MAJOR EQUAL 1)
    if(PACKAGE_FIND_VERSION_MINOR LESS 4 OR (PACKAGE_FIND_VERSION_MINOR EQUAL 4 AND PACKAGE_FIND_VERSION_PATCH EQUAL 0))
        set(PACKAGE_VERSION_COMPATIBLE TRUE)
    endif()
endif()
]=])
file(MAKE_DIRECTORY "${tree}/directory")

# run(<arguments>...): the script with those arguments, each passed as one. Sets r_rc; r_text, the output and the error output with
# each run of whitespace as one space; and r_wrong, the requests that a refusal says the file answers wrongly, in order, each as
# "<request> accepted" or "<request> refused".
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
    string(REGEX MATCHALL "a request for [0-9.]+ is (accepted|refused)," lines "${text}")
    set(wrong "")
    foreach(line IN LISTS lines)
        string(REGEX REPLACE "^a request for ([0-9.]+) is ([a-z]+),$" "\\1 \\2" item "${line}")
        list(APPEND wrong "${item}")
    endforeach()
    set(r_rc "${rc}" PARENT_SCOPE)
    set(r_text "${text}" PARENT_SCOPE)
    set(r_wrong "${wrong}" PARENT_SCOPE)
endfunction()

# expect(<label> <outcome> <needles> <arguments>...): the script, run with <arguments>, passes when <outcome> is pass and is refused
# when it is fail, and its output says each of <needles>, a list.
function(expect label outcome needles)
    set(arguments "")
    if(ARGC GREATER 3)
        math(EXPR last "${ARGC} - 1")
        foreach(i RANGE 3 ${last})
            string(REPLACE ";" "\\;" argument "${ARGV${i}}")
            list(APPEND arguments "${argument}")
        endforeach()
    endif()
    run(${arguments})
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(outcome STREQUAL "pass" AND NOT r_rc EQUAL 0)
        string(APPEND failures "\n  ${label}: refused, want a pass: ${r_text}")
    elseif(outcome STREQUAL "fail" AND r_rc EQUAL 0)
        string(APPEND failures "\n  ${label}: passed, want a refusal: ${r_text}")
    else()
        foreach(needle IN LISTS needles)
            string(FIND "${r_text}" "${needle}" at)
            if(at EQUAL -1)
                string(APPEND failures "\n  ${label}: the output does not say '${needle}': ${r_text}")
            endif()
        endforeach()
    endif()
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

# file_of(<out> <name>): the path of <name>'s version file.
function(file_of out name)
    set(${out} "${tree}/${name}/FixtureConfigVersion.cmake" PARENT_SCOPE)
endfunction()

# expect_table(<label> <name> <version> <table> [<refused>]): the script passes over <name>'s file with PROJECT_VERSION=<version> and,
# when given, REFUSED=<refused>, and says that the file accepts and refuses exactly the requests of <table>, the text
# "accepts ... and refuses ..." of its report.
function(expect_table label name version table)
    file_of(file ${name})
    set(refused "")
    if(ARGC GREATER 4)
        string(REPLACE ";" "\\;" refused "-DREFUSED=${ARGV4}")
    endif()
    expect("${label}" pass "package version ${version}: ${file} ${table}, as SameMajorVersion does"
           "-DVERSION_FILE=${file}" "-DPROJECT_VERSION=${version}" ${refused})
    set(cases ${cases} PARENT_SCOPE)
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

# expect_wrong(<label> <name> <version> <wrong> [<refused>]): the script, run as expect_table runs it, refuses the file, naming it and
# SameMajorVersion, and the requests that it says the file answers wrongly are exactly <wrong>, a list of "<request> accepted" and
# "<request> refused", in order.
function(expect_wrong label name version wrong)
    file_of(file ${name})
    set(arguments "-DVERSION_FILE=${file}" "-DPROJECT_VERSION=${version}")
    if(ARGC GREATER 4)
        string(REPLACE ";" "\\;" refused "-DREFUSED=${ARGV4}")
        list(APPEND arguments "${refused}")
    endif()
    run(${arguments})
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(r_rc EQUAL 0)
        string(APPEND failures "\n  ${label}: passed, want a refusal: ${r_text}")
    else()
        if(NOT "${r_wrong}" STREQUAL "${wrong}")
            string(APPEND failures "\n  ${label}: want the requests answered wrongly to be '${wrong}', got '${r_wrong}': ${r_text}")
        endif()
        foreach(needle IN ITEMS "${file} does not answer" "a SameMajorVersion file for version ${version}")
            string(FIND "${r_text}" "${needle}" at)
            if(at EQUAL -1)
                string(APPEND failures "\n  ${label}: the refusal does not say '${needle}': ${r_text}")
            endif()
        endforeach()
    endif()
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

# ── accepts ──────────────────────────────────────────────────────────────────
set(table_1.4.0 "accepts 1, 1.0, 1.4, 1.4.0, 1.3 and refuses 1.5, 1.4.1, 2, 2.0, 0")
set(table_5.0.1 "accepts 5, 5.0, 5.0.1, 5.0.0 and refuses 5.1, 5.0.2, 6, 6.0, 4")
expect_table("SameMajorVersion 1.4.0, ARCH_INDEPENDENT" major-1.4.0-arch 1.4.0 "${table_1.4.0}")
expect_table("SameMajorVersion 1.4.0" major-1.4.0 1.4.0 "${table_1.4.0}")
expect_table("SameMajorVersion 5.0.1, ARCH_INDEPENDENT" major-5.0.1-arch 5.0.1 "${table_5.0.1}")
expect_table("SameMajorVersion 5.0.1" major-5.0.1 5.0.1 "${table_5.0.1}")
expect_table("SameMajorVersion 0.4.2, with no major release before it" major-0.4.2 0.4.2
             "accepts 0, 0.0, 0.4, 0.4.2, 0.4.0, 0.3 and refuses 0.5, 0.4.3, 1, 1.0")
expect_table("SameMajorVersion 1.4.0, written by hand to read the request's numbers" hand-1.4.0 1.4.0 "${table_1.4.0}")
expect_table("SameMinorVersion 1.0.3, which accepts a request for 1 as SameMajorVersion does" same-minor-1.0.3 1.0.3
             "accepts 1, 1.0, 1.0.3, 1.0.0 and refuses 1.1, 1.0.4, 2, 2.0, 0")
expect_table("REFUSED, asked after the table" major-1.4.0-arch 1.4.0 "${table_1.4.0}, 0.3, 0.3.2, 0.9" "0.3;0.3.2;0.9")
expect_table("REFUSED with empty entries and one that the table holds" major-5.0.1 5.0.1 "${table_5.0.1}, 0.5.6, 0.6, 0.6.0, 0.9"
             ";0.5.6;;0.6;0.6.0;6;0.9;")

# ── rejects ──────────────────────────────────────────────────────────────────
expect_wrong("AnyNewerVersion 1.4.0" any-newer-1.4.0 1.4.0 "0 accepted")
expect_wrong("AnyNewerVersion 5.0.1, with REFUSED" any-newer-5.0.1 5.0.1 "4 accepted;0.6 accepted;0.9 accepted" "0.6;0.9")
expect_wrong("SameMinorVersion 1.4.0" same-minor-1.4.0 1.4.0 "1 refused;1.0 refused;1.3 refused")
expect_wrong("SameMinorVersion 1.0.3, asked as 1.1.0" same-minor-1.0.3 1.1.0 "1.1 refused;1.1.0 refused")
expect_wrong("ExactVersion 1.4.0" exact-1.4.0 1.4.0 "1 refused;1.0 refused;1.4 refused;1.3 refused")
expect_wrong("ExactVersion 5.0.1" exact-5.0.1 5.0.1 "5 refused;5.0 refused;5.0.0 refused")
expect_wrong("a file for 1.3.0, asked as 1.4.0" major-1.3.0 1.4.0 "1.4 refused;1.4.0 refused")
expect_wrong("a file for 1.4.1, asked as 1.4.0" major-1.4.1 1.4.0 "1.4.1 accepted")
expect_wrong("a file for 1.5.0, asked as 1.4.0" major-1.5.0 1.4.0 "1.5 accepted;1.4.1 accepted")
expect_wrong("a file for 2.4.0, asked as 1.4.0" major-2.4.0 1.4.0
             "1 refused;1.0 refused;1.4 refused;1.4.0 refused;1.3 refused;2 accepted;2.0 accepted")
expect_wrong("a REFUSED request that the file accepts" major-1.4.0 1.4.0 "1.2 accepted" "0.3;1.2;0.9")

# ── the usage ────────────────────────────────────────────────────────────────
file_of(good major-1.4.0)
file_of(gone gone)
set(usage "usage: cmake -DVERSION_FILE=<file> -DPROJECT_VERSION=<version>")
expect("no VERSION_FILE" fail "VERSION_FILE is not set;${usage}" -DPROJECT_VERSION=1.4.0)
expect("an empty VERSION_FILE" fail "VERSION_FILE is not set;${usage}" "-DVERSION_FILE=" -DPROJECT_VERSION=1.4.0)
expect("no PROJECT_VERSION" fail "PROJECT_VERSION is not set;${usage}" "-DVERSION_FILE=${good}")
expect("an empty PROJECT_VERSION" fail "PROJECT_VERSION is not set;${usage}" "-DVERSION_FILE=${good}" "-DPROJECT_VERSION=")
expect("neither" fail "VERSION_FILE is not set;PROJECT_VERSION is not set" -DREFUSED=0.3)
foreach(bad IN ITEMS 1.4 1.4.0.1 v1.4.0 1.4.0-rc1)
    expect("PROJECT_VERSION ${bad}" fail "PROJECT_VERSION '${bad}' is not major.minor.patch;${usage}"
           "-DVERSION_FILE=${good}" "-DPROJECT_VERSION=${bad}")
endforeach()
expect("a file that is not there" fail "VERSION_FILE ${gone} is not a file;${usage}"
       "-DVERSION_FILE=${gone}" -DPROJECT_VERSION=1.4.0)
expect("a directory" fail "VERSION_FILE ${tree}/directory is not a file" "-DVERSION_FILE=${tree}/directory" -DPROJECT_VERSION=1.4.0)
foreach(bad IN ITEMS 0.x v0.3 0.3.2.1 0..3 .3 -1)
    expect("REFUSED ${bad}" fail "REFUSED names '${bad}', which is not a request;${usage}"
           "-DVERSION_FILE=${good}" -DPROJECT_VERSION=1.4.0 "-DREFUSED=0.3;${bad};0.9")
endforeach()
expect("every problem in one run" fail
       "VERSION_FILE ${gone} is not a file;PROJECT_VERSION '1.4' is not major.minor.patch;REFUSED names 'v0.3';REFUSED names '0.x'"
       "-DVERSION_FILE=${gone}" -DPROJECT_VERSION=1.4 "-DREFUSED=v0.3;0.9;0.x")

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_package_version failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_package_version: ok (${cases} cases)")
