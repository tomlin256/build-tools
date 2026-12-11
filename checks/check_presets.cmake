# check_presets.cmake — a project's CMakePresets.json names one build tree for each kind on each platform, in one shape, and its
# documents name only those trees.
#
# Run by a project's ctest as
#
#   cmake -DSOURCE_DIR=<dir> -DHOST_SYSTEM_NAME=<name> -DKINDS=<kind>:<build-type>[:<mode>];... [-DSANITIZE_OPTION=<name>]
#         [-DDOCS=<path>;...] -P check_presets.cmake
#
# A tree is build/<preset name>, so the name of a preset is the name of its tree, which build_tools_guard_tree
# (modules/build_tools_platform.cmake) reads as <kind>-<os>-<arch>. The file takes one shape, in which each setting has one place: a
# hidden configure preset base sets the tree's directory from the preset's name; a hidden configure preset for each kind sets its
# build type and, for a kind with a sanitizer mode, the project's option that holds the mode; a hidden preset for each host, in each
# of the three sections, carries the condition that says which OS it is for; the hidden test preset base carries the test settings;
# and the visible presets, a configure, a build and a test preset for each kind on each host, inherit them and set nothing of their
# own. A preset cannot see the CPU: ${hostSystemName} is the one fact of the host that a condition can read, so the presets of both
# Linux hosts are listed on any Linux host, and the guard is what refuses the wrong one.
#
# The hosts are what build_tools_get_platform spells for Darwin arm64, Linux aarch64 and Linux x86_64: macos-arm64, linux-arm64 and
# linux-x86_64. KINDS is the project's table of kinds, each <kind>:<build-type>[:<mode>]. A kind is spelled as the guard reads one,
# one lower-case word, a letter and then letters and digits, and is not base; a build type is one word, as Debug. A mode is one that
# build_tools_get_sanitizer_flags (modules/build_tools_sanitizers.cmake of the copy of build-tools that holds this script) accepts,
# and needs SANITIZE_OPTION, the name of the project's option that holds it. A kind named asan or tsan has that mode, since the guard
# refuses a tree of that name that is not configured for it.
#
# The rules:
#
#   R1  version is a whole number, at least 3, the first version with condition, and the file includes no other, so that the presets
#       that R2 to R7 read are all of the project's.
#   R2  base is hidden and its binaryDir is ${sourceDir}/build/${presetName}; it sets no cacheVariables and inherits nothing.
#   R3  each host has a hidden configure preset of its name whose condition is ${hostSystemName} equals the host's system name
#       (Darwin, Linux); it sets no binaryDir and no cacheVariables, and inherits nothing.
#   R4  each kind has a hidden configure preset of its name, which sets CMAKE_BUILD_TYPE to the kind's build type and, for a kind with
#       a mode, SANITIZE_OPTION to the mode, and nothing else: no other cache variable, and no member but name, hidden and
#       cacheVariables. A tree is what its name says, and CI and a developer add their own flags on the command line.
#   R5  the visible configure presets are exactly the pairs <kind>-<host>, and no two configure presets share a name; each pair
#       inherits base, its kind and its host, in any order, and nothing else, and sets no binaryDir and no cacheVariables of its own.
#   R6  each pair has a visible build preset and a visible test preset of its name, which name it as configurePreset and inherit
#       their host's preset of the same section and nothing else; no other build or test preset is visible, and no two presets of a
#       section share a name. Each host has a hidden build preset and a hidden test preset of its name, with R3's condition, and
#       its test preset inherits base and nothing else. The test preset base is hidden and sets output.outputOnFailure to true,
#       execution.timeout to 120 and execution.noTestsAction to error, so that a test that hangs fails and a preset that finds no
#       tests is no pass; no other test preset sets output or execution.
#   R7  of the presets that the file defines, cmake --list-presets=all lists, in each of the three sections, exactly the pairs whose
#       host's system name is HOST_SYSTEM_NAME, so that CMake agrees with the text of R3 and R6. CMake lists the presets of a
#       developer's own CMakeUserPresets.json too, and those are theirs: R7 holds none of them. A line of its listing that this
#       check cannot read fails it, so that a change in how CMake lays the listing out is not read as a listing of nothing.
#   R8  each file of DOCS, a path relative to SOURCE_DIR, names only visible configure presets, as --preset <name>, --preset=<name>
#       and build/<name>, and no command in it configures, builds, installs or tests build itself: -B build, -Bbuild, -B ./build,
#       --build build, --install build and --test-dir build, with or without a / after build. A tree at build/ is one that no preset
#       defines, which the guard lets through, because its name claims no platform.
#
# Why only base sets a binaryDir and only a kind preset sets cache variables: a pair takes each member, and each cache variable, from
# the first of its parents that sets it, in the order that its inherits names them, which R5 leaves free. So a build type in base, or
# in a host preset named before the kind, would be the tree's whatever its kind; a variable in a host preset would reach every tree
# of that host whose kind does not set it, as a kind with no mode does not set the mode; a binaryDir in a host preset named before
# base would move the tree; and a parent of base or of a host preset would bring its own, so neither inherits.
#
# CMake refuses a member of the file that it does not know, so the file cannot carry its own reasons: they are here. Its
# cmakeMinimumRequired names the CMake that can read the file, and this does not hold it.
#
# Every problem is reported in one run, each on a line that names its rule and its preset, or its document and line, and then the
# check fails. A parameter that is missing or wrong is refused with the usage, each one named, and a mode that the module does not
# accept stops at the module's own message. A SOURCE_DIR with no CMakePresets.json, or with one that is not a JSON object, is refused
# alone.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of a project and must fail here.

cmake_minimum_required(VERSION 4.0)

string(CONCAT usage "usage: cmake -DSOURCE_DIR=<dir> -DHOST_SYSTEM_NAME=<name> -DKINDS=<kind>:<build-type>[:<mode>];... "
                    "[-DSANITIZE_OPTION=<name>] [-DDOCS=<path>;...] -P check_presets.cmake")

# ── the parameters ───────────────────────────────────────────────────────────
set(problems "")
foreach(var IN ITEMS SOURCE_DIR HOST_SYSTEM_NAME KINDS)
    if("${${var}}" STREQUAL "")
        string(APPEND problems "${var} is not set\n")
    endif()
endforeach()
if(NOT "${SOURCE_DIR}" STREQUAL "")
    if(IS_DIRECTORY "${SOURCE_DIR}")
        # The documents are named relative to it, which takes an absolute path.
        cmake_path(ABSOLUTE_PATH SOURCE_DIR NORMALIZE)
        string(REGEX REPLACE "(.)/+$" "\\1" SOURCE_DIR "${SOURCE_DIR}")
    else()
        string(APPEND problems "SOURCE_DIR is '${SOURCE_DIR}', which is not a directory\n")
    endif()
endif()
if(DEFINED SANITIZE_OPTION AND NOT "${SANITIZE_OPTION}" MATCHES "^[A-Za-z_][A-Za-z0-9_]*$")
    string(APPEND problems "SANITIZE_OPTION is '${SANITIZE_OPTION}', which is not the name of a cache variable\n")
endif()

# The kinds, in their order, and for each its build type, build_type_of_<kind>, and its mode, mode_of_<kind>, empty for none.
set(kinds "")
foreach(entry IN LISTS KINDS)
    if("${entry}" STREQUAL "")
        string(APPEND problems "KINDS has an empty entry\n")
        continue()
    endif()
    string(REPLACE ":" ";" fields "${entry}")
    list(LENGTH fields count)
    if(count LESS 2 OR count GREATER 3)
        string(APPEND problems "KINDS has '${entry}', which is not <kind>:<build-type> or <kind>:<build-type>:<mode>\n")
        continue()
    endif()
    list(GET fields 0 kind)
    list(GET fields 1 build_type)
    set(mode "")
    if(count EQUAL 3)
        list(GET fields 2 mode)
        if("${mode}" STREQUAL "")
            string(APPEND problems "KINDS has '${entry}', whose mode is empty: a kind with no mode has no third field\n")
        endif()
    endif()
    if(NOT "${kind}" MATCHES "^[a-z][a-z0-9]*$")
        string(APPEND problems "KINDS has '${entry}', whose kind '${kind}' is not one lower-case word, a letter and then letters and "
                               "digits, as the guard reads the kind of a tree's name\n")
    elseif("${kind}" STREQUAL "base")
        string(APPEND problems "KINDS has '${entry}': base is the preset that sets the tree's directory, and no kind\n")
    elseif("${kind}" IN_LIST kinds)
        string(APPEND problems "KINDS names the kind '${kind}' twice\n")
    endif()
    if(NOT "${build_type}" MATCHES "^[A-Za-z][A-Za-z0-9]*$")
        string(APPEND problems "KINDS has '${entry}', whose build type '${build_type}' is not one word, as Debug or "
                               "RelWithDebInfo\n")
    endif()
    if("${kind}" MATCHES "^(asan|tsan)$" AND NOT "${mode}" STREQUAL "${kind}")
        string(APPEND problems "KINDS has '${entry}': the guard refuses a tree named for the ${kind} sanitizer that is not "
                               "configured for it, so the kind ${kind} has the mode ${kind}\n")
    endif()
    if(NOT "${mode}" STREQUAL "" AND NOT DEFINED SANITIZE_OPTION)
        string(APPEND problems "KINDS gives the kind '${kind}' the mode '${mode}', and a mode needs SANITIZE_OPTION, the name of the "
                               "project's option that holds it\n")
    endif()
    list(APPEND kinds "${kind}")
    set(build_type_of_${kind} "${build_type}")
    set(mode_of_${kind} "${mode}")
endforeach()

set(docs "")
if(DEFINED DOCS)
    if("${DOCS}" STREQUAL "")
        string(APPEND problems "DOCS is empty: name a file, or leave it out\n")
    endif()
    foreach(doc IN LISTS DOCS)
        if("${doc}" STREQUAL "")
            if(NOT "${DOCS}" STREQUAL "")
                string(APPEND problems "DOCS has an empty entry\n")
            endif()
        elseif(IS_ABSOLUTE "${doc}")
            string(APPEND problems "DOCS names '${doc}', which is not a path relative to SOURCE_DIR\n")
        else()
            list(APPEND docs "${doc}")
        endif()
    endforeach()
endif()

if(NOT problems STREQUAL "")
    message(FATAL_ERROR "${problems}${usage}")
endif()

# ── the hosts, and the modes ─────────────────────────────────────────────────
cmake_path(SET modules NORMALIZE "${CMAKE_CURRENT_LIST_DIR}/../modules")
include("${modules}/build_tools_platform.cmake")
include("${modules}/build_tools_sanitizers.cmake")

# The module stops, with its own message, at a mode that it does not accept.
foreach(kind IN LISTS kinds)
    if(NOT "${mode_of_${kind}}" STREQUAL "")
        build_tools_get_sanitizer_flags(ignored_compile ignored_link "${mode_of_${kind}}" OPTION_NAME "${SANITIZE_OPTION}")
    endif()
endforeach()

set(host_systems  Darwin Linux   Linux)
set(host_machines arm64  aarch64 x86_64)
set(hosts "")
foreach(system machine IN ZIP_LISTS host_systems host_machines)
    build_tools_get_platform(host "${system}" "${machine}")
    list(APPEND hosts "${host}")
    set(system_of_${host} "${system}")
    set(machine_of_${host} "${machine}")
endforeach()

# ── reading the file ─────────────────────────────────────────────────────────
# json_value(<out> <json> <key>...): the value that the keys lead to, as string(JSON GET) gives it, a true as ON, or empty where they
# lead to none.
function(json_value out json)
    string(JSON value ERROR_VARIABLE error GET "${json}" ${ARGN})
    if(error)
        set(value "")
    endif()
    set(${out} "${value}" PARENT_SCOPE)
endfunction()

# json_type(<out> <json> <key>...): the type of that value, NULL, NUMBER, STRING, BOOLEAN, ARRAY or OBJECT, or empty where there is
# none.
function(json_type out json)
    string(JSON type ERROR_VARIABLE error TYPE "${json}" ${ARGN})
    if(error)
        set(type "")
    endif()
    set(${out} "${type}" PARENT_SCOPE)
endfunction()

# json_members(<out> <json> <key>...): the names of the members of the object that the keys lead to, or empty where they lead to no
# object.
function(json_members out json)
    set(names "")
    json_type(type "${json}" ${ARGN})
    if(type STREQUAL "OBJECT")
        string(JSON count LENGTH "${json}" ${ARGN})
        if(count GREATER 0)
            math(EXPR last "${count} - 1")
            foreach(i RANGE ${last})
                string(JSON name MEMBER "${json}" ${ARGN} ${i})
                list(APPEND names "${name}")
            endforeach()
        endif()
    endif()
    set(${out} "${names}" PARENT_SCOPE)
endfunction()

# is_hidden(<out> <preset>): TRUE when the preset's hidden is true.
function(is_hidden out preset)
    json_type(type "${preset}" hidden)
    json_value(hidden "${preset}" hidden)
    if(type STREQUAL "BOOLEAN" AND hidden)
        set(${out} TRUE PARENT_SCOPE)
    else()
        set(${out} FALSE PARENT_SCOPE)
    endif()
endfunction()

# parents(<out> <preset>): the presets that its inherits names, a string or an array of them, in its order.
function(parents out preset)
    set(result "")
    json_type(type "${preset}" inherits)
    if(type STREQUAL "STRING")
        json_value(result "${preset}" inherits)
    elseif(type STREQUAL "ARRAY")
        string(JSON count LENGTH "${preset}" inherits)
        if(count GREATER 0)
            math(EXPR last "${count} - 1")
            foreach(i RANGE ${last})
                string(JSON item GET "${preset}" inherits ${i})
                list(APPEND result "${item}")
            endforeach()
        endif()
    endif()
    set(${out} "${result}" PARENT_SCOPE)
endfunction()

# condition_is(<out> <preset> <system>): TRUE when the preset's own condition is ${hostSystemName} equals <system>.
function(condition_is out preset system)
    json_value(type "${preset}" condition type)
    json_value(lhs "${preset}" condition lhs)
    json_value(rhs "${preset}" condition rhs)
    if(type STREQUAL "equals" AND lhs STREQUAL "\${hostSystemName}" AND rhs STREQUAL "${system}")
        set(${out} TRUE PARENT_SCOPE)
    else()
        set(${out} FALSE PARENT_SCOPE)
    endif()
endfunction()

# encode(<out> <text>) and decode(<out> <text>): the characters that a CMake list gives meaning to, written as words and back, so that
# a line of a text can be an item of a list. CMake reads \; as a ; within an item, and splits no list inside [ ].
function(encode out text)
    string(REPLACE "\\" "<backslash>" text "${text}")
    string(REPLACE ";" "<semicolon>" text "${text}")
    string(REPLACE "[" "<lbracket>" text "${text}")
    string(REPLACE "]" "<rbracket>" text "${text}")
    set(${out} "${text}" PARENT_SCOPE)
endfunction()
function(decode out text)
    string(REPLACE "<rbracket>" "]" text "${text}")
    string(REPLACE "<lbracket>" "[" text "${text}")
    string(REPLACE "<semicolon>" ";" text "${text}")
    string(REPLACE "<backslash>" "\\" text "${text}")
    set(${out} "${text}" PARENT_SCOPE)
endfunction()

set(file "${SOURCE_DIR}/CMakePresets.json")
if(NOT EXISTS "${file}" OR IS_DIRECTORY "${file}")
    message(FATAL_ERROR "presets: ${file} cannot be read, so no rule can be held")
endif()
file(READ "${file}" json)
string(JSON top_type ERROR_VARIABLE json_error TYPE "${json}")
if(json_error)
    message(FATAL_ERROR "presets: ${file} is not JSON that CMake can read: ${json_error}")
elseif(NOT top_type STREQUAL "OBJECT")
    message(FATAL_ERROR "presets: ${file} holds a JSON ${top_type}, not an object")
endif()

# Each preset by section and name, as ${<section>__<name>}; <section>_names lists the names in the file's order, and
# <section>_twice those that more than one preset has.
foreach(section IN ITEMS configure build test)
    set(${section}_names "")
    set(${section}_twice "")
    json_type(type "${json}" ${section}Presets)
    if(type STREQUAL "ARRAY")
        string(JSON count LENGTH "${json}" ${section}Presets)
        if(count GREATER 0)
            math(EXPR last "${count} - 1")
            foreach(i RANGE ${last})
                string(JSON preset GET "${json}" ${section}Presets ${i})
                json_value(name "${preset}" name)
                if("${name}" IN_LIST ${section}_names)
                    list(APPEND ${section}_twice "${name}")
                endif()
                list(APPEND ${section}_names "${name}")
                set(${section}__${name} "${preset}")
            endforeach()
        endif()
    endif()
    list(REMOVE_DUPLICATES ${section}_twice)
endforeach()

# ── R1: the version ──────────────────────────────────────────────────────────
json_type(version_type "${json}" version)
json_value(version "${json}" version)
if(version_type STREQUAL "")
    string(APPEND problems "  R1: there is no version\n")
elseif(NOT version_type STREQUAL "NUMBER")
    string(TOLOWER "${version_type}" written)
    string(APPEND problems "  R1: version is the ${written} '${version}', not a whole number of at least 3\n")
elseif(NOT version MATCHES "^[0-9]+$" OR version LESS 3)
    string(APPEND problems "  R1: version is ${version}, not a whole number of at least 3\n")
endif()
json_type(include_type "${json}" include)
if(include_type STREQUAL "ARRAY")
    set(included "")
    string(JSON count LENGTH "${json}" include)
    if(count GREATER 0)
        math(EXPR last "${count} - 1")
        foreach(i RANGE ${last})
            string(JSON item GET "${json}" include ${i})
            list(APPEND included "${item}")
        endforeach()
    endif()
    string(JOIN ", " shown ${included})
    string(APPEND problems "  R1: the file includes '${shown}', and a project's presets are all in CMakePresets.json\n")
elseif(NOT include_type STREQUAL "")
    json_value(shown "${json}" include)
    string(APPEND problems "  R1: the file includes '${shown}', and a project's presets are all in CMakePresets.json\n")
endif()

# ── R2: base ─────────────────────────────────────────────────────────────────
set(base "${configure__base}")
if("${base}" STREQUAL "")
    string(APPEND problems "  R2: there is no configure preset 'base'\n")
else()
    is_hidden(hidden "${base}")
    if(NOT hidden)
        string(APPEND problems "  R2: 'base' is not hidden\n")
    endif()
    json_value(dir "${base}" binaryDir)
    if(NOT "${dir}" STREQUAL "\${sourceDir}/build/\${presetName}")
        string(APPEND problems "  R2: 'base' has binaryDir '${dir}', not '\${sourceDir}/build/\${presetName}'\n")
    endif()
    json_type(type "${base}" cacheVariables)
    if(NOT type STREQUAL "")
        string(APPEND problems "  R2: 'base' sets cacheVariables, and the kind presets are the one place for them\n")
    endif()
    parents(inherited "${base}")
    if(NOT "${inherited}" STREQUAL "")
        string(JOIN ", " shown ${inherited})
        string(APPEND problems "  R2: 'base' inherits '${shown}', and base inherits nothing\n")
    endif()
endif()

# ── R3: the host presets ─────────────────────────────────────────────────────
foreach(host IN LISTS hosts)
    set(system "${system_of_${host}}")
    set(preset "${configure__${host}}")
    if("${preset}" STREQUAL "")
        string(APPEND problems "  R3: there is no host preset '${host}' (${system} ${machine_of_${host}}) among the configure "
                               "presets\n")
        continue()
    endif()
    is_hidden(hidden "${preset}")
    if(NOT hidden)
        string(APPEND problems "  R3: the host preset '${host}' is not hidden\n")
    endif()
    condition_is(ok "${preset}" "${system}")
    if(NOT ok)
        string(APPEND problems "  R3: the condition of the host preset '${host}' is not \${hostSystemName} equals ${system}\n")
    endif()
    json_type(type "${preset}" binaryDir)
    if(NOT type STREQUAL "")
        string(APPEND problems "  R3: the host preset '${host}' sets a binaryDir, and base is the one place for it\n")
    endif()
    json_type(type "${preset}" cacheVariables)
    if(NOT type STREQUAL "")
        string(APPEND problems "  R3: the host preset '${host}' sets cacheVariables, and the kind presets are the one place for them\n")
    endif()
    parents(inherited "${preset}")
    if(NOT "${inherited}" STREQUAL "")
        string(JOIN ", " shown ${inherited})
        string(APPEND problems "  R3: the host preset '${host}' inherits '${shown}', and a host preset of the configure presets "
                               "inherits nothing\n")
    endif()
endforeach()

# ── R4: the kind presets ─────────────────────────────────────────────────────
set(nothing_else "and a kind preset sets the build type and the mode and nothing else")
foreach(kind IN LISTS kinds)
    set(preset "${configure__${kind}}")
    set(build_type "${build_type_of_${kind}}")
    set(mode "${mode_of_${kind}}")
    if("${preset}" STREQUAL "")
        string(APPEND problems "  R4: there is no kind preset '${kind}'\n")
        continue()
    endif()
    is_hidden(hidden "${preset}")
    if(NOT hidden)
        string(APPEND problems "  R4: the kind preset '${kind}' is not hidden\n")
    endif()
    json_members(members "${preset}")
    foreach(member IN LISTS members)
        if(NOT member MATCHES "^(name|hidden|cacheVariables)$")
            string(APPEND problems "  R4: the kind preset '${kind}' has '${member}', ${nothing_else}: it holds name, hidden and "
                                   "cacheVariables\n")
        endif()
    endforeach()
    json_value(got "${preset}" cacheVariables CMAKE_BUILD_TYPE)
    if(NOT "${got}" STREQUAL "${build_type}")
        string(APPEND problems "  R4: the kind preset '${kind}' sets CMAKE_BUILD_TYPE '${got}', not '${build_type}'\n")
    endif()
    if(NOT "${mode}" STREQUAL "")
        json_value(got "${preset}" cacheVariables "${SANITIZE_OPTION}")
        if(NOT "${got}" STREQUAL "${mode}")
            string(APPEND problems "  R4: the kind preset '${kind}' sets ${SANITIZE_OPTION} '${got}', not '${mode}'\n")
        endif()
    endif()
    json_members(variables "${preset}" cacheVariables)
    foreach(variable IN LISTS variables)
        if("${variable}" STREQUAL "CMAKE_BUILD_TYPE")
            continue()
        elseif(DEFINED SANITIZE_OPTION AND "${variable}" STREQUAL "${SANITIZE_OPTION}")
            if("${mode}" STREQUAL "")
                json_value(got "${preset}" cacheVariables "${variable}")
                string(APPEND problems "  R4: the kind preset '${kind}' sets ${variable} '${got}', and only a kind with a mode sets "
                                       "it\n")
            endif()
        else()
            string(APPEND problems "  R4: the kind preset '${kind}' sets the cache variable ${variable}, ${nothing_else}\n")
        endif()
    endforeach()
endforeach()

# ── R5: the visible configure presets ────────────────────────────────────────
# The pairs, each <kind>-<host>, and the host of each as host_of_<pair>.
set(pairs "")
foreach(kind IN LISTS kinds)
    foreach(host IN LISTS hosts)
        set(name "${kind}-${host}")
        list(APPEND pairs "${name}")
        set(host_of_${name} "${host}")
        set(preset "${configure__${name}}")
        if("${preset}" STREQUAL "")
            string(APPEND problems "  R5: there is no configure preset '${name}'\n")
            continue()
        endif()
        is_hidden(hidden "${preset}")
        if(hidden)
            string(APPEND problems "  R5: '${name}' is hidden\n")
        endif()
        json_type(type "${preset}" binaryDir)
        if(NOT type STREQUAL "")
            string(APPEND problems "  R5: '${name}' sets a binaryDir of its own, and base is the one place for it\n")
        endif()
        json_type(type "${preset}" cacheVariables)
        if(NOT type STREQUAL "")
            string(APPEND problems "  R5: '${name}' sets cacheVariables of its own, and the kind presets are the one place for them\n")
        endif()
        parents(got "${preset}")
        set(want base "${kind}" "${host}")
        set(got_sorted "${got}")
        set(want_sorted "${want}")
        list(SORT got_sorted)
        list(SORT want_sorted)
        if(NOT "${got_sorted}" STREQUAL "${want_sorted}")
            string(JOIN ", " got_shown ${got})
            string(JOIN ", " want_shown ${want})
            string(APPEND problems "  R5: '${name}' inherits '${got_shown}', not '${want_shown}'\n")
        endif()
    endforeach()
endforeach()
set(names "${configure_names}")
list(REMOVE_DUPLICATES names)
foreach(name IN LISTS names)
    is_hidden(hidden "${configure__${name}}")
    if(NOT hidden AND NOT "${name}" IN_LIST pairs)
        string(APPEND problems "  R5: '${name}' is a visible configure preset that is no pair of a kind and a host\n")
    endif()
endforeach()
foreach(name IN LISTS configure_twice)
    string(APPEND problems "  R5: the name '${name}' is given to more than one configure preset\n")
endforeach()

# ── R6: the build and test presets ───────────────────────────────────────────
foreach(section IN ITEMS build test)
    foreach(host IN LISTS hosts)
        set(system "${system_of_${host}}")
        set(preset "${${section}__${host}}")
        if("${preset}" STREQUAL "")
            string(APPEND problems "  R6: there is no hidden ${section} preset '${host}'\n")
            continue()
        endif()
        is_hidden(hidden "${preset}")
        if(NOT hidden)
            string(APPEND problems "  R6: the ${section} preset '${host}' is not hidden\n")
        endif()
        condition_is(ok "${preset}" "${system}")
        if(NOT ok)
            string(APPEND problems "  R6: the condition of the ${section} preset '${host}' is not \${hostSystemName} equals "
                                   "${system}\n")
        endif()
        if(section STREQUAL "test")
            parents(got "${preset}")
            if(NOT "${got}" STREQUAL "base")
                string(JOIN ", " shown ${got})
                string(APPEND problems "  R6: the test preset '${host}' inherits '${shown}', not 'base'\n")
            endif()
        endif()
    endforeach()

    foreach(name IN LISTS pairs)
        set(host "${host_of_${name}}")
        set(preset "${${section}__${name}}")
        if("${preset}" STREQUAL "")
            string(APPEND problems "  R6: there is no ${section} preset '${name}'\n")
            continue()
        endif()
        is_hidden(hidden "${preset}")
        if(hidden)
            string(APPEND problems "  R6: the ${section} preset '${name}' is hidden\n")
        endif()
        json_value(configure_preset "${preset}" configurePreset)
        if(NOT "${configure_preset}" STREQUAL "${name}")
            string(APPEND problems "  R6: the ${section} preset '${name}' names configurePreset '${configure_preset}', not "
                                   "'${name}'\n")
        endif()
        parents(got "${preset}")
        if(NOT "${got}" STREQUAL "${host}")
            string(JOIN ", " shown ${got})
            string(APPEND problems "  R6: the ${section} preset '${name}' inherits '${shown}', not '${host}'\n")
        endif()
    endforeach()

    set(names "${${section}_names}")
    list(REMOVE_DUPLICATES names)
    foreach(name IN LISTS names)
        is_hidden(hidden "${${section}__${name}}")
        if(NOT hidden AND NOT "${name}" IN_LIST pairs)
            string(APPEND problems "  R6: '${name}' is a visible ${section} preset that is no pair of a kind and a host\n")
        endif()
    endforeach()
    foreach(name IN LISTS ${section}_twice)
        string(APPEND problems "  R6: the name '${name}' is given to more than one ${section} preset\n")
    endforeach()
endforeach()

# The test settings: base sets them, and no other test preset sets output or execution.
set(test_base "${test__base}")
if("${test_base}" STREQUAL "")
    string(APPEND problems "  R6: there is no test preset 'base'\n")
else()
    is_hidden(hidden "${test_base}")
    if(NOT hidden)
        string(APPEND problems "  R6: the test preset 'base' is not hidden\n")
    endif()
    json_type(type "${test_base}" output outputOnFailure)
    json_value(on_failure "${test_base}" output outputOnFailure)
    if(NOT type STREQUAL "BOOLEAN" OR NOT on_failure)
        string(APPEND problems "  R6: the test preset 'base' does not set output.outputOnFailure to true\n")
    endif()
    json_value(timeout "${test_base}" execution timeout)
    if(NOT "${timeout}" STREQUAL "120")
        string(APPEND problems "  R6: the test preset 'base' sets execution.timeout '${timeout}', not 120\n")
    endif()
    json_value(action "${test_base}" execution noTestsAction)
    if(NOT "${action}" STREQUAL "error")
        string(APPEND problems "  R6: the test preset 'base' sets execution.noTestsAction '${action}', not 'error'\n")
    endif()
endif()
set(names "${test_names}")
list(REMOVE_DUPLICATES names)
foreach(name IN LISTS names)
    if("${name}" STREQUAL "base")
        continue()
    endif()
    foreach(member IN ITEMS output execution)
        json_type(type "${test__${name}}" ${member})
        if(NOT type STREQUAL "")
            string(APPEND problems "  R6: the test preset '${name}' sets ${member}, and the test preset base is the one place for "
                                   "the test settings\n")
        endif()
    endforeach()
endforeach()

# ── R7: what CMake lists for this host ───────────────────────────────────────
set(expected "")
foreach(name IN LISTS pairs)
    if("${system_of_${host_of_${name}}}" STREQUAL "${HOST_SYSTEM_NAME}")
        list(APPEND expected "${name}")
    endif()
endforeach()
execute_process(COMMAND "${CMAKE_COMMAND}" -S "${SOURCE_DIR}" --list-presets=all
                RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
if(NOT rc EQUAL 0)
    string(STRIP "${err}" err)
    string(REPLACE "\n" "\n      " err "${err}")
    string(APPEND problems "  R7: cmake --list-presets=all fails (${rc}): ${err}\n")
else()
    foreach(section IN ITEMS configure build test)
        set(listed_${section} "")
    endforeach()
    # A section starts at its line "Available <section> presets:", and each preset of it is a line "  "<name>"", followed, where it
    # has a display name, by spaces that line the names up, and "- <display name>". A section of another kind, as workflow, is read
    # and not held.
    string(REPLACE "\r" "" out "${out}")
    encode(out "${out}")
    string(REPLACE "\n" ";" lines "${out}")
    set(section "")
    foreach(line IN LISTS lines)
        if("${line}" STREQUAL "")
            continue()
        elseif("${line}" MATCHES "^Available ([a-z]+) presets:$")
            set(section "${CMAKE_MATCH_1}")
        elseif(NOT section STREQUAL "" AND "${line}" MATCHES "^  \"([^\"]+)\"( +- .*)?$")
            list(APPEND listed_${section} "${CMAKE_MATCH_1}")
        else()
            decode(line "${line}")
            string(APPEND problems "  R7: cmake --list-presets=all prints a line that this check cannot read: '${line}'\n")
        endif()
    endforeach()
    foreach(section IN ITEMS configure build test)
        foreach(name IN LISTS expected)
            if(NOT "${name}" IN_LIST listed_${section})
                string(APPEND problems "  R7: on ${HOST_SYSTEM_NAME}, cmake does not list the ${section} preset '${name}'\n")
            endif()
        endforeach()
        # A name that the file does not define is a preset of the developer's CMakeUserPresets.json.
        foreach(name IN LISTS listed_${section})
            if(NOT "${name}" IN_LIST expected AND "${name}" IN_LIST ${section}_names)
                string(APPEND problems "  R7: on ${HOST_SYSTEM_NAME}, cmake lists the ${section} preset '${name}', which is no pair "
                                       "for this host\n")
            endif()
        endforeach()
    endforeach()
endif()

# ── R8: the documents ────────────────────────────────────────────────────────
# A document is read line by line, so that each problem names its line. CMake's regex has no lookahead and no \b, so a command on
# build itself is the flag, build and an optional /, and then anything that does not continue a path or the end of the line:
# --build build/debug-macos-arm64 is not one.
set(flags      "-B *"       "--build +" "--install +" "--test-dir +")
set(flag_texts "-B"         "--build"   "--install"   "--test-dir")
set(verbs      "configures" "builds"    "installs"    "tests")
foreach(doc IN LISTS docs)
    if(NOT EXISTS "${SOURCE_DIR}/${doc}" OR IS_DIRECTORY "${SOURCE_DIR}/${doc}")
        string(APPEND problems "  R8: ${doc} cannot be read\n")
        continue()
    endif()
    file(READ "${SOURCE_DIR}/${doc}" text)
    string(REPLACE "\r" "" text "${text}")
    encode(text "${text}")
    string(REPLACE "\n" ";" lines "${text}")
    set(number 0)
    foreach(line IN LISTS lines)
        math(EXPR number "${number} + 1")
        foreach(flag flag_text verb IN ZIP_LISTS flags flag_texts verbs)
            if("${line}" MATCHES "${flag}(\\./)?build/?([^A-Za-z0-9_/.-]|$)")
                string(APPEND problems "  R8: ${doc}:${number}: ${flag_text} build ${verb} build itself, a tree that no preset "
                                       "defines\n")
            endif()
        endforeach()
        set(named "")
        string(REGEX MATCHALL "--preset[ =]+[A-Za-z0-9_-]+" uses "${line}")
        foreach(use IN LISTS uses)
            string(REGEX REPLACE "^--preset[ =]+" "" name "${use}")
            list(APPEND named "${name}")
        endforeach()
        string(REGEX MATCHALL "build/[A-Za-z0-9_-]+" uses "${line}")
        foreach(use IN LISTS uses)
            string(REGEX REPLACE "^build/" "" name "${use}")
            list(APPEND named "${name}")
        endforeach()
        list(REMOVE_DUPLICATES named)
        foreach(name IN LISTS named)
            set(preset "${configure__${name}}")
            if("${preset}" STREQUAL "")
                string(APPEND problems "  R8: ${doc}:${number}: names '${name}', which is no configure preset\n")
            else()
                is_hidden(hidden "${preset}")
                if(hidden)
                    string(APPEND problems "  R8: ${doc}:${number}: names '${name}', which is a hidden preset\n")
                endif()
            endif()
        endforeach()
    endforeach()
endforeach()

# ── the verdict ──────────────────────────────────────────────────────────────
if(NOT problems STREQUAL "")
    string(REGEX MATCHALL "\n" breaks "${problems}")
    list(LENGTH breaks count)
    set(noun "problems")
    if(count EQUAL 1)
        set(noun "problem")
    endif()
    message(FATAL_ERROR "presets: ${count} ${noun} in ${file} and the documents that name its trees:\n${problems}")
endif()
list(LENGTH kinds kind_count)
list(LENGTH hosts host_count)
set(kind_noun "kinds")
if(kind_count EQUAL 1)
    set(kind_noun "kind")
endif()
if(docs)
    string(JOIN ", " shown ${docs})
    set(read_docs "and R8 in ${shown}")
else()
    set(read_docs "and no DOCS is given for R8")
endif()
message(STATUS "presets: R1 to R7 hold in ${file} for ${kind_count} ${kind_noun} on ${host_count} hosts, ${read_docs}")
