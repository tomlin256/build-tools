# check_sanitizer_coverage.cmake — every compile unit of a sanitizer tree, and every link line where asked, carries the options of
# the tree's mode, and none switches a sanitizer off.
#
# Run by a project's ctest as
#
#   cmake -DBUILD_DIR=<dir> -DMODE=<asan|tsan> -DMIN_UNITS=<n> [-DMIN_EXECUTABLES=<n>] [-DUNITS_FROM=<dir>;...]
#         -P check_sanitizer_coverage.cmake
#
# A canary shows that the sanitizer is live in the one program that it is, and says nothing of the rest of the tree. A target that
# is made after the project gives its targets the options, a fetched dependency's among them, is built without them, and its tests
# pass, uninstrumented, in a tree named for the sanitizer. For ThreadSanitizer an uninstrumented library in instrumented programs is
# the worst case: the synchronisation in it is invisible, so a clean run proves nothing about it.
#
# MODE is asan or tsan. Its options are what build_tools_get_sanitizer_flags gives it, in modules/build_tools_sanitizers.cmake of
# the copy of build-tools that holds this script, so that one table says what a mode means; a module that gives the mode no compile
# option or no link option is refused, since a tree that carries nothing would pass. It reads two sides of BUILD_DIR, each of which
# sees what the other cannot:
#
#   - The compile side: compile_commands.json, whose units are those of every target, a static library's and a fetched
#     dependency's included. Each entry must have a "file" and a "command", and the command must carry every compile option of the
#     mode and no argument that starts with -fno-sanitize=, wherever it stands: one after the mode's options switches a sanitizer
#     off while they are still on the command line. Each option must stay in effect, too: GCC and Clang take the last of an option
#     and its negation, so for an option of the mode -fno-<flag> or -fno-<flag>=<value>, an argument -f<flag> or -f<flag>=<anything>
#     after the option's last occurrence undoes it and is refused, as -fsanitize-recover=all after -fno-sanitize-recover=undefined
#     is, and one before it is not. The negations are derived from the mode's options, with no list of them here. An entry with no
#     "file" is named by its index, counted from 0. A link line cannot see a unit: a static library has none, and a program that
#     links one carries the link options whether or not its units were compiled with the compile options.
#   - The link side, read only when MIN_EXECUTABLES is given: the link.txt that the Makefiles generator writes for each target that
#     CMakeFiles/TargetDirectories.txt lists, so that a directory left behind by a target that is gone is not read. A link.txt with
#     no -o argument archives a static library and is passed over; every other is a link line, of a program or a shared library,
#     and must carry every link option of the mode and no -fno-sanitize=. The Ninja generator writes no link.txt, so a Ninja tree
#     is read without MIN_EXECUTABLES, on its compile side alone.
#
# A command is split into its arguments as a POSIX shell splits it: white space outside quotes, a run of spaces, a tab or a line
# break, separates them, quotes group, and a backslash escapes. An option is one whole argument: -fsanitize=address is not
# -fsanitize=address,undefined, and an option inside a quoted argument, as in -DNOTE="built with -fsanitize=thread", is not that
# option. The text of a command is never searched.
#
# Both sides read files whose layout is CMake's and no contract, so each has a floor, which the project gives and which has no
# default: fewer units than MIN_UNITS, or fewer link lines than MIN_EXECUTABLES, are refused, so that an empty or partial tree, a
# wrong BUILD_DIR or a changed layout fails instead of passing on what it did not read. UNITS_FROM names directories, each an
# absolute path, as the sources of the dependencies that a project fetches: each must exist and hold a unit of the database, so that
# the scan is seen to reach them.
#
# Every problem is reported in one run, each naming its unit, its link.txt or its directory, and then the check fails. What it
# cannot read, a database that is not there or not in CMake's layout, a list of targets that is not there, or fewer units or link
# lines than a floor, is reported with what to do: configure the tree, or name the right one; the advice on giving the options
# follows only a unit or a link line that lacks them, has -fno-sanitize= or undoes one. A pass says how many units and link lines it
# read, or that it did not read the link side. A parameter that is missing or wrong is refused, each one named, with the usage.
#
# BUILD_DIR is a parameter so that a tree that a test writes, with a defect made by hand, can be read in a sanitizer tree's place
# and must fail here.

cmake_minimum_required(VERSION 4.0)

string(CONCAT usage "usage: cmake -DBUILD_DIR=<dir> -DMODE=<asan|tsan> -DMIN_UNITS=<n> [-DMIN_EXECUTABLES=<n>] "
                    "[-DUNITS_FROM=<dir>;...] -P check_sanitizer_coverage.cmake")

# ── the parameters ───────────────────────────────────────────────────────────
set(problems "")
if("${BUILD_DIR}" STREQUAL "")
    string(APPEND problems "BUILD_DIR is not set\n")
else()
    get_filename_component(build_dir "${BUILD_DIR}" ABSOLUTE)
    if(NOT IS_DIRECTORY "${build_dir}")
        string(APPEND problems "BUILD_DIR is '${BUILD_DIR}', which is not a directory\n")
    endif()
endif()
if(NOT DEFINED MODE)
    string(APPEND problems "MODE is not set\n")
elseif(NOT "${MODE}" MATCHES "^(asan|tsan)$")
    string(APPEND problems "MODE is '${MODE}', and the mode of a sanitizer tree is asan or tsan\n")
endif()
if(NOT DEFINED MIN_UNITS)
    string(APPEND problems "MIN_UNITS is not set: the fewest compile units that the tree may have, which has no default\n")
elseif(NOT "${MIN_UNITS}" MATCHES "^[1-9][0-9]*$")
    string(APPEND problems "MIN_UNITS is '${MIN_UNITS}', not a count of at least one\n")
endif()
if(DEFINED MIN_EXECUTABLES AND NOT "${MIN_EXECUTABLES}" MATCHES "^[1-9][0-9]*$")
    string(APPEND problems "MIN_EXECUTABLES is '${MIN_EXECUTABLES}', not a count of at least one: give one, or leave it out and "
                           "the link side is not read\n")
endif()
set(from_dirs "")
if(DEFINED UNITS_FROM)
    if("${UNITS_FROM}" STREQUAL "")
        string(APPEND problems "UNITS_FROM is empty: name a directory, or leave it out\n")
    else()
        foreach(entry IN LISTS UNITS_FROM)
            if("${entry}" STREQUAL "")
                string(APPEND problems "UNITS_FROM '${UNITS_FROM}' has an empty entry\n")
            elseif(NOT IS_ABSOLUTE "${entry}")
                string(APPEND problems "UNITS_FROM names '${entry}', which is not an absolute path\n")
            else()
                get_filename_component(dir "${entry}" ABSOLUTE)
                list(APPEND from_dirs "${dir}")
            endif()
        endforeach()
    endif()
endif()
if(NOT problems STREQUAL "")
    message(FATAL_ERROR "${problems}${usage}")
endif()

# ── the options of the mode ──────────────────────────────────────────────────
cmake_path(SET module NORMALIZE "${CMAKE_CURRENT_LIST_DIR}/../modules/build_tools_sanitizers.cmake")
include("${module}")
build_tools_get_sanitizer_flags(want_compile want_link "${MODE}" OPTION_NAME MODE)
if("${want_compile}" STREQUAL "" OR "${want_link}" STREQUAL "")
    message(FATAL_ERROR "build_tools_get_sanitizer_flags in ${module} gives the mode '${MODE}' no compile option or no link "
                        "option, so a tree would pass that carries nothing: that is not build-tools' module")
endif()

# arguments_of(<out> <command>): the arguments of <command> as a POSIX shell splits it: white space outside quotes, spaces, tabs and
# line breaks, separates them, quotes group, and a backslash escapes the next character. Each ; [ and ] is written <semicolon>,
# <lbracket> and <rbracket> first, so that the list keeps every argument whole; no option that this check looks for holds one.
function(arguments_of out command)
    string(REPLACE ";" "<semicolon>" command "${command}")
    string(REPLACE "[" "<lbracket>" command "${command}")
    string(REPLACE "]" "<rbracket>" command "${command}")
    separate_arguments(arguments UNIX_COMMAND "${command}")
    set(${out} "${arguments}" PARENT_SCOPE)
endfunction()

# shown(<out> <arguments>): <arguments>, a list that arguments_of gave, as text for a report: joined with commas, and each ; [ and ]
# written as itself again.
function(shown out arguments)
    list(JOIN arguments ", " text)
    string(REPLACE "<semicolon>" ";" text "${text}")
    string(REPLACE "<lbracket>" "[" text "${text}")
    string(REPLACE "<rbracket>" "]" text "${text}")
    set(${out} "${text}" PARENT_SCOPE)
endfunction()

# check_arguments(<name> <arguments> <option>...): appends to the caller's problems a line, naming <name>, for the options that
# <arguments>, a list that arguments_of gave, does not hold; one for the arguments in it that start with -fno-sanitize=; and one for
# each option that an argument after it undoes. It sets the caller's uninstrumented to TRUE where it appends a line.
function(check_arguments name arguments)
    set(lacking "")
    foreach(option IN LISTS ARGN)
        if(NOT option IN_LIST arguments)
            list(APPEND lacking "${option}")
        endif()
    endforeach()
    set(off "")
    foreach(argument IN LISTS arguments)
        if(argument MATCHES "^-fno-sanitize=")
            list(APPEND off "${argument}")
        endif()
    endforeach()
    if(NOT lacking STREQUAL "")
        list(JOIN lacking ", " text)
        string(APPEND problems "  ${name}: no ${text}\n")
        set(uninstrumented TRUE PARENT_SCOPE)
    endif()
    if(NOT off STREQUAL "")
        shown(text "${off}")
        string(APPEND problems "  ${name}: has ${text}\n")
        set(uninstrumented TRUE PARENT_SCOPE)
    endif()
    # GCC and Clang take the last of an option and its negation: an option -fno-<flag> or -fno-<flag>=<value> is undone by an
    # argument -f<flag> or -f<flag>=<anything> after its last occurrence, and not by one before it.
    foreach(option IN LISTS ARGN)
        if(NOT option MATCHES "^-fno-([^=]+)")
            continue()
        endif()
        set(flag "-f${CMAKE_MATCH_1}")
        set(seen FALSE)
        set(undoing "")
        foreach(argument IN LISTS arguments)
            string(FIND "${argument}" "${flag}=" at)
            if(argument STREQUAL option)
                set(seen TRUE)
                set(undoing "")
            elseif(seen AND (argument STREQUAL flag OR at EQUAL 0))
                list(APPEND undoing "${argument}")
            endif()
        endforeach()
        if(NOT undoing STREQUAL "")
            shown(text "${undoing}")
            string(APPEND problems "  ${name}: has ${text} after ${option}, undoing it\n")
            set(uninstrumented TRUE PARENT_SCOPE)
        endif()
    endforeach()
    set(problems "${problems}" PARENT_SCOPE)
endfunction()

# ── the compile side ─────────────────────────────────────────────────────────
set(db_file "${build_dir}/compile_commands.json")
set(db_read FALSE)
set(units 0)
set(uninstrumented FALSE)
set(index 0)
foreach(dir IN LISTS from_dirs)
    set(from_${index} 0)
    math(EXPR index "${index} + 1")
endforeach()
if(NOT EXISTS "${db_file}")
    string(APPEND problems "  ${db_file} does not exist: configure the tree with CMAKE_EXPORT_COMPILE_COMMANDS=ON first, or name "
                           "the right tree in BUILD_DIR\n")
else()
    file(READ "${db_file}" db)
    string(JSON type ERROR_VARIABLE error TYPE "${db}")
    if(NOT type STREQUAL "ARRAY")
        string(APPEND problems "  ${db_file} is not a JSON array, as a compile database is: configure the tree again, so that "
                               "CMake writes it anew\n")
    else()
        set(db_read TRUE)
        string(JSON units LENGTH "${db}")
    endif()
endif()
if(units GREATER 0)
    math(EXPR last "${units} - 1")
    foreach(i RANGE ${last})
        string(JSON entry GET "${db}" ${i})
        string(JSON file ERROR_VARIABLE no_file GET "${entry}" file)
        string(JSON command ERROR_VARIABLE no_command GET "${entry}" command)
        if(no_file)
            string(APPEND problems "  compile: entry ${i}: no \"file\", which CMake writes for every unit: configure the tree "
                                   "again\n")
            continue()
        endif()
        set(index 0)
        foreach(dir IN LISTS from_dirs)
            cmake_path(IS_PREFIX dir "${file}" NORMALIZE below)
            if(below)
                math(EXPR from_${index} "${from_${index}} + 1")
            endif()
            math(EXPR index "${index} + 1")
        endforeach()
        if(no_command)
            string(APPEND problems "  compile: ${file}: no \"command\", which CMake writes for every unit, and this check reads "
                                   "no other form: configure the tree again\n")
            continue()
        endif()
        arguments_of(arguments "${command}")
        check_arguments("compile: ${file}" "${arguments}" ${want_compile})
    endforeach()
endif()
if(db_read AND units LESS MIN_UNITS)
    string(APPEND problems "  scanned only ${units} compile units in ${db_file}, want at least ${MIN_UNITS} (MIN_UNITS): configure "
                           "the whole tree, or name the right tree in BUILD_DIR\n")
endif()
set(index 0)
foreach(dir IN LISTS from_dirs)
    if(NOT EXISTS "${dir}")
        string(APPEND problems "  UNITS_FROM ${dir}: it does not exist: correct the path, or configure the tree first where it "
                               "fetches the sources there\n")
    elseif(db_read AND from_${index} EQUAL 0)
        string(APPEND problems "  UNITS_FROM ${dir}: it holds no unit of ${db_file}: the tree compiles none of its sources, or "
                               "names them by another path\n")
    endif()
    math(EXPR index "${index} + 1")
endforeach()

# ── the link side ────────────────────────────────────────────────────────────
set(link_lines 0)
if(DEFINED MIN_EXECUTABLES)
    set(dirs_file "${build_dir}/CMakeFiles/TargetDirectories.txt")
    if(NOT EXISTS "${dirs_file}")
        string(APPEND problems "  ${dirs_file} does not exist: configure the tree first, or name the right tree in BUILD_DIR\n")
    else()
        file(STRINGS "${dirs_file}" target_dirs)
        foreach(dir IN LISTS target_dirs)
            if(NOT EXISTS "${dir}/link.txt")
                continue()
            endif()
            file(READ "${dir}/link.txt" command)
            arguments_of(arguments "${command}")
            if(NOT "-o" IN_LIST arguments)
                continue()
            endif()
            math(EXPR link_lines "${link_lines} + 1")
            file(RELATIVE_PATH link_file "${build_dir}" "${dir}/link.txt")
            check_arguments("link: ${link_file}" "${arguments}" ${want_link})
        endforeach()
        if(link_lines LESS MIN_EXECUTABLES)
            string(APPEND problems "  scanned only ${link_lines} link lines, in the link.txt of the targets that ${dirs_file} "
                                   "lists, want at least ${MIN_EXECUTABLES} (MIN_EXECUTABLES): configure the whole tree with the "
                                   "Makefiles generator, or name the right tree in BUILD_DIR; a tree of a generator that writes no "
                                   "link.txt, as Ninja, is read without MIN_EXECUTABLES\n")
        endif()
    endif()
endif()

# ── the verdict ──────────────────────────────────────────────────────────────
list(JOIN want_compile " " compile_text)
list(JOIN want_link " " link_text)
if(DEFINED MIN_EXECUTABLES)
    set(sides "${units} compile units and ${link_lines} link lines")
else()
    set(sides "${units} compile units; the link side was not read, for MIN_EXECUTABLES is not given")
endif()
if(NOT problems STREQUAL "")
    string(REGEX MATCHALL "\n" breaks "${problems}")
    list(LENGTH breaks count)
    set(noun problems)
    if(count EQUAL 1)
        set(noun problem)
    endif()
    set(advice "")
    if(uninstrumented)
        string(CONCAT advice "Each unit must carry ${compile_text} and each link line ${link_text}; none may have -fno-sanitize=, "
                             "which switches a sanitizer off, nor an argument after one of the options that undoes it. A project "
                             "gives the options to every target of its tree, the dependencies that it fetches included, with "
                             "build_tools_add_target_options once its last target is made.")
    endif()
    message(FATAL_ERROR "sanitizer coverage of ${build_dir}, mode '${MODE}': ${count} ${noun}, having read ${sides}:\n"
                        "${problems}${advice}")
endif()
set(status "sanitizer coverage of ${build_dir}, mode '${MODE}': ${units} compile units carry ${compile_text}")
if(DEFINED MIN_EXECUTABLES)
    string(APPEND status ", ${link_lines} link lines carry ${link_text},")
endif()
string(APPEND status " and none has -fno-sanitize= or an argument that undoes one of them")
set(index 0)
foreach(dir IN LISTS from_dirs)
    string(APPEND status "; ${from_${index}} of the units are below ${dir}")
    math(EXPR index "${index} + 1")
endforeach()
if(NOT DEFINED MIN_EXECUTABLES)
    string(APPEND status "; the link side was not read, for MIN_EXECUTABLES is not given")
endif()
message(STATUS "${status}")
