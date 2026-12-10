# check_sanitizer_coverage_fixtures.cmake — test_sanitizer_coverage: checks/check_sanitizer_coverage.cmake accepts a sanitizer
# tree whose every unit and link line carries the options of its mode, and refuses every other, naming each unit, link.txt or
# directory and the reason.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_sanitizer_coverage_fixtures.cmake
#
# It writes build trees under a new directory below SCRATCH_DIR each run, whose name holds an é and a [, so that every path that
# the check reads does, in the layout of the Makefiles generator, with the options that build_tools_get_sanitizer_flags
# (SOURCE_DIR/modules/build_tools_sanitizers.cmake) gives asan, or tsan where a case says so, and runs
# SOURCE_DIR/checks/check_sanitizer_coverage.cmake over each as a child, as a project's ctest runs it, with MIN_UNITS=40 and
# MIN_EXECUTABLES=25 where a case does not say otherwise. A tree has 45 units in CMake's layout of compile_commands.json, whose
# commands hold runs of spaces and a quoted define, -DNOTE="\"a b\"", as CMake writes them, and one of them a tab and a line break
# between arguments; 5 of the units are below a dependency's directory. It has 30 link lines, one of them a link.txt of two
# commands, a link and a strip, besides a static library's link.txt, an ar and a ranlib, a target with none, a directory that
# TargetDirectories.txt lists and CMake does not make, as edit_cache's, and a link.txt of a target that is gone, which carries
# nothing and which TargetDirectories.txt does not list. Its CMakeCache.txt names the directory where it is as the one where it was
# configured. Some cases read a tree through a symbolic link, which they make beside it. It needs no sanitizer, no compiler and no
# network.
#
# What it holds:
#
#   - accepts, saying what it read: the tree, whose stale link.txt is not read, whose archive and strip, which have no -o, are
#     passed over, and whose edit_cache directory, which is not there, is passed over too; the tree with floors equal to its
#     counts; the tree read through a BUILD_DIR that is a link to it, and a tree configured through a link to it, read where it
#     is; a tree that lists a fetched dependency's directory outside it, as a FETCHCONTENT_BASE_DIR outside the tree puts it,
#     whose link line is read; a unit and a link line with their options quoted; a -fno-sanitize= inside a quoted argument, and
#     inside one whose spaces a backslash escapes; a unit whose options follow an argument that ends in a backslash; with no
#     MIN_EXECUTABLES, a tree of the Ninja generator, which has no link.txt, and a tree whose link lines lack the options, each
#     saying that the link side was not read; and UNITS_FROM directories that hold units, one written with a trailing slash, each
#     counted;
#   - an argument that undoes an option of the mode, refused after the option, naming the unit, and accepted before it:
#     -fsanitize-recover=undefined and -fsanitize-recover=all with asan's -fno-sanitize-recover=undefined, and -fomit-frame-pointer
#     with -fno-omit-frame-pointer in asan and in tsan; accepted between two of the option, whose last is the one in effect; and
#     -fomit-frame-pointer in place of -fno-omit-frame-pointer, refused as a unit without the option, not as one that undoes it;
#   - refuses, naming the unit, the link.txt or the directory and the reason: the tree as tsan; a unit without each compile option,
#     with part of one, with -fno-sanitize= after its options, as -fno-sanitize=vptr, and before them, after an argument that ends
#     in a backslash, after a define that opens a bracket and after one that closes one, and with its options only inside a quoted
#     argument; a link line without each link option, with -fno-sanitize=, also in a tree read through a link, named by its path
#     below the tree, and in a fetched dependency's directory outside the tree, named by its whole path, and with its option only
#     inside a quoted argument; a link.txt whose second command links without the options, named by its line; an entry with no
#     "command" and one with no "file"; one unit and one link line under the floors; no database and one that is not an array; a
#     database all on one line and one whose split at CMake's line breaks would mislead, each read an entry at a time and refused
#     for its one defect; no TargetDirectories.txt; with MIN_EXECUTABLES a tree of the Ninja generator; a UNITS_FROM directory
#     that holds no unit, one whose path is a prefix of a directory that holds units, and one that is not there; a tree with nine
#     of these and of the above, every one named in one run. Refused alone, with neither side read and no floor or advice after:
#     no CMakeCache.txt, and one that names no CMAKE_CACHEFILE_DIR, each in a tree with a link line that lacks the options; a tree
#     configured in a container, at a path that is not here; and a copy of a tree, whose cache names the tree that it was copied
#     from, which is there, and which lists that tree's directories, whose link lines carry the options that the copy's lack.
#     What the check cannot read, a floor and a UNITS_FROM are refused with what to do, and without the advice on the options,
#     which a unit or link line without them gets;
#   - the options come from the module beside the check: a stand-in module that gives the mode no compile option, or no link
#     option, is refused;
#   - the usage, each refusal naming the parameter and the usage: no arguments, which names the three that are required; MIN_UNITS
#     missing, zero and not a number; MIN_EXECUTABLES zero, empty and not a number; a MODE that is not a mode, OFF, an empty one and
#     one in another case; a BUILD_DIR that is not a directory; and UNITS_FROM empty, with an empty entry and with a relative path.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the script and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_sanitizer_coverage_fixtures.cmake")
    endif()
endforeach()
set(script "${SOURCE_DIR}/checks/check_sanitizer_coverage.cmake")
if(NOT EXISTS "${script}")
    message(FATAL_ERROR "test_sanitizer_coverage: ${script} does not exist")
endif()
include("${SOURCE_DIR}/modules/build_tools_sanitizers.cmake")
foreach(mode IN ITEMS asan tsan)
    build_tools_get_sanitizer_flags(${mode}_compile ${mode}_link ${mode} OPTION_NAME MODE)
    if("${${mode}_compile}" STREQUAL "" OR "${${mode}_link}" STREQUAL "")
        message(FATAL_ERROR "test_sanitizer_coverage: ${SOURCE_DIR}/modules/build_tools_sanitizers.cmake gives ${mode} no compile "
                            "option or no link option, so the trees would carry nothing")
    endif()
endforeach()
# The cases on an option undone write the negations of these options.
foreach(entry IN ITEMS "asan -fno-omit-frame-pointer" "asan -fno-sanitize-recover=undefined" "tsan -fno-omit-frame-pointer")
    separate_arguments(entry UNIX_COMMAND "${entry}")
    list(GET entry 0 mode)
    list(GET entry 1 option)
    if(NOT option IN_LIST ${mode}_compile)
        message(FATAL_ERROR "test_sanitizer_coverage: ${SOURCE_DIR}/modules/build_tools_sanitizers.cmake gives ${mode} no "
                            "${option}, whose negation the cases on an option undone write")
    endif()
endforeach()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory. The é and the [ are in every path that a case reads.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${SCRATCH_DIR}/José[-${suffix}")
set(sources "${scratch}/sources")
file(MAKE_DIRECTORY "${sources}/app" "${sources}/dep" "${sources}/de" "${sources}/empty")
set(failures "")
set(cases 0)

# json(<out> <text>): <text> as a JSON string, in its quotes, with each backslash, double quote, tab and line break escaped.
function(json out text)
    string(REPLACE "\\" "\\\\" text "${text}")
    string(REPLACE "\"" "\\\"" text "${text}")
    string(REPLACE "\t" "\\t" text "${text}")
    string(REPLACE "\n" "\\n" text "${text}")
    set(${out} "\"${text}\"" PARENT_SCOPE)
endfunction()

# tree(<name> [MODE <mode>] [UNITS <n>] [LINKS <n>] [UNIT3 <text>] [LINK2 <text>] [NO_COMMAND] [NO_FILE] [NO_LINK_FILES]): writes
# the build tree <scratch>/<name>, with the options of <mode>, asan or tsan, asan by default, and sets <name> to its path.
#
#   compile_commands.json   <n> units, 45 by default, written as CMake writes the file. Unit i is <sources>/app/u<i>.cpp, or
#                           <sources>/dep/u<i>.cpp from unit 41 on. Its command carries the compile options two spaces apart,
#                           among other arguments, -DNOTE="\"a b\"" among them, as CMake writes a define whose value is quoted;
#                           unit 7's options are a tab and a line break apart. UNIT3 is unit 3's text in the options' place.
#                           NO_COMMAND gives unit 4 an "arguments" array in place of its "command", and NO_FILE takes unit 5's
#                           "file" away.
#   link.txt                one for each of <n> programs, 30 by default, in CMakeFiles/exe<j>.dir, with the link options;
#                           program 3's holds two commands, as CMake writes one on each line, the link, with a tab among its
#                           arguments, and a strip, and LINK2 is program 2's text in the options' place. A static library's, an
#                           ar and a ranlib, and a stale one of a target that is gone, which carries no option and has
#                           -fno-sanitize=all. NO_LINK_FILES writes none, as the Ninja generator does.
#   TargetDirectories.txt   the directories of the programs, of the library, of a target with no link.txt and of edit_cache, which
#                           CMake lists and does not make, and not the stale one.
#   CMakeCache.txt          as CMake writes it, with the tree's directory in CMAKE_CACHEFILE_DIR, among other entries.
function(tree name)
    cmake_parse_arguments(PARSE_ARGV 1 arg "NO_COMMAND;NO_FILE;NO_LINK_FILES" "MODE;UNITS;LINKS;UNIT3;LINK2" "")
    set(mode asan)
    if(DEFINED arg_MODE)
        set(mode ${arg_MODE})
    endif()
    set(compile_options ${${mode}_compile})
    set(link_options ${${mode}_link})
    set(units 45)
    if(DEFINED arg_UNITS)
        set(units ${arg_UNITS})
    endif()
    set(links 30)
    if(DEFINED arg_LINKS)
        set(links ${arg_LINKS})
    endif()
    set(dir "${scratch}/${name}")
    file(MAKE_DIRECTORY "${dir}/CMakeFiles")
    json(directory "${dir}")
    set(define [[-DNOTE="\"a b\""]])

    set(body "")
    set(separator "")
    foreach(i RANGE 1 ${units})
        if(i GREATER 40)
            set(source "${sources}/dep/u${i}.cpp")
        else()
            set(source "${sources}/app/u${i}.cpp")
        endif()
        if(i EQUAL 3 AND DEFINED arg_UNIT3)
            set(options "${arg_UNIT3}")
        elseif(i EQUAL 7)
            list(JOIN compile_options "\t\n  " options)
        else()
            list(JOIN compile_options "  " options)
        endif()
        json(command "/usr/bin/c++    ${define} -O1 -g  ${options} -o CMakeFiles/app.dir/u${i}.cpp.o -c ${source}")
        json(file "${source}")
        json(output "CMakeFiles/app.dir/u${i}.cpp.o")
        string(APPEND body "${separator}{\n  \"directory\": ${directory},\n")
        if(i EQUAL 4 AND arg_NO_COMMAND)
            json(compiler "/usr/bin/c++")
            string(APPEND body "  \"arguments\": [${compiler}, \"-c\", ${file}],\n")
        else()
            string(APPEND body "  \"command\": ${command},\n")
        endif()
        if(NOT (i EQUAL 5 AND arg_NO_FILE))
            string(APPEND body "  \"file\": ${file},\n")
        endif()
        string(APPEND body "  \"output\": ${output}\n}")
        set(separator ",\n")
    endforeach()
    file(WRITE "${dir}/compile_commands.json" "[\n${body}\n]")

    set(listed "")
    list(JOIN link_options "  " link_text)
    foreach(j RANGE 1 ${links})
        set(target_dir "${dir}/CMakeFiles/exe${j}.dir")
        file(MAKE_DIRECTORY "${target_dir}")
        string(APPEND listed "${target_dir}\n")
        if(arg_NO_LINK_FILES)
            continue()
        endif()
        set(options "${link_text}")
        if(j EQUAL 2 AND DEFINED arg_LINK2)
            set(options "${arg_LINK2}")
        endif()
        set(objects "CMakeFiles/exe${j}.dir/main.cpp.o -o bin/exe${j}  liblibrary.a")
        if(j EQUAL 3)
            file(WRITE "${target_dir}/link.txt" "/usr/bin/c++ -O1 -g\t${options}  ${objects}\n/usr/bin/strip bin/exe${j}\n")
        else()
            file(WRITE "${target_dir}/link.txt" "/usr/bin/c++ -O1 -g  ${options} ${objects}\n")
        endif()
    endforeach()
    file(MAKE_DIRECTORY "${dir}/CMakeFiles/library.dir" "${dir}/CMakeFiles/custom.dir")
    string(APPEND listed "${dir}/CMakeFiles/library.dir\n${dir}/CMakeFiles/custom.dir\n${dir}/CMakeFiles/edit_cache.dir\n")
    if(NOT arg_NO_LINK_FILES)
        file(WRITE "${dir}/CMakeFiles/library.dir/link.txt"
             "/usr/bin/ar qc liblibrary.a  CMakeFiles/library.dir/library.cpp.o\n/usr/bin/ranlib liblibrary.a\n")
        file(WRITE "${dir}/CMakeFiles/stale.dir/link.txt"
             "/usr/bin/c++ -O1 -g -fno-sanitize=all CMakeFiles/stale.dir/main.cpp.o -o bin/stale\n")
    endif()
    file(WRITE "${dir}/CMakeFiles/TargetDirectories.txt" "${listed}")
    file(WRITE "${dir}/CMakeCache.txt"
         "# This is the CMakeCache file.\n# For build in directory: ${dir}\n# KEY:TYPE=VALUE\n\n"
         "//Path to a program.\nCMAKE_AR:FILEPATH=/usr/bin/ar\n\n"
         "########################\n# INTERNAL cache entries\n########################\n\n"
         "//This is the directory where this CMakeCache.txt was created\nCMAKE_CACHEFILE_DIR:INTERNAL=${dir}\n"
         "//Major version of cmake used to create the current loaded cache\nCMAKE_CACHE_MAJOR_VERSION:INTERNAL=4\n")
    set(${name} "${dir}" PARENT_SCOPE)
endfunction()

# configured_at(<tree> <dir>): rewrites the CMakeCache.txt and TargetDirectories.txt of <tree> as CMake writes them where it
# configures the tree at <dir>, as for a tree configured there and copied or moved to <tree> since.
function(configured_at tree dir)
    foreach(name IN ITEMS CMakeCache.txt CMakeFiles/TargetDirectories.txt)
        file(READ "${tree}/${name}" text)
        string(REPLACE "${tree}" "${dir}" text "${text}")
        file(WRITE "${tree}/${name}" "${text}")
    endforeach()
endfunction()

# fetched(<name> <options>): a target directory of a dependency that the tree <scratch>/<name> fetches, below <scratch>/deps, as
# a FETCHCONTENT_BASE_DIR outside the tree puts it, with a link.txt that links a program with <options>, and lists it in the
# tree's TargetDirectories.txt. Sets <name>_fetched to the directory.
function(fetched name options)
    set(dir "${scratch}/deps/${name}-build/CMakeFiles/tool.dir")
    file(WRITE "${dir}/link.txt" "/usr/bin/c++ -O1 -g  ${options} CMakeFiles/tool.dir/tool.cpp.o -o tool\n")
    file(APPEND "${scratch}/${name}/CMakeFiles/TargetDirectories.txt" "${dir}\n")
    set(${name}_fetched "${dir}" PARENT_SCOPE)
endfunction()

# run_case(<label> <want> <needles> [<arguments>...]): runs the script with <arguments>, each passed as one, and requires <want>,
# PASS for an exit of 0 or FAIL for any other, and an output that says each of <needles>, a list, and does not say a needle that
# starts with !. The output and the error output are read as one, with each run of white space as one space, as CMake wraps the
# lines of an error. A [ in a path would fold a list, so each argument reaches the child in a bracket argument of a call that
# cmake_language(EVAL) runs, and the needles are split with their [ and ] encoded.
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

list(JOIN asan_compile " " compile_text)
list(JOIN asan_link " " link_text)
list(JOIN asan_compile "  " compile_default)
list(JOIN asan_link "  " link_default)
list(JOIN asan_compile ", " compile_list)
list(JOIN asan_link ", " link_list)
set(floors -DMIN_UNITS=40 -DMIN_EXECUTABLES=25)
set(u1 "${sources}/app/u1.cpp")
set(u3 "${sources}/app/u3.cpp")
set(u4 "${sources}/app/u4.cpp")
set(exe1 "link: CMakeFiles/exe1.dir/link.txt:1")
set(exe2 "link: CMakeFiles/exe2.dir/link.txt:1")
set(advice "build_tools_add_target_options")
set(usage "usage: cmake -DBUILD_DIR=<dir> -DMODE=<asan|tsan> -DMIN_UNITS=<n> [-DMIN_EXECUTABLES=<n>]")
# As CMake writes a define whose value ends in a backslash: the argument is -DTRAIL=x\.
set(trail [[-DTRAIL="x\\"]])

# ── accepts ──────────────────────────────────────────────────────────────────
tree(full)
set(carried "45 compile units carry ${compile_text}, 30 link lines carry ${link_text}, and none has -fno-sanitize= or an argument")
run_case("a tree that carries every option" PASS "${carried} that undoes one of them"
         "-DBUILD_DIR=${full}" -DMODE=asan ${floors})

run_case("floors equal to the tree's counts" PASS "45 compile units carry;30 link lines carry"
         "-DBUILD_DIR=${full}" -DMODE=asan -DMIN_UNITS=45 -DMIN_EXECUTABLES=30)

# A link in BUILD_DIR, or in the directory where the tree was configured, is no false refusal.
file(CREATE_LINK "${full}" "${scratch}/link-to-full" SYMBOLIC)
run_case("a BUILD_DIR that is a link to the tree" PASS "${carried} that undoes one of them"
         "-DBUILD_DIR=${scratch}/link-to-full" -DMODE=asan ${floors})

tree(through_link)
file(CREATE_LINK "${through_link}" "${scratch}/link-to-through_link" SYMBOLIC)
configured_at("${through_link}" "${scratch}/link-to-through_link")
run_case("a tree configured through a link to it, read where it is" PASS "${carried} that undoes one of them"
         "-DBUILD_DIR=${through_link}" -DMODE=asan ${floors})

tree(fetched_tool)
fetched(fetched_tool "${link_default}")
run_case("a tree that lists a fetched dependency's directory outside it, whose link line is read" PASS
         "45 compile units carry ${compile_text}, 31 link lines carry ${link_text}"
         "-DBUILD_DIR=${fetched_tool}" -DMODE=asan ${floors})

list(TRANSFORM asan_compile PREPEND "\"" OUTPUT_VARIABLE quoted)
list(TRANSFORM quoted APPEND "\"")
list(JOIN quoted " " unit3)
list(TRANSFORM asan_link PREPEND "'" OUTPUT_VARIABLE quoted)
list(TRANSFORM quoted APPEND "'")
list(JOIN quoted " " link2)
tree(quoted UNIT3 "${unit3}" LINK2 "${link2}")
run_case("a unit and a link line with their options quoted" PASS "45 compile units carry"
         "-DBUILD_DIR=${quoted}" -DMODE=asan ${floors})

tree(off_quoted UNIT3 "${compile_default} \"-DNOTE=built without -fno-sanitize=all\""
                LINK2 "${link_default} '-DNOTE=linked without -fno-sanitize=all'")
run_case("a -fno-sanitize= inside a quoted argument, which is no such argument" PASS "and none has -fno-sanitize="
         "-DBUILD_DIR=${off_quoted}" -DMODE=asan ${floors})

set(escaped_note [[-DNOTE=built\ without\ -fno-sanitize=all]])
tree(off_escaped UNIT3 "${compile_default} ${escaped_note}")
run_case("a -fno-sanitize= inside an argument whose spaces a backslash escapes" PASS "45 compile units carry"
         "-DBUILD_DIR=${off_escaped}" -DMODE=asan ${floors})

tree(trail_before UNIT3 "${trail} ${compile_default}")
run_case("a unit whose options follow an argument that ends in a backslash" PASS "45 compile units carry"
         "-DBUILD_DIR=${trail_before}" -DMODE=asan ${floors})

tree(ninja NO_LINK_FILES)
run_case("no MIN_EXECUTABLES, and a tree of the Ninja generator, which has no link.txt" PASS
         "45 compile units carry ${compile_text} and none has -fno-sanitize=;the link side was not read"
         "-DBUILD_DIR=${ninja}" -DMODE=asan -DMIN_UNITS=40)

tree(bad_links LINK2 "-fno-sanitize=all")
run_case("no MIN_EXECUTABLES, and link lines that lack the options, which are not read" PASS "the link side was not read"
         "-DBUILD_DIR=${bad_links}" -DMODE=asan -DMIN_UNITS=40)

run_case("UNITS_FROM directories that hold units, one with a trailing slash" PASS
         "5 of the units are below ${sources}/dep;40 of the units are below ${sources}/app"
         "-DBUILD_DIR=${full}" -DMODE=asan ${floors} "-DUNITS_FROM=${sources}/dep;${sources}/app/")

# ── an argument that undoes an option: refused after the option, accepted before it ──
foreach(value IN ITEMS undefined all)
    tree(recover_${value}_after UNIT3 "${compile_default}  -fsanitize-recover=${value}")
    run_case("a unit with -fsanitize-recover=${value} after its options" FAIL
             "compile: ${u3}: has -fsanitize-recover=${value} after -fno-sanitize-recover=undefined, undoing it;${advice}"
             "-DBUILD_DIR=${recover_${value}_after}" -DMODE=asan ${floors})
    tree(recover_${value}_before UNIT3 "-fsanitize-recover=${value}  ${compile_default}")
    run_case("a unit with -fsanitize-recover=${value} before its options" PASS "45 compile units carry"
             "-DBUILD_DIR=${recover_${value}_before}" -DMODE=asan ${floors})
endforeach()
foreach(mode IN ITEMS asan tsan)
    list(JOIN ${mode}_compile "  " options)
    tree(${mode}_omit_after MODE ${mode} UNIT3 "${options}  -fomit-frame-pointer")
    run_case("a unit with -fomit-frame-pointer after its options, in ${mode}" FAIL
             "compile: ${u3}: has -fomit-frame-pointer after -fno-omit-frame-pointer, undoing it;${advice}"
             "-DBUILD_DIR=${${mode}_omit_after}" -DMODE=${mode} ${floors})
    tree(${mode}_omit_before MODE ${mode} UNIT3 "-fomit-frame-pointer  ${options}")
    run_case("a unit with -fomit-frame-pointer before its options, in ${mode}" PASS "45 compile units carry"
             "-DBUILD_DIR=${${mode}_omit_before}" -DMODE=${mode} ${floors})
endforeach()
tree(omit_again UNIT3 "${compile_default}  -fomit-frame-pointer  -fno-omit-frame-pointer")
run_case("a unit that gives -fno-omit-frame-pointer again after -fomit-frame-pointer" PASS "45 compile units carry"
         "-DBUILD_DIR=${omit_again}" -DMODE=asan ${floors})
string(REPLACE "-fno-omit-frame-pointer" "-fomit-frame-pointer" unit3 "${compile_default}")
tree(omit_instead UNIT3 "${unit3}")
run_case("a unit with -fomit-frame-pointer in place of -fno-omit-frame-pointer, which lacks the option and undoes nothing" FAIL
         "compile: ${u3}: no -fno-omit-frame-pointer;!undoing it" "-DBUILD_DIR=${omit_instead}" -DMODE=asan ${floors})

# ── refuses ──────────────────────────────────────────────────────────────────
run_case("the tree as tsan" FAIL "compile: ${u1}: no -fsanitize=thread;${exe1}: no -fsanitize=thread;${advice}"
         "-DBUILD_DIR=${full}" -DMODE=tsan ${floors})

set(k 0)
foreach(option IN LISTS asan_compile)
    math(EXPR k "${k} + 1")
    set(rest ${asan_compile})
    list(REMOVE_ITEM rest "${option}")
    list(JOIN rest "  " unit3)
    tree(unit_drop_${k} UNIT3 "${unit3}")
    run_case("a unit without ${option}" FAIL "compile: ${u3}: no ${option};${advice}"
             "-DBUILD_DIR=${unit_drop_${k}}" -DMODE=asan ${floors})
endforeach()

string(REPLACE "-fsanitize=address,undefined" "-fsanitize=address" unit3 "${compile_default}")
tree(part UNIT3 "${unit3}")
run_case("a unit with part of an option" FAIL "compile: ${u3}: no -fsanitize=address,undefined"
         "-DBUILD_DIR=${part}" -DMODE=asan ${floors})

tree(unit_off_after UNIT3 "${compile_default} -fno-sanitize=vptr")
run_case("a unit with -fno-sanitize= after its options" FAIL "compile: ${u3}: has -fno-sanitize=vptr;${advice}"
         "-DBUILD_DIR=${unit_off_after}" -DMODE=asan ${floors})

tree(unit_off_before UNIT3 "-fno-sanitize=address ${compile_default}")
run_case("a unit with -fno-sanitize= before its options" FAIL "compile: ${u3}: has -fno-sanitize=address"
         "-DBUILD_DIR=${unit_off_before}" -DMODE=asan ${floors})

tree(trail_off UNIT3 "${compile_default} ${trail} -fno-sanitize=all")
run_case("a unit with -fno-sanitize= after an argument that ends in a backslash" FAIL
         "compile: ${u3}: has -fno-sanitize=all;${advice}" "-DBUILD_DIR=${trail_off}" -DMODE=asan ${floors})

tree(open_off UNIT3 "${compile_default} -DOPEN=[ -fno-sanitize=all")
run_case("a unit with -fno-sanitize= after a define that opens a bracket, as CMake writes it" FAIL
         "compile: ${u3}: has -fno-sanitize=all" "-DBUILD_DIR=${open_off}" -DMODE=asan ${floors})

tree(close_off UNIT3 "${compile_default} -DCLOSE=] -fno-sanitize=all")
run_case("a unit with -fno-sanitize= after a define that closes a bracket" FAIL
         "compile: ${u3}: has -fno-sanitize=all" "-DBUILD_DIR=${close_off}" -DMODE=asan ${floors})

tree(unit_inside UNIT3 "\"-DNOTE=built with ${compile_text} as its options\"")
run_case("a unit whose options are only inside a quoted argument" FAIL "compile: ${u3}: no ${compile_list}"
         "-DBUILD_DIR=${unit_inside}" -DMODE=asan ${floors})

set(k 0)
foreach(option IN LISTS asan_link)
    math(EXPR k "${k} + 1")
    set(rest ${asan_link} -Wl,-dead_strip)
    list(REMOVE_ITEM rest "${option}")
    list(JOIN rest "  " link2)
    tree(link_drop_${k} LINK2 "${link2}")
    run_case("a link line without ${option}" FAIL "${exe2}: no ${option};${advice}"
             "-DBUILD_DIR=${link_drop_${k}}" -DMODE=asan ${floors})
endforeach()

tree(link_off LINK2 "${link_default} -fno-sanitize=all")
run_case("a link line with -fno-sanitize=" FAIL "${exe2}: has -fno-sanitize=all" "-DBUILD_DIR=${link_off}" -DMODE=asan ${floors})

file(CREATE_LINK "${link_off}" "${scratch}/link-to-link_off" SYMBOLIC)
run_case("a link line with -fno-sanitize= in a tree read through a link, named by its path below the tree" FAIL
         "${exe2}: has -fno-sanitize=all" "-DBUILD_DIR=${scratch}/link-to-link_off" -DMODE=asan ${floors})

tree(fetched_off)
fetched(fetched_off "${link_default} -fno-sanitize=all")
run_case("a link line with -fno-sanitize= in a fetched dependency's directory outside the tree, named by its whole path" FAIL
         "link: ${fetched_off_fetched}/link.txt:1: has -fno-sanitize=all;${advice}"
         "-DBUILD_DIR=${fetched_off}" -DMODE=asan ${floors})

tree(link_inside LINK2 "'-DNOTE=linked with ${link_text} as its options'")
run_case("a link line whose option is only inside a quoted argument" FAIL "${exe2}: no ${link_list}"
         "-DBUILD_DIR=${link_inside}" -DMODE=asan ${floors})

tree(second_link LINK2 "${link_default} CMakeFiles/exe2.dir/main.cpp.o -o bin/exe2\n/usr/bin/c++ -O1 -g")
run_case("a link.txt whose second command links without the options" FAIL
         "link: CMakeFiles/exe2.dir/link.txt:2: no ${link_list};!${exe2}:;${advice}"
         "-DBUILD_DIR=${second_link}" -DMODE=asan ${floors})

tree(no_command NO_COMMAND)
run_case("an entry with no \"command\"" FAIL "compile: ${u4}: no \"command\"" "-DBUILD_DIR=${no_command}" -DMODE=asan ${floors})

tree(no_file NO_FILE)
run_case("an entry with no \"file\", named by its index" FAIL "compile: entry 4: no \"file\""
         "-DBUILD_DIR=${no_file}" -DMODE=asan ${floors})

tree(few_units UNITS 39)
run_case("one unit under the floor" FAIL "scanned only 39 compile units;want at least 40 (MIN_UNITS);!${advice}"
         "-DBUILD_DIR=${few_units}" -DMODE=asan ${floors})

tree(few_links LINKS 24)
run_case("one link line under the floor" FAIL "scanned only 24 link lines;want at least 25 (MIN_EXECUTABLES);!${advice}"
         "-DBUILD_DIR=${few_links}" -DMODE=asan ${floors})

tree(no_database)
file(REMOVE "${no_database}/compile_commands.json")
run_case("no database, which is reported with what to do" FAIL
         "1 problem, having read 0 compile units;${no_database}/compile_commands.json does not exist: configure the tree;!${advice}"
         "-DBUILD_DIR=${no_database}" -DMODE=asan ${floors})

tree(not_array)
file(WRITE "${not_array}/compile_commands.json" "{\"directory\": \"${not_array}\"}\n")
run_case("a database that is not an array" FAIL "compile_commands.json is not a JSON array;configure the tree again"
         "-DBUILD_DIR=${not_array}" -DMODE=asan ${floors})

# A database that CMake would not write is read an entry at a time, whatever its layout.
tree(one_line UNIT3 "${compile_default} -fno-sanitize=all")
file(READ "${one_line}/compile_commands.json" db)
string(REPLACE "\n" "" db "${db}")
file(WRITE "${one_line}/compile_commands.json" "${db}")
run_case("a database all on one line, read an entry at a time" FAIL
         "1 problem, having read 45 compile units;compile: ${u3}: has -fno-sanitize=all"
         "-DBUILD_DIR=${one_line}" -DMODE=asan ${floors})

# Split at CMake's line breaks, this one gives as many pieces as it has entries: units 3 and 4 are one piece, which parses as
# unit 3 alone, and unit 10 is two, the first of which does not parse.
tree(misleading NO_COMMAND)
file(READ "${misleading}/compile_commands.json" db)
string(REPLACE "u3.cpp.o\"\n},\n{" "u3.cpp.o\"\n}, {" db "${db}")
set(output10 "\"output\": \"CMakeFiles/app.dir/u10.cpp.o\"")
string(REPLACE "${output10}" "${output10},\n  \"extra\": [{\"a\": 1},\n{\"b\": 2}]" db "${db}")
file(WRITE "${misleading}/compile_commands.json" "${db}")
run_case("a database whose split at CMake's line breaks would mislead, read an entry at a time" FAIL
         "1 problem, having read 45 compile units;compile: ${u4}: no \"command\""
         "-DBUILD_DIR=${misleading}" -DMODE=asan ${floors})

tree(no_targets)
file(REMOVE "${no_targets}/CMakeFiles/TargetDirectories.txt")
run_case("no TargetDirectories.txt, which is reported with what to do" FAIL
         "${no_targets}/CMakeFiles/TargetDirectories.txt does not exist: configure the tree;!${advice}"
         "-DBUILD_DIR=${no_targets}" -DMODE=asan ${floors})

# Refused alone, with neither side read: each tree below has a link line that lacks the options, or lists none of its own.
tree(no_cache LINK2 "${link_default} -fno-sanitize=all")
file(REMOVE "${no_cache}/CMakeCache.txt")
string(CONCAT needles "${no_cache}/CMakeCache.txt does not exist: configure the tree first;having read neither side;"
                      "!has -fno-sanitize=all;!${advice}")
run_case("no CMakeCache.txt, which is reported with what to do" FAIL "${needles}"
         "-DBUILD_DIR=${no_cache}" -DMODE=asan ${floors})

tree(no_entry LINK2 "${link_default} -fno-sanitize=all")
file(READ "${no_entry}/CMakeCache.txt" cache)
string(REPLACE "CMAKE_CACHEFILE_DIR:INTERNAL=${no_entry}\n" "" cache "${cache}")
file(WRITE "${no_entry}/CMakeCache.txt" "${cache}")
string(CONCAT needles "${no_entry}/CMakeCache.txt names no CMAKE_CACHEFILE_DIR;configure the tree again;having read neither side;"
                      "!has -fno-sanitize=all;!${advice}")
run_case("a CMakeCache.txt that names no CMAKE_CACHEFILE_DIR" FAIL "${needles}"
         "-DBUILD_DIR=${no_entry}" -DMODE=asan ${floors})

# Configured in a container, at a path that is not here: what it lists is not here either.
set(container "/work/José[-${suffix}/elsewhere")
tree(elsewhere)
configured_at("${elsewhere}" "${container}")
string(CONCAT needles "${elsewhere} was configured at ${container}: the tree was configured at another path;"
                      "having read neither side;!Makefiles;!${advice}")
run_case("a tree configured in a container, at a path that is not here" FAIL "${needles}"
         "-DBUILD_DIR=${elsewhere}" -DMODE=asan ${floors})

# A copy of the tree full, whose own link line lacks the options: as a copy does, it names full as where it was configured and
# lists full's directories, whose link lines carry them.
tree(copy LINK2 "${link_default} -fno-sanitize=all")
configured_at("${copy}" "${full}")
string(CONCAT needles "${copy} was configured at ${full}: the tree was configured at another path, as in a container, or moved "
                      "or copied since;having read neither side;!Makefiles;!link: ;!${advice}")
run_case("a copy of a tree, configured where the tree that it was copied from is" FAIL "${needles}"
         "-DBUILD_DIR=${copy}" -DMODE=asan ${floors})

run_case("with MIN_EXECUTABLES, a tree of the Ninja generator" FAIL "scanned only 0 link lines;as Ninja, is read without"
         "-DBUILD_DIR=${ninja}" -DMODE=asan ${floors})

run_case("a UNITS_FROM directory that holds no unit" FAIL "UNITS_FROM ${sources}/empty: it holds no unit of;!${advice}"
         "-DBUILD_DIR=${full}" -DMODE=asan ${floors} "-DUNITS_FROM=${sources}/dep;${sources}/empty")

run_case("a UNITS_FROM directory whose path is a prefix of one that holds units" FAIL
         "UNITS_FROM ${sources}/de: it holds no unit of;!${advice}"
         "-DBUILD_DIR=${full}" -DMODE=asan ${floors} "-DUNITS_FROM=${sources}/de")

run_case("a UNITS_FROM directory that is not there" FAIL "UNITS_FROM ${sources}/gone: it does not exist;!${advice}"
         "-DBUILD_DIR=${full}" -DMODE=asan ${floors} "-DUNITS_FROM=${sources}/gone")

list(GET asan_compile -1 dropped)
set(rest ${asan_compile})
list(REMOVE_ITEM rest "${dropped}")
list(JOIN rest "  " unit3)
tree(many UNIT3 "${unit3}  -fomit-frame-pointer" NO_COMMAND NO_FILE LINK2 "${link_default} -fno-sanitize=all")
set(needles "9 problems" "compile: ${u3}: no ${dropped}" "compile: ${u3}: has -fomit-frame-pointer after -fno-omit-frame-pointer"
            "compile: ${u4}: no \"command\"" "compile: entry 4: no \"file\"" "${exe2}: has -fno-sanitize=all"
            "scanned only 45 compile units" "scanned only 30 link lines" "UNITS_FROM ${sources}/gone: it does not exist"
            "UNITS_FROM ${sources}/empty: it holds no unit")
run_case("nine problems, every one named in one run" FAIL "${needles}"
         "-DBUILD_DIR=${many}" -DMODE=asan -DMIN_UNITS=46 -DMIN_EXECUTABLES=31 "-DUNITS_FROM=${sources}/gone;${sources}/empty")

# ── the options come from the module beside the check ────────────────────────
# stand_in(<name> <compile> <link>): a copy of the script in <scratch>/<name>/checks, beside a module whose
# build_tools_get_sanitizer_flags gives every mode <compile> and <link>. Sets <name> to the copy of the script.
function(stand_in name compile link)
    file(COPY "${script}" DESTINATION "${scratch}/${name}/checks")
    file(WRITE "${scratch}/${name}/modules/build_tools_sanitizers.cmake"
         "function(build_tools_get_sanitizer_flags compile_out link_out mode)\n"
         "    set(\${compile_out} \"${compile}\" PARENT_SCOPE)\n"
         "    set(\${link_out} \"${link}\" PARENT_SCOPE)\n"
         "endfunction()\n")
    set(${name} "${scratch}/${name}/checks/check_sanitizer_coverage.cmake" PARENT_SCOPE)
endfunction()

set(real_script "${script}")
stand_in(no_compile_options "" "${asan_link}")
set(script "${no_compile_options}")
run_case("a module beside the check that gives the mode no compile option" FAIL
         "gives the mode 'asan' no compile option or no link option" "-DBUILD_DIR=${full}" -DMODE=asan ${floors})
stand_in(no_link_options "${asan_compile}" "")
set(script "${no_link_options}")
run_case("a module beside the check that gives the mode no link option" FAIL
         "gives the mode 'asan' no compile option or no link option" "-DBUILD_DIR=${full}" -DMODE=asan ${floors})
set(script "${real_script}")

# ── the usage ────────────────────────────────────────────────────────────────
run_case("no arguments" FAIL "BUILD_DIR is not set;MODE is not set;MIN_UNITS is not set;${usage}")
run_case("MIN_UNITS missing" FAIL "MIN_UNITS is not set;${usage}" "-DBUILD_DIR=${full}" -DMODE=asan -DMIN_EXECUTABLES=25)
foreach(value IN ITEMS 0 forty)
    run_case("MIN_UNITS ${value}" FAIL "MIN_UNITS is '${value}', not a count of at least one;${usage}"
             "-DBUILD_DIR=${full}" -DMODE=asan "-DMIN_UNITS=${value}" -DMIN_EXECUTABLES=25)
endforeach()
foreach(value IN ITEMS 0 "" twenty-five)
    run_case("MIN_EXECUTABLES '${value}'" FAIL "MIN_EXECUTABLES is '${value}', not a count of at least one;${usage}"
             "-DBUILD_DIR=${full}" -DMODE=asan -DMIN_UNITS=40 "-DMIN_EXECUTABLES=${value}")
endforeach()
foreach(mode IN ITEMS adress OFF "" ASAN)
    run_case("MODE '${mode}'" FAIL "MODE is '${mode}', and the mode of a sanitizer tree is asan or tsan;${usage}"
             "-DBUILD_DIR=${full}" "-DMODE=${mode}" ${floors})
endforeach()
run_case("a BUILD_DIR that is not a directory" FAIL "BUILD_DIR is '${scratch}/gone', which is not a directory;${usage}"
         "-DBUILD_DIR=${scratch}/gone" -DMODE=asan ${floors})
run_case("UNITS_FROM empty" FAIL "UNITS_FROM is empty;${usage}" "-DBUILD_DIR=${full}" -DMODE=asan ${floors} "-DUNITS_FROM=")
run_case("UNITS_FROM with an empty entry" FAIL "has an empty entry;${usage}"
         "-DBUILD_DIR=${full}" -DMODE=asan ${floors} "-DUNITS_FROM=${sources}/dep;")
run_case("UNITS_FROM with a relative path" FAIL "UNITS_FROM names 'sources/dep', which is not an absolute path;${usage}"
         "-DBUILD_DIR=${full}" -DMODE=asan ${floors} "-DUNITS_FROM=sources/dep")

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_sanitizer_coverage: some of ${cases} cases failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_sanitizer_coverage: ok (${cases} cases)")
