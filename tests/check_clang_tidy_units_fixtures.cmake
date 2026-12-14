# check_clang_tidy_units_fixtures.cmake — test_clang_tidy_units_fixtures: checks/check_clang_tidy_units.cmake accepts a tree whose
# compile database's units are exactly the units registered, and refuses every other, naming each unit, entry or file and the reason.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_clang_tidy_units_fixtures.cmake
#
# It writes build trees, each a compile_commands.json in the layout that CMake writes, below a checkout of its own whose path holds a
# space, under a new directory of SCRATCH_DIR each run, and runs SOURCE_DIR/checks/check_clang_tidy_units.cmake over each as a
# child, as the gate's clang_tidy_units test runs it, each list whole in one argument, with EXTENSIONS the extensions that the gate
# passes where CMake 4 makes them, unless a case gives its own. The units are invented: the check reads the database and never the
# files. It needs no clang-tidy, no compiler and no build.
#
# What it holds:
#
#   - accepts, saying how many units it compared: two units, beside a dependency's source below a _deps, a source generated in the
#     tree, a file outside the root and one unit in three entries; one unit, as one; a registered path with a dot-dot segment, one
#     with a doubled separator and one with a dot segment, each the unit that it names; the registered units in another order;
#     entries spelt with dot segments, each the unit that it names; a unit below each of two directories of EXCLUDE, which
#     nothing registered; and units of the extensions c++ and CPP, which EXTENSIONS holds;
#   - refuses, naming the units and no other: a unit of the database that is not registered, with the causes, and two; nothing
#     registered, which names every unit; a registered unit that the database does not list, with the causes and their remedies,
#     and two of a unity build, whose database lists the batch that holds them; both at once; a registered header, a file outside
#     the root, one below the tree and one below a _deps, each of which the database lists, as no units of the gate; and a
#     registered unit below a directory of EXCLUDE, which the database lists with a dot segment, as no unit of the gate; and a
#     registered .cc file, which the database lists, as no unit where EXTENSIONS holds cpp alone;
#   - refuses files in a unit's place that their entries compile as C++ by an explicit language option, with extensions that are
#     not units', naming each once with the remedy and no other file. By GCC's and Clang's: an Objective-C++ file by -x c++, a C
#     file by -xc++, in two spellings of its path, one by --language=c++, an Objective-C file by --language c++, and C files whose
#     commands hold a word that ends in a backslash, and an include directory that opens or closes a bracket, before the option.
#     By MSVC's and clang-cl's: C files by /TP, by -TP, and by a /Tp of the file joined to it, apart from it after a -TC, relative
#     to the entry's directory, and before a /Tc of it. In arguments: a C file by -x c++ after a word that opens a bracket, and one
#     by a -Tp of it. Beside an Objective-C++ file compiled with no option. It accepts, beside two units, one of them compiled by
#     -x c++: Objective-C and Objective-C++ files compiled with no option; C files whose option names c, whose last option names c,
#     whose option is inside a quoted word, and whose option names c++-header; C files compiled by /TC, by /TP and a later -TC,
#     beside a /Tp of another file, joined to it and apart, and by /TP with a /Tc of the file; C files whose arguments name c, hold
#     -x c++ in one word, and name no language beside a command that names c++; C files compiled as C++ outside the root, below the
#     tree, below a _deps and below a directory of EXCLUDE; and C files whose entries have no command, and a command that is an
#     array that holds -xc++;
#   - refuses as the gate's rule does: an empty database, with a unit registered and with none, and a directory of EXCLUDE that is
#     not below the root;
#   - refuses, naming the database and, for an entry, its index, and comparing nothing: no database, with the remedy; text that is
#     not JSON, with the parser's reason and no guess at its top level; an object, a string and a number; an entry with no file;
#     and in one database an entry that is not an object and files that are null, a number, a boolean, an array, an object, empty
#     and a relative path, every one named in one run;
#   - refuses, naming each parameter and the usage, and comparing nothing: no arguments, no SOURCE_DIR, BUILD_DIR, REGISTERED or
#     EXTENSIONS, an empty SOURCE_DIR, BUILD_DIR or EXTENSIONS, a relative SOURCE_DIR and a relative BUILD_DIR, and an empty
#     EXCLUDE; and items of REGISTERED, each named with its index: a unit twice, in one spelling and in two, an empty item, a
#     relative one, which is not taken as below the root, and every one of those in one run;
#   - takes a path that holds a character that a CMake list gives meaning to as one item: it accepts units beside one below a
#     directory that opens a bracket, as many as there are; units below directories that open and close a bracket, beside a file
#     whose name ends in a backslash, with a directory of EXCLUDE that opens a bracket; and a checkout whose path opens a bracket.
#     It refuses a unit whose path holds a ;, which no REGISTERED can carry, naming it whole; and in that checkout, each kind of
#     difference, one of them below a directory that closes a bracket and one a header whose name holds a backslash, files
#     compiled as C++ by -x c++ and by a /Tp of each in a command, relative to the entry's directory and in arguments, items of
#     REGISTERED and a refusal of the rule, each path shown as it is;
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
# in its order, in the layout that CMake writes, and sets <name> to the tree's path. Each <file> is read as it was passed, so that
# one that holds a [, a ] or a ; is one file.
function(database name)
    set(dir "${root}/build/${name}")
    file(MAKE_DIRECTORY "${dir}")
    json(directory "${dir}")
    set(body "")
    set(separator "")
    if(ARGC GREATER 1)
        math(EXPR last "${ARGC} - 1")
        foreach(i RANGE 1 ${last})
            json(quoted "${ARGV${i}}")
            json(command "/usr/bin/c++ -O1 -g -o CMakeFiles/unit.dir/unit.cpp.o -c \"${ARGV${i}}\"")
            string(APPEND body "${separator}{\n  \"directory\": ${directory},\n  \"command\": ${command},\n  \"file\": ${quoted},\n"
                               "  \"output\": \"CMakeFiles/unit.dir/unit.cpp.o\"\n}")
            set(separator ",\n")
        endforeach()
    endif()
    file(WRITE "${dir}/compile_commands.json" "[\n${body}\n]")
    set(${name} "${dir}" PARENT_SCOPE)
endfunction()

# commands(<name> [<file> <command>]...): writes the build tree <root>/build/<name> as database() does, with an entry for each
# <file> whose command is the <command> after it, each read as it was passed. A <command> of NONE gives the entry no command, and
# one that starts with " is written as it is, the entry's members beside its directory and file, as arguments() writes one.
function(commands name)
    set(dir "${root}/build/${name}")
    file(MAKE_DIRECTORY "${dir}")
    json(directory "${dir}")
    set(body "")
    set(separator "")
    math(EXPR last "${ARGC} - 1")
    foreach(i RANGE 1 ${last} 2)
        math(EXPR j "${i} + 1")
        json(quoted "${ARGV${i}}")
        set(command "${ARGV${j}}")
        if(command STREQUAL "NONE")
            set(member "")
        elseif(command MATCHES "^\"")
            set(member "  ${command},\n")
        else()
            json(command "${command}")
            set(member "  \"command\": ${command},\n")
        endif()
        string(APPEND body "${separator}{\n  \"directory\": ${directory},\n${member}  \"file\": ${quoted},\n"
                           "  \"output\": \"CMakeFiles/unit.dir/unit.o\"\n}")
        set(separator ",\n")
    endforeach()
    file(WRITE "${dir}/compile_commands.json" "[\n${body}\n]")
    set(${name} "${dir}" PARENT_SCOPE)
endfunction()

# compiles(<out> <options> <file>): sets <out> to the command that compiles <file> with <options>, as CMake writes it.
function(compiles out options file)
    set(${out} "/usr/bin/c++ -O1 -g ${options} -o CMakeFiles/unit.dir/unit.o -c \"${file}\"" PARENT_SCOPE)
endfunction()

# arguments(<out> <word>...): sets <out> to the "arguments" member of an entry, for commands(), an array of each <word> as it was
# passed.
function(arguments out)
    set(items "")
    set(separator "")
    math(EXPR last "${ARGC} - 1")
    foreach(i RANGE 1 ${last})
        json(word "${ARGV${i}}")
        string(APPEND items "${separator}${word}")
        set(separator ", ")
    endforeach()
    set(${out} "\"arguments\": [${items}]" PARENT_SCOPE)
endfunction()

# run_case(<label> <want> <needles> [<argument>...]): runs the check with each <argument> passed whole, a list among them, and
# -DEXTENSIONS=${extensions} after them where a case has arguments and none of them is an EXTENSIONS, or NO_EXTENSIONS, which is
# not passed; and requires <want>, PASS for an exit of 0 or FAIL for any other, and an output that says each of <needles>, a list,
# and does not say a needle that starts with !. The output and the error output are read as one, with each run of white space as
# one space, as CMake wraps the lines of an error. Each argument reaches the child in a bracket argument of a call that
# cmake_language(EVAL) runs, so that a ; in it splits nothing. The needles are split with each [ and ] written as a word, so that a
# path that holds one is one needle, and <semicolon> in a needle is a ;.
function(run_case label want needles)
    set(call "execute_process(COMMAND [==[${CMAKE_COMMAND}]==]")
    if(ARGC GREATER 3)
        set(given FALSE)
        math(EXPR last "${ARGC} - 1")
        foreach(i RANGE 3 ${last})
            if("${ARGV${i}}" STREQUAL "NO_EXTENSIONS")
                set(given TRUE)
                continue()
            endif()
            if("${ARGV${i}}" MATCHES "^-DEXTENSIONS=")
                set(given TRUE)
            endif()
            string(APPEND call " [==[${ARGV${i}}]==]")
        endforeach()
        if(NOT given)
            string(APPEND call " [==[-DEXTENSIONS=${extensions}]==]")
        endif()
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
    string(REPLACE "[" "<lbracket>" needles "${needles}")
    string(REPLACE "]" "<rbracket>" needles "${needles}")
    foreach(needle IN LISTS needles)
        string(REPLACE "<lbracket>" "[" needle "${needle}")
        string(REPLACE "<rbracket>" "]" needle "${needle}")
        string(REPLACE "<semicolon>" ";" needle "${needle}")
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

# The extensions of the units that the gate passes where CMake 4 makes CMAKE_CXX_SOURCE_FILE_EXTENSIONS: its list less m, mm and M.
set(extensions "C;c++;cc;cpp;cxx;mpp;CPP;ixx;cppm;ccm;cxxm;c++m")
set(unit_a "${root}/tests/unit_a.cpp")
set(unit_b "${root}/tests/unit_b.cpp")
set(unit_c "${root}/examples/unit_c.cpp")
set(two "the 2 units the gate checks are exactly the 2 that the tree compiles")
set(unregistered_text "the compile database lists units that were not registered")
set(unlisted_text "units were registered that the compile database does not list")
set(left_out_text "files were registered that the compile database lists and that are no units of the gate")
# What a refusal of a difference says of its causes, and of how to end each.
string(CONCAT unregistered_causes "a source of a target made, or given to a target by target_sources, after "
                                  "build_tools_add_clang_tidy_tests in the root CMakeLists.txt, or a source inside a generator "
                                  "expression?")
string(CONCAT unlisted_causes "a source of a target whose EXPORT_COMPILE_COMMANDS is off, as it is on a target made before "
                              "CMAKE_EXPORT_COMPILE_COMMANDS is set: set the variable ON before the first target of the root "
                              "CMakeLists.txt; a source of a unity build, whose database lists the batches that it compiles in "
                              "place of their sources: configure the tree with CMAKE_UNITY_BUILD off; or a source that no target "
                              "compiles, as an item of the INTERFACE_SOURCES of a target that no target links is?")
string(CONCAT no_database_remedy "Set CMAKE_EXPORT_COMPILE_COMMANDS ON before the first target of the root CMakeLists.txt: the "
                                 "variable sets each target's EXPORT_COMPILE_COMMANDS when the target is made, and a tree none of "
                                 "whose targets has it on is given no database.")
# A refusal before any unit is compared says none of these.
set(not_compared "!${unregistered_text};!${unlisted_text};!${left_out_text};!found no")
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
database(one "${unit_a}" "${root}/build/one/gen/g.cpp")
run_case("one unit, as one" PASS "the one unit the gate checks is exactly the one that the tree compiles;!the 1 unit"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${one}" "-DREGISTERED=${unit_a}")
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
database(other_extensions "${root}/tests/u.c++" "${root}/tests/v.CPP" "${root}/tests/w.c" "${root}/tests/x.mm")
run_case("units of the extensions c++ and CPP, which EXTENSIONS holds, beside a C file and an Objective-C++ file" PASS "${two}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${other_extensions}" "-DREGISTERED=${root}/tests/u.c++;${root}/tests/v.CPP")

# ── refuses, naming the units ────────────────────────────────────────────────
database(unregistered "${unit_a}" "${unit_b}" "${unit_c}")
run_case("a unit of the database that is not registered is named, with the causes" FAIL
         "${unregistered_text};${unregistered_causes};${unit_c};!${unit_a};!${unit_b};!${unlisted_text};!${left_out_text}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${unregistered}" "-DREGISTERED=${unit_a};${unit_b}")
run_case("two units of the database that are not registered are both named" FAIL
         "${unregistered_text};${unit_b};${unit_c};!${unit_a};!${unlisted_text};!${left_out_text}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${unregistered}" "-DREGISTERED=${unit_a}")
run_case("nothing registered names every unit" FAIL
         "${unregistered_text};${unit_a};${unit_b};${unit_c};!${unlisted_text};!${left_out_text}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${unregistered}" "-DREGISTERED=")
database(unbuilt "${unit_a}")
run_case("a registered unit that the database does not list is named, with the causes and their remedies" FAIL
         "${unlisted_text};${unlisted_causes};${unit_b};!${unit_a};!${unregistered_text};!${left_out_text}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${unbuilt}" "-DREGISTERED=${unit_a};${unit_b}")
# A unity build's entry is the batch that it compiles, in the tree, which holds unit_b and unit_c.
database(unity "${unit_a}" "${root}/build/unity/CMakeFiles/stub.dir/Unity/unity_0_cxx.cxx")
run_case("two registered units of a unity build, whose database lists the batch that holds them, are both named" FAIL
         "${unlisted_text};${unit_b};${unit_c};!${unit_a};!${unregistered_text};!${left_out_text}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${unity}" "-DREGISTERED=${unit_a};${unit_b};${unit_c}")
database(both "${unit_a}" "${unit_c}")
run_case("both at once" FAIL "${unregistered_text};${unit_c};${unlisted_text};${unit_b};!${unit_a};!${left_out_text}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${both}" "-DREGISTERED=${unit_a};${unit_b}")
# A registered file of each kind that the rule leaves out, each of which the database lists: the dependency's is outside the tree.
set(header "${root}/include/stub/unit.hpp")
set(generated "${root}/build/non_units/gen/g.cpp")
set(dependency "${root}/build/other/_deps/dep-src/d.cpp")
database(non_units "${unit_a}" "${header}" /elsewhere/ext.cpp "${unit_b}" "${generated}" "${dependency}")
run_case("a registered header, a file outside the root, one below the tree and one below a _deps are each named as no unit" FAIL
         "${left_out_text};${header};/elsewhere/ext.cpp;${generated};${dependency};!${unit_a};!${unit_b};!${unregistered_text};!${unlisted_text}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${non_units}"
         "-DREGISTERED=${unit_a};${header};/elsewhere/ext.cpp;${unit_b};${generated};${dependency}")
# The database spells the canary with a dot segment: it lists the file that the registered path names.
database(left_out "${unit_a}" "${root}/tests/./canaries/canary.cpp" "${unit_b}" "${sanitizer_canary}")
run_case("a registered unit below a directory of EXCLUDE, which the database lists, is named as no unit of the gate" FAIL
         "${left_out_text};${canary};!${sanitizer_canary};!${unregistered_text};!${unlisted_text}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${left_out}" "-DREGISTERED=${unit_a};${unit_b};${canary}"
         "-DEXCLUDE=${canaries};${sanitizer_canaries}")
database(cc "${unit_a}" "${root}/tests/unit_d.cc")
run_case("a registered .cc file, which the database lists, is named as no unit where EXTENSIONS holds cpp alone" FAIL
         "${left_out_text};or with an extension that is not one of EXTENSIONS;${root}/tests/unit_d.cc;!${unit_a};!${unregistered_text};!${unlisted_text}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${cc}" "-DREGISTERED=${unit_a};${root}/tests/unit_d.cc" "-DEXTENSIONS=cpp")

# ── files compiled as C++ by an explicit language option ─────────────────────
# CMake writes -x c++ for GCC and Clang in the command of a source whose LANGUAGE is set, and /TP or -TP for MSVC and clang-cl in
# the command of each source that it compiles as C++. Beside the two units: files that no option compiles as C++, in a command or
# in arguments and for each compiler, files that one does where the rule leaves them out, and a unit compiled by -x c++.
set(plain "${root}/src/plain")
set(cl "/usr/bin/cl /nologo /FoCMakeFiles/unit.dir/unit.obj")
compiles(unit_a_as_cxx "-x c++" "${unit_a}")
compiles(unit_a_command "" "${unit_a}")
compiles(unit_b_command "" "${unit_b}")
compiles(plain_mm "" "${plain}.mm")
compiles(plain_m "" "${plain}.m")
compiles(as_c "-x c" "${root}/src/as_c.c")
compiles(last_c "-x c++ -DLATER -x c" "${root}/src/last_c.c")
compiles(quoted_option "\"-DNOTE= -x c++ \"" "${root}/src/quoted.c")
compiles(header_option "-x c++-header" "${root}/src/header.c")
compiles(outside "-x c++" /elsewhere/outside.c)
compiles(in_tree "-x c++" "${root}/build/not_as_cxx/gen/g.c")
compiles(in_deps "-x c++" "${root}/build/other/_deps/dep-src/d.c")
compiles(in_canaries "-x c++" "${canaries}/c.c")
json(array_file "${root}/src/array.c")
arguments(arguments_c /usr/bin/cc -x c -c "${root}/src/arguments_c.c")
arguments(arguments_word /usr/bin/c++ "-DNOTE= -x c++ " -c "${root}/src/arguments_word.c")
arguments(arguments_first /usr/bin/cc -c "${root}/src/arguments_first.c")
compiles(command_beside "-x c++" "${root}/src/arguments_first.c")
json(command_beside "${command_beside}")
commands(not_as_cxx "${unit_a}" "${unit_a_as_cxx}" "${unit_b}" "${unit_b_command}" "${plain}.mm" "${plain_mm}"
         "${plain}.m" "${plain_m}" "${root}/src/as_c.c" "${as_c}" "${root}/src/last_c.c" "${last_c}"
         "${root}/src/quoted.c" "${quoted_option}" "${root}/src/header.c" "${header_option}" /elsewhere/outside.c "${outside}"
         "${root}/build/not_as_cxx/gen/g.c" "${in_tree}" "${root}/build/other/_deps/dep-src/d.c" "${in_deps}"
         "${canaries}/c.c" "${in_canaries}" "${root}/src/no_command.c" NONE
         "${root}/src/array.c" "\"command\": [\"/usr/bin/c++\", \"-c\", ${array_file}, \"-xc++\"]"
         "${root}/src/arguments_c.c" "${arguments_c}" "${root}/src/arguments_word.c" "${arguments_word}"
         "${root}/src/arguments_first.c" "${arguments_first}, \"command\": ${command_beside}"
         "${root}/src/msvc_c.c" "${cl} /TC -c \"${root}/src/msvc_c.c\""
         "${root}/src/last_tc.c" "${cl} /TP /DLATER -TC -c \"${root}/src/last_tc.c\""
         "${root}/src/tp_other.c" "${cl} \"/Tp${root}/src/other.c\" -c \"${root}/src/tp_other.c\""
         "${root}/src/tp_other_apart.c" "${cl} -Tp \"${root}/src/other.c\" -c \"${root}/src/tp_other_apart.c\""
         "${root}/src/tc_named.c" "${cl} /TP \"/Tc${root}/src/tc_named.c\"")
run_case("files that no option compiles as C++, in a command or in arguments and for each compiler, or that are not in a unit's place, beside a unit compiled by -x c++"
         PASS "${two}" "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${not_as_cxx}" "-DREGISTERED=${unit_a};${unit_b}" "-DEXCLUDE=${canaries}")
# Each spelling of each option. GCC's and Clang's: a file in two spellings of its path, a word that ends in a backslash before the
# option, and include directories that open and close a bracket before it. MSVC's and clang-cl's: /TP, -TP, and a /Tp of the file
# joined to it, apart from it after a -TC, relative to the entry's directory, and before a /Tc of it. In arguments: -x c++ after a
# word that opens a bracket, and a -Tp of the file. Beside an Objective-C++ file that is compiled with no option.
set(as_cxx_text "the compile database compiles files as C++ by an explicit language option")
set(as_cxx_remedy "the gate takes C++ sources by their extension, so each of them wants one of those")
list(JOIN extensions ", ." shown_extensions)
compiles(spaced "-x c++" "${root}/src/spaced.mm")
compiles(joined "-xc++" "${root}/src/joined.c")
compiles(joined_again "-xc++" "${root}/src/./joined.c")
compiles(equals "--language=c++" "${root}/src/equals.c")
compiles(separate "--language c++" "${root}/src/separate.m")
compiles(backslash [[-DX=a\\ -x c++]] "${root}/src/backslash.c")
compiles(opening_include "\"-I${root}/include[1\" -x c++" "${root}/src/opening.c")
compiles(closing_include "\"-I${root}/include]1\" -x c++" "${root}/src/closing.c")
arguments(arguments_cxx /usr/bin/c++ "-I${root}/include[1" -x c++ -c "${root}/src/arguments_cxx.c")
arguments(arguments_tp /usr/bin/clang-cl -c "-Tp${root}/src/arguments_tp.c")
commands(as_cxx "${unit_a}" "${unit_a_command}" "${unit_b}" "${unit_b_command}" "${plain}.mm" "${plain_mm}"
         "${root}/src/spaced.mm" "${spaced}" "${root}/src/joined.c" "${joined}" "${root}/src/./joined.c" "${joined_again}"
         "${root}/src/equals.c" "${equals}" "${root}/src/separate.m" "${separate}" "${root}/src/backslash.c" "${backslash}"
         "${root}/src/opening.c" "${opening_include}" "${root}/src/closing.c" "${closing_include}"
         "${root}/src/msvc_tp.c" "${cl} /TP -c \"${root}/src/msvc_tp.c\""
         "${root}/src/clang_cl_tp.c" "/usr/bin/clang-cl /nologo -TP -c -- \"${root}/src/clang_cl_tp.c\""
         "${root}/src/tp_joined.c" "${cl} \"/Tp${root}/src/tp_joined.c\""
         "${root}/src/tp_apart.c" "${cl} -TC -Tp \"${root}/src/tp_apart.c\""
         "${root}/src/tp_relative.c" "${cl} /Tp../../src/tp_relative.c"
         "${root}/src/tp_over_tc.c" "${cl} \"/Tp${root}/src/tp_over_tc.c\" \"/Tc${root}/src/tp_over_tc.c\""
         "${root}/src/arguments_cxx.c" "${arguments_cxx}" "${root}/src/arguments_tp.c" "${arguments_tp}")
set(as_cxx_files spaced.mm joined.c equals.c separate.m backslash.c opening.c closing.c msvc_tp.c clang_cl_tp.c tp_joined.c
                 tp_apart.c tp_relative.c tp_over_tc.c arguments_cxx.c arguments_tp.c)
list(TRANSFORM as_cxx_files PREPEND "${root}/src/")
run_case("files in a unit's place compiled as C++ by each spelling of each option, in a command or in arguments, are each named once, with the remedy" FAIL
         "${as_cxx_text};${as_cxx_remedy};none of .${shown_extensions};${as_cxx_files};!${plain}.mm;!${root}/src/./joined.c;!${root}/src/joined.c ${root}/src/joined.c;!${unit_a};!${unregistered_text};!${unlisted_text};!${left_out_text}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${as_cxx}" "-DREGISTERED=${unit_a};${unit_b}")

# ── refuses as the gate's rule does ──────────────────────────────────────────
database(empty)
set(no_unit "the clang-tidy gate cannot list the units of ${empty}/compile_commands.json: found no C++ source under ${root} among 0 candidate(s)")
run_case("an empty database" FAIL "${no_unit}" "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${empty}" "-DREGISTERED=${unit_a}")
run_case("an empty database and nothing registered" FAIL "${no_unit}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${empty}" "-DREGISTERED=")
run_case("a directory of EXCLUDE that is not below the root" FAIL
         "EXCLUDE '${scratch}/elsewhere' is not a directory below the root ${root}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_a};${unit_b}" "-DEXCLUDE=${scratch}/elsewhere")

# ── refuses what is not a database as CMake writes one ───────────────────────
set(none "${root}/build/none")
file(MAKE_DIRECTORY "${none}")
run_case("no compile database, with the remedy" FAIL "${none}/compile_commands.json does not exist;${no_database_remedy}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${none}" "-DREGISTERED=${unit_a}")

set(malformed "${root}/build/malformed")
set(malformed_database "${malformed}/compile_commands.json")
file(WRITE "${malformed_database}" "this is not json")
run_case("text that is not JSON, with the parser's reason and no guess at its top level" FAIL
         "${malformed_database} is not a compile database: failed parsing json string;!its top level is;${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${malformed}" "-DREGISTERED=${unit_a}")
json(quoted "${unit_a}")
file(WRITE "${malformed_database}" "{\"file\": ${quoted}}")
run_case("a database that is an object" FAIL
         "${malformed_database} is not a compile database: its top level is OBJECT;${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${malformed}" "-DREGISTERED=${unit_a}")
file(WRITE "${malformed_database}" "${quoted}")
run_case("a database that is a string" FAIL
         "${malformed_database} is not a compile database: its top level is STRING;${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${malformed}" "-DREGISTERED=${unit_a}")
file(WRITE "${malformed_database}" "5")
run_case("a database that is a number" FAIL
         "${malformed_database} is not a compile database: its top level is NUMBER;${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${malformed}" "-DREGISTERED=${unit_a}")
json(directory "${malformed}")
file(WRITE "${malformed_database}" "[{\"directory\": ${directory}}]")
run_case("an entry with no file" FAIL "${malformed_database} is not a compile database as CMake writes one;entry 0 has no file;${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${malformed}" "-DREGISTERED=${unit_a}")
# Entries 0 and 9 are units; each between them is named.
json(unit_b_quoted "${unit_b}")
file(WRITE "${malformed_database}"
     "[\n{\"directory\": ${directory}, \"file\": ${quoted}},\n\"an entry\",\n{\"directory\": ${directory}, \"file\": null},\n"
     "{\"directory\": ${directory}, \"file\": 5},\n{\"directory\": ${directory}, \"file\": true},\n"
     "{\"directory\": ${directory}, \"file\": [${quoted}]},\n{\"directory\": ${directory}, \"file\": {\"path\": ${quoted}}},\n"
     "{\"directory\": ${directory}, \"file\": \"\"},\n{\"directory\": ${directory}, \"file\": \"tests/unit_b.cpp\"},\n"
     "{\"directory\": ${directory}, \"file\": ${unit_b_quoted}}\n]")
run_case("an entry that is no object, and files that are null, a number, a boolean, an array, an object, empty and relative, every one named in one run" FAIL
         "entry 1 has no file;entry 2 has no file: its \"file\" is NULL;entry 3 has no file: its \"file\" is NUMBER;entry 4 has no file: its \"file\" is BOOLEAN;entry 5 has no file: its \"file\" is ARRAY;entry 6 has no file: its \"file\" is OBJECT;entry 7 has no file: its \"file\" is empty;entry 8 names 'tests/unit_b.cpp', which is not an absolute path;!entry 0;!entry 9;${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${malformed}" "-DREGISTERED=${unit_a};${unit_b}")

# ── the parameters, refused with the usage ───────────────────────────────────
run_case("no arguments" FAIL
         "SOURCE_DIR is not set or is empty;BUILD_DIR is not set or is empty;REGISTERED is not set;EXTENSIONS is not set or is empty;${usage}")
run_case("no EXTENSIONS" FAIL "EXTENSIONS is not set or is empty;${usage};!SOURCE_DIR is not set;!REGISTERED is not set;${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_a};${unit_b}" NO_EXTENSIONS)
run_case("an empty EXTENSIONS" FAIL "EXTENSIONS is not set or is empty;${usage};${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_a};${unit_b}" "-DEXTENSIONS=")
run_case("no SOURCE_DIR" FAIL "SOURCE_DIR is not set or is empty;${usage};!BUILD_DIR is not set;!REGISTERED is not set"
         "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_a};${unit_b}")
run_case("no BUILD_DIR" FAIL "BUILD_DIR is not set or is empty;${usage};!SOURCE_DIR is not set;!REGISTERED is not set"
         "-DSOURCE_DIR=${root}" "-DREGISTERED=${unit_a};${unit_b}")
run_case("no REGISTERED" FAIL "REGISTERED is not set;${usage};!SOURCE_DIR is not set;!BUILD_DIR is not set"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}")
run_case("an empty SOURCE_DIR" FAIL "SOURCE_DIR is not set or is empty;${usage}"
         "-DSOURCE_DIR=" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_a};${unit_b}")
run_case("an empty BUILD_DIR" FAIL "BUILD_DIR is not set or is empty;${usage}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=" "-DREGISTERED=${unit_a};${unit_b}")
run_case("a relative SOURCE_DIR" FAIL
         "SOURCE_DIR is 'the checkout', which is not an absolute path, as the gate passes it;${usage};!BUILD_DIR is;${not_compared}"
         "-DSOURCE_DIR=the checkout" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_a};${unit_b}")
run_case("a relative BUILD_DIR" FAIL
         "BUILD_DIR is 'build/accepted', which is not an absolute path, as the gate passes it;${usage};!SOURCE_DIR is;${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=build/accepted" "-DREGISTERED=${unit_a};${unit_b}")
run_case("an empty EXCLUDE" FAIL "EXCLUDE is empty: name the directories that the gate leaves out, or leave EXCLUDE out;${usage}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_a};${unit_b}" "-DEXCLUDE=")
run_case("a unit registered twice, in one spelling, is named with both items" FAIL
         "REGISTERED items 0 and 1 both name ${unit_a}, which the gate registers once;${usage};${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_a};${unit_a};${unit_b}")
run_case("a unit registered twice, in two spellings, is named with both items" FAIL
         "REGISTERED items 0 and 1 both name ${unit_a}, which the gate registers once;${usage};${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_a};${root}/tests/./unit_a.cpp;${unit_b}")
run_case("an empty item of REGISTERED is named" FAIL
         "REGISTERED item 1 is empty, where the gate passes the absolute path of a unit;${usage};${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_a};;${unit_b}")
# The database lists the unit that the relative path names below the root.
run_case("a relative item of REGISTERED is named, and not taken as below the root" FAIL
         "REGISTERED item 1, 'tests/unit_b.cpp', is not an absolute path, as the gate passes each unit;${usage};${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}" "-DREGISTERED=${unit_a};tests/unit_b.cpp")
run_case("every problem of REGISTERED in one run, each item named by its index" FAIL
         "REGISTERED item 0 is empty;REGISTERED item 2, 'tests/unit_b.cpp', is not an absolute path;REGISTERED items 1 and 3 both name ${unit_a};REGISTERED items 1 and 5 both name ${unit_a};REGISTERED item 6 is empty;!REGISTERED items 3 and 5;!REGISTERED item 4;${usage};${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${accepted}"
         "-DREGISTERED=;${unit_a};tests/unit_b.cpp;${root}/tests//unit_a.cpp;${unit_b};${unit_a};")

# ── paths that hold a character that a CMake list gives meaning to ───────────
# In a list, a [ that no ] closes and a ] that no [ opened join an item to the ones after it, and so does a \ at the end of one.
set(opening "${root}/a[1/u.cpp")
database(brackets "${opening}" "${root}/tests/v.cpp" "${root}/tests/w.cpp")
run_case("units beside one below a directory that opens a bracket, as many as there are" PASS
         "the 3 units the gate checks are exactly the 3 that the tree compiles"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${brackets}" "-DREGISTERED=${opening};${root}/tests/v.cpp;${root}/tests/w.cpp")
set(closing "${root}/tests/close]1/x.cpp")
set(skipped "${root}/tests/skipped[1")
database(specials "${opening}" "${root}/include/line\\" "${closing}" "${unit_a}" "${skipped}/s.cpp" "${unit_b}")
run_case("units below directories that open and close a bracket, beside a file whose name ends in a backslash, with a directory of EXCLUDE that opens a bracket" PASS
         "the 4 units the gate checks are exactly the 4 that the tree compiles"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${specials}" "-DREGISTERED=${opening};${closing};${unit_a};${unit_b}"
         "-DEXCLUDE=${skipped};${canaries}")
database(semicolon "${unit_a}" "${root}/tests/a;b/u.cpp" "${unit_b}")
run_case("a unit whose path holds a ;, which no REGISTERED can carry, is named whole as not registered" FAIL
         "${unregistered_text};${root}/tests/a<semicolon>b/u.cpp;!${unlisted_text};!${left_out_text}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${semicolon}" "-DREGISTERED=${unit_a};${unit_b}")

# A checkout whose path opens a bracket, so that every path below it does.
set(plain_root "${root}")
set(root "${scratch}/the checkout [1")
set(bracket_a "${root}/tests/unit_a.cpp")
set(bracket_b "${root}/tests/unit_b.cpp")
set(bracket_c "${root}/examples/close]2/unit_c.cpp")
set(bracket_header "${root}/include/back\\slash.hpp")
database(bracket_root "${bracket_a}" "${bracket_b}" "${root}/build/bracket_root/gen/g.cpp" "${root}/build/other/_deps/dep-src/d.cpp")
run_case("a checkout whose path opens a bracket, beside a source generated in the tree and a dependency's source" PASS "${two}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${bracket_root}" "-DREGISTERED=${bracket_a};${bracket_b}")
database(bracket_differences "${bracket_a}" "${bracket_c}" "${bracket_header}")
run_case("in a checkout whose path opens a bracket, each kind of difference names its paths as they are" FAIL
         "${unregistered_text};${bracket_c};${unlisted_text};${bracket_b};${left_out_text};${bracket_header};!${bracket_a}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${bracket_differences}" "-DREGISTERED=${bracket_a};${bracket_b};${bracket_header}")
run_case("in a checkout whose path opens a bracket, items of REGISTERED are named as they are" FAIL
         "REGISTERED item 1, 'tests/x[2.cpp', is not an absolute path;REGISTERED items 0 and 2 both name ${bracket_a};${not_compared}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${bracket_root}" "-DREGISTERED=${bracket_a};tests/x[2.cpp;${root}/tests/./unit_a.cpp")
compiles(bracket_a_command "" "${bracket_a}")
compiles(bracket_b_command "" "${bracket_b}")
compiles(bracket_as_cxx_command "-x c++" "${root}/src/as_cxx.c")
arguments(bracket_arguments_tp /usr/bin/cl "/Tp${root}/src/arguments_tp.c")
commands(bracket_as_cxx "${bracket_a}" "${bracket_a_command}" "${bracket_b}" "${bracket_b_command}"
         "${root}/src/as_cxx.c" "${bracket_as_cxx_command}" "${root}/src/tp.c" "/usr/bin/cl /nologo \"/Tp${root}/src/tp.c\""
         "${root}/src/tp_relative.c" "/usr/bin/cl /nologo /Tp../../src/tp_relative.c"
         "${root}/src/arguments_tp.c" "${bracket_arguments_tp}")
run_case("in a checkout whose path opens a bracket, files compiled as C++ by -x c++, and by a /Tp of each in a command, relative to the entry's directory and in arguments, are named as they are"
         FAIL "${as_cxx_text};${root}/src/as_cxx.c;${root}/src/tp.c;${root}/src/tp_relative.c;${root}/src/arguments_tp.c;!${unregistered_text};!${unlisted_text};!${left_out_text}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${bracket_as_cxx}" "-DREGISTERED=${bracket_a};${bracket_b}")
run_case("in a checkout whose path opens a bracket, a refusal of the rule names its paths as they are" FAIL
         "EXCLUDE '${scratch}/elsewhere[2' is not a directory below the root ${root}"
         "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${bracket_root}" "-DREGISTERED=${bracket_a};${bracket_b}" "-DEXCLUDE=${scratch}/elsewhere[2")
set(root "${plain_root}")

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
