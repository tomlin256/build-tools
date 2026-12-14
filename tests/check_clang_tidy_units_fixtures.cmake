# check_clang_tidy_units_fixtures.cmake — test_clang_tidy_units_fixtures: checks/check_clang_tidy_units.cmake accepts a tree whose
# compile database's units are exactly the units registered, and refuses every other, naming each unit, entry or file and the reason.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_clang_tidy_units_fixtures.cmake
#
# It writes build trees, each a compile_commands.json in the layout that CMake writes, below a checkout of its own whose path holds a
# space, under a new directory of SCRATCH_DIR each run, and runs SOURCE_DIR/checks/check_clang_tidy_units.cmake over each as a
# child, as the gate's clang_tidy_units test runs it, each list whole in one argument. The units are invented: the check reads the
# database and never the files. It needs no clang-tidy, no compiler and no build.
#
# What it holds:
#
#   - accepts, saying how many units it compared: two units, beside a dependency's source below a _deps, a source generated in the
#     tree, a file outside the root and one unit in three entries; a registered path with a dot-dot segment, one with a doubled
#     separator and one with a dot segment, each the unit that it names; the registered units in another order; entries spelt with
#     dot segments, each the unit that it names; and a unit below each of two directories of EXCLUDE, which nothing registered;
#   - refuses, naming the units and no other: a unit of the database that is not registered; nothing registered, which names every
#     unit; a registered unit that the database does not list; both at once; and a registered unit below a directory of EXCLUDE,
#     which the database lists with a dot segment, as no unit of the gate;
#   - refuses as the gate's rule does: an empty database, with a unit registered and with none, and a directory of EXCLUDE that is
#     not below the root;
#   - refuses, naming the database and, for an entry, its index, and comparing nothing: no database; text that is not JSON, with the
#     parser's reason and no guess at its top level; an object; an entry with no file; and in one database an entry that is not an
#     object and files that are null, a number, empty and a relative path, every one named in one run;
#   - refuses, naming each parameter and the usage: no arguments, no SOURCE_DIR, BUILD_DIR or REGISTERED, an empty SOURCE_DIR or
#     BUILD_DIR, and an empty EXCLUDE;
#   - a copy of build-tools that holds the check and every module but the gate's is refused, naming the module, and not with CMake's
#     own error.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the check and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_clang_tidy_units_fixtures.cmake")
    endif()
endforeach()
set(script "${SOURCE_DIR}/checks/check_clang_tidy_units.cmake")
if(NOT EXISTS "${script}")
    message(FATAL_ERROR "test_clang_tidy_units_fixtures: ${script} does not exist")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
file(MAKE_DIRECTORY "${SCRATCH_DIR}/run-${suffix}")
file(REAL_PATH "${SCRATCH_DIR}/run-${suffix}" scratch)
set(root "${scratch}/the checkout")
file(MAKE_DIRECTORY "${root}")
set(failures "")
set(cases 0)

# json(<out> <text>): <text> as a JSON string, in its quotes, with each backslash and double quote escaped.
function(json out text)
    string(REPLACE "\\" "\\\\" text "${text}")
    string(REPLACE "\"" "\\\"" text "${text}")
    set(${out} "\"${text}\"" PARENT_SCOPE)
endfunction()

# database(<name> [<file>...]): writes the build tree <root>/build/<name>, whose compile_commands.json has an entry for each <file>,
# in its order, in the layout that CMake writes, and sets <name> to the tree's path.
function(database name)
    set(dir "${root}/build/${name}")
    file(MAKE_DIRECTORY "${dir}")
    json(directory "${dir}")
    set(body "")
    set(separator "")
    foreach(file IN LISTS ARGN)
        json(quoted "${file}")
        json(command "/usr/bin/c++ -O1 -g -o CMakeFiles/unit.dir/unit.cpp.o -c \"${file}\"")
        string(APPEND body "${separator}{\n  \"directory\": ${directory},\n  \"command\": ${command},\n  \"file\": ${quoted},\n"
                           "  \"output\": \"CMakeFiles/unit.dir/unit.cpp.o\"\n}")
        set(separator ",\n")
    endforeach()
    file(WRITE "${dir}/compile_commands.json" "[\n${body}\n]")
    set(${name} "${dir}" PARENT_SCOPE)
endfunction()

# run_case(<label> <want> <needles> [<argument>...]): runs the check with each <argument> passed whole, a list among them, and
# requires <want>, PASS for an exit of 0 or FAIL for any other, and an output that says each of <needles>, a list, and does not say
# a needle that starts with !. The output and the error output are read as one, with each run of white space as one space, as CMake
# wraps the lines of an error. Each argument reaches the child in a bracket argument of a call that cmake_language(EVAL) runs, so
# that a ; in it splits nothing.
function(run_case label want needles)
    set(call "execute_process(COMMAND [==[${CMAKE_COMMAND}]==]")
    if(ARGC GREATER 3)
        math(EXPR last "${ARGC} - 1")
        foreach(i RANGE 3 ${last})
            string(APPEND call " [==[${ARGV${i}}]==]")
        endforeach()
    endif()
    string(APPEND call " -P [==[${script}]==] RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)")
    cmake_language(EVAL CODE "${call}")
    string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(want STREQUAL "PASS" AND NOT rc EQUAL 0)
        string(APPEND failures "\n  ${label}: refused (${rc}), want a pass: ${text}")
    elseif(want STREQUAL "FAIL" AND rc EQUAL 0)
        string(APPEND failures "\n  ${label}: passed, want a refusal: ${text}")
    endif()
    foreach(needle IN LISTS needles)
        if(needle MATCHES "^!(.*)$")
            string(FIND "${text}" "${CMAKE_MATCH_1}" at)
            if(NOT at EQUAL -1)
                string(APPEND failures "\n  ${label}: the output says '${CMAKE_MATCH_1}', want it not to: ${text}")
            endif()
        else()
            string(FIND "${text}" "${needle}" at)
            if(at EQUAL -1)
                string(APPEND failures "\n  ${label}: the output does not say '${needle}': ${text}")
            endif()
        endif()
    endforeach()
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

set(unit_a "${root}/tests/unit_a.cpp")
set(unit_b "${root}/tests/unit_b.cpp")
set(unit_c "${root}/examples/unit_c.cpp")
set(two "the 2 units the gate checks are exactly the 2 that the tree compiles")
set(unregistered_text "the compile database lists units that were not registered")
set(unlisted_text "units were registered that the compile database does not list")
set(left_out_text "files were registered that the compile database lists and that are no units of the gate")
# The start of the usage, which holds no ; that would split a list of needles.
set(usage "usage: cmake -DSOURCE_DIR=<root> -DBUILD_DIR=<tree> \"-DREGISTERED=<unit>")
# The directories that the call leaves out, and a unit below each.
set(canaries "${root}/tests/canaries")
set(sanitizer_canaries "${root}/tests/sanitizer_canaries")
set(canary "${canaries}/canary.cpp")
set(sanitizer_canary "${sanitizer_canaries}/canary_asan.cpp")

# ── accepts ──────────────────────────────────────────────────────────────────
database(accepted "${unit_a}" "${unit_b}" "${unit_b}" "${unit_b}" "${root}/build/other/_deps/dep-src/d.cpp"
         "${root}/build/accepted/gen/g.cpp" /elsewhere/ext.cpp)
run_case("two units, beside a dependency's source, a generated source, a file outside the root and one unit in three entries" PASS
         "${two}" "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_a};${unit_b}")
run_case("a registered path with a dot-dot segment is the unit that it names" PASS "${two}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${root}/tests/../tests/unit_a.cpp;${unit_b}")
run_case("a registered path with a doubled separator and one with a dot segment are the units that they name" PASS "${two}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${root}/tests//unit_a.cpp;${root}/./tests/unit_b.cpp")
run_case("the registered units in another order" PASS "${two}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_b};${unit_a}")
database(dotted "${root}/examples/../tests/unit_a.cpp" "${root}/tests/./unit_b.cpp")
run_case("entries spelt with dot segments are the units that they name" PASS "${two}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${dotted}" "-DREGISTERED=${unit_a};${unit_b}")
database(excluded "${unit_a}" "${canary}" "${unit_b}" "${sanitizer_canary}")
run_case("a unit below each of two directories of EXCLUDE, which nothing registered" PASS "${two}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${excluded}" "-DREGISTERED=${unit_a};${unit_b}"
         "-DEXCLUDE=${canaries};${sanitizer_canaries}")

# ── refuses, naming the units ────────────────────────────────────────────────
database(unregistered "${unit_a}" "${unit_b}" "${unit_c}")
run_case("a unit of the database that is not registered is named" FAIL
         "${unregistered_text};${unit_c};!${unit_a};!${unit_b};!${unlisted_text};!${left_out_text}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${unregistered}" "-DREGISTERED=${unit_a};${unit_b}")
run_case("nothing registered names every unit" FAIL
         "${unregistered_text};${unit_a};${unit_b};${unit_c};!${unlisted_text};!${left_out_text}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${unregistered}" "-DREGISTERED=")
database(unbuilt "${unit_a}")
run_case("a registered unit that the database does not list is named" FAIL
         "${unlisted_text};${unit_b};!${unit_a};!${unregistered_text};!${left_out_text}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${unbuilt}" "-DREGISTERED=${unit_a};${unit_b}")
database(both "${unit_a}" "${unit_c}")
run_case("both at once" FAIL "${unregistered_text};${unit_c};${unlisted_text};${unit_b};!${unit_a};!${left_out_text}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${both}" "-DREGISTERED=${unit_a};${unit_b}")
# The database spells the canary with a dot segment: it lists the file that the registered path names.
database(left_out "${unit_a}" "${root}/tests/./canaries/canary.cpp" "${unit_b}" "${sanitizer_canary}")
run_case("a registered unit below a directory of EXCLUDE, which the database lists, is named as no unit of the gate" FAIL
         "${left_out_text};${canary};!${sanitizer_canary};!${unregistered_text};!${unlisted_text}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${left_out}" "-DREGISTERED=${unit_a};${unit_b};${canary}"
         "-DEXCLUDE=${canaries};${sanitizer_canaries}")

# ── refuses as the gate's rule does ──────────────────────────────────────────
database(empty)
set(no_unit "the clang-tidy gate cannot list the units of ${empty}/compile_commands.json: found no .cpp, .cc or .cxx source under ${root} among 0")
run_case("an empty database" FAIL "${no_unit}" "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${empty}" "-DREGISTERED=${unit_a}")
run_case("an empty database and nothing registered" FAIL "${no_unit}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${empty}" "-DREGISTERED=")
run_case("a directory of EXCLUDE that is not below the root" FAIL
         "EXCLUDE '${scratch}/elsewhere' is not a directory below the root ${root}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_a};${unit_b}" "-DEXCLUDE=${scratch}/elsewhere")

# ── refuses what is not a database as CMake writes one ───────────────────────
set(none "${root}/build/none")
file(MAKE_DIRECTORY "${none}")
run_case("no compile database" FAIL "${none}/compile_commands.json does not exist;CMAKE_EXPORT_COMPILE_COMMANDS"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${none}" "-DREGISTERED=${unit_a}")

set(malformed "${root}/build/malformed")
set(malformed_database "${malformed}/compile_commands.json")
set(not_compared "!${unregistered_text};!${unlisted_text};!${left_out_text};!found no")
file(WRITE "${malformed_database}" "this is not json")
run_case("text that is not JSON, with the parser's reason and no guess at its top level" FAIL
         "${malformed_database} is not a compile database: failed parsing json string;!its top level is;${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${malformed}" "-DREGISTERED=${unit_a}")
json(quoted "${unit_a}")
file(WRITE "${malformed_database}" "{\"file\": ${quoted}}")
run_case("a database that is an object" FAIL
         "${malformed_database} is not a compile database: its top level is OBJECT;${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${malformed}" "-DREGISTERED=${unit_a}")
json(directory "${malformed}")
file(WRITE "${malformed_database}" "[{\"directory\": ${directory}}]")
run_case("an entry with no file" FAIL "${malformed_database} is not a compile database as CMake writes one;entry 0 has no file;${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${malformed}" "-DREGISTERED=${unit_a}")
# Entries 0 and 6 are units; each between them is named.
json(unit_b_quoted "${unit_b}")
file(WRITE "${malformed_database}"
     "[\n{\"directory\": ${directory}, \"file\": ${quoted}},\n\"an entry\",\n{\"directory\": ${directory}, \"file\": null},\n"
     "{\"directory\": ${directory}, \"file\": 5},\n{\"directory\": ${directory}, \"file\": \"\"},\n"
     "{\"directory\": ${directory}, \"file\": \"tests/unit_b.cpp\"},\n{\"directory\": ${directory}, \"file\": ${unit_b_quoted}}\n]")
run_case("an entry that is no object, and files that are null, a number, empty and relative, every one named in one run" FAIL
         "entry 1 has no file;entry 2 has no file: its \"file\" is NULL;entry 3 has no file: its \"file\" is NUMBER;entry 4 has no file: its \"file\" is empty;entry 5 names 'tests/unit_b.cpp', which is not an absolute path;!entry 0;!entry 6;${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${malformed}" "-DREGISTERED=${unit_a};${unit_b}")

# ── the usage ────────────────────────────────────────────────────────────────
run_case("no arguments" FAIL "SOURCE_DIR is not set;BUILD_DIR is not set;REGISTERED is not set;${usage}")
run_case("no SOURCE_DIR" FAIL "SOURCE_DIR is not set;${usage};!BUILD_DIR is not set;!REGISTERED is not set"
         "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_a};${unit_b}")
run_case("no BUILD_DIR" FAIL "BUILD_DIR is not set;${usage};!SOURCE_DIR is not set;!REGISTERED is not set"
         "-DSOURCE_DIR=${root}" "-DREGISTERED=${unit_a};${unit_b}")
run_case("no REGISTERED" FAIL "REGISTERED is not set;${usage};!SOURCE_DIR is not set;!BUILD_DIR is not set"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}")
run_case("an empty SOURCE_DIR" FAIL "SOURCE_DIR is not set;${usage}"
         "-DSOURCE_DIR=" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_a};${unit_b}")
run_case("an empty BUILD_DIR" FAIL "BUILD_DIR is not set;${usage}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=" "-DREGISTERED=${unit_a};${unit_b}")
run_case("an empty EXCLUDE" FAIL "EXCLUDE is empty: name the directories that the gate leaves out, or leave EXCLUDE out;${usage}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_a};${unit_b}" "-DEXCLUDE=")

# ── the copy's module ────────────────────────────────────────────────────────
# A copy of build-tools that holds the check, VERSION and every module but the gate's: the check names the module that it lacks.
set(bare "${scratch}/a copy without the module")
file(COPY "${SOURCE_DIR}/VERSION" DESTINATION "${bare}")
file(COPY "${SOURCE_DIR}/modules" DESTINATION "${bare}" PATTERN "build_tools_clang_tidy.cmake" EXCLUDE)
file(COPY "${script}" DESTINATION "${bare}/checks")
set(real_script "${script}")
set(script "${bare}/checks/check_clang_tidy_units.cmake")
run_case("a copy of build-tools with no module of the gate" FAIL
         "${bare}/modules/build_tools_clang_tidy.cmake does not exist;tools/vendor.cmake of build-tools;!include could not find"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_a};${unit_b}")
set(script "${real_script}")

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_clang_tidy_units_fixtures: some of ${cases} cases failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_clang_tidy_units_fixtures: ok (${cases} cases)")
