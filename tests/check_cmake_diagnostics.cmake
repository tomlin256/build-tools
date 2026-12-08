# check_cmake_diagnostics.cmake — test_cmake_diagnostics: the strict configure flags, -Werror=author -Werror=deprecated, make a CMake
# author warning, a deprecation and, from CMake 4.5, a non-target directive fail a configure.
#
# Run by ctest as
#
#   cmake -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> -P check_cmake_diagnostics.cmake
#
# A project whose CI configures with those flags has any CMake author or deprecation warning, its own or a dependency's, fail the run.
# A CMake that does not know a -W option ignores it without a word, and a gate that is spelled wrong, or that CMake has changed, still
# passes. So the gate itself is tested, with probe projects that need no network and compile nothing: one that says
# message(AUTHOR_WARNING) or message(DEPRECATION) fails to configure under the flags and warns without them; a clean one configures
# under them with no notice, and under -Werror=dev, the spelling that CMake 4.4 deprecates, with one, which is what gives the clean run
# its meaning. From 4.5, which added the category non-target-directive: add_compile_options fails with CMake Error
# (non-target-directive) under the flags, configures silently without them, and target_compile_options configures under them. Were a
# CMake to stop reporting the category, checks/check_non_target_directives.cmake would hold a rule that nothing enforces.
#
# The categories need CMake 4.4, and the cases of non-target-directive need 4.5: before 4.5 they are skipped, and the status line says
# so. The probes hold the command names as text, so build-tools' run of check_non_target_directives.cmake exempts this file.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SCRATCH_DIR GENERATOR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSCRATCH_DIR=<dir> -DGENERATOR=<name> -P check_cmake_diagnostics.cmake")
    endif()
endforeach()

set(strict_flags -Werror=author -Werror=deprecated)
list(JOIN strict_flags " " strict_text)
set(stale_flag -Werror=dev)

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${SCRATCH_DIR}/run-${suffix}")
set(problems "")
set(cases 0)

# probe_code(<rc> <output> <name> <code> [<flags>...]): configure a project whose body is <code>, with <flags>. <output> holds the
# output and the error output together.
function(probe_code rc_var out_var name code)
    set(dir "${scratch}/${name}")
    file(MAKE_DIRECTORY "${dir}")
    file(WRITE "${dir}/CMakeLists.txt"
         "cmake_minimum_required(VERSION 4.0)\n"
         "project(probe NONE)\n"
         "${code}\n")
    execute_process(
        COMMAND ${CMAKE_COMMAND} -G "${GENERATOR}" -S "${dir}" -B "${dir}/build" ${ARGN}
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    set(${rc_var} "${rc}" PARENT_SCOPE)
    set(${out_var} "${out}${err}" PARENT_SCOPE)
endfunction()

# probe(<rc> <output> <name> <kind> [<flags>...]): probe_code for a project that says message(<kind> "probe").
function(probe rc_var out_var name kind)
    probe_code(rc out "${name}" "message(${kind} \"probe\")" ${ARGN})
    set(${rc_var} "${rc}" PARENT_SCOPE)
    set(${out_var} "${out}" PARENT_SCOPE)
endfunction()

# A failed configure exits with a positive number. Anything else, such as the text execute_process gives when it cannot start CMake,
# is not a failure CMake reported.
function(failed var out)
    if(NOT "${${var}}" MATCHES "^[1-9][0-9]*$")
        set(${out} FALSE PARENT_SCOPE)
    else()
        set(${out} TRUE PARENT_SCOPE)
    endif()
endfunction()

# A clean project, configured with the strict flags, exits 0 and prints no notice.
probe(rc out clean STATUS ${strict_flags})
if(NOT rc STREQUAL "0")
    string(APPEND problems "  ${strict_text} on a clean project exited ${rc}:\n${out}\n")
endif()
if(out MATCHES "option is deprecated")
    string(APPEND problems "  ${strict_text} on a clean project printed a deprecation notice:\n${out}\n")
endif()
math(EXPR cases "${cases} + 1")

probe(rc out author AUTHOR_WARNING ${strict_flags})
failed(rc did_fail)
if(NOT did_fail OR NOT out MATCHES "CMake Error \\(author\\)")
    string(APPEND problems "  ${strict_text} did not make message(AUTHOR_WARNING) a CMake Error (author); exit ${rc}:\n${out}\n")
endif()
math(EXPR cases "${cases} + 1")

probe(rc out deprecation DEPRECATION ${strict_flags})
failed(rc did_fail)
if(NOT did_fail OR NOT out MATCHES "CMake Error \\(deprecated\\)")
    string(APPEND problems "  ${strict_text} did not make message(DEPRECATION) a CMake Error (deprecated); exit ${rc}:\n${out}\n")
endif()
math(EXPR cases "${cases} + 1")

# Without the flags it is a warning: the flags are what makes it fatal, not the probe.
probe(rc out author_unflagged AUTHOR_WARNING)
if(NOT rc STREQUAL "0" OR NOT out MATCHES "CMake Warning \\(author\\)")
    string(APPEND problems "  message(AUTHOR_WARNING) without the flags was not a CMake Warning (author) that configured; "
                           "exit ${rc}:\n${out}\n")
endif()
math(EXPR cases "${cases} + 1")

# -Werror=dev draws a notice or fails. Were it clean, the clean run of the strict flags in the first case would prove nothing.
probe(rc out stale STATUS ${stale_flag})
failed(rc did_fail)
if(NOT did_fail AND NOT out MATCHES "option is deprecated")
    string(APPEND problems "  ${stale_flag} on a clean project is clean on CMake ${CMAKE_VERSION}, so a clean ${strict_text} proves "
                           "nothing:\n${out}\n")
endif()
math(EXPR cases "${cases} + 1")

# The category of CMake 4.5. The flags make a directory-wide option an error, a CMake without them says nothing, and a target command
# is what the error asks for.
set(category_note "")
if(CMAKE_VERSION VERSION_LESS 4.5)
    set(category_note "; the non-target-directive cases are skipped, since CMake ${CMAKE_VERSION} has no such category")
else()
    probe_code(rc out directive "add_compile_options(-Wall)" ${strict_flags})
    failed(rc did_fail)
    if(NOT did_fail OR NOT out MATCHES "CMake Error \\(non-target-directive\\)")
        string(APPEND problems "  ${strict_text} did not make add_compile_options a CMake Error (non-target-directive); "
                               "exit ${rc}:\n${out}\n")
    endif()
    math(EXPR cases "${cases} + 1")

    probe_code(rc out directive_unflagged "add_compile_options(-Wall)")
    if(NOT rc STREQUAL "0" OR out MATCHES "non-target-directive")
        string(APPEND problems "  add_compile_options without the flags did not configure silently; exit ${rc}:\n${out}\n")
    endif()
    math(EXPR cases "${cases} + 1")

    probe_code(rc out target_command
               "add_library(probe_library INTERFACE)\ntarget_compile_options(probe_library INTERFACE -Wall)" ${strict_flags})
    if(NOT rc STREQUAL "0" OR out MATCHES "non-target-directive")
        string(APPEND problems "  ${strict_text} refused target_compile_options; exit ${rc}:\n${out}\n")
    endif()
    math(EXPR cases "${cases} + 1")
endif()

if(NOT problems STREQUAL "")
    message(FATAL_ERROR "test_cmake_diagnostics failed: the strict configure flags are ${strict_text}, but:\n${problems}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_cmake_diagnostics: ok (${cases} cases ran on CMake ${CMAKE_VERSION}${category_note})")
