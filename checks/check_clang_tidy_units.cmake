# check_clang_tidy_units.cmake — the units that the clang-tidy gate registered are the units of the tree's compile database, both
# ways.
#
# Run by the gate's clang_tidy_units test, which build_tools_clang_tidy_add_tests registers, as
#
#   cmake -DSOURCE_DIR=<root> -DBUILD_DIR=<tree> "-DREGISTERED=<unit>;..." ["-DEXCLUDE=<dir>;..."] -P check_clang_tidy_units.cmake
#
# The gate registers a test for each unit among the sources of the targets that exist at its call. clang-tidy takes a unit's flags
# from the tree's compile_commands.json, which lists each file that the tree compiles, and analyses a file that it does not list
# with flags guessed from its neighbours' entries, not the flags of the build. A gate that checks fewer files than the tree builds
# passes all the same, so this holds the two to each other. It reads BUILD_DIR/compile_commands.json and takes the units among the
# files of its entries by the gate's own rule, _build_tools_clang_tidy_select of modules/build_tools_clang_tidy.cmake in the copy of
# build-tools that holds this script, with SOURCE_DIR as the root, BUILD_DIR as the build tree and the directories of EXCLUDE left
# out. Those units and REGISTERED must be the same, each path normalised, so that one with a dot segment or a doubled separator is
# the file that it names, and each difference fails, naming its units:
#
#   - a unit of the database that is not registered: a target made after build_tools_clang_tidy_add_tests in the root
#     CMakeLists.txt, or a source inside a generator expression, which the walk of the targets cannot read, so that a unit that is
#     built is not checked;
#   - a registered unit that the database does not list: a source that no target compiles, whose flags clang-tidy would guess;
#   - a registered file that the database lists and that is no unit by the rule: one outside SOURCE_DIR, below BUILD_DIR, a _deps
#     or a directory of EXCLUDE, or one that is not a .cpp, .cc or .cxx file.
#
# What it reads must be a database as CMake writes one. Anything else is refused before any unit is compared, naming the database
# and, for an entry, its index, counted from 0: a file that is not there; text that is not JSON, with the parser's reason; a top
# level that is not an array; and, every one in one run, an entry with no "file", one whose "file" is not a string or is empty, and
# one whose "file" is not an absolute path. The rule's own refusals stop it too: a database with no unit, two units whose tests
# would have one name and a unit whose test would be one of the gate's own, each naming the files, and a directory of EXCLUDE that
# is not below SOURCE_DIR.
#
# The gate passes each path absolute and each list whole in one argument: SOURCE_DIR is the project's root and BUILD_DIR its tree;
# REGISTERED holds the units that the gate registered, and may be empty, so that a gate that registered nothing fails here, naming
# every unit; EXCLUDE holds the directories that the call leaves out, and is given only where it leaves one out. A missing
# SOURCE_DIR, BUILD_DIR or REGISTERED, an empty SOURCE_DIR or BUILD_DIR, and an empty EXCLUDE are refused, each named, with the
# usage. A copy of build-tools that holds this script and no module of the gate is refused, naming the module. A pass says how many
# units it compared. It needs no clang-tidy and no build.
#
# BUILD_DIR is a parameter so that a tree that a test writes, with a defect made by hand, can be read in a project's tree's place
# and must fail here.

cmake_minimum_required(VERSION 4.0)

string(CONCAT usage "usage: cmake -DSOURCE_DIR=<root> -DBUILD_DIR=<tree> \"-DREGISTERED=<unit>;...\" [\"-DEXCLUDE=<dir>;...\"] "
                    "-P check_clang_tidy_units.cmake")
set(problems "")
foreach(var IN ITEMS SOURCE_DIR BUILD_DIR)
    if("${${var}}" STREQUAL "")
        string(APPEND problems "${var} is not set\n")
    endif()
endforeach()
if(NOT DEFINED REGISTERED)
    string(APPEND problems "REGISTERED is not set\n")
endif()
if(DEFINED EXCLUDE AND "${EXCLUDE}" STREQUAL "")
    string(APPEND problems "EXCLUDE is empty: name the directories that the gate leaves out, or leave EXCLUDE out\n")
endif()
if(NOT problems STREQUAL "")
    message(FATAL_ERROR "${problems}${usage}")
endif()

# The rule of what a unit is: the module of the copy that holds this script.
cmake_path(SET module NORMALIZE "${CMAKE_CURRENT_LIST_DIR}/../modules/build_tools_clang_tidy.cmake")
if(NOT EXISTS "${module}")
    message(FATAL_ERROR "${module} does not exist: the copy of build-tools that holds this script has no module of the clang-tidy "
                        "gate, whose rule says which files are units. Write the copy with tools/vendor.cmake of build-tools.")
endif()
include("${module}")

# ── the database ─────────────────────────────────────────────────────────────
set(database "${BUILD_DIR}/compile_commands.json")
if(NOT EXISTS "${database}")
    message(FATAL_ERROR "${database} does not exist: the tree was configured without a compile database, which clang-tidy reads. "
                        "Set CMAKE_EXPORT_COMPILE_COMMANDS in the root CMakeLists.txt, and configure with a Makefiles generator "
                        "or Ninja.")
endif()
file(READ "${database}" json)
string(JSON type ERROR_VARIABLE problem TYPE "${json}")
if(NOT problem STREQUAL "NOTFOUND")
    message(FATAL_ERROR "${database} is not a compile database: ${problem}")
endif()
if(NOT type STREQUAL "ARRAY")
    message(FATAL_ERROR "${database} is not a compile database: its top level is ${type}, and a database is an array of entries")
endif()

# The file of each entry, as the entry gives it. CMake writes each as an absolute path.
string(JSON count LENGTH "${json}")
set(files "")
set(unread "")
if(count GREATER 0)
    math(EXPR last "${count} - 1")
    foreach(i RANGE ${last})
        string(JSON file_type ERROR_VARIABLE problem TYPE "${json}" ${i} file)
        if(NOT problem STREQUAL "NOTFOUND")
            string(APPEND unread "\n  entry ${i} has no file (${problem})")
            continue()
        endif()
        string(JSON file GET "${json}" ${i} file)
        if(NOT file_type STREQUAL "STRING")
            string(APPEND unread "\n  entry ${i} has no file: its \"file\" is ${file_type}, where CMake writes a path")
        elseif("${file}" STREQUAL "")
            string(APPEND unread "\n  entry ${i} has no file: its \"file\" is empty")
        elseif(NOT IS_ABSOLUTE "${file}")
            string(APPEND unread "\n  entry ${i} names '${file}', which is not an absolute path, as CMake writes each file")
        else()
            list(APPEND files "${file}")
        endif()
    endforeach()
endif()
if(NOT unread STREQUAL "")
    message(FATAL_ERROR "${database} is not a compile database as CMake writes one:${unread}")
endif()

# ── the units ────────────────────────────────────────────────────────────────
_build_tools_clang_tidy_select(compiled problem "${SOURCE_DIR}" "${BUILD_DIR}" "${files}" "${EXCLUDE}")
if(NOT "${problem}" STREQUAL "")
    message(FATAL_ERROR "the clang-tidy gate cannot list the units of ${database}: ${problem}")
endif()

# Each registered path, and each file of the database, as the file that it names, as the rule reads the units.
set(registered "")
foreach(unit IN LISTS REGISTERED)
    cmake_path(NORMAL_PATH unit)
    list(APPEND registered "${unit}")
endforeach()
list(SORT registered)
set(listed "")
foreach(file IN LISTS files)
    cmake_path(NORMAL_PATH file)
    list(APPEND listed "${file}")
endforeach()

set(unchecked "")
foreach(unit IN LISTS compiled)
    if(NOT unit IN_LIST registered)
        list(APPEND unchecked "${unit}")
    endif()
endforeach()
set(unbuilt "")
set(left_out "")
foreach(unit IN LISTS registered)
    if(unit IN_LIST compiled)
        continue()
    endif()
    if(unit IN_LIST listed)
        list(APPEND left_out "${unit}")
    else()
        list(APPEND unbuilt "${unit}")
    endif()
endforeach()

set(failures "")
if(NOT unchecked STREQUAL "")
    list(JOIN unchecked "\n    " shown)
    string(APPEND failures "\n  the compile database lists units that were not registered, so they are built and not checked (a "
                           "target made after build_tools_clang_tidy_add_tests in the root CMakeLists.txt, or a source inside a "
                           "generator expression?):\n    ${shown}")
endif()
if(NOT unbuilt STREQUAL "")
    list(JOIN unbuilt "\n    " shown)
    string(APPEND failures "\n  units were registered that the compile database does not list, so clang-tidy would guess their "
                           "flags (a source that no target compiles?):\n    ${shown}")
endif()
if(NOT left_out STREQUAL "")
    list(JOIN left_out "\n    " shown)
    string(APPEND failures "\n  files were registered that the compile database lists and that are no units of the gate: outside "
                           "${SOURCE_DIR}, below ${BUILD_DIR}, a _deps or a directory of EXCLUDE, or not a .cpp, .cc or .cxx "
                           "file:\n    ${shown}")
endif()
if(NOT failures STREQUAL "")
    message(FATAL_ERROR "the clang-tidy units are not the units of ${database}:${failures}")
endif()
list(LENGTH compiled units)
message(STATUS "the ${units} units the gate checks are exactly the ${units} that the tree compiles")
