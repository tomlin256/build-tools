# check_warning_flags_fixtures.cmake — test_warning_flags_fixtures: checks/check_warning_flags.cmake accepts a project's tree whose
# own units carry the warning flags and whose dependencies' do not, and a parent's tree in which neither its own unit nor the
# project's carries any, and refuses every other, naming each unit, entry, directory or parameter and the reason.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_warning_flags_fixtures.cmake
#
# It writes, under a new directory below SCRATCH_DIR each run, whose name holds an é, a [ and a $, so that every path that the check
# reads does: a checkout with sources in src/, tests/ and examples/ and none in docs/ or exam/, a dependency's sources in a _deps at
# its top and in another tree's _deps below it; a dependency's sources outside it, one of them in a sibling whose name begins with
# the checkout's; a parent project's sources; and build trees, below the checkout or outside it, each with a compile_commands.json in
# CMake's layout and a CMakeCache.txt that names the tree as where it was configured. The checkout is below a directory named _deps,
# as a project that is fetched into another's _deps and configured there as a top-level project of its own is, so that only a _deps
# below the checkout marks a dependency. A unit carries the flags that build_tools_get_warning_flags
# (SOURCE_DIR/modules/build_tools_warnings.cmake) gives GNU, two spaces apart among other arguments, -DNOTE="\"a b\"" among them, as
# CMake writes a define whose value is quoted, and one unit's flags are a tab and a line break apart; a path in a "command" is in
# double quotes with its $ written \$$, as CMake writes one for Make and Ninja. It runs SOURCE_DIR/checks/check_warning_flags.cmake
# over each tree as a child, as a project's ctest runs it, with COMPILER_ID=GNU, WARNINGS_AS_ERRORS=ON,
# DIRECTORIES=src;tests;examples and MIN_UNITS=10 over a project's tree, and the checkout as SOURCE_DIR, PARENT_UNIT, the parent's own
# source, and MIN_UNITS=7 over a parent's, where a case does not say otherwise. It needs no compiler and no network.
#
# What it holds:
#
#   - accepts, saying what it read: a project's tree with the option on, also spelt yes, and one with it off, also spelt 0, whose
#     units carry -Werror=deprecated-declarations and not -Werror; a dependency in the tree's own _deps, in a _deps at the top of
#     the checkout, in another tree's _deps below the checkout, outside the checkout, in a sibling of the checkout whose name begins
#     with the checkout's, in a sibling of a tree outside the checkout whose name begins with the tree's, and a source that the
#     build generates in the tree's _deps, which is not there and is read without a warning; a dependency that carries -Wall,
#     -Wextra and -Werror of its own, and one with -Wpedantic only inside a quoted argument; the units that CMake writes in the tree
#     for the project's targets, a precompiled header's, a unity build's, counted for the directory whose binary directory holds it,
#     and a generated source that is not there, read without a warning; a precompiled header's unit in a tree outside the checkout
#     read through a BINARY_DIR that is a link; the tree read through a SOURCE_DIR that is a link to the checkout, through a
#     BINARY_DIR that is a link to the tree, and a database that names the project's files through a link to the checkout; a
#     CMakeCache.txt with an entry whose name ends as CMAKE_CACHEFILE_DIR's, before it; a unit of the project with a ; inside a
#     quoted argument and with an argument that ends with a \; its flags in a response file, and in response files 8 deep, read in
#     place; a response file whose $ is doubled, as CMake writes one, read as the compiler reads it; a precompiled header given by
#     -Xclang, as CMake gives one for Clang; a unit of the project with system directories in a _deps, at the top of the checkout,
#     the _deps itself, in another tree's and in the tree's own, and below the tree, and one with system directories outside the
#     checkout, one of them not there, and the checkout's by -I and -iquote; -iwithprefixbefore after an -iprefix of the checkout,
#     in both spellings; -iwithsysroot of a directory of the checkout below another -isysroot; -isystem =<dir> below an -isysroot
#     that is not the checkout, after a --sysroot that is; a threshold set to 0; a dependency's unit with -w, a flag of its own
#     undone and the checkout as a system directory; a parent's tree, its PARENT_UNIT given through a link, one whose own unit has
#     -w and -Wno-error=<name>, one with a dependency's unit with -Wall, -Wextra and -Werror of its own, and one with a unit below
#     the tree and outside its _deps with those of the parent's;
#   - refuses, naming the unit, the entry or the directory and the reason: a unit of the project without each flag, -Werror with the
#     option on among them, with -Werror with the option off, also written --warn-error and -Xclang=-Werror, and with its flags only
#     inside a quoted argument, and with -Wall\, an argument that ends with a \, in -Wall's place; a unit of the project with -w
#     before its flags, also in a response file, in one that another names, in one read against a "directory" below the tree, and
#     written -Xclang -w, -Xclang=-w, -Wp,-w and -Xarch_arm64 -w, with --no-warnings after them, with -Wno-unused-parameter before
#     them, also written --warn-no-unused-parameter, with --warn-no-everything, with --warn-no-error, with -Wno-error and
#     -Wno-error=deprecated-declarations after them with the option off, with a warning's level set to 0 or none, and with
#     --warning-suppression-mappings; a unit of the project that takes a directory of the checkout as a system one, by each of
#     -isystem, -idirafter, -isystem-after, -cxx-isystem, -c-isystem, -objc-isystem, -objcxx-isystem, -iwithsysroot, -iframework and
#     -iframeworkwithsysroot, by -isystem, -isystem-after and -iframeworkwithsysroot joined to it, by -isystem after -isystem of an
#     empty argument, by a relative -isystem, joined or not, read against the entry's "directory", the tree's or one below it, by
#     one named through a link, also one that is not there, by -isystem in a response file as CMake writes one for a target's
#     include directories, by -Xclang -isystem, -Xclang -internal-isystem and -Xclang -internal-externc-isystem, by -Xpreprocessor
#     -isystem and by -Wp,-isystem, by --include-directory-after in both spellings, by -iwithprefix after an -iprefix of the
#     checkout, and by --include-with-prefix and --include-with-prefix-after after --include-prefix, by -isystem =<dir> and
#     -iwithsysroot below an -isysroot of the checkout, by -isystem =<dir> below a --sysroot of the checkout, and by -isystem
#     $SYSROOT<dir>, written as CMake writes it; one with a relative -isystem and no "directory", and one with a relative
#     "directory"; one with --system-header-prefix in either spelling; a response file that is not there, one named by a relative
#     path with no "directory" or a relative one to read it against, and response files 9 deep; a precompiled header's unit of the
#     project without the flags, with the advice for a unit of the tree, and a dependency's generated source in the tree's _deps
#     with -Wpedantic, without it; a directory of DIRECTORIES that holds no unit, also one whose name begins another's; a tree with
#     no dependency's unit; a dependency's unit with -Wpedantic, and one in another tree's _deps with
#     -Werror=deprecated-declarations; in a parent's tree, the project's unit with each flag, the parent's own unit with one, and a
#     dependency's unit with -Wpedantic; a PARENT_UNIT that is no unit; fewer units of the project, and fewer units of a parent's
#     tree, than MIN_UNITS; an entry with no "file", named by its index, one whose "file" is not a full path, and one with no
#     "command"; no database, and one that is not an array; a database all on one line, and one whose split at CMake's line breaks
#     would mislead, each read an entry at a time and refused for its one defect; and a tree with seven of these, every one named in
#     one run. The advice on giving the flags follows only a unit that carries them wrongly. Refused alone, having read no unit: no
#     CMakeCache.txt, one that names no CMAKE_CACHEFILE_DIR, a tree configured in a container, at a path that is not here, and a
#     copy of a tree, whose cache names the tree that it was copied from;
#   - the flags come from the module beside the check: an id that gets none from it, in either kind of tree, is refused, naming the
#     id, and a stand-in module that gives another list makes the check ask for that one;
#   - the usage, each refusal naming the parameter and the usage: no arguments, which names the six of a project's tree; each of
#     those six missing; an empty COMPILER_ID, refused by the check before the module sees it, and an empty WARNINGS_AS_ERRORS;
#     MIN_UNITS zero and not a number; a BINARY_DIR and a SOURCE_DIR that are not directories; DIRECTORIES with an empty entry, a
#     full path and a path that is not a directory of the checkout; a PARENT_UNIT that is empty, not a full path and not a file; a
#     parent's tree with none of its other parameters; and the parameters of a project's tree alone given with PARENT_UNIT.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the script and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_warning_flags_fixtures.cmake")
    endif()
endforeach()
set(script "${SOURCE_DIR}/checks/check_warning_flags.cmake")
if(NOT EXISTS "${script}")
    message(FATAL_ERROR "test_warning_flags_fixtures: ${script} does not exist")
endif()
include("${SOURCE_DIR}/modules/build_tools_warnings.cmake")
build_tools_get_warning_flags(five GNU ON)
build_tools_get_warning_flags(four GNU OFF)
# The cases on -Werror and on a dependency's unit write these flags, and need the lists to hold them.
if(NOT "-Werror" IN_LIST five OR "-Werror" IN_LIST four)
    message(FATAL_ERROR "test_warning_flags_fixtures: ${SOURCE_DIR}/modules/build_tools_warnings.cmake gives GNU the list "
                        "'${five}' with the option on and '${four}' with it off, and the cases want -Werror in the first alone")
endif()
foreach(flag IN ITEMS -Wall -Wextra -Wpedantic -Werror=deprecated-declarations)
    if(NOT flag IN_LIST four)
        message(FATAL_ERROR "test_warning_flags_fixtures: ${SOURCE_DIR}/modules/build_tools_warnings.cmake gives GNU no ${flag}, "
                            "which the cases on a dependency's unit and on a flag undone write")
    endif()
endforeach()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
file(MAKE_DIRECTORY "${SCRATCH_DIR}")
# By real path, as the check names a directory that it reads. A new name each run: on a container's bind mount of a host's files, a
# process that enters a directory removed and made again under the same name can fail to read its working directory. The é, the [
# and the $ are in every path that a case reads.
file(REAL_PATH "${SCRATCH_DIR}" scratch_root)
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${scratch_root}/José[\$x-${suffix}")
set(checkout "${scratch}/_deps/project-src")
set(parent_dir "${scratch}/parent")
set(consumer "${parent_dir}/consumer.cpp")
set(failures "")
set(cases 0)

# ── the sources ──────────────────────────────────────────────────────────────
# Unit i of the project is u<i>.cpp: 1 to 4 in src/, 5 to 8 in tests/, 9 and 10 in examples/. d3.cpp is a dependency's source at
# each place that tree()'s DEP_AT names but generated, where the build writes one and no file is.
foreach(i RANGE 1 10)
    if(i LESS_EQUAL 4)
        set(sub src)
    elseif(i LESS_EQUAL 8)
        set(sub tests)
    else()
        set(sub examples)
    endif()
    set(sub_${i} ${sub})
    file(WRITE "${checkout}/${sub}/u${i}.cpp" "int u${i}() { return ${i}; }\n")
endforeach()
set(place_checkout-deps "${checkout}/_deps/top-src")
set(place_other-tree "${checkout}/build/other/_deps/other-src")
set(place_outside "${scratch}/outside/dep-src")
set(place_fork "${checkout}-fork")
foreach(place IN ITEMS checkout-deps other-tree outside fork)
    file(WRITE "${place_${place}}/d3.cpp" "int d3() { return 3; }\n")
endforeach()
file(MAKE_DIRECTORY "${checkout}/docs" "${checkout}/exam" "${scratch}/sdk")
file(WRITE "${consumer}" "int main() { return 0; }\n")
file(WRITE "${parent_dir}/other.cpp" "int other() { return 0; }\n")
file(CREATE_LINK "${checkout}" "${scratch}/link-to-checkout" SYMBOLIC)
file(CREATE_LINK "${parent_dir}" "${scratch}/link-to-parent" SYMBOLIC)

# json(<out> <text>): <text> as a JSON string, in its quotes, with each backslash, double quote, tab and line break escaped.
function(json out text)
    string(REPLACE "\\" "\\\\" text "${text}")
    string(REPLACE "\"" "\\\"" text "${text}")
    string(REPLACE "\t" "\\t" text "${text}")
    string(REPLACE "\n" "\\n" text "${text}")
    set(${out} "\"${text}\"" PARENT_SCOPE)
endfunction()

# q(<out> <argument>): <argument> as CMake writes one that holds a character that the shell reads, as $ is, in a unit's "command"
# for Make and Ninja: in double quotes, with each \, " and ` escaped, and each $ written \$$.
function(q out argument)
    string(REPLACE "\\" "\\\\" argument "${argument}")
    string(REPLACE "\"" "\\\"" argument "${argument}")
    string(REPLACE "`" "\\`" argument "${argument}")
    string(REPLACE "$" "\\$$" argument "${argument}")
    set(${out} "\"${argument}\"" PARENT_SCOPE)
endfunction()

# entry(<file> <object> <text> [<kind>]): appends to the caller's body the entry of a unit, in CMake's layout: its "directory" is
# the caller's entry_dir, its "command" compiles <file> into <object> with <text> among other arguments, its "file" is <file>, and
# its "output" <object>. <kind> is FILE_GONE for an entry with no "file", ARGUMENTS for one with an "arguments" array in place of
# its "command", RELATIVE for one whose "file" is <file> below the checkout, as a relative path, and DIRECTORY_GONE for one with no
# "directory". ARGV3 is read only where it was given: a function sees its caller's variables, the caller's own ARGV3 among them.
function(entry file object text)
    set(kind "")
    if(ARGC GREATER 3)
        set(kind "${ARGV3}")
    endif()
    json(directory "${entry_dir}")
    set(define [[-DNOTE="\"a b\""]])
    q(file_argument "${file}")
    json(command "/usr/bin/c++    ${define} -O2 -g  ${text} -o ${object} -c ${file_argument}")
    json(output "${object}")
    if(kind STREQUAL "RELATIVE")
        file(RELATIVE_PATH relative "${checkout}" "${file}")
        json(file_text "${relative}")
    else()
        json(file_text "${file}")
    endif()
    string(APPEND body "${separator}{\n")
    if(NOT kind STREQUAL "DIRECTORY_GONE")
        string(APPEND body "  \"directory\": ${directory},\n")
    endif()
    if(kind STREQUAL "ARGUMENTS")
        json(compiler "/usr/bin/c++")
        string(APPEND body "  \"arguments\": [${compiler}, \"-c\", ${file_text}],\n")
    else()
        string(APPEND body "  \"command\": ${command},\n")
    endif()
    if(NOT kind STREQUAL "FILE_GONE")
        string(APPEND body "  \"file\": ${file_text},\n")
    endif()
    string(APPEND body "  \"output\": ${output}\n}")
    set(body "${body}" PARENT_SCOPE)
    set(separator ",\n" PARENT_SCOPE)
endfunction()

# tree(<name> [OFF] [PARENT] [OUTSIDE] [NO_EXAMPLES] [UNITY] [NO_DEPS] [NO_FILE] [NO_COMMAND] [RELATIVE_FILE] [NO_DIRECTORY] [LINKED]
#      [OWN3 <text>] [DIR3 <directory>] [PCH <text>] [GEN <text>] [CONSUMER <text>] [DEP1 <text>] [DEP_AT <place> [DEP3 <text>]]):
#      writes a build tree, and sets <name> to its path.
#
# A project's tree is <checkout>/build/<name>, or <scratch>/trees/<name> with OUTSIDE, and its compile_commands.json lists the
# project's units 1 to 10, with the list of the option on, or OFF's, and with OWN3 in unit 3's flags' place; NO_EXAMPLES leaves 9
# and 10 out, and UNITY puts in place of 5 to 8 one unit of a unity build, in <tree>/tests, with the list. PCH adds the unit of a
# precompiled header, in <tree>/CMakeFiles, with PCH as its flags, and GEN one of a source that the build generates, in
# <tree>/generated, where no file is, with GEN. A parent's tree, PARENT, is <parent_dir>/build/<name>, and lists the parent's own
# unit, consumer.cpp, with CONSUMER as its flags, then the project's units 1 to 4, taken in, with no flags, or OWN3 for unit 3. Both
# list then the units of a dependency in the tree's _deps, d1.cpp with DEP1 as its flags and d2.cpp with none, unless NO_DEPS, and
# d3.cpp with DEP3, where DEP_AT says: checkout-deps, other-tree, outside and fork, its sources above, generated,
# <tree>/_deps/gen-build, where no file is, or tree-sibling, <tree>-sibling, a sibling of a tree OUTSIDE the checkout. NO_FILE takes
# unit 5's "file" away, NO_COMMAND gives unit 4 an "arguments" array in place of its "command", RELATIVE_FILE gives unit 6 a "file"
# relative to the checkout, NO_DIRECTORY takes unit 3's "directory" away and DIR3 makes it <directory>, and LINKED names the
# project's units through a link to the checkout. Each other "directory" is the tree's. Its CMakeCache.txt is as CMake writes it,
# with the tree's directory in CMAKE_CACHEFILE_DIR, among other entries.
function(tree name)
    cmake_parse_arguments(PARSE_ARGV 1 arg
                          "OFF;PARENT;OUTSIDE;NO_EXAMPLES;UNITY;NO_DEPS;NO_FILE;NO_COMMAND;RELATIVE_FILE;NO_DIRECTORY;LINKED"
                          "OWN3;DIR3;PCH;GEN;CONSUMER;DEP1;DEP_AT;DEP3" "")
    if(arg_PARENT)
        set(dir "${parent_dir}/build/${name}")
        set(own_flags "")
        set(last_unit 4)
    else()
        set(dir "${checkout}/build/${name}")
        if(arg_OUTSIDE)
            set(dir "${scratch}/trees/${name}")
        endif()
        set(own_flags ${five})
        if(arg_OFF)
            set(own_flags ${four})
        endif()
        set(last_unit 10)
        if(arg_NO_EXAMPLES)
            set(last_unit 8)
        endif()
    endif()
    set(base "${checkout}")
    if(arg_LINKED)
        set(base "${scratch}/link-to-checkout")
    endif()
    file(MAKE_DIRECTORY "${dir}")
    set(body "")
    set(separator "")
    set(entry_dir "${dir}")
    list(JOIN own_flags "  " own_text)

    if(arg_PARENT)
        entry("${consumer}" "CMakeFiles/consumer.dir/consumer.cpp.o" "${arg_CONSUMER}")
    endif()
    foreach(i RANGE 1 ${last_unit})
        if(arg_UNITY AND i GREATER_EQUAL 5 AND i LESS_EQUAL 8)
            if(i EQUAL 5)
                set(unity "${dir}/tests/CMakeFiles/t.dir/Unity/unity_0_cxx.cxx")
                file(WRITE "${unity}" "#include \"${checkout}/tests/u5.cpp\"\n")
                entry("${unity}" "tests/CMakeFiles/t.dir/Unity/unity_0_cxx.cxx.o" "${own_text}")
            endif()
            continue()
        endif()
        if(i EQUAL 3 AND DEFINED arg_OWN3)
            set(text "${arg_OWN3}")
        elseif(i EQUAL 7)
            list(JOIN own_flags "\t\n  " text)
        else()
            set(text "${own_text}")
        endif()
        set(kind "")
        if(i EQUAL 4 AND arg_NO_COMMAND)
            set(kind ARGUMENTS)
        elseif(i EQUAL 5 AND arg_NO_FILE)
            set(kind FILE_GONE)
        elseif(i EQUAL 6 AND arg_RELATIVE_FILE)
            set(kind RELATIVE)
        elseif(i EQUAL 3 AND arg_NO_DIRECTORY)
            set(kind DIRECTORY_GONE)
        endif()
        if(i EQUAL 3 AND DEFINED arg_DIR3)
            set(entry_dir "${arg_DIR3}")
        endif()
        entry("${base}/${sub_${i}}/u${i}.cpp" "CMakeFiles/app.dir/u${i}.cpp.o" "${text}" ${kind})
        set(entry_dir "${dir}")
    endforeach()
    if(DEFINED arg_PCH)
        file(WRITE "${dir}/CMakeFiles/app.dir/cmake_pch.hxx.cxx" "/* generated by CMake */\n")
        entry("${dir}/CMakeFiles/app.dir/cmake_pch.hxx.cxx" "CMakeFiles/app.dir/cmake_pch.hxx.pch" "${arg_PCH}")
    endif()
    if(DEFINED arg_GEN)
        entry("${dir}/generated/gen.cpp" "CMakeFiles/app.dir/generated/gen.cpp.o" "${arg_GEN}")
    endif()
    if(NOT arg_NO_DEPS)
        file(WRITE "${dir}/_deps/dep-src/d1.cpp" "int d1() { return 1; }\n")
        file(WRITE "${dir}/_deps/dep-src/d2.cpp" "int d2() { return 2; }\n")
        entry("${dir}/_deps/dep-src/d1.cpp" "_deps/dep-build/CMakeFiles/dep.dir/d1.cpp.o" "${arg_DEP1}")
        entry("${dir}/_deps/dep-src/d2.cpp" "_deps/dep-build/CMakeFiles/dep.dir/d2.cpp.o" "")
    endif()
    if(DEFINED arg_DEP_AT)
        if(arg_DEP_AT STREQUAL "generated")
            set(source "${dir}/_deps/gen-build/d3.cpp")
        elseif(arg_DEP_AT STREQUAL "tree-sibling")
            set(source "${dir}-sibling/d3.cpp")
            file(WRITE "${source}" "int d3() { return 3; }\n")
        else()
            set(source "${place_${arg_DEP_AT}}/d3.cpp")
        endif()
        entry("${source}" "CMakeFiles/third.dir/d3.cpp.o" "${arg_DEP3}")
    endif()
    file(WRITE "${dir}/compile_commands.json" "[\n${body}\n]")
    file(WRITE "${dir}/CMakeCache.txt"
         "# This is the CMakeCache file.\n# For build in directory: ${dir}\n# KEY:TYPE=VALUE\n\n"
         "//Path to a program.\nCMAKE_AR:FILEPATH=/usr/bin/ar\n\n"
         "########################\n# INTERNAL cache entries\n########################\n\n"
         "//This is the directory where this CMakeCache.txt was created\nCMAKE_CACHEFILE_DIR:INTERNAL=${dir}\n"
         "//Major version of cmake used to create the current loaded cache\nCMAKE_CACHE_MAJOR_VERSION:INTERNAL=4\n")
    set(${name} "${dir}" PARENT_SCOPE)
endfunction()

# configured_at(<tree> <dir>): rewrites the CMakeCache.txt of <tree> as CMake writes it where it configures the tree at <dir>, as for
# a tree configured there and copied or moved to <tree> since.
function(configured_at tree dir)
    file(READ "${tree}/CMakeCache.txt" text)
    string(REPLACE "${tree}" "${dir}" text "${text}")
    file(WRITE "${tree}/CMakeCache.txt" "${text}")
endfunction()

# run_case(<label> <want> <needles> <script> <arguments>): runs <script> with <arguments>, a text of bracket arguments, each a
# parameter, and requires <want>, PASS for an exit of 0 or FAIL for any other, and an output that says each of <needles>, a list,
# and does not say a needle that starts with !. The output and the error output are read as one, with each run of white space as
# one space, as CMake wraps the lines of an error. A [ in a path would fold a list, so each argument reaches the child in a bracket
# argument of a call that cmake_language(EVAL) runs, and the needles are split with their [ and ] encoded.
function(run_case label want needles script arguments)
    cmake_language(EVAL CODE "execute_process(COMMAND [==[${CMAKE_COMMAND}]==] ${arguments} -P [==[${script}]==] "
                             "RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)")
    string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(want STREQUAL "PASS" AND NOT rc EQUAL 0)
        string(APPEND failures "\n  ${label}: refused (${rc}), want a pass: ${text}")
    elseif(want STREQUAL "FAIL" AND rc EQUAL 0)
        string(APPEND failures "\n  ${label}: passed, want a refusal: ${text}")
    endif()
    string(REPLACE "[" "<lbracket>" needles "${needles}")
    string(REPLACE "]" "<rbracket>" needles "${needles}")
    foreach(needle IN LISTS needles)
        string(REPLACE "<lbracket>" "[" needle "${needle}")
        string(REPLACE "<rbracket>" "]" needle "${needle}")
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

# scan_project(<label> <want> <needles> <tree> [SOURCE <dir>] [ID <id>] [AS_ERRORS <value>] [DIRECTORIES <dirs>] [MIN_UNITS <n>]
#              [SCRIPT <script>] [OMIT <parameter>...] [EXTRA <argument>...]): run_case over a project's tree, <tree> as its
# BINARY_DIR, the checkout as its SOURCE_DIR, and the parameters of a project's tree as above unless a keyword gives another value,
# an empty one included, or OMIT leaves the parameter out. EXTRA adds arguments that hold no path.
function(scan_project label want needles tree)
    cmake_parse_arguments(PARSE_ARGV 4 arg "" "SOURCE;ID;AS_ERRORS;DIRECTORIES;MIN_UNITS;SCRIPT" "OMIT;EXTRA")
    set(value_BINARY_DIR "${tree}")
    set(value_SOURCE_DIR "${checkout}")
    set(value_COMPILER_ID GNU)
    set(value_WARNINGS_AS_ERRORS ON)
    set(value_DIRECTORIES "src;tests;examples")
    set(value_MIN_UNITS 10)
    set(run_script "${script}")
    foreach(pair IN ITEMS SOURCE:value_SOURCE_DIR ID:value_COMPILER_ID AS_ERRORS:value_WARNINGS_AS_ERRORS
                          DIRECTORIES:value_DIRECTORIES MIN_UNITS:value_MIN_UNITS SCRIPT:run_script)
        string(REPLACE ":" ";" pair "${pair}")
        list(GET pair 0 keyword)
        list(GET pair 1 variable)
        if(DEFINED arg_${keyword})
            set(${variable} "${arg_${keyword}}")
        endif()
    endforeach()
    set(arguments "")
    foreach(name IN ITEMS BINARY_DIR SOURCE_DIR COMPILER_ID WARNINGS_AS_ERRORS DIRECTORIES MIN_UNITS)
        if(NOT name IN_LIST arg_OMIT)
            string(APPEND arguments " [==[-D${name}=${value_${name}}]==]")
        endif()
    endforeach()
    foreach(argument IN LISTS arg_EXTRA)
        string(APPEND arguments " [==[${argument}]==]")
    endforeach()
    run_case("${label}" ${want} "${needles}" "${run_script}" "${arguments}")
    set(cases ${cases} PARENT_SCOPE)
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

# scan_parent(<label> <want> <needles> <tree> [SOURCE <dir>] [ID <id>] [PARENT_UNIT <file>] [MIN_UNITS <n>] [OMIT <parameter>...]
#             [EXTRA <argument>...]): run_case over a parent's tree, as scan_project does over a project's.
function(scan_parent label want needles tree)
    cmake_parse_arguments(PARSE_ARGV 4 arg "" "SOURCE;ID;PARENT_UNIT;MIN_UNITS" "OMIT;EXTRA")
    set(value_BINARY_DIR "${tree}")
    set(value_SOURCE_DIR "${checkout}")
    set(value_COMPILER_ID GNU)
    set(value_PARENT_UNIT "${consumer}")
    set(value_MIN_UNITS 7)
    foreach(pair IN ITEMS SOURCE:value_SOURCE_DIR ID:value_COMPILER_ID PARENT_UNIT:value_PARENT_UNIT MIN_UNITS:value_MIN_UNITS)
        string(REPLACE ":" ";" pair "${pair}")
        list(GET pair 0 keyword)
        list(GET pair 1 variable)
        if(DEFINED arg_${keyword})
            set(${variable} "${arg_${keyword}}")
        endif()
    endforeach()
    set(arguments "")
    foreach(name IN ITEMS BINARY_DIR SOURCE_DIR COMPILER_ID PARENT_UNIT MIN_UNITS)
        if(NOT name IN_LIST arg_OMIT)
            string(APPEND arguments " [==[-D${name}=${value_${name}}]==]")
        endif()
    endforeach()
    foreach(argument IN LISTS arg_EXTRA)
        string(APPEND arguments " [==[${argument}]==]")
    endforeach()
    run_case("${label}" ${want} "${needles}" "${script}" "${arguments}")
    set(cases ${cases} PARENT_SCOPE)
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

list(JOIN five " " five_text)
list(JOIN four " " four_text)
list(JOIN five ", " five_list)
list(JOIN five "  " own3)
list(JOIN four "  " own3_off)
set(markers "-Wpedantic or -Werror=deprecated-declarations")
set(advice "build_tools_add_target_options")
set(tree_advice "build a dependency below the tree's _deps")
set(parent_advice "PROJECT_IS_TOP_LEVEL")
set(usage "usage: cmake -DBINARY_DIR=<tree> -DSOURCE_DIR=<checkout> -DCOMPILER_ID=<id> -DWARNINGS_AS_ERRORS=<bool>")
set(parent_usage "or: cmake -DBINARY_DIR=<tree> -DSOURCE_DIR=<checkout> -DCOMPILER_ID=<id> -DPARENT_UNIT=<file> -DMIN_UNITS=<n>")
set(u3 "src/u3.cpp")
set(system_text "a directory of the project, as a system one")
set(undo_text "and a -Wno- option, or a warning's level set to 0 or none, can undo the flags")
q(q_checkout "${checkout}")
q(q_src "${checkout}/src")
q(q_tests "${checkout}/tests")
q(q_checkout_slash "${checkout}/")
q(q_sdk "${scratch}/sdk")

# ── accepts ──────────────────────────────────────────────────────────────────
tree(on)
set(carried "the 10 units of the project carry ${five_text} (4 below src, 4 below tests, 2 below examples)")
set(carried11 "the 11 units of the project carry ${five_text} (4 below src, 4 below tests, 2 below examples)")
set(kept "with nothing that undoes them and no directory of the project taken as a system one")
foreach(value IN ITEMS ON yes)
    scan_project("a project's tree, the option ${value}" PASS
                 "${carried}, ${kept}, and none of the 2 units of the dependencies carries ${markers}" "${on}" AS_ERRORS ${value})
endforeach()

tree(off OFF)
foreach(value IN ITEMS OFF 0)
    scan_project("a project's tree, the option ${value}" PASS "the 10 units of the project carry ${four_text} and not -Werror"
                 "${off}" AS_ERRORS ${value})
endforeach()

foreach(place IN ITEMS checkout-deps other-tree outside fork generated)
    tree(dep_${place} DEP_AT ${place})
endforeach()
set(three "none of the 3 units of the dependencies carries")
scan_project("a dependency in a _deps at the top of the checkout" PASS "${carried};${three}" "${dep_checkout-deps}")
scan_project("a dependency in another tree's _deps, below the checkout" PASS "${carried};${three}" "${dep_other-tree}")
scan_project("a dependency outside the checkout" PASS "${carried};${three}" "${dep_outside}")
scan_project("a dependency in a sibling of the checkout whose name begins with the checkout's" PASS "${carried};${three}"
             "${dep_fork}")
scan_project("a dependency's source that the build generates in the tree's _deps, which is not there" PASS
             "${carried};${three};!does not refer to an existing path" "${dep_generated}")
tree(dep_tree_sibling OUTSIDE DEP_AT tree-sibling)
scan_project("a dependency in a sibling of a tree outside the checkout, whose name begins with the tree's" PASS
             "${carried};${three}" "${dep_tree_sibling}")

tree(dep_own_flags DEP1 "-Wall  -Wextra  -Werror")
scan_project("a dependency that carries -Wall, -Wextra and -Werror of its own" PASS "${carried}" "${dep_own_flags}")

tree(dep_quoted DEP1 "\"-DNOTE=built without -Wpedantic here\"")
scan_project("a dependency with -Wpedantic only inside a quoted argument" PASS "${carried}" "${dep_quoted}")

# The units that CMake writes in the tree for the project's own targets.
tree(pch PCH "${own3}")
scan_project("a precompiled header's unit of the project in the tree" PASS "${carried11}" "${pch}")
tree(unity UNITY)
scan_project("a unity build's unit of the project, counted for the directory whose binary directory holds it" PASS
             "the 7 units of the project carry ${five_text} (4 below src, 1 below tests, 2 below examples)" "${unity}" MIN_UNITS 7)
tree(generated GEN "${own3}")
scan_project("a source of the project that the build generates in the tree, outside _deps, which is not there" PASS
             "${carried11};!does not refer to an existing path" "${generated}")
tree(pch_outside OUTSIDE PCH "${own3}")
file(CREATE_LINK "${pch_outside}" "${scratch}/link-to-pch-outside" SYMBOLIC)
scan_project("a precompiled header's unit in a tree outside the checkout, read through a BINARY_DIR that is a link" PASS
             "${carried11}" "${scratch}/link-to-pch-outside")

scan_project("a SOURCE_DIR that is a link to the checkout" PASS "${carried}" "${on}" SOURCE "${scratch}/link-to-checkout")

file(CREATE_LINK "${on}" "${scratch}/link-to-on" SYMBOLIC)
scan_project("a BINARY_DIR that is a link to the tree" PASS "${carried}" "${scratch}/link-to-on")

# CMake sorts the internal entries, and one whose name ends as CMAKE_CACHEFILE_DIR's can come first.
tree(cache_lookalike)
file(READ "${cache_lookalike}/CMakeCache.txt" cache)
string(REPLACE "########################\n\n" "########################\n\nA_CMAKE_CACHEFILE_DIR:INTERNAL=${scratch}/nowhere\n" cache
       "${cache}")
file(WRITE "${cache_lookalike}/CMakeCache.txt" "${cache}")
scan_project("a CMakeCache.txt with an entry whose name ends as CMAKE_CACHEFILE_DIR's, before it" PASS "${carried}"
             "${cache_lookalike}")

tree(linked LINKED)
scan_project("a database that names the project's files through a link to the checkout" PASS "${carried}" "${linked}")

# An argument as the shell splits a command line: a ; inside quotes is one argument's, and a \ at an argument's end its last.
tree(semicolon OWN3 "${own3}  \"-DLIST=a;-Wno-all\"")
scan_project("a unit of the project with a ; inside a quoted argument" PASS "${carried}" "${semicolon}")
tree(backslash OWN3 "\"-DPATH=x\\\\\"  ${own3}")
scan_project("a unit of the project with an argument that ends with a \\, before its flags" PASS "${carried}" "${backslash}")

# Response files, read in place against the entry's "directory", as the compiler reads them.
tree(rsp_flags OWN3 "@CMakeFiles/app.dir/flags.rsp")
file(WRITE "${rsp_flags}/CMakeFiles/app.dir/flags.rsp" "${own3}\n")
scan_project("a unit of the project whose flags are in a response file, read in place" PASS "${carried}" "${rsp_flags}")
tree(rsp_8 OWN3 "@CMakeFiles/app.dir/r1.rsp")
foreach(k RANGE 1 7)
    math(EXPR next "${k} + 1")
    file(WRITE "${rsp_8}/CMakeFiles/app.dir/r${k}.rsp" "-DDEPTH${k}  @CMakeFiles/app.dir/r${next}.rsp\n")
endforeach()
file(WRITE "${rsp_8}/CMakeFiles/app.dir/r8.rsp" "${own3}\n")
scan_project("a unit of the project whose flags are in response files 8 deep, read in place" PASS "${carried}" "${rsp_8}")
tree(rsp_doubled OWN3 "${own3}  @CMakeFiles/app.dir/includes_CXX.rsp")
string(REPLACE "$" "\\$$" doubled "${checkout}/src")
file(WRITE "${rsp_doubled}/CMakeFiles/app.dir/includes_CXX.rsp" "-isystem \"${doubled}\"\n")
scan_project("a response file whose $ is doubled, as CMake writes one, which the compiler reads as two" PASS "${carried}, ${kept}"
             "${rsp_doubled}")

q(q_pch "${checkout}/build/pch_user/CMakeFiles/app.dir/cmake_pch.hxx.pch")
q(q_hxx "${checkout}/build/pch_user/CMakeFiles/app.dir/cmake_pch.hxx")
tree(pch_user OWN3 "${own3}  -Xclang -include-pch -Xclang ${q_pch}  -Xclang -include -Xclang ${q_hxx}")
scan_project("a precompiled header given by -Xclang, as CMake gives one for Clang, read through" PASS "${carried}, ${kept}"
             "${pch_user}")

# A system directory that is not the project's: in a _deps, at the top of the checkout, the _deps itself, in another tree's and in
# the tree's own, joined to its option or not; below the tree, where the build writes; outside the checkout, one of them not there.
set(system_deps "${checkout}/build/system_deps")
q(a "${place_checkout-deps}")
q(b "${checkout}/_deps")
q(c "-isystem${place_other-tree}")
q(d "${system_deps}/_deps/dep-src")
q(e "${system_deps}/generated")
tree(system_deps OWN3 "${own3}  -isystem ${a}  -isystem ${b}  ${c}  -idirafter ${d}  -isystem ${e}")
scan_project("a unit of the project with system directories in a _deps and below the tree" PASS "${carried}, ${kept}"
             "${system_deps}")
q(a "${place_outside}")
q(b "${scratch}/nowhere/Frameworks")
tree(system_outside OWN3 "${own3}  -isystem ${a}  -iframework ${b}  -I ${q_src}  -iquote ${q_tests}")
scan_project("a unit of the project with system directories outside the checkout, and the checkout's by -I and -iquote" PASS
             "${carried}, ${kept};!does not refer to an existing path" "${system_outside}")
tree(prefix_before OWN3 "${own3}  -iprefix ${q_checkout_slash}  -iwithprefixbefore src  --include-with-prefix-before=tests")
scan_project("-iwithprefixbefore after an -iprefix of the checkout, in both spellings" PASS "${carried}, ${kept}"
             "${prefix_before}")
tree(sysroot_other OWN3 "${own3}  -isysroot ${q_sdk}  -iwithsysroot ${q_src}")
scan_project("-iwithsysroot of a directory of the checkout below another -isysroot" PASS "${carried}, ${kept}" "${sysroot_other}")
q(a "--sysroot=${checkout}")
tree(sysroot_last OWN3 "${own3}  ${a}  -isysroot ${q_sdk}  -isystem =/src")
scan_project("-isystem =<dir> below an -isysroot that is not the checkout, after a --sysroot that is" PASS "${carried}, ${kept}"
             "${sysroot_last}")
tree(threshold OWN3 "${own3}  -Wframe-larger-than=0  -Wstack-usage=0")
scan_project("a unit of the project with a threshold set to 0" PASS "${carried}, ${kept}" "${threshold}")

tree(dep_undone DEP1 "-Wall  -Wno-all  -w  -Werror  -Wno-error=unused-variable  -isystem ${q_src}")
scan_project("a dependency's unit with -w, a flag of its own undone and the checkout as a system directory" PASS "${carried}"
             "${dep_undone}")

tree(parent PARENT)
set(parent_carried "neither ${consumer}, one of its 7 units, nor the 4 units of the project carries ${five_text}")
scan_parent("a parent's tree" PASS "${parent_carried}, and none of the 2 others carries ${markers}" "${parent}")
scan_parent("a parent's tree, its PARENT_UNIT given through a link" PASS "one of its 7 units" "${parent}"
            PARENT_UNIT "${scratch}/link-to-parent/consumer.cpp")
tree(parent_silenced PARENT CONSUMER "-w  -Wno-error=unused-variable")
scan_parent("a parent's tree whose own unit has -w and -Wno-error=<name>" PASS "${parent_carried}" "${parent_silenced}")
tree(parent_dep_own PARENT DEP1 "-Wall  -Wextra  -Werror")
scan_parent("in a parent's tree, a dependency's unit with -Wall, -Wextra and -Werror of its own" PASS "${parent_carried}"
            "${parent_dep_own}")
tree(parent_pch PARENT PCH "-Wall  -Wextra  -Werror")
scan_parent("in a parent's tree, a unit below the tree and outside its _deps, with -Wall, -Wextra and -Werror of the parent's" PASS
            "one of its 8 units, nor the 4 units of the project carries" "${parent_pch}")

# ── refuses ──────────────────────────────────────────────────────────────────
set(k 0)
foreach(flag IN LISTS five)
    math(EXPR k "${k} + 1")
    set(rest ${five})
    list(REMOVE_ITEM rest "${flag}")
    list(JOIN rest "  " text)
    tree(own_without_${k} OWN3 "${text}")
    scan_project("a unit of the project without ${flag}, the option on" FAIL
                 "1 problem;${u3}: the project's unit has no ${flag};${advice};!${tree_advice};!${checkout}/${u3}"
                 "${own_without_${k}}")
endforeach()

tree(own_werror OFF OWN3 "${own3}")
scan_project("a unit of the project with -Werror, the option off" FAIL
             "1 problem;${u3}: the project's unit has -Werror, which the list has not, for WARNINGS_AS_ERRORS is 'OFF';${advice}"
             "${own_werror}" AS_ERRORS OFF)
foreach(spelling IN ITEMS --warn-error -Xclang=-Werror)
    tree(own_werror_${spelling} OFF OWN3 "${own3_off}  ${spelling}")
    scan_project("a unit of the project with -Werror written ${spelling}, the option off" FAIL
                 "1 problem;${u3}: the project's unit has -Werror (written ${spelling}), which the list has not;${advice}"
                 "${own_werror_${spelling}}" AS_ERRORS OFF)
endforeach()

tree(own_quoted OWN3 "\"-DNOTE=built with ${five_text}\"")
scan_project("a unit of the project with its flags only inside a quoted argument" FAIL
             "${u3}: the project's unit has no ${five_list}" "${own_quoted}")
set(rest ${five})
list(REMOVE_ITEM rest -Wall)
list(JOIN rest "  " text)
tree(own_backslash OWN3 "\"-Wall\\\\\"  ${text}")
scan_project("a unit of the project with -Wall\\, an argument that ends with a \\, in -Wall's place" FAIL
             "1 problem;${u3}: the project's unit has no -Wall;${advice}" "${own_backslash}")

# A flag undone: -w, --no-warnings and any -Wno- option, each wherever it stands, as one from CXXFLAGS in the environment, ahead of
# the flags, does, and each as the compiler reads it: from a response file, passed on by -Xclang, -Wp or -Xarch_<arch>, or in its
# long spelling.
set(silences "which silences every warning wherever it stands")
tree(own_w OWN3 "-w  ${own3}")
scan_project("a unit of the project with -w before its flags" FAIL "1 problem;${u3}: the project's unit has -w, ${silences};${advice}"
             "${own_w}")
tree(own_w_rsp OWN3 "${own3}  @CMakeFiles/app.dir/flags.rsp")
file(WRITE "${own_w_rsp}/CMakeFiles/app.dir/flags.rsp" "-DX  -w\n")
scan_project("a unit of the project with -w in a response file" FAIL
             "1 problem;${u3}: the project's unit has -w (written @CMakeFiles/app.dir/flags.rsp), ${silences};${advice}"
             "${own_w_rsp}")
tree(own_w_nested OWN3 "${own3}  @CMakeFiles/app.dir/outer.rsp")
file(WRITE "${own_w_nested}/CMakeFiles/app.dir/outer.rsp" "-DX @CMakeFiles/app.dir/inner.rsp\n")
file(WRITE "${own_w_nested}/CMakeFiles/app.dir/inner.rsp" "-w\n")
scan_project("a unit of the project with -w in a response file that another names" FAIL
             "1 problem;${u3}: the project's unit has -w (written @CMakeFiles/app.dir/outer.rsp), ${silences}" "${own_w_nested}")
set(k 0)
foreach(spelling IN ITEMS "-Xclang -w" "-Xclang=-w" "-Wp,-w" "-Xarch_arm64 -w")
    math(EXPR k "${k} + 1")
    tree(own_w_${k} OWN3 "${own3}  ${spelling}")
    scan_project("a unit of the project with -w written ${spelling}" FAIL
                 "1 problem;${u3}: the project's unit has -w (written ${spelling}), ${silences};${advice}" "${own_w_${k}}")
endforeach()
tree(own_no_warnings OWN3 "${own3}  --no-warnings")
scan_project("a unit of the project with --no-warnings after its flags" FAIL
             "1 problem;${u3}: the project's unit has --no-warnings, which silences every warning" "${own_no_warnings}")
tree(own_negation OWN3 "-Wno-unused-parameter  ${own3}")
scan_project("a unit of the project with -Wno-unused-parameter before its flags" FAIL
             "1 problem;${u3}: the project's unit has -Wno-unused-parameter, ${undo_text};${advice}" "${own_negation}")
foreach(name IN ITEMS unused-parameter everything error)
    tree(own_warn_${name} OWN3 "${own3}  --warn-no-${name}")
    scan_project("a unit of the project with --warn-no-${name}" FAIL
                 "1 problem;${u3}: the project's unit has -Wno-${name} (written --warn-no-${name}), ${undo_text};${advice}"
                 "${own_warn_${name}}")
endforeach()
tree(own_negations_off OFF OWN3 "${own3_off}  -Wno-error  -Wno-error=deprecated-declarations")
scan_project("a unit of the project with -Wno-error and -Wno-error=deprecated-declarations after its flags, the option off" FAIL
             "1 problem;${u3}: the project's unit has -Wno-error, -Wno-error=deprecated-declarations, ${undo_text}"
             "${own_negations_off}" AS_ERRORS OFF)
tree(own_levels OWN3 "${own3}  -Wformat=0  -Wimplicit-fallthrough=0  -Wnormalized=none")
scan_project("a unit of the project with a warning's level set to 0 or none" FAIL
             "1 problem;${u3}: the project's unit has -Wformat=0, -Wimplicit-fallthrough=0, -Wnormalized=none, ${undo_text}"
             "${own_levels}")
q(a "--warning-suppression-mappings=${checkout}/suppressions.txt")
tree(own_mappings OWN3 "${own3}  ${a}")
set(needles "1 problem" "${u3}: the project's unit has --warning-suppression-mappings=${checkout}/suppressions.txt, which"
            "silences the warnings that its file names" "${advice}")
scan_project("a unit of the project with --warning-suppression-mappings" FAIL "${needles}" "${own_mappings}")

# A directory of the project taken as a system one: by each option, as the next argument and, for those whose names begin as
# another's, joined to it; relative, read against the entry's "directory"; through a link to the checkout; as the compiler reads
# its arguments. --system-header-prefix in either spelling.
set(takes_src "which takes ${checkout}/src, ${system_text}")
set(k 0)
foreach(option IN ITEMS -isystem -idirafter -isystem-after -cxx-isystem -c-isystem -objc-isystem -objcxx-isystem -iwithsysroot
                        -iframework -iframeworkwithsysroot)
    math(EXPR k "${k} + 1")
    tree(system_${k} OWN3 "${own3}  ${option} ${q_src}")
    scan_project("a unit of the project with ${option} of a directory of the checkout" FAIL
                 "1 problem;${u3}: the project's unit has ${option} ${checkout}/src, ${takes_src};${advice}" "${system_${k}}")
endforeach()
foreach(option IN ITEMS -isystem -isystem-after -iframeworkwithsysroot)
    math(EXPR k "${k} + 1")
    q(a "${option}${checkout}/src")
    tree(system_${k} OWN3 "${own3}  ${a}")
    scan_project("a unit of the project with ${option} joined to a directory of the checkout" FAIL
                 "1 problem;${u3}: the project's unit has ${option}${checkout}/src, ${takes_src}" "${system_${k}}")
endforeach()
tree(system_relative OWN3 "${own3}  -isystem ../../src")
scan_project("a unit of the project with -isystem of a relative directory, read against the entry's \"directory\"" FAIL
             "1 problem;${u3}: the project's unit has -isystem ../../src, ${takes_src}" "${system_relative}")
tree(system_after_empty OWN3 "${own3}  -isystem \"\"  -isystem ${q_src}")
scan_project("a unit of the project with -isystem of a directory of the checkout after -isystem of an empty argument" FAIL
             "1 problem;${u3}: the project's unit has -isystem ${checkout}/src, ${takes_src}" "${system_after_empty}")
tree(prefix_empty OWN3 "${own3}  -iprefix ${q_src}  -iwithprefix \"\"")
scan_project("a unit of the project with -iwithprefix of an empty argument after an -iprefix of a directory of the checkout" FAIL
             "1 problem;${u3}: the project's unit has -iwithprefix \"\", ${takes_src}" "${prefix_empty}")
tree(system_relative_joined OWN3 "${own3}  -isystem../../src")
scan_project("a unit of the project with -isystem joined to a relative directory" FAIL
             "1 problem;${u3}: the project's unit has -isystem../../src, ${takes_src}" "${system_relative_joined}")
tree(system_subdir OWN3 "${own3}  -isystem ../../../src" DIR3 "${checkout}/build/system_subdir/src")
scan_project("a unit of the project with a relative -isystem, read against a \"directory\" below the tree" FAIL
             "1 problem;${u3}: the project's unit has -isystem ../../../src, ${takes_src}" "${system_subdir}")
q(a "${scratch}/link-to-checkout/generated")
tree(system_gone_linked OWN3 "${own3}  -isystem ${a}")
scan_project("a unit of the project with -isystem of a directory of the checkout that is not there, named through a link" FAIL
             "1 problem;${u3}: the project's unit has -isystem ${scratch}/link-to-checkout/generated, which takes ${checkout}/generated"
             "${system_gone_linked}")
q(a "${scratch}/link-to-checkout/tests")
tree(system_linked OWN3 "${own3}  -isystem ${a}")
scan_project("a unit of the project with -isystem of a directory of the checkout named through a link" FAIL
             "1 problem;${u3}: the project's unit has -isystem ${scratch}/link-to-checkout/tests, which takes ${checkout}/tests"
             "${system_linked}")
set(no_full_directory "a relative directory, and its entry has no \"directory\" that is a full path")
tree(system_no_directory NO_DIRECTORY OWN3 "${own3}  -isystem src")
scan_project("a unit of the project with -isystem of a relative directory, and no \"directory\"" FAIL
             "1 problem;${u3}: the project's unit has -isystem src, ${no_full_directory};!${advice}" "${system_no_directory}")
tree(system_relative_directory DIR3 "build" OWN3 "${own3}  -isystem src")
scan_project("a unit of the project with -isystem of a relative directory, and a relative \"directory\"" FAIL
             "1 problem;${u3}: the project's unit has -isystem src, ${no_full_directory};!${advice}"
             "${system_relative_directory}")

tree(system_rsp OWN3 "${own3}  @CMakeFiles/app.dir/includes_CXX.rsp")
file(WRITE "${system_rsp}/CMakeFiles/app.dir/includes_CXX.rsp" "-I\"${checkout}/tests\" -isystem \"${checkout}/src\"\n")
set(needles "1 problem" "${u3}: the project's unit has -isystem ${checkout}/src (written @CMakeFiles/app.dir/includes_CXX.rsp),"
            "(written @CMakeFiles/app.dir/includes_CXX.rsp), ${takes_src}" "${advice}")
scan_project("a unit of the project with -isystem in a response file, as CMake writes one for a target's include directories" FAIL
             "${needles}" "${system_rsp}")
# Read against the entry's "directory", which is not the tree's.
tree(rsp_subdir OWN3 "${own3}  @CMakeFiles/app.dir/flags.rsp" DIR3 "${checkout}/build/rsp_subdir/src")
file(WRITE "${rsp_subdir}/src/CMakeFiles/app.dir/flags.rsp" "-w\n")
scan_project("a unit of the project with -w in a response file read against a \"directory\" below the tree" FAIL
             "1 problem;${u3}: the project's unit has -w (written @CMakeFiles/app.dir/flags.rsp), ${silences}" "${rsp_subdir}")
set(k 0)
foreach(pass IN ITEMS "-Xclang -isystem -Xclang" "-Xclang -internal-isystem -Xclang" "-Xclang -internal-externc-isystem -Xclang"
                      "-Xpreprocessor -isystem -Xpreprocessor")
    math(EXPR k "${k} + 1")
    string(REGEX REPLACE "^[^ ]+ ([^ ]+) .*$" "\\1" option "${pass}")
    tree(system_pass_${k} OWN3 "${own3}  ${pass} ${q_src}")
    set(needles "1 problem" "${u3}: the project's unit has ${option} ${checkout}/src (written ${pass} ${checkout}/src),"
                "(written ${pass} ${checkout}/src), ${takes_src}" "${advice}")
    scan_project("a unit of the project with ${pass} <dir> of a directory of the checkout" FAIL "${needles}"
                 "${system_pass_${k}}")
endforeach()
q(a "-Wp,-isystem,${checkout}/src")
tree(system_wp OWN3 "${own3}  ${a}")
scan_project("a unit of the project with -Wp,-isystem,<dir> of a directory of the checkout" FAIL
             "1 problem;${u3}: the project's unit has -isystem ${checkout}/src (written -Wp,-isystem,${checkout}/src), ${takes_src}"
             "${system_wp}")
q(a "--include-directory-after=${checkout}/src")
tree(system_after_joined OWN3 "${own3}  ${a}")
set(needles "1 problem" "${u3}: the project's unit has -idirafter${checkout}/src (written --include-directory-after="
            "(written --include-directory-after=${checkout}/src), ${takes_src}")
scan_project("a unit of the project with --include-directory-after=<dir> of a directory of the checkout" FAIL "${needles}"
             "${system_after_joined}")
tree(system_after OWN3 "${own3}  --include-directory-after ${q_src}")
set(needles "1 problem" "${u3}: the project's unit has -idirafter ${checkout}/src (written --include-directory-after "
            "(written --include-directory-after ${checkout}/src), ${takes_src}")
scan_project("a unit of the project with --include-directory-after <dir> of a directory of the checkout" FAIL "${needles}"
             "${system_after}")
tree(system_prefix OWN3 "${own3}  -iprefix ${q_checkout_slash}  -iwithprefix src")
scan_project("a unit of the project with -iwithprefix after an -iprefix of the checkout" FAIL
             "1 problem;${u3}: the project's unit has -iwithprefix src, ${takes_src}" "${system_prefix}")
q(a "--include-prefix=${checkout}/")
tree(system_prefix_long OWN3 "${own3}  ${a}  --include-with-prefix=src")
scan_project("a unit of the project with --include-with-prefix=<dir> after --include-prefix=<prefix> of the checkout" FAIL
             "1 problem;${u3}: the project's unit has -iwithprefixsrc (written --include-with-prefix=src), ${takes_src}"
             "${system_prefix_long}")
tree(system_prefix_after OWN3 "${own3}  --include-prefix ${q_checkout_slash}  --include-with-prefix-after tests")
set(needles "1 problem" "${u3}: the project's unit has -iwithprefix tests (written --include-with-prefix-after tests), which"
            "which takes ${checkout}/tests, ${system_text}")
scan_project("a unit of the project with --include-with-prefix-after <dir> after --include-prefix <prefix> of the checkout" FAIL
             "${needles}" "${system_prefix_after}")
tree(sysroot_equals OWN3 "${own3}  -isysroot ${q_checkout}  -isystem =/src")
scan_project("a unit of the project with -isystem =<dir> below an -isysroot of the checkout" FAIL
             "1 problem;${u3}: the project's unit has -isystem =/src, ${takes_src}" "${sysroot_equals}")
tree(sysroot_with OWN3 "${own3}  -isysroot ${q_checkout}  -iwithsysroot /src")
scan_project("a unit of the project with -iwithsysroot <dir> below an -isysroot of the checkout" FAIL
             "1 problem;${u3}: the project's unit has -iwithsysroot /src, ${takes_src}" "${sysroot_with}")
q(a "--sysroot=${checkout}")
tree(sysroot_driver OWN3 "${own3}  ${a}  -isystem =/src")
scan_project("a unit of the project with -isystem =<dir> below a --sysroot of the checkout" FAIL
             "1 problem;${u3}: the project's unit has -isystem =/src, ${takes_src}" "${sysroot_driver}")
q(a "$SYSROOT/src")
tree(sysroot_variable OWN3 "${own3}  -isysroot ${q_checkout}  -isystem ${a}")
scan_project("a unit of the project with -isystem $SYSROOT<dir>, written as CMake writes it, below an -isysroot of the checkout"
             FAIL "1 problem;${u3}: the project's unit has -isystem $SYSROOT/src, ${takes_src}" "${sysroot_variable}")

tree(prefix_joined OWN3 "${own3}  --system-header-prefix=src/")
scan_project("a unit of the project with --system-header-prefix=<prefix>" FAIL
             "1 problem;${u3}: the project's unit has --system-header-prefix=src/, which makes a header;${advice}" "${prefix_joined}")
tree(prefix_separate OWN3 "${own3}  --system-header-prefix  src/")
scan_project("a unit of the project with --system-header-prefix <prefix>" FAIL
             "1 problem;${u3}: the project's unit has --system-header-prefix src/, which makes a header;${advice}"
             "${prefix_separate}")

# A response file that cannot be read as the compiler reads it.
tree(rsp_gone OWN3 "${own3}  @CMakeFiles/app.dir/gone.rsp")
set(needles "1 problem" "${u3}: has @CMakeFiles/app.dir/gone.rsp, whose response file"
            "whose response file ${rsp_gone}/CMakeFiles/app.dir/gone.rsp is not there to read" "!${advice}")
scan_project("a response file that is not there" FAIL "${needles}" "${rsp_gone}")
set(no_full_directory_rsp "a response file named by a relative path, and its entry has no \"directory\" that is a full path")
tree(rsp_no_directory NO_DIRECTORY OWN3 "${own3}  @CMakeFiles/app.dir/flags.rsp")
scan_project("a response file named by a relative path, and no \"directory\"" FAIL
             "1 problem;${u3}: has @CMakeFiles/app.dir/flags.rsp, ${no_full_directory_rsp};!${advice}" "${rsp_no_directory}")
tree(rsp_relative_directory DIR3 "build" OWN3 "${own3}  @CMakeFiles/app.dir/flags.rsp")
scan_project("a response file named by a relative path, and a relative \"directory\"" FAIL
             "1 problem;${u3}: has @CMakeFiles/app.dir/flags.rsp, ${no_full_directory_rsp};!${advice}" "${rsp_relative_directory}")
tree(rsp_9 OWN3 "${own3}  @CMakeFiles/app.dir/r1.rsp")
foreach(k RANGE 1 8)
    math(EXPR next "${k} + 1")
    file(WRITE "${rsp_9}/CMakeFiles/app.dir/r${k}.rsp" "-DDEPTH${k}  @CMakeFiles/app.dir/r${next}.rsp\n")
endforeach()
file(WRITE "${rsp_9}/CMakeFiles/app.dir/r9.rsp" "-DDEPTH9\n")
scan_project("response files 9 deep" FAIL
             "1 problem;${u3}: has @CMakeFiles/app.dir/r1.rsp, whose response files nest more than 8 deep;!${advice}" "${rsp_9}")

# The units that CMake writes in the tree for the project's targets are the project's; a dependency's are in the tree's _deps.
tree(pch_bare PCH "-DX")
set(needles "1 problem" "${pch_bare}/CMakeFiles/app.dir/cmake_pch.hxx.cxx: the project's unit has no ${five_list}" "${advice}"
            "${tree_advice}")
scan_project("a precompiled header's unit of the project without the flags" FAIL "${needles}" "${pch_bare}")
tree(dep_generated_pedantic DEP_AT generated DEP3 "-Wpedantic")
scan_project("a dependency's source that the build generates in the tree's _deps, with -Wpedantic" FAIL
             "1 problem;${dep_generated_pedantic}/_deps/gen-build/d3.cpp: a dependency's unit has -Wpedantic;${advice};!${tree_advice}"
             "${dep_generated_pedantic}")

tree(no_examples NO_EXAMPLES)
scan_project("a directory of DIRECTORIES that holds no unit" FAIL
             "1 problem;DIRECTORIES examples: no unit of the project below ${checkout}/examples;!${advice}"
             "${no_examples}" MIN_UNITS 8)
scan_project("a directory of DIRECTORIES that holds no unit, whose name begins another's" FAIL
             "1 problem;DIRECTORIES exam: no unit of the project below ${checkout}/exam or below ${on}/exam" "${on}"
             DIRECTORIES "src;tests;examples;exam")

tree(no_deps NO_DEPS)
scan_project("a tree with no dependency's unit" FAIL
             "1 problem;no unit of a dependency among the 10 units of ${no_deps}/compile_commands.json;!${advice}" "${no_deps}")

tree(dep_pedantic DEP1 "-Wpedantic")
scan_project("a dependency's unit with -Wpedantic" FAIL
             "1 problem;${dep_pedantic}/_deps/dep-src/d1.cpp: a dependency's unit has -Wpedantic;${advice}" "${dep_pedantic}")

tree(dep_deprecated DEP_AT other-tree DEP3 "-Werror=deprecated-declarations")
scan_project("a dependency's unit in another tree's _deps with -Werror=deprecated-declarations" FAIL
             "1 problem;${place_other-tree}/d3.cpp: a dependency's unit has -Werror=deprecated-declarations;${advice}"
             "${dep_deprecated}")

set(k 0)
foreach(flag IN LISTS five)
    math(EXPR k "${k} + 1")
    tree(parent_${k} PARENT OWN3 "${flag}")
    set(needles "1 problem" "${u3}: the project's unit has ${flag}, of its flags, below the top level" "!${checkout}/${u3}"
                "${parent_advice}")
    scan_parent("in a parent's tree, the project's unit with ${flag}" FAIL "${needles}" "${parent_${k}}")
endforeach()

tree(parent_consumer PARENT CONSUMER "-Wall")
scan_parent("in a parent's tree, the parent's own unit with -Wall" FAIL
            "1 problem;${consumer}: the parent's own unit has -Wall, of the project's flags;${parent_advice}" "${parent_consumer}")

tree(parent_dep PARENT DEP1 "-Wpedantic")
scan_parent("in a parent's tree, a dependency's unit with -Wpedantic" FAIL
            "1 problem;${parent_dep}/_deps/dep-src/d1.cpp: a unit of neither the parent nor the project has -Wpedantic;${parent_advice}"
            "${parent_dep}")

scan_parent("a PARENT_UNIT that is no unit" FAIL
            "1 problem;PARENT_UNIT ${parent_dir}/other.cpp: no unit of ${parent}/compile_commands.json is that file;!${parent_advice}"
            "${parent}" PARENT_UNIT "${parent_dir}/other.cpp")

scan_project("fewer units of the project than MIN_UNITS" FAIL
             "1 problem;read only 10 units of the project in ${on}/compile_commands.json, want at least 11 (MIN_UNITS);!${advice}"
             "${on}" MIN_UNITS 11)

scan_parent("fewer units of a parent's tree than MIN_UNITS" FAIL
            "1 problem;read only 7 units in ${parent}/compile_commands.json, want at least 8 (MIN_UNITS)" "${parent}" MIN_UNITS 8)

tree(no_file NO_FILE)
scan_project("an entry with no \"file\", named by its index" FAIL "1 problem;entry 4: no \"file\", which CMake writes for every unit"
             "${no_file}" MIN_UNITS 9)

tree(relative_file RELATIVE_FILE)
scan_project("an entry whose \"file\" is not a full path" FAIL
             "1 problem;entry 5: its \"file\", 'tests/u6.cpp', is not a full path" "${relative_file}" MIN_UNITS 9)

tree(no_command NO_COMMAND)
scan_project("an entry with no \"command\"" FAIL "1 problem;src/u4.cpp: no \"command\";!${advice}" "${no_command}")

tree(no_database)
file(REMOVE "${no_database}/compile_commands.json")
scan_project("no database, which is reported with what to do" FAIL
             "1 problem, having read 0 units;${no_database}/compile_commands.json does not exist: configure the tree;!${advice}"
             "${no_database}")

tree(not_array)
file(WRITE "${not_array}/compile_commands.json" "{\"directory\": \"${not_array}\"}\n")
scan_project("a database that is not an array" FAIL "1 problem;compile_commands.json is not a JSON array;configure the tree again"
             "${not_array}")

# A database that CMake would not write is read an entry at a time, whatever its layout.
tree(one_line OWN3 "${own3_off}")
file(READ "${one_line}/compile_commands.json" db)
string(REPLACE "\n" "" db "${db}")
file(WRITE "${one_line}/compile_commands.json" "${db}")
scan_project("a database all on one line, read an entry at a time" FAIL
             "1 problem, having read 12 units, 10 of the project's and 2 of the dependencies';${u3}: the project's unit has no -Werror"
             "${one_line}")

# Split at CMake's line breaks, this one gives as many pieces as it has entries: units 3 and 4 are one piece, which parses as unit 3
# alone, and unit 10 is two, the first of which does not parse.
tree(misleading NO_COMMAND)
file(READ "${misleading}/compile_commands.json" db)
string(REPLACE "u3.cpp.o\"\n},\n{" "u3.cpp.o\"\n}, {" db "${db}")
set(output10 "\"output\": \"CMakeFiles/app.dir/u10.cpp.o\"")
string(REPLACE "${output10}" "${output10},\n  \"extra\": [{\"a\": 1},\n{\"b\": 2}]" db "${db}")
file(WRITE "${misleading}/compile_commands.json" "${db}")
scan_project("a database whose split at CMake's line breaks would mislead, read an entry at a time" FAIL
             "1 problem, having read 12 units;src/u4.cpp: no \"command\"" "${misleading}")

list(GET four 0 dropped)
set(rest ${five})
list(REMOVE_ITEM rest "${dropped}")
list(JOIN rest "  " text)
tree(many OWN3 "${text}" NO_EXAMPLES NO_FILE NO_COMMAND DEP1 "-Wpedantic")
set(needles "7 problems" "${u3}: the project's unit has no ${dropped}" "src/u4.cpp: no \"command\"" "entry 4: no \"file\""
            "${many}/_deps/dep-src/d1.cpp: a dependency's unit has -Wpedantic" "DIRECTORIES examples: no unit of the project"
            "DIRECTORIES docs: no unit of the project" "read only 7 units of the project" "${advice}")
scan_project("seven problems, every one named in one run" FAIL "${needles}" "${many}" "DIRECTORIES" "src;tests;examples;docs")

# Refused alone, having read no unit: each tree below has a unit of the project without its flags.
tree(no_cache OWN3 "${own3_off}")
file(REMOVE "${no_cache}/CMakeCache.txt")
scan_project("no CMakeCache.txt, which is reported with what to do" FAIL
             "1 problem, having read no unit;${no_cache}/CMakeCache.txt does not exist: configure the tree first;!no -Werror;!${advice}"
             "${no_cache}")

tree(no_entry OWN3 "${own3_off}")
file(READ "${no_entry}/CMakeCache.txt" cache)
string(REPLACE "CMAKE_CACHEFILE_DIR:INTERNAL=${no_entry}\n" "" cache "${cache}")
file(WRITE "${no_entry}/CMakeCache.txt" "${cache}")
scan_project("a CMakeCache.txt that names no CMAKE_CACHEFILE_DIR" FAIL
             "1 problem, having read no unit;${no_entry}/CMakeCache.txt names no CMAKE_CACHEFILE_DIR;!no -Werror;!${advice}"
             "${no_entry}")

# Configured in a container, at a path that is not here.
set(container "/work/José[\$x-${suffix}/elsewhere")
tree(elsewhere OWN3 "${own3_off}")
configured_at("${elsewhere}" "${container}")
set(needles "1 problem, having read no unit" "${elsewhere} was configured at ${container}: the tree was configured at another path"
            "!no -Werror")
scan_project("a tree configured in a container, at a path that is not here" FAIL "${needles}" "${elsewhere}")

# A copy of the tree on, whose own unit lacks a flag: as a copy does, its cache names on as where it was configured.
tree(copy OWN3 "${own3_off}")
configured_at("${copy}" "${on}")
scan_project("a copy of a tree, configured where the tree that it was copied from is" FAIL
             "1 problem, having read no unit;${copy} was configured at ${on}: the tree was configured at another path;!no -Werror"
             "${copy}")

# ── the flags come from the module beside the check ──────────────────────────
scan_project("an id that gets no flags" FAIL "gives the compiler id 'MSVC' no flags;${usage}" "${on}" ID MSVC)
scan_parent("an id that gets no flags, in a parent's tree" FAIL "gives the compiler id 'Intel' no flags" "${parent}" ID Intel)

# A copy of the check beside a module whose function gives every id -Wstand-in, and -Werror after it where <as-errors> is true.
file(COPY "${script}" DESTINATION "${scratch}/stand-in/checks")
file(WRITE "${scratch}/stand-in/modules/build_tools_warnings.cmake"
     "function(build_tools_get_warning_flags out id as_errors)\n"
     "    set(flags -Wstand-in)\n"
     "    if(as_errors)\n"
     "        list(APPEND flags -Werror)\n"
     "    endif()\n"
     "    set(\${out} \"\${flags}\" PARENT_SCOPE)\n"
     "endfunction()\n")
scan_project("a module beside the check that gives another list" FAIL "src/u1.cpp: the project's unit has no -Wstand-in;!no -Wall"
             "${on}" SCRIPT "${scratch}/stand-in/checks/check_warning_flags.cmake")

# ── the usage ────────────────────────────────────────────────────────────────
set(project_parameters BINARY_DIR SOURCE_DIR COMPILER_ID WARNINGS_AS_ERRORS DIRECTORIES MIN_UNITS)
set(needles "${usage}" "${parent_usage}")
foreach(name IN LISTS project_parameters)
    list(APPEND needles "${name} is not set")
endforeach()
scan_project("no arguments" FAIL "${needles}" "${on}" OMIT ${project_parameters})
foreach(name IN LISTS project_parameters)
    scan_project("${name} missing" FAIL "${name} is not set;${usage}" "${on}" OMIT ${name})
endforeach()
scan_project("an empty COMPILER_ID, refused before the module sees it" FAIL
             "COMPILER_ID is not set;${usage};!build_tools_get_warning_flags:" "${on}" ID "")
scan_project("an empty WARNINGS_AS_ERRORS" FAIL "WARNINGS_AS_ERRORS is not set;${usage}" "${on}" AS_ERRORS "")
foreach(value IN ITEMS 0 ten)
    scan_project("MIN_UNITS ${value}" FAIL "MIN_UNITS is '${value}', not a count of at least one;${usage}" "${on}" MIN_UNITS ${value})
endforeach()
scan_project("a BINARY_DIR that is not a directory" FAIL "BINARY_DIR is '${scratch}/gone', which is not a directory;${usage}"
             "${scratch}/gone")
scan_project("a SOURCE_DIR that is not a directory" FAIL "SOURCE_DIR is '${scratch}/gone', which is not a directory;${usage}"
             "${on}" SOURCE "${scratch}/gone")
scan_project("DIRECTORIES with an empty entry" FAIL "has an empty entry;${usage}" "${on}" DIRECTORIES "src;;tests")
scan_project("DIRECTORIES with a full path" FAIL "DIRECTORIES names '/src', which is not a path relative to SOURCE_DIR;${usage}"
             "${on}" DIRECTORIES "src;/src")
scan_project("DIRECTORIES with a path that is not a directory of the checkout" FAIL
             "DIRECTORIES names 'gone', which is not a directory of SOURCE_DIR;${usage}" "${on}" DIRECTORIES "src;gone")
scan_parent("an empty PARENT_UNIT" FAIL "PARENT_UNIT is empty;${parent_usage}" "${parent}" PARENT_UNIT "")
scan_parent("a PARENT_UNIT that is not a full path" FAIL "PARENT_UNIT is 'consumer.cpp', which is not a full path;${parent_usage}"
            "${parent}" PARENT_UNIT consumer.cpp)
scan_parent("a PARENT_UNIT that is not a file" FAIL "PARENT_UNIT is '${parent_dir}', which is not a file;${parent_usage}"
            "${parent}" PARENT_UNIT "${parent_dir}")
scan_parent("a parent's tree with none of its other parameters" FAIL
            "BINARY_DIR is not set;SOURCE_DIR is not set;COMPILER_ID is not set;MIN_UNITS is not set;!PARENT_UNIT is;${parent_usage}"
            "${parent}" OMIT BINARY_DIR SOURCE_DIR COMPILER_ID MIN_UNITS)
set(needles "${parent_usage}" "!SOURCE_DIR is given")
foreach(name IN ITEMS WARNINGS_AS_ERRORS DIRECTORIES)
    list(APPEND needles "${name} is given with PARENT_UNIT")
endforeach()
scan_parent("the parameters of a project's tree alone, given with PARENT_UNIT" FAIL "${needles}" "${parent}"
            EXTRA -DWARNINGS_AS_ERRORS=ON -DDIRECTORIES=src)

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_warning_flags_fixtures: some of ${cases} cases failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_warning_flags_fixtures: ok (${cases} cases)")
