# check_warning_flags.cmake — the compile units of a project's tree carry its warning flags and no dependency's does, or, in the
# tree of a parent project that takes the project in, no unit carries any of them.
#
# Run by a project's ctest over its own tree as
#
#   cmake -DBINARY_DIR=<tree> -DSOURCE_DIR=<checkout> -DCOMPILER_ID=<id> -DWARNINGS_AS_ERRORS=<bool> -DDIRECTORIES=<dir>;...
#         -DMIN_UNITS=<n> -P check_warning_flags.cmake
#
# and over the tree of a parent project that takes it in below the top level as
#
#   cmake -DBINARY_DIR=<tree> -DCOMPILER_ID=<id> -DPARENT_UNIT=<file> -DMIN_UNITS=<n> -P check_warning_flags.cmake
#
# PARENT_UNIT, given, makes it the second; SOURCE_DIR, WARNINGS_AS_ERRORS and DIRECTORIES are the first's alone, and are refused
# beside it.
#
# A warning gate that stops applying still passes: a target that is made after the project gives its directories the flags, or in a
# directory that it does not name, builds without them, a dependency's target given them builds with them, and the build says
# nothing of either. The flags are what build_tools_get_warning_flags gives COMPILER_ID, the tree's CMAKE_CXX_COMPILER_ID, in
# modules/build_tools_warnings.cmake of the copy of build-tools that holds this script, so that one table says what they are: with
# WARNINGS_AS_ERRORS, the value of the project's option, as its <as-errors> for a project's tree, and with a true one for a parent's,
# so that the list then holds -Werror. An id that gets no flags is refused, so that a project registers this check only for a
# compiler that gets them, where it holds something.
#
# A project's tree. A unit is the project's when its file, by real path, is below SOURCE_DIR, not below BINARY_DIR, and not below a
# directory named _deps inside SOURCE_DIR: a tree fetches a dependency into its own _deps, and a tree that takes a dependency's
# sources from another tree finds them in that tree's _deps, below the checkout too. Any other unit is a dependency's, wherever its
# file is. A directory is the project's by the same rule, and a file or a directory that is not there, as a source that the build
# generates, is taken by its path as written.
#
#   - Each of the project's units carries every flag of the list, and -Werror only where the list has it: a unit with -Werror is
#     refused where WARNINGS_AS_ERRORS is false.
#   - Each of the project's units keeps the flags in effect: it has no -w or --no-warnings, which silence every warning, and no
#     argument that starts with -Wno-, each wherever it stands. GCC gives a more specific option priority over a less specific one
#     whatever their order, as -Wno-unused-parameter over -Wextra, and Clang's groups, as -Wno-everything, undo the flags in ways
#     that no list of exact negations can follow.
#   - No unit of the project takes a directory of the project as a system directory, whose headers' warnings the compiler
#     silences, as a library that marks its include directory SYSTEM for its users does to its own tests: none names one after
#     -isystem, -idirafter, -isystem-after, -cxx-isystem, -iwithsysroot, -iframework or -iframeworkwithsysroot, joined to the option
#     or as the next argument, a relative one read against the entry's "directory", and none has --system-header-prefix, in
#     either spelling.
#   - Each directory of DIRECTORIES, a path relative to SOURCE_DIR, holds one of the project's units, and there are at least
#     MIN_UNITS of them, so that a wrong SOURCE_DIR, a directory that the tree stops building or a new layout cannot pass by
#     finding none.
#   - At least one unit is a dependency's, and none carries -Wpedantic or -Werror=deprecated-declarations: no dependency sets either
#     for itself, so either on one is the project's list reaching it. -Wall, -Wextra and -Werror mark nothing, for a dependency may
#     set them for itself.
#
# A parent's tree. No unit carries a flag of the list, -Werror included, the parent's own, the project's and every dependency's
# alike, for a project gives its flags at the top level only. PARENT_UNIT, the full path of a source file of the parent's own, is a
# unit, compared by real path, so that the tree read is the parent's, and there are at least MIN_UNITS units.
#
# A flag is one whole argument of a unit's "command", which is split into its arguments as a shell splits a command line, with
# separate_arguments(UNIX_COMMAND): white space outside quotes, a run of spaces, a tab or a line break, separates them, quotes group,
# and a backslash escapes the next character. -Werror is not -Werror=deprecated-declarations, and a flag inside a quoted argument, as
# in -DNOTE="built with -Wpedantic", is not that flag. The text of a command is never searched. A path or an argument may hold any
# character, as é, [, ] or a \ at its end.
#
# A tree's files name the paths where it was configured, so that a copy of a tree names the units of the tree that it was copied
# from. BINARY_DIR is read only where the tree was configured, the directory that its CMakeCache.txt names in CMAKE_CACHEFILE_DIR,
# the two compared by real path, so that a link in either is no false refusal: a tree configured at another path, as in a container,
# or moved or copied since, is refused unread, and so is one whose CMakeCache.txt is not there or names no such directory. Its
# compile_commands.json must be there, and each entry must have a "file", a full path, as CMake writes every one, and a "command",
# and a "directory", a full path, where a unit of the project names a relative system directory.
# The database is split into its entries where CMake ends one and begins the next, and read an entry at a time where that split
# does not hold.
#
# Every problem is reported in one run, each naming its unit, a unit of the project by its path below SOURCE_DIR and any other by
# its file, or its entry or its directory, and then the check fails; what it cannot read is reported with what to do, and the advice
# on giving the flags follows only a unit that carries them where it must not, lacks them, undoes them or takes a directory of the
# project as a system one. A parameter that is missing, empty or wrong is refused, each one named, with the usage. A pass says what
# it read.
#
# BINARY_DIR is a parameter so that a tree that a test writes, with a defect made by hand, can be read in a project's tree's place and
# must fail here.

cmake_minimum_required(VERSION 4.0)

string(CONCAT usage "usage: cmake -DBINARY_DIR=<tree> -DSOURCE_DIR=<checkout> -DCOMPILER_ID=<id> -DWARNINGS_AS_ERRORS=<bool> "
                    "-DDIRECTORIES=<dir>;... -DMIN_UNITS=<n> -P check_warning_flags.cmake\n"
                    "   or: cmake -DBINARY_DIR=<tree> -DCOMPILER_ID=<id> -DPARENT_UNIT=<file> -DMIN_UNITS=<n> "
                    "-P check_warning_flags.cmake")

# An argument of a command is an item of a CMake list here, so the characters that a list gives meaning to are written as text that
# it does not, and written back where one is shown: CMake reads \; as a ; within an item, and splits no list inside [ ]. A path is
# held in a variable of its own, never in a list.
function(encode text out)
    string(REPLACE "\\" "<backslash>" text "${text}")
    string(REPLACE ";" "<semicolon>" text "${text}")
    string(REPLACE "[" "<lbracket>" text "${text}")
    string(REPLACE "]" "<rbracket>" text "${text}")
    set(${out} "${text}" PARENT_SCOPE)
endfunction()
function(decode text out)
    string(REPLACE "<rbracket>" "]" text "${text}")
    string(REPLACE "<lbracket>" "[" text "${text}")
    string(REPLACE "<semicolon>" ";" text "${text}")
    string(REPLACE "<backslash>" "\\" text "${text}")
    set(${out} "${text}" PARENT_SCOPE)
endfunction()

# ── the parameters ───────────────────────────────────────────────────────────
set(parent FALSE)
if(DEFINED PARENT_UNIT)
    set(parent TRUE)
endif()
set(problems "")
if("${BINARY_DIR}" STREQUAL "")
    string(APPEND problems "BINARY_DIR is not set: the tree whose compile_commands.json this check reads\n")
else()
    get_filename_component(binary_dir "${BINARY_DIR}" ABSOLUTE)
    if(NOT IS_DIRECTORY "${binary_dir}")
        string(APPEND problems "BINARY_DIR is '${BINARY_DIR}', which is not a directory\n")
    endif()
endif()
# The check refuses an empty id itself: the module would refuse it naming its own call, not this parameter.
if("${COMPILER_ID}" STREQUAL "")
    string(APPEND problems "COMPILER_ID is not set: the CMake id of the tree's C++ compiler, its CMAKE_CXX_COMPILER_ID\n")
endif()
if("${MIN_UNITS}" STREQUAL "")
    string(APPEND problems "MIN_UNITS is not set: the fewest units that the scan must read, which has no default\n")
elseif(NOT "${MIN_UNITS}" MATCHES "^[1-9][0-9]*$")
    string(APPEND problems "MIN_UNITS is '${MIN_UNITS}', not a count of at least one\n")
endif()
# The k-th directory of DIRECTORIES is dir_name_<k>, as given, and dir_real_<k>, its real path, of dir_count.
set(dir_count 0)
if(parent)
    if("${PARENT_UNIT}" STREQUAL "")
        string(APPEND problems "PARENT_UNIT is empty: the full path of a source file of the parent's own\n")
    elseif(NOT IS_ABSOLUTE "${PARENT_UNIT}")
        string(APPEND problems "PARENT_UNIT is '${PARENT_UNIT}', which is not a full path\n")
    elseif(NOT EXISTS "${PARENT_UNIT}" OR IS_DIRECTORY "${PARENT_UNIT}")
        string(APPEND problems "PARENT_UNIT is '${PARENT_UNIT}', which is not a file\n")
    endif()
    foreach(name IN ITEMS SOURCE_DIR WARNINGS_AS_ERRORS DIRECTORIES)
        if(DEFINED ${name})
            string(APPEND problems "${name} is given with PARENT_UNIT: it is a parameter of a project's tree, and PARENT_UNIT "
                                   "reads a parent's\n")
        endif()
    endforeach()
else()
    set(source_dir "")
    if("${SOURCE_DIR}" STREQUAL "")
        string(APPEND problems "SOURCE_DIR is not set: the project's checkout\n")
    else()
        get_filename_component(source_dir "${SOURCE_DIR}" ABSOLUTE)
        if(NOT IS_DIRECTORY "${source_dir}")
            string(APPEND problems "SOURCE_DIR is '${SOURCE_DIR}', which is not a directory\n")
            set(source_dir "")
        endif()
    endif()
    if("${WARNINGS_AS_ERRORS}" STREQUAL "")
        string(APPEND problems "WARNINGS_AS_ERRORS is not set: the value of the project's option that makes every warning an "
                               "error, as the tree has it\n")
    endif()
    if("${DIRECTORIES}" STREQUAL "")
        string(APPEND problems "DIRECTORIES is not set: the directories, relative to SOURCE_DIR, each of which must hold a unit of "
                               "the project\n")
    else()
        # A list whose [ and ] are a path's.
        string(REPLACE "[" "<lbracket>" entries "${DIRECTORIES}")
        string(REPLACE "]" "<rbracket>" entries "${entries}")
        foreach(entry IN LISTS entries)
            string(REPLACE "<lbracket>" "[" entry "${entry}")
            string(REPLACE "<rbracket>" "]" entry "${entry}")
            if("${entry}" STREQUAL "")
                string(APPEND problems "DIRECTORIES '${DIRECTORIES}' has an empty entry\n")
            elseif(IS_ABSOLUTE "${entry}")
                string(APPEND problems "DIRECTORIES names '${entry}', which is not a path relative to SOURCE_DIR\n")
            elseif(NOT source_dir STREQUAL "")
                if(NOT IS_DIRECTORY "${source_dir}/${entry}")
                    string(APPEND problems "DIRECTORIES names '${entry}', which is not a directory of SOURCE_DIR\n")
                else()
                    set(dir_name_${dir_count} "${entry}")
                    file(REAL_PATH "${source_dir}/${entry}" dir_real_${dir_count})
                    set(dir_units_${dir_count} 0)
                    math(EXPR dir_count "${dir_count} + 1")
                endif()
            endif()
        endforeach()
    endif()
endif()
if(NOT problems STREQUAL "")
    message(FATAL_ERROR "${problems}${usage}")
endif()

# ── the flags ────────────────────────────────────────────────────────────────
cmake_path(SET module NORMALIZE "${CMAKE_CURRENT_LIST_DIR}/../modules/build_tools_warnings.cmake")
include("${module}")
if(parent)
    build_tools_get_warning_flags(flags "${COMPILER_ID}" ON)
else()
    build_tools_get_warning_flags(flags "${COMPILER_ID}" "${WARNINGS_AS_ERRORS}")
endif()
if("${flags}" STREQUAL "")
    message(FATAL_ERROR "build_tools_get_warning_flags in ${module} gives the compiler id '${COMPILER_ID}' no flags, so this check "
                        "would hold nothing: register it only for a compiler whose id gets them\n${usage}")
endif()
set(as_errors FALSE)
if("-Werror" IN_LIST flags)
    set(as_errors TRUE)
endif()
# Of the list, the flags that no dependency sets for itself.
set(markers -Wpedantic -Werror=deprecated-declarations)

# ── where the tree was configured ────────────────────────────────────────────
# CMakeCache.txt names the directory where CMake configured the tree in CMAKE_CACHEFILE_DIR, which CMake itself checks against the
# directory that it runs in. The two directories are compared by real path, so that a link in either is no false refusal.
file(REAL_PATH "${binary_dir}" real_binary)
if(parent)
    set(subject "warning flags of ${binary_dir}, a parent's tree")
else()
    set(subject "warning flags of ${binary_dir}")
endif()
set(cache_file "${binary_dir}/CMakeCache.txt")
set(unread "")
if(NOT EXISTS "${cache_file}")
    set(unread "${cache_file} does not exist: configure the tree first, or name the right tree in BINARY_DIR")
else()
    file(READ "${cache_file}" cache)
    if(NOT cache MATCHES "(^|\n)CMAKE_CACHEFILE_DIR:INTERNAL=([^\r\n]+)")
        string(CONCAT unread "${cache_file} names no CMAKE_CACHEFILE_DIR, the directory where the tree was configured, which "
                             "CMake writes in every cache: configure the tree again")
    else()
        set(configured "${CMAKE_MATCH_2}")
        set(real_configured "")
        if(IS_DIRECTORY "${configured}")
            file(REAL_PATH "${configured}" real_configured)
        endif()
        if(NOT "${real_configured}" STREQUAL "${real_binary}")
            string(CONCAT unread "${binary_dir} was configured at ${configured}: the tree was configured at another path, as in a "
                                 "container, or moved or copied since: configure it again where it is, or read it at the path "
                                 "where it was configured")
        endif()
    endif()
endif()
if(NOT unread STREQUAL "")
    message(FATAL_ERROR "${subject}: 1 problem, having read no unit:\n  ${unread}\n")
endif()

if(parent)
    file(REAL_PATH "${PARENT_UNIT}" real_parent_unit)
else()
    file(REAL_PATH "${source_dir}" real_source)
endif()

# arguments_of(<command> <out>): the arguments of <command> as a shell splits a command line, each encoded. Each ; [ and ] is encoded
# before the split, in which none of them takes part, and each \ after it: a \ in <command> escapes the character after it, and one
# that the split leaves is a character of an argument, which before the ; between two items would escape it.
function(arguments_of command out)
    string(REPLACE ";" "<semicolon>" command "${command}")
    string(REPLACE "[" "<lbracket>" command "${command}")
    string(REPLACE "]" "<rbracket>" command "${command}")
    separate_arguments(arguments UNIX_COMMAND "${command}")
    string(REPLACE "\\" "<backslash>" arguments "${arguments}")
    set(${out} "${arguments}" PARENT_SCOPE)
endfunction()

# held(<out> <arguments> <flag>...): the flags that <arguments>, a list that arguments_of gave, holds, each a whole argument.
function(held out arguments)
    set(found "")
    foreach(flag IN LISTS ARGN)
        if(flag IN_LIST arguments)
            list(APPEND found "${flag}")
        endif()
    endforeach()
    set(${out} "${found}" PARENT_SCOPE)
endfunction()

# real(<path> <out>): <path>, a full path, by its real path where it is there, and as written, normalized, where it is not.
function(real path out)
    if(EXISTS "${path}")
        file(REAL_PATH "${path}" path)
    else()
        cmake_path(SET path NORMALIZE "${path}")
    endif()
    set(${out} "${path}" PARENT_SCOPE)
endfunction()

# ours(<path> <out> <relative>): sets <out> to TRUE where <path>, a real path that real() gave, is the project's, below SOURCE_DIR,
# not below BINARY_DIR and not below a directory named _deps inside SOURCE_DIR, and to FALSE where it is not; and <relative> to
# its path relative to SOURCE_DIR, where it is below SOURCE_DIR.
function(ours path out relative)
    set(mine FALSE)
    set(below "")
    cmake_path(IS_PREFIX real_source "${path}" NORMALIZE in_source)
    cmake_path(IS_PREFIX real_binary "${path}" NORMALIZE in_binary)
    if(in_source AND NOT in_binary)
        file(RELATIVE_PATH below "${real_source}" "${path}")
        if(NOT below MATCHES "(^|/)_deps(/|$)")
            set(mine TRUE)
        endif()
    endif()
    set(${out} ${mine} PARENT_SCOPE)
    set(${relative} "${below}" PARENT_SCOPE)
endfunction()

# check_undoing(<name> <arguments>): appends to the caller's problems a line, naming <name>, where <arguments>, a list that
# arguments_of gave of a unit of the project, holds -w or --no-warnings, and one where it holds arguments that start with -Wno-.
# It sets the caller's misflagged to TRUE where it appends a line.
function(check_undoing name arguments)
    held(silencing "${arguments}" -w --no-warnings)
    if(NOT silencing STREQUAL "")
        list(JOIN silencing ", " text)
        string(APPEND problems "  ${name}: the project's unit has ${text}, which silences every warning wherever it stands, those "
                               "that -Werror makes errors too\n")
        set(misflagged TRUE PARENT_SCOPE)
    endif()
    set(negations "")
    foreach(argument IN LISTS arguments)
        if(argument MATCHES "^-Wno-")
            list(APPEND negations "${argument}")
        endif()
    endforeach()
    if(NOT negations STREQUAL "")
        list(JOIN negations ", " text)
        decode("${text}" text)
        string(APPEND problems "  ${name}: the project's unit has ${text}, and a -Wno- option can undo the flags wherever it "
                               "stands\n")
        set(misflagged TRUE PARENT_SCOPE)
    endif()
    set(problems "${problems}" PARENT_SCOPE)
endfunction()

# check_system(<name> <arguments> <directory>): appends to the caller's problems a line, naming <name> and the argument, for each
# argument of <arguments>, a list that arguments_of gave of a unit of the project, that takes a directory of the project as a
# system directory, a relative one read against <directory>, the entry's "directory", and for each --system-header-prefix. A
# system directory's option is followed by the directory, joined to it or as the next argument; a longer option comes before a
# shorter one that begins it, so that -isystem-after is not -isystem joined to "-after". It sets the caller's misflagged to TRUE
# where it appends a line.
function(check_system name arguments directory)
    set(options "-isystem-after|-cxx-isystem|-iframeworkwithsysroot|-iframework|-iwithsysroot|-idirafter|-isystem")
    set(pending "")
    foreach(argument IN LISTS arguments)
        if(NOT pending STREQUAL "")
            set(option "${pending}")
            set(value "${argument}")
            set(shown "${pending} ${argument}")
            set(pending "")
        elseif(argument STREQUAL "--system-header-prefix" OR argument MATCHES "^(${options})$")
            set(pending "${argument}")
            continue()
        elseif(argument MATCHES "^--system-header-prefix")
            set(option "--system-header-prefix")
            set(shown "${argument}")
        elseif(argument MATCHES "^(${options})(.+)$")
            set(option "${CMAKE_MATCH_1}")
            set(value "${CMAKE_MATCH_2}")
            set(shown "${argument}")
        else()
            continue()
        endif()
        decode("${shown}" shown)
        if(option STREQUAL "--system-header-prefix")
            string(APPEND problems "  ${name}: the project's unit has ${shown}, which makes a header that an include names by the "
                                   "prefix a system header, whose warnings the compiler silences\n")
            set(misflagged TRUE PARENT_SCOPE)
            continue()
        endif()
        decode("${value}" value)
        if(NOT IS_ABSOLUTE "${value}")
            if(NOT IS_ABSOLUTE "${directory}")
                string(APPEND problems "  ${name}: the project's unit has ${shown}, a relative directory, and no \"directory\" in its "
                                       "entry, the full path that CMake writes for every unit, to read it against: configure the "
                                       "tree again\n")
                continue()
            endif()
            cmake_path(ABSOLUTE_PATH value BASE_DIRECTORY "${directory}" NORMALIZE)
        endif()
        real("${value}" value)
        ours("${value}" mine relative)
        if(mine)
            string(APPEND problems "  ${name}: the project's unit has ${shown}, which takes a directory of the project as a system "
                                   "one, whose headers' warnings the compiler silences\n")
            set(misflagged TRUE PARENT_SCOPE)
        endif()
    endforeach()
    set(problems "${problems}" PARENT_SCOPE)
endfunction()

# ── the units ────────────────────────────────────────────────────────────────
set(db_file "${binary_dir}/compile_commands.json")
set(db_read FALSE)
set(units 0)
set(own 0)
set(theirs 0)
set(parent_found FALSE)
set(misflagged FALSE)
if(NOT EXISTS "${db_file}")
    string(APPEND problems "  ${db_file} does not exist: configure the tree with CMAKE_EXPORT_COMPILE_COMMANDS=ON first, or name "
                           "the right tree in BINARY_DIR\n")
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
    # The i-th entry is entry_<i>. string(JSON GET) parses the whole database for each entry that it gives, so that reading every
    # entry with it takes a time that grows with the square of their number. The text inside the array's brackets is split instead
    # where CMake ends one entry and begins the next, "}," at the end of a line and "{" at the start of the next, and each piece is
    # parsed alone. The split is taken only when it gives as many pieces as the array has entries and each parses as an object; any
    # other database is read an entry at a time. A piece that held two entries would parse as the first alone, so a count that
    # matches only because an entry was split in two is caught by the half that does not parse.
    string(STRIP "${db}" text)
    string(LENGTH "${text}" length)
    math(EXPR length "${length} - 2")
    string(SUBSTRING "${text}" 1 ${length} text)
    string(STRIP "${text}" text)
    encode("${text}" text)
    string(REPLACE "},\n{" "};{" pieces "${text}")
    list(LENGTH pieces count)
    set(split FALSE)
    if(count EQUAL units)
        set(split TRUE)
        set(i 0)
        foreach(piece IN LISTS pieces)
            decode("${piece}" entry_${i})
            string(JSON type ERROR_VARIABLE error TYPE "${entry_${i}}")
            if(NOT type STREQUAL "OBJECT")
                set(split FALSE)
                break()
            endif()
            math(EXPR i "${i} + 1")
        endforeach()
    endif()
    math(EXPR last "${units} - 1")
    if(NOT split)
        foreach(i RANGE ${last})
            string(JSON entry_${i} GET "${db}" ${i})
        endforeach()
    endif()

    foreach(i RANGE ${last})
        string(JSON file ERROR_VARIABLE no_file GET "${entry_${i}}" file)
        if(no_file)
            string(APPEND problems "  entry ${i}: no \"file\", which CMake writes for every unit: configure the tree again\n")
            continue()
        endif()
        if(NOT IS_ABSOLUTE "${file}")
            string(APPEND problems "  entry ${i}: its \"file\", '${file}', is not a full path, as CMake writes every one: configure "
                                   "the tree again\n")
            continue()
        endif()
        real("${file}" real_file)
        if(parent)
            set(name "${file}")
            if(real_file STREQUAL real_parent_unit)
                set(parent_found TRUE)
            endif()
        else()
            ours("${real_file}" mine relative)
            if(mine)
                set(name "${relative}")
                math(EXPR own "${own} + 1")
                set(k 0)
                while(k LESS dir_count)
                    cmake_path(IS_PREFIX dir_real_${k} "${real_file}" NORMALIZE below)
                    if(below)
                        math(EXPR dir_units_${k} "${dir_units_${k}} + 1")
                    endif()
                    math(EXPR k "${k} + 1")
                endwhile()
            else()
                set(name "${file}")
                math(EXPR theirs "${theirs} + 1")
            endif()
        endif()

        string(JSON command ERROR_VARIABLE no_command GET "${entry_${i}}" command)
        if(no_command)
            string(APPEND problems "  ${name}: no \"command\", which CMake writes for every unit, and this check reads no other "
                                   "form: configure the tree again\n")
            continue()
        endif()
        arguments_of("${command}" arguments)
        if(parent)
            held(found "${arguments}" ${flags})
            if(NOT found STREQUAL "")
                list(JOIN found ", " text)
                string(APPEND problems "  ${name}: has ${text}, of the project's flags\n")
                set(misflagged TRUE)
            endif()
        elseif(mine)
            set(lacking "")
            foreach(flag IN LISTS flags)
                if(NOT flag IN_LIST arguments)
                    list(APPEND lacking "${flag}")
                endif()
            endforeach()
            if(NOT lacking STREQUAL "")
                list(JOIN lacking ", " text)
                string(APPEND problems "  ${name}: the project's unit has no ${text}\n")
                set(misflagged TRUE)
            endif()
            if(NOT as_errors AND "-Werror" IN_LIST arguments)
                string(APPEND problems "  ${name}: the project's unit has -Werror, which the list has not, for WARNINGS_AS_ERRORS is "
                                       "'${WARNINGS_AS_ERRORS}'\n")
                set(misflagged TRUE)
            endif()
            check_undoing("${name}" "${arguments}")
            string(JSON directory ERROR_VARIABLE no_directory GET "${entry_${i}}" directory)
            if(no_directory)
                set(directory "")
            endif()
            check_system("${name}" "${arguments}" "${directory}")
        else()
            held(found "${arguments}" ${markers})
            if(NOT found STREQUAL "")
                list(JOIN found ", " text)
                string(APPEND problems "  ${name}: a dependency's unit has ${text}, which the project's flags give\n")
                set(misflagged TRUE)
            endif()
        endif()
    endforeach()
endif()

if(db_read)
    if(parent)
        if(NOT parent_found)
            string(APPEND problems "  PARENT_UNIT ${PARENT_UNIT}: no unit of ${db_file} is that file: the tree is not the parent's, "
                                   "or does not compile it\n")
        endif()
        if(units LESS MIN_UNITS)
            string(APPEND problems "  read only ${units} units in ${db_file}, want at least ${MIN_UNITS} (MIN_UNITS): configure the "
                                   "whole tree, or name the right tree in BINARY_DIR\n")
        endif()
    else()
        set(k 0)
        while(k LESS dir_count)
            if(dir_units_${k} EQUAL 0)
                string(APPEND problems "  DIRECTORIES ${dir_name_${k}}: no unit of the project below ${dir_real_${k}}: the tree "
                                       "builds none of its sources, or names them by another path\n")
            endif()
            math(EXPR k "${k} + 1")
        endwhile()
        if(own LESS MIN_UNITS)
            string(APPEND problems "  read only ${own} units of the project in ${db_file}, want at least ${MIN_UNITS} (MIN_UNITS): "
                                   "configure the whole tree, or name the right tree in BINARY_DIR and the right checkout in "
                                   "SOURCE_DIR\n")
        endif()
        if(theirs EQUAL 0)
            string(APPEND problems "  no unit of a dependency among the ${units} units of ${db_file}, so that flags that reach one "
                                   "could not be seen: configure the tree with the dependencies that the project fetches\n")
        endif()
    endif()
endif()

# ── the verdict ──────────────────────────────────────────────────────────────
list(JOIN flags " " flags_text)
list(JOIN markers " or " markers_text)
if(parent)
    set(read "${units} units")
else()
    set(read "${units} units, ${own} of the project's and ${theirs} of the dependencies'")
endif()
if(NOT problems STREQUAL "")
    string(REGEX MATCHALL "\n" breaks "${problems}")
    list(LENGTH breaks count)
    set(noun problems)
    if(count EQUAL 1)
        set(noun problem)
    endif()
    set(advice "")
    if(misflagged AND parent)
        string(CONCAT advice "No unit of a parent's tree may carry ${flags_text}. A project gives its flags at the top level only, "
                             "where PROJECT_IS_TOP_LEVEL is true, so that a parent that takes it in builds with its own: not "
                             "through the cache, nor through a target's INTERFACE_COMPILE_OPTIONS.")
    elseif(misflagged)
        set(no_werror "")
        if(NOT as_errors)
            set(no_werror " and not -Werror")
        endif()
        string(CONCAT advice "Each unit of the project must carry ${flags_text}${no_werror}, with no -w, --no-warnings or -Wno- "
                             "option and no directory of the project taken as a system one, and no unit of a dependency may "
                             "carry ${markers_text}. A project gives the list to the targets of its own directories, and to no "
                             "dependency's, with build_tools_add_target_options(IN <directory>... COMPILE <flag>...) at the top "
                             "level once its last target is made: a target made after the call, or in a directory that the call "
                             "does not name, has none of the flags. -w and a -Wno- option take effect wherever they stand, as from "
                             "CXXFLAGS in the environment, which CMake puts in CMAKE_CXX_FLAGS; a target takes a directory as a "
                             "system one where it, or a library that it links, marks the directory SYSTEM.")
    endif()
    message(FATAL_ERROR "${subject}: ${count} ${noun}, having read ${read}:\n${problems}${advice}")
endif()
if(parent)
    message(STATUS "${subject}: none of its ${units} units carries ${flags_text}, and ${PARENT_UNIT} is one of them")
else()
    set(held_text "")
    set(k 0)
    while(k LESS dir_count)
        if(NOT held_text STREQUAL "")
            string(APPEND held_text ", ")
        endif()
        string(APPEND held_text "${dir_units_${k}} below ${dir_name_${k}}")
        math(EXPR k "${k} + 1")
    endwhile()
    set(no_werror "")
    if(NOT as_errors)
        set(no_werror " and not -Werror")
    endif()
    message(STATUS "${subject}: the ${own} units of the project carry ${flags_text}${no_werror} (${held_text}), with nothing that "
                   "undoes them and no directory of the project taken as a system one, and none of the ${theirs} units of the "
                   "dependencies carries ${markers_text}")
endif()
