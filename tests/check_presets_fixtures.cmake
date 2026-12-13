# check_presets_fixtures.cmake — test_presets_fixtures: checks/check_presets.cmake passes presets of the shape that it holds, for the
# kinds of flywheel-dag, of cryptocogs and of build-tools, and refuses each rule broken, naming the rule and the preset.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_presets_fixtures.cmake
#
# It writes checkouts under SCRATCH_DIR, each a CMakePresets.json and most a README.md, and runs SOURCE_DIR/checks/check_presets.cmake
# over each with this host's system name, so that R7 asks this host's cmake what it lists; a case that R7 alone refuses changes a
# preset of this host. A good file is written in the shape that the check holds, one preset to a line, and each refused case changes
# it with string(JSON), as a hand-made change to a project's file would. A refusal's output is read with each run of white space as
# one space, since CMake wraps a long message. The check takes the name of a project's sanitizer option as a parameter, so the
# files name theirs EXAMPLE_SANITIZE and SAMPLE_SANITIZE.
#
# What it holds:
#
#   - accepts: flywheel-dag's five kinds, with a sanitizer option and a README that names trees in each spelling the check reads,
#     whose lines hold a ; and a [ that no ] closes, trees beside build/ (build-gcc, build.old) and a path that ends in build/
#     (rebuild/cache); cryptocogs' four kinds in that shape, with another option and no DOCS; build-tools' one kind, debug, with no
#     option and a README; flywheel-dag's file with an inherits written as an array of one and in another order, a display name
#     that holds a ; and a [, a description, a hidden preset that nothing inherits and test settings of the project's own in base,
#     and beside a developer's CMakeUserPresets.json, whose presets cmake lists too; the file at version 10 with a $comment at its
#     top, in a preset of each place in the shape, and within a condition, output and execution; a README with a word that ends in
#     cd before build (abcd build); and a kind whose mode is OFF. A pass says how many kinds and hosts it held and which documents
#     it read;
#   - refuses, naming the rule and the preset, or the document and the line, a file that breaks a rule: for R1 version 2, "3", 3.5
#     and none, and an include; for R2 base missing, visible, with another binaryDir, with cacheVariables and inheriting; for R3 a
#     host preset missing, visible, with another condition, notEquals among them, a binaryDir, cacheVariables or a parent; for R4 a
#     kind preset missing, visible, with another build type or none, another mode, a mode on a kind without one, a third variable,
#     $comment within its cacheVariables, and another member, inherits among them, for a project with a sanitizer option and for
#     one without; for R2, R3 and R5 a member that the shape does not give the preset (environment, toolchainFile); for R5 a pair
#     missing or hidden, with its own binaryDir or cacheVariables, another parent, one besides or one too few, a visible preset that
#     is no pair, and a name given twice; for R6 a pair's build or test preset missing, hidden, naming another configure preset or
#     inheriting another host or a host besides, a host's build preset missing, visible or with a condition on $env{HOST}, a host's
#     test preset with another condition, or that does not inherit base or inherits another besides, a member that the shape does
#     not give a host's build or test preset or a pair's (jobs, filter, targets), a visible build preset that is no pair, a test
#     preset's name given twice, the test preset base missing, visible or without each of its three settings, inheriting, or with a
#     filter, an environment or a configuration, a test setting in base that runs fewer tests or none or passes a test that fails
#     (showOnly, stopOnFailure, enableFailover, testPassthroughArguments, repeat until-pass) or that the check does not know,
#     another test preset with execution or output, and cryptocogs' build and test presets as they are, each pair with its own
#     condition and settings; for R7 the file read with the other OS's system name, a preset of this host that its own condition
#     hides, a listing that fails and a line of a listing that cannot be read; for R8 a document that names a hidden preset,
#     through --preset and --preset=, or a name that is no preset, through --preset, build/ and <dir>/build/, that configures,
#     builds, installs, tests or enters build itself, in each spelling, quoted or not, that is not there or is a directory, and a
#     second document's problem, named with its path and line;
#   - every problem of a file that breaks several rules is reported in one run, and the count is of problems, not of lines;
#   - the parameters: SOURCE_DIR, HOST_SYSTEM_NAME and KINDS missing, a SOURCE_DIR that is no directory, a HOST_SYSTEM_NAME that is
#     neither Darwin nor Linux, each malformed entry of KINDS, a kind given twice, a kind named base, an asan or tsan kind without
#     its mode, a mode without SANITIZE_OPTION, a SANITIZE_OPTION that is no name, a mode that the sanitizer module refuses, an
#     empty DOCS, an empty entry and an absolute path in it, and a SOURCE_DIR with no CMakePresets.json, or with one that is not
#     JSON or not an object, are each refused, naming what is wrong.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the script and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_presets_fixtures.cmake")
    endif()
endforeach()
set(script "${SOURCE_DIR}/checks/check_presets.cmake")
if(NOT EXISTS "${script}")
    message(FATAL_ERROR "test_presets_fixtures: ${script} does not exist")
endif()

# The presets that it writes are for Darwin and Linux hosts, and R7 asks this host's cmake which of them it lists: this_host's are
# listed here, and other_host's are listed on a host of other_system.
if(CMAKE_HOST_SYSTEM_NAME STREQUAL "Darwin")
    set(this_host macos-arm64)
    set(other_host linux-arm64)
    set(other_system Linux)
elseif(CMAKE_HOST_SYSTEM_NAME STREQUAL "Linux")
    set(this_host linux-arm64)
    set(other_host macos-arm64)
    set(other_system Darwin)
else()
    message(FATAL_ERROR "test_presets_fixtures: this host is ${CMAKE_HOST_SYSTEM_NAME}, and the presets that the test writes are for "
                        "Darwin and Linux hosts")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${SCRATCH_DIR}/run-${suffix}")
set_property(GLOBAL PROPERTY PRESETS_FIXTURE_CASES 0)
set_property(GLOBAL PROPERTY PRESETS_FIXTURE_FAILURES "")

# ── the files ────────────────────────────────────────────────────────────────
set(hosts   macos-arm64 linux-arm64 linux-x86_64)
set(systems Darwin      Linux       Linux)

# presets_json(<out> <option> <row>...): a CMakePresets.json of the shape that the check holds, for the kinds <row>..., each
# <kind>:<build-type>[:<mode>] as KINDS gives one, whose modes the cache variable <option> holds; <option> is not read where no
# kind has a mode. One preset to a line, as a project writes them.
function(presets_json out option)
    set(configure "    { \"name\": \"base\", \"hidden\": true, \"binaryDir\": \"\${sourceDir}/build/\${presetName}\" }")
    set(kinds "")
    foreach(row IN LISTS ARGN)
        string(REPLACE ":" ";" fields "${row}")
        list(GET fields 0 kind)
        list(GET fields 1 build_type)
        set(variables "\"CMAKE_BUILD_TYPE\": \"${build_type}\"")
        list(LENGTH fields count)
        if(count EQUAL 3)
            list(GET fields 2 mode)
            string(APPEND variables ", \"${option}\": \"${mode}\"")
        endif()
        string(APPEND configure ",\n    { \"name\": \"${kind}\", \"hidden\": true, \"cacheVariables\": { ${variables} } }")
        list(APPEND kinds "${kind}")
    endforeach()
    set(build "")
    set(separator "")
    string(CONCAT test "    { \"name\": \"base\", \"hidden\": true, \"output\": { \"outputOnFailure\": true }, "
                       "\"execution\": { \"timeout\": 120, \"noTestsAction\": \"error\" } }")
    foreach(host system IN ZIP_LISTS hosts systems)
        set(condition "\"condition\": { \"type\": \"equals\", \"lhs\": \"\${hostSystemName}\", \"rhs\": \"${system}\" }")
        string(APPEND configure ",\n    { \"name\": \"${host}\", \"hidden\": true, ${condition} }")
        string(APPEND build "${separator}    { \"name\": \"${host}\", \"hidden\": true, ${condition} }")
        set(separator ",\n")
        string(APPEND test ",\n    { \"name\": \"${host}\", \"hidden\": true, \"inherits\": \"base\", ${condition} }")
    endforeach()
    foreach(kind IN LISTS kinds)
        foreach(host IN LISTS hosts)
            set(name "${kind}-${host}")
            string(APPEND configure ",\n    { \"name\": \"${name}\", \"inherits\": [\"base\", \"${kind}\", \"${host}\"] }")
            string(APPEND build ",\n    { \"name\": \"${name}\", \"inherits\": \"${host}\", \"configurePreset\": \"${name}\" }")
            string(APPEND test ",\n    { \"name\": \"${name}\", \"inherits\": \"${host}\", \"configurePreset\": \"${name}\" }")
        endforeach()
    endforeach()
    string(CONCAT text "{\n  \"version\": 3,\n  \"cmakeMinimumRequired\": { \"major\": 3, \"minor\": 21, \"patch\": 0 },\n\n"
                       "  \"configurePresets\": [\n${configure}\n  ],\n\n"
                       "  \"buildPresets\": [\n${build}\n  ],\n\n"
                       "  \"testPresets\": [\n${test}\n  ]\n}\n")
    set(${out} "${text}" PARENT_SCOPE)
endfunction()

# preset_index(<out> <json> <section> <name>): the index of the preset <name> in <section>Presets, which must hold it.
function(preset_index out json section name)
    string(JSON count LENGTH "${json}" ${section}Presets)
    math(EXPR last "${count} - 1")
    foreach(i RANGE ${last})
        string(JSON found GET "${json}" ${section}Presets ${i} name)
        if(found STREQUAL name)
            set(${out} ${i} PARENT_SCOPE)
            return()
        endif()
    endforeach()
    message(FATAL_ERROR "test_presets_fixtures: the file has no ${section} preset '${name}' to change")
endfunction()

# set_member(<variable> <section> <name> <key>... <value>): in the JSON that <variable> holds, the preset's member at the keys set to
# the JSON <value>.
function(set_member variable section name)
    preset_index(i "${${variable}}" ${section} ${name})
    string(JSON changed SET "${${variable}}" ${section}Presets ${i} ${ARGN})
    set(${variable} "${changed}" PARENT_SCOPE)
endfunction()

# remove_member(<variable> <section> <name> [<key>...]): the preset's member at the keys removed, or the preset itself.
function(remove_member variable section name)
    preset_index(i "${${variable}}" ${section} ${name})
    string(JSON changed REMOVE "${${variable}}" ${section}Presets ${i} ${ARGN})
    set(${variable} "${changed}" PARENT_SCOPE)
endfunction()

# add_preset(<variable> <section> <preset>): the JSON object <preset> added at the end of <section>Presets.
function(add_preset variable section preset)
    string(JSON count LENGTH "${${variable}}" ${section}Presets)
    string(JSON changed SET "${${variable}}" ${section}Presets ${count} "${preset}")
    set(${variable} "${changed}" PARENT_SCOPE)
endfunction()

# write_tree(<tree> <json> [<readme>]): the checkout <scratch>/<tree>, holding the file and, where one is given, a README.md.
function(write_tree tree json)
    file(WRITE "${scratch}/${tree}/CMakePresets.json" "${json}")
    if(ARGC GREATER 2)
        file(WRITE "${scratch}/${tree}/README.md" "${ARGV2}")
    endif()
endfunction()

set(fd_kinds "relwithdebinfo:RelWithDebInfo;release:Release;debug:Debug;asan:RelWithDebInfo:asan;tsan:RelWithDebInfo:tsan")
set(cc_kinds "release:Release;debug:Debug;asan:RelWithDebInfo:asan;tsan:RelWithDebInfo:tsan")
presets_json(fd_json EXAMPLE_SANITIZE ${fd_kinds})
presets_json(cc_json SAMPLE_SANITIZE ${cc_kinds})
presets_json(bt_json "" debug:Debug)

# A README for flywheel-dag's kinds, naming trees in each spelling that R8 reads: each --preset and build/<name> is a visible
# configure preset, and no command is on build itself; its commands work in build-gcc and build.old, and its prose names
# build/<kind>-<os>-<arch>, build/, build-gcc and rebuild/cache, which R8 lets through. Its lines hold a ; and a [ that no ] closes,
# which a CMake list reads as a separator and as the start of a bracket. Lines added after it are counted from fd_lines.
set(fd_readme [=[
# An example

```bash
cmake --preset relwithdebinfo-macos-arm64        # relwithdebinfo-linux-arm64 or -linux-x86_64 on Linux
cmake --build --preset relwithdebinfo-macos-arm64
ctest --preset relwithdebinfo-macos-arm64
./build/relwithdebinfo-macos-arm64/bin/quickstart
cmake --install build/release-linux-arm64 --prefix /opt/example
cmake --preset=asan-linux-x86_64; ctest --test-dir build/asan-linux-x86_64
cmake -S . -B build/tsan-macos-arm64 --preset tsan-macos-arm64
cmake -B build-gcc && cmake --build build.old && cd build-gcc     # the reader's own trees [gcc, and an old one
```

The trees are `build/<kind>-<os>-<arch>`, and `cmake --list-presets` lists this host's. A tree whose name claims no platform, as
`cmake -B scratch` makes, is the reader's own, and so is `build-gcc` beside `build/`; `rebuild/cache` names no tree.
]=])
string(REGEX MATCHALL "\n" breaks "${fd_readme}")
list(LENGTH breaks fd_lines)
math(EXPR line_1 "${fd_lines} + 1")
math(EXPR line_2 "${fd_lines} + 2")
math(EXPR line_3 "${fd_lines} + 3")

set(bt_readme [=[
```bash
cmake --preset debug-macos-arm64        # -linux-arm64 or -linux-x86_64 on Linux
cmake --build --preset debug-macos-arm64
ctest --preset debug-macos-arm64
```
]=])

# ── running the check ────────────────────────────────────────────────────────
function(note_case)
    get_property(n GLOBAL PROPERTY PRESETS_FIXTURE_CASES)
    math(EXPR n "${n} + 1")
    set_property(GLOBAL PROPERTY PRESETS_FIXTURE_CASES ${n})
endfunction()
function(note_failure text)
    set_property(GLOBAL APPEND_STRING PROPERTY PRESETS_FIXTURE_FAILURES "\n  ${text}")
endfunction()

# run(<arguments>...): the check with those arguments, each passed as one, so that the semicolons of a list stay in it. Sets r_rc and
# r_text, the output and the error output with each run of white space as one space.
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
    set(r_rc "${rc}" PARENT_SCOPE)
    set(r_text "${text}" PARENT_SCOPE)
endfunction()

# expect(<pass|fail> <label> <needles> <arguments>...): the check with the arguments passes or fails as told, and its output says each
# of <needles>, a list.
function(expect outcome label needles)
    set(arguments "")
    if(ARGC GREATER 3)
        math(EXPR last "${ARGC} - 1")
        foreach(i RANGE 3 ${last})
            string(REPLACE ";" "\\;" argument "${ARGV${i}}")
            list(APPEND arguments "${argument}")
        endforeach()
    endif()
    run(${arguments})
    note_case()
    if(outcome STREQUAL "pass" AND NOT r_rc EQUAL 0)
        note_failure("${label}: refused, want a pass: ${r_text}")
        return()
    elseif(outcome STREQUAL "fail" AND r_rc EQUAL 0)
        note_failure("${label}: passed, want a refusal: ${r_text}")
        return()
    endif()
    foreach(needle IN LISTS needles)
        string(FIND "${r_text}" "${needle}" at)
        if(at EQUAL -1)
            note_failure("${label}: the output does not say '${needle}': ${r_text}")
        endif()
    endforeach()
endfunction()

# fd_refuses(<label> <tree> <json> <needles> [<readme>]): the checkout <tree>, written with <json> and fd_readme or <readme>, is
# refused by the check with flywheel-dag's kinds, the option EXAMPLE_SANITIZE and DOCS=README.md, and the refusal says each needle.
function(fd_refuses label tree json needles)
    set(readme "${fd_readme}")
    if(ARGC GREATER 4)
        set(readme "${ARGV4}")
    endif()
    write_tree(${tree} "${json}" "${readme}")
    expect(fail "${label}" "${needles}" "-DSOURCE_DIR=${scratch}/${tree}" "-DHOST_SYSTEM_NAME=${CMAKE_HOST_SYSTEM_NAME}"
           "-DKINDS=${fd_kinds}" -DSANITIZE_OPTION=EXAMPLE_SANITIZE -DDOCS=README.md)
endfunction()

set(host_arg "-DHOST_SYSTEM_NAME=${CMAKE_HOST_SYSTEM_NAME}")
set(nothing_else "and a kind preset sets the build type and the mode and nothing else")
set(test_place "and the test preset base is the one place for the test settings")

# ── accepts ──────────────────────────────────────────────────────────────────
write_tree(flywheel_dag "${fd_json}" "${fd_readme}")
expect(pass "flywheel-dag's kinds"
       "R1 to R7 hold in ${scratch}/flywheel_dag/CMakePresets.json for 5 kinds on 3 hosts, and R8 in README.md"
       "-DSOURCE_DIR=${scratch}/flywheel_dag" "${host_arg}" "-DKINDS=${fd_kinds}" -DSANITIZE_OPTION=EXAMPLE_SANITIZE
       -DDOCS=README.md)

write_tree(cryptocogs "${cc_json}")
expect(pass "cryptocogs' kinds"
       "R1 to R7 hold in ${scratch}/cryptocogs/CMakePresets.json for 4 kinds on 3 hosts, and no DOCS is given for R8"
       "-DSOURCE_DIR=${scratch}/cryptocogs" "${host_arg}" "-DKINDS=${cc_kinds}" -DSANITIZE_OPTION=SAMPLE_SANITIZE)

write_tree(build_tools "${bt_json}" "${bt_readme}")
expect(pass "build-tools' kind" "for 1 kind on 3 hosts, and R8 in README.md"
       "-DSOURCE_DIR=${scratch}/build_tools" "${host_arg}" -DKINDS=debug:Debug -DDOCS=README.md)

# What the shape leaves free: an inherits as a string or an array of one, the parents of a pair in any order, a display name, which
# the listing shows after the name, here with a ; and a [ in it, and a description, neither of which CMake passes on; a hidden
# preset that nothing inherits; and test settings of the project's own in base, besides the three that the check holds.
set(j "${fd_json}")
set_member(j build "debug-${this_host}" inherits "[\"${this_host}\"]")
set_member(j test "debug-${this_host}" inherits "[\"${this_host}\"]")
set_member(j test linux-x86_64 inherits "[\"base\"]")
set_member(j configure release-linux-x86_64 inherits "[\"linux-x86_64\", \"release\", \"base\"]")
set_member(j configure "release-${this_host}" description "\"The release tree of this host\"")
set_member(j build "debug-${this_host}" description "\"Every target of the debug tree\"")
set_member(j test "debug-${this_host}" displayName "\"Debug tests\"")
add_preset(j configure "{ \"name\": \"local\", \"hidden\": true }")
set_member(j test base output verbosity "\"verbose\"")
set_member(j test base execution jobs 8)
set_member(j test base execution scheduleRandom true)
set_member(j test base execution repeat "{ \"mode\": \"until-fail\", \"count\": 2 }")
# string(JSON) itself, since a function's arguments would split the value at its ;.
preset_index(i "${j}" configure "debug-${this_host}")
string(JSON j SET "${j}" configurePresets ${i} displayName "\"Debug; on this host [arm\"")
write_tree(free "${j}" "${fd_readme}")
expect(pass "what the shape leaves free" "R1 to R7 hold"
       "-DSOURCE_DIR=${scratch}/free" "${host_arg}" "-DKINDS=${fd_kinds}" -DSANITIZE_OPTION=EXAMPLE_SANITIZE -DDOCS=README.md)

# A developer's own CMakeUserPresets.json, whose presets cmake lists beside the project's.
write_tree(user_presets "${fd_json}" "${fd_readme}")
string(CONCAT user_json "{\n  \"version\": 3,\n"
                        "  \"configurePresets\": [ { \"name\": \"mine\", \"inherits\": \"debug-${this_host}\" } ],\n"
                        "  \"buildPresets\": [ { \"name\": \"mine\", \"configurePreset\": \"mine\" } ]\n}\n")
file(WRITE "${scratch}/user_presets/CMakeUserPresets.json" "${user_json}")
expect(pass "a developer's CMakeUserPresets.json" "R1 to R7 hold"
       "-DSOURCE_DIR=${scratch}/user_presets" "${host_arg}" "-DKINDS=${fd_kinds}" -DSANITIZE_OPTION=EXAMPLE_SANITIZE -DDOCS=README.md)

# A mode of OFF is a mode that the module accepts, and the kind's preset sets it.
set(j "${fd_json}")
set_member(j configure debug cacheVariables EXAMPLE_SANITIZE "\"OFF\"")
write_tree(mode_off "${j}" "${fd_readme}")
expect(pass "a kind whose mode is OFF" "R1 to R7 hold"
       "-DSOURCE_DIR=${scratch}/mode_off" "${host_arg}"
       "-DKINDS=relwithdebinfo:RelWithDebInfo;release:Release;debug:Debug:OFF;asan:RelWithDebInfo:asan;tsan:RelWithDebInfo:tsan"
       -DSANITIZE_OPTION=EXAMPLE_SANITIZE -DDOCS=README.md)

# Notes in $comment, which CMake reads from version 10: at the top of the file, in a preset of each place in the shape, and within a
# condition, output and execution.
string(JSON j SET "${fd_json}" version 10)
string(JSON j SET "${j}" "\$comment" "\"one tree for each kind on each host\"")
set_member(j configure base "\$comment" "\"the tree's directory\"")
set_member(j configure asan "\$comment" "[\"a sanitizer's kind\", \"built RelWithDebInfo\"]")
set_member(j configure linux-arm64 "\$comment" "\"Linux on arm64\"")
set_member(j configure linux-arm64 condition "\$comment" "\"as CMake spells the system\"")
set_member(j configure "debug-${this_host}" "\$comment" "\"this host's debug tree\"")
set_member(j build "${this_host}" "\$comment" "\"this host\"")
set_member(j build "debug-${this_host}" "\$comment" "\"this host's debug tree\"")
set_member(j test base "\$comment" "\"the gate\"")
set_member(j test base output "\$comment" "\"a failure shows its output\"")
set_member(j test base execution "\$comment" "\"a test that hangs fails\"")
set_member(j test "${this_host}" "\$comment" "\"this host\"")
set_member(j test "debug-${this_host}" "\$comment" "\"this host's debug tree\"")
write_tree(comments "${j}" "${fd_readme}")
expect(pass "notes in \$comment, from version 10" "R1 to R7 hold"
       "-DSOURCE_DIR=${scratch}/comments" "${host_arg}" "-DKINDS=${fd_kinds}" -DSANITIZE_OPTION=EXAMPLE_SANITIZE -DDOCS=README.md)

# R8 reads cd where it starts a word: a word that ends in cd before build enters nothing.
write_tree(word_cd "${fd_json}" "${fd_readme}The tools build with `make -C tools/abcd build`.\n")
expect(pass "a word that ends in cd before build" "R1 to R7 hold"
       "-DSOURCE_DIR=${scratch}/word_cd" "${host_arg}" "-DKINDS=${fd_kinds}" -DSANITIZE_OPTION=EXAMPLE_SANITIZE -DDOCS=README.md)

# ── R1: the version ──────────────────────────────────────────────────────────
string(JSON j SET "${fd_json}" version 2)
fd_refuses("version 2" version_2 "${j}" "R1: version is 2, not a whole number of at least 3")
# Two problems, one of them CMake's error, which R7 quotes on lines of their own.
string(JSON j SET "${fd_json}" version "\"3\"")
fd_refuses("version \"3\"" version_string "${j}"
           "presets: 2 problems in;R1: version is the string '3', not a whole number of at least 3;R7: cmake --list-presets=all fails")
string(JSON j SET "${fd_json}" version 3.5)
fd_refuses("version 3.5" version_fraction "${j}" "R1: version is 3.5, not a whole number of at least 3")
string(JSON j REMOVE "${fd_json}" version)
fd_refuses("no version" version_none "${j}" "R1: there is no version")
# The included file defines a visible preset of its own, which cmake lists and R2 to R6 would not read.
string(JSON j SET "${fd_json}" version 4)
string(JSON j SET "${j}" include "[\"more.json\"]")
file(WRITE "${scratch}/include/more.json"
     "{ \"version\": 4, \"configurePresets\": [ { \"name\": \"extra\", \"binaryDir\": \"\${sourceDir}/build/extra\" } ] }\n")
fd_refuses("a file that includes another" include "${j}"
           "R1: the file includes 'more.json', and a project's presets are all in CMakePresets.json")

# ── R2: base ─────────────────────────────────────────────────────────────────
set(j "${fd_json}")
remove_member(j configure base)
fd_refuses("no base" base_none "${j}" "R2: there is no configure preset 'base'")
set(j "${fd_json}")
remove_member(j configure base hidden)
fd_refuses("base visible" base_visible "${j}" "R2: 'base' is not hidden")
set(j "${fd_json}")
set_member(j configure base binaryDir "\"\${sourceDir}/build\"")
fd_refuses("base with another binaryDir" base_dir "${j}"
           "R2: 'base' has binaryDir '\${sourceDir}/build', not '\${sourceDir}/build/\${presetName}'")
set(j "${fd_json}")
set_member(j configure base cacheVariables "{ \"CMAKE_BUILD_TYPE\": \"Debug\" }")
fd_refuses("base with cacheVariables" base_variables "${j}"
           "R2: 'base' sets cacheVariables, and the kind presets are the one place for them")
set(j "${fd_json}")
set_member(j configure base inherits "\"debug\"")
fd_refuses("base that inherits" base_inherits "${j}" "R2: 'base' inherits 'debug', and base inherits nothing")

# ── R3: the host presets ─────────────────────────────────────────────────────
set(j "${fd_json}")
remove_member(j configure linux-x86_64)
fd_refuses("a host preset missing" host_none "${j}"
           "R3: there is no host preset 'linux-x86_64' (Linux x86_64) among the configure presets")
set(j "${fd_json}")
remove_member(j configure macos-arm64 hidden)
fd_refuses("a host preset visible" host_visible "${j}" "R3: the host preset 'macos-arm64' is not hidden")
set(j "${fd_json}")
set_member(j configure linux-arm64 condition rhs "\"Darwin\"")
fd_refuses("a host preset with another condition" host_condition "${j}"
           "R3: the condition of the host preset 'linux-arm64' is not \${hostSystemName} equals Linux")
set(j "${fd_json}")
set_member(j configure macos-arm64 condition type "\"notEquals\"")
fd_refuses("a host preset whose condition is notEquals" host_not_equals "${j}"
           "R3: the condition of the host preset 'macos-arm64' is not \${hostSystemName} equals Darwin")
set(j "${fd_json}")
set_member(j configure macos-arm64 binaryDir "\"\${sourceDir}/out/\${presetName}\"")
fd_refuses("a host preset with a binaryDir" host_dir "${j}"
           "R3: the host preset 'macos-arm64' sets a binaryDir, and base is the one place for it")
set(j "${fd_json}")
set_member(j configure linux-arm64 cacheVariables "{ \"EXAMPLE_SANITIZE\": \"tsan\" }")
fd_refuses("a host preset with cacheVariables" host_variables "${j}"
           "R3: the host preset 'linux-arm64' sets cacheVariables, and the kind presets are the one place for them")
set(j "${fd_json}")
set_member(j configure linux-x86_64 inherits "[\"asan\"]")
fd_refuses("a host preset that inherits" host_inherits "${j}"
           "R3: the host preset 'linux-x86_64' inherits 'asan', and a host preset of the configure presets inherits nothing")

# ── R4: the kind presets ─────────────────────────────────────────────────────
set(j "${fd_json}")
remove_member(j configure release)
fd_refuses("a kind preset missing" kind_none "${j}" "R4: there is no kind preset 'release'")
set(j "${fd_json}")
remove_member(j configure debug hidden)
fd_refuses("a kind preset visible" kind_visible "${j}" "R4: the kind preset 'debug' is not hidden")
set(j "${fd_json}")
set_member(j configure release cacheVariables CMAKE_BUILD_TYPE "\"Debug\"")
fd_refuses("a kind preset with another build type" kind_type "${j}"
           "R4: the kind preset 'release' sets CMAKE_BUILD_TYPE 'Debug', not 'Release'")
set(j "${fd_json}")
remove_member(j configure debug cacheVariables CMAKE_BUILD_TYPE)
fd_refuses("a kind preset with no build type" kind_no_type "${j}"
           "R4: the kind preset 'debug' sets CMAKE_BUILD_TYPE '', not 'Debug'")
set(j "${fd_json}")
set_member(j configure tsan cacheVariables EXAMPLE_SANITIZE "\"asan\"")
fd_refuses("a kind preset with another mode" kind_mode "${j}"
           "R4: the kind preset 'tsan' sets EXAMPLE_SANITIZE 'asan', not 'tsan'")
set(j "${fd_json}")
set_member(j configure release cacheVariables EXAMPLE_SANITIZE "\"asan\"")
fd_refuses("a mode on a kind without one" kind_extra_mode "${j}"
           "R4: the kind preset 'release' sets EXAMPLE_SANITIZE 'asan', and only a kind with a mode sets it")
set(j "${fd_json}")
set_member(j configure asan cacheVariables CMAKE_CXX_FLAGS "\"-O1\"")
fd_refuses("a kind preset with a third variable" kind_third "${j}"
           "R4: the kind preset 'asan' sets the cache variable CMAKE_CXX_FLAGS, ${nothing_else}")
# Within cacheVariables, $comment is a cache variable of that name, even from version 10.
string(JSON j SET "${fd_json}" version 10)
set_member(j configure debug cacheVariables "\$comment" "\"the build type\"")
fd_refuses("a kind preset with \$comment among its cacheVariables" kind_comment "${j}"
           "R4: the kind preset 'debug' sets the cache variable \$comment, ${nothing_else}")
set(j "${fd_json}")
set_member(j configure relwithdebinfo generator "\"Ninja\"")
fd_refuses("a kind preset with another member" kind_member "${j}"
           "R4: the kind preset 'relwithdebinfo' has 'generator', ${nothing_else}: it holds name, hidden and cacheVariables")
set(j "${fd_json}")
set_member(j configure tsan inherits "\"relwithdebinfo\"")
fd_refuses("a kind preset that inherits" kind_inherits "${j}" "R4: the kind preset 'tsan' has 'inherits', ${nothing_else}")
# A project without a sanitizer option: a variable for a mode is a variable like any other.
set(j "${bt_json}")
set_member(j configure debug cacheVariables EXAMPLE_SANITIZE "\"asan\"")
write_tree(no_option_mode "${j}" "${bt_readme}")
expect(fail "a mode in a project without an option"
       "R4: the kind preset 'debug' sets the cache variable EXAMPLE_SANITIZE, ${nothing_else}"
       "-DSOURCE_DIR=${scratch}/no_option_mode" "${host_arg}" -DKINDS=debug:Debug -DDOCS=README.md)

# ── R5: the visible configure presets ────────────────────────────────────────
set(j "${fd_json}")
remove_member(j configure debug-linux-x86_64)
fd_refuses("a pair missing" pair_none "${j}" "R5: there is no configure preset 'debug-linux-x86_64'")
set(j "${fd_json}")
set_member(j configure release-macos-arm64 hidden true)
fd_refuses("a pair hidden" pair_hidden "${j}" "R5: 'release-macos-arm64' is hidden")
set(j "${fd_json}")
set_member(j configure release-linux-arm64 binaryDir "\"\${sourceDir}/build/elsewhere\"")
fd_refuses("a pair with its own binaryDir" pair_dir "${j}"
           "R5: 'release-linux-arm64' sets a binaryDir of its own, and base is the one place for it")
set(j "${fd_json}")
set_member(j configure release-linux-arm64 cacheVariables "{ \"EXAMPLE_SANITIZE\": \"asan\" }")
fd_refuses("a pair with its own cacheVariables" pair_variables "${j}"
           "R5: 'release-linux-arm64' sets cacheVariables of its own, and the kind presets are the one place for them")
set(j "${fd_json}")
set_member(j configure asan-linux-arm64 inherits "[\"base\", \"tsan\", \"linux-arm64\"]")
fd_refuses("a pair with another parent" pair_other_parent "${j}"
           "R5: 'asan-linux-arm64' inherits 'base, tsan, linux-arm64', not 'base, asan, linux-arm64'")
set(j "${fd_json}")
set_member(j configure debug-macos-arm64 inherits "[\"base\", \"debug\", \"macos-arm64\", \"release\"]")
fd_refuses("a pair with a parent besides" pair_more_parents "${j}"
           "R5: 'debug-macos-arm64' inherits 'base, debug, macos-arm64, release', not 'base, debug, macos-arm64'")
set(j "${fd_json}")
set_member(j configure debug-macos-arm64 inherits "[\"base\", \"macos-arm64\"]")
fd_refuses("a pair without its kind" pair_fewer_parents "${j}"
           "R5: 'debug-macos-arm64' inherits 'base, macos-arm64', not 'base, debug, macos-arm64'")
set(j "${fd_json}")
add_preset(j configure "{ \"name\": \"debug-macos-x86_64\", \"inherits\": [\"base\", \"debug\", \"macos-arm64\"] }")
fd_refuses("a visible configure preset that is no pair" pair_extra "${j}"
           "R5: 'debug-macos-x86_64' is a visible configure preset that is no pair of a kind and a host")
set(j "${fd_json}")
add_preset(j configure "{ \"name\": \"debug-linux-arm64\", \"inherits\": [\"base\", \"debug\", \"linux-arm64\"] }")
fd_refuses("a configure preset's name twice" pair_twice "${j}"
           "R5: the name 'debug-linux-arm64' is given to more than one configure preset")

# ── R6: the build and test presets ───────────────────────────────────────────
set(j "${fd_json}")
remove_member(j build release-linux-x86_64)
fd_refuses("a build preset missing" build_none "${j}" "R6: there is no build preset 'release-linux-x86_64'")
set(j "${fd_json}")
remove_member(j test tsan-macos-arm64)
fd_refuses("a test preset missing" test_none "${j}" "R6: there is no test preset 'tsan-macos-arm64'")
set(j "${fd_json}")
set_member(j build release-macos-arm64 hidden true)
fd_refuses("a build preset hidden" build_hidden "${j}" "R6: the build preset 'release-macos-arm64' is hidden")
set(j "${fd_json}")
set_member(j test debug-linux-arm64 configurePreset "\"debug-linux-x86_64\"")
fd_refuses("a test preset that names another configure preset" test_configure "${j}"
           "R6: the test preset 'debug-linux-arm64' names configurePreset 'debug-linux-x86_64', not 'debug-linux-arm64'")
set(j "${fd_json}")
set_member(j build tsan-linux-x86_64 inherits "\"linux-arm64\"")
fd_refuses("a build preset that inherits another host" build_parent "${j}"
           "R6: the build preset 'tsan-linux-x86_64' inherits 'linux-arm64', not 'linux-x86_64'")
set(j "${fd_json}")
remove_member(j build linux-arm64)
fd_refuses("a host's build preset missing" build_host_none "${j}" "R6: there is no hidden build preset 'linux-arm64'")
set(j "${fd_json}")
remove_member(j build linux-x86_64 hidden)
fd_refuses("a host's build preset visible" build_host_visible "${j}" "R6: the build preset 'linux-x86_64' is not hidden")
set(j "${fd_json}")
set_member(j test macos-arm64 condition rhs "\"Linux\"")
fd_refuses("a host's test preset with another condition" test_host_condition "${j}"
           "R6: the condition of the test preset 'macos-arm64' is not \${hostSystemName} equals Darwin")
set(j "${fd_json}")
remove_member(j test linux-arm64 inherits)
fd_refuses("a host's test preset that does not inherit base" test_host_parent "${j}"
           "R6: the test preset 'linux-arm64' inherits '', not 'base'")
set(j "${fd_json}")
set_member(j build linux-x86_64 condition lhs "\"\$env{HOST}\"")
fd_refuses("a host's build preset whose condition reads another value" build_host_lhs "${j}"
           "R6: the condition of the build preset 'linux-x86_64' is not \${hostSystemName} equals Linux")
set(j "${fd_json}")
set_member(j test linux-arm64 inherits "[\"base\", \"macos-arm64\"]")
set_member(j build debug-linux-arm64 inherits "[\"linux-arm64\", \"linux-x86_64\"]")
set(needles
    "R6: the test preset 'linux-arm64' inherits 'base, macos-arm64', not 'base'"
    "R6: the build preset 'debug-linux-arm64' inherits 'linux-arm64, linux-x86_64', not 'linux-arm64'")
fd_refuses("a host's test preset and a pair's build preset with a parent besides" r6_more_parents "${j}" "${needles}")
set(j "${fd_json}")
add_preset(j build "{ \"name\": \"everything\", \"inherits\": \"macos-arm64\", \"configurePreset\": \"debug-macos-arm64\" }")
fd_refuses("a visible build preset that is no pair" build_extra "${j}"
           "R6: 'everything' is a visible build preset that is no pair of a kind and a host")
set(j "${fd_json}")
add_preset(j test "{ \"name\": \"release-linux-arm64\", \"inherits\": \"linux-arm64\", \"configurePreset\": \"release-linux-arm64\" }")
fd_refuses("a test preset's name twice" test_twice "${j}" "R6: the name 'release-linux-arm64' is given to more than one test preset")
set(j "${fd_json}")
remove_member(j test base)
fd_refuses("no test preset base" test_base_none "${j}" "R6: there is no test preset 'base'")
set(j "${fd_json}")
remove_member(j test base hidden)
fd_refuses("the test preset base visible" test_base_visible "${j}" "R6: the test preset 'base' is not hidden")
set(j "${fd_json}")
set_member(j test base output outputOnFailure false)
fd_refuses("the test preset base without outputOnFailure" test_base_output "${j}"
           "R6: the test preset 'base' does not set output.outputOnFailure to true")
set(j "${fd_json}")
set_member(j test base execution timeout 60)
fd_refuses("the test preset base with another timeout" test_base_timeout "${j}"
           "R6: the test preset 'base' sets execution.timeout '60', not 120")
set(j "${fd_json}")
set_member(j test base execution noTestsAction "\"ignore\"")
fd_refuses("the test preset base with another noTestsAction" test_base_action "${j}"
           "R6: the test preset 'base' sets execution.noTestsAction 'ignore', not 'error'")
set(j "${fd_json}")
set_member(j test tsan-linux-arm64 execution "{ \"noTestsAction\": \"ignore\" }")
fd_refuses("a test preset besides base with execution" test_execution "${j}"
           "R6: the test preset 'tsan-linux-arm64' sets execution, ${test_place}")
set(j "${fd_json}")
set_member(j test linux-x86_64 output "{ \"verbosity\": \"verbose\" }")
fd_refuses("a host's test preset with output" test_output "${j}" "R6: the test preset 'linux-x86_64' sets output, ${test_place}")

# ── what each preset holds ───────────────────────────────────────────────────
# A setting where the shape gives it no place: an environment in base or in a host preset, which reaches every tree, or every tree of
# the host, and which the guard cannot see; a pair's own toolchain; a host's own jobs; and a filter or targets that have a preset do
# less than its tree holds.
set(j "${fd_json}")
set_member(j configure base environment "{ \"CC\": \"gcc-14\" }")
set_member(j configure linux-arm64 environment "{ \"CXXFLAGS\": \"-fsanitize=thread\" }")
set_member(j configure debug-linux-x86_64 toolchainFile "\"\${sourceDir}/cmake/gcc.cmake\"")
set(needles
    "R2: 'base' has 'environment', and base holds name, hidden and binaryDir"
    "R3: the host preset 'linux-arm64' has 'environment', and a host preset of the configure presets holds name, hidden and condition"
    "R5: 'debug-linux-x86_64' has 'toolchainFile', and a pair sets nothing of its own: it holds name, inherits, displayName and")
fd_refuses("a setting in base, a host preset or a pair of the configure presets" configure_members "${j}" "${needles}")
set(pair_holds "and a pair sets nothing of its own: it holds name, inherits, configurePreset, displayName and description")
set(j "${fd_json}")
set_member(j build macos-arm64 jobs 8)
set_member(j test linux-x86_64 filter "{ \"exclude\": { \"name\": \"^slow_\" } }")
set_member(j build release-linux-arm64 targets "[\"engine\"]")
set_member(j test asan-linux-x86_64 filter "{ \"exclude\": { \"name\": \"^slow_\" } }")
set(needles
    "R6: the build preset 'macos-arm64' has 'jobs', and a host's build preset holds name, hidden and condition"
    "R6: the test preset 'linux-x86_64' has 'filter', and a host's test preset holds name, hidden, condition and inherits"
    "R6: the build preset 'release-linux-arm64' has 'targets', ${pair_holds}"
    "R6: the test preset 'asan-linux-x86_64' has 'filter', ${pair_holds}")
fd_refuses("a setting in a host's build or test preset, or in a pair's" build_test_members "${j}" "${needles}")
# The test preset base: no parent, no filter, no environment, whose CTEST_NO_TESTS_ACTION overrides noTestsAction, and no
# configuration.
set(j "${fd_json}")
add_preset(j test "{ \"name\": \"extra\", \"hidden\": true }")
set_member(j test base inherits "\"extra\"")
set_member(j test base filter "{ \"include\": { \"label\": \"fast\" } }")
set_member(j test base environment "{ \"CTEST_NO_TESTS_ACTION\": \"ignore\" }")
set_member(j test base configuration "\"Debug\"")
set(needles
    "R6: the test preset 'base' inherits 'extra', and base inherits nothing"
    "R6: the test preset 'base' has 'filter', which runs only the tests that it matches, and base runs every test of the tree"
    "R6: the test preset 'base' has 'environment', which reaches ctest itself, whose CTEST_NO_TESTS_ACTION overrides"
    "R6: the test preset 'base' has 'configuration', and the test preset base holds name, hidden, output and execution")
fd_refuses("the test preset base with members that are not its own" test_base_members "${j}" "${needles}")
# Test settings in base that run fewer tests than the tree holds, or none, or pass a test that fails.
set(j "${fd_json}")
set_member(j test base execution showOnly "\"human\"")
set_member(j test base execution stopOnFailure true)
set_member(j test base execution enableFailover true)
set_member(j test base execution repeat "{ \"mode\": \"until-pass\", \"count\": 3 }")
set(needles
    "R6: the test preset 'base' sets execution.showOnly, which lists the tests and runs none"
    "R6: the test preset 'base' sets execution.stopOnFailure, which stops the run at its first failure"
    "R6: the test preset 'base' sets execution.enableFailover, which resumes a run cut short with only the tests that it had not"
    "R6: the test preset 'base' sets execution.repeat in the mode 'until-pass', which runs a test that fails or hangs again")
fd_refuses("test settings in base that run fewer tests, or none, or pass a failure" test_base_fewer "${j}" "${needles}")
# One that version 12 of the file adds, and one that the check does not know; CMake refuses both in a file of version 3.
set(j "${fd_json}")
set_member(j test base execution testPassthroughArguments "[\"--gtest_list_tests\"]")
set_member(j test base output colour true)
set(needles
    "R6: the test preset 'base' sets execution.testPassthroughArguments, which gives every test arguments"
    "R6: the test preset 'base' sets output.colour, which this check does not know")
fd_refuses("a test setting of version 12, and one that the check does not know" test_base_unknown "${j}" "${needles}")

# cryptocogs' build and test presets as they are: each pair carries its host's condition, and each test preset the settings.
set(j "${cc_json}")
foreach(section IN ITEMS build test)
    foreach(host system IN ZIP_LISTS hosts systems)
        remove_member(j ${section} ${host})
        foreach(kind IN ITEMS release debug asan tsan)
            remove_member(j ${section} ${kind}-${host} inherits)
            set_member(j ${section} ${kind}-${host} condition
                       "{ \"type\": \"equals\", \"lhs\": \"\${hostSystemName}\", \"rhs\": \"${system}\" }")
            if(section STREQUAL "test")
                set_member(j test ${kind}-${host} output "{ \"outputOnFailure\": true }")
                set_member(j test ${kind}-${host} execution "{ \"noTestsAction\": \"error\", \"timeout\": 120 }")
            endif()
        endforeach()
    endforeach()
endforeach()
remove_member(j test base)
write_tree(cryptocogs_shape "${j}")
set(needles
    "R6: there is no hidden build preset 'macos-arm64'"
    "R6: the build preset 'release-macos-arm64' inherits '', not 'macos-arm64'"
    "R6: there is no test preset 'base'"
    "R6: the test preset 'debug-linux-arm64' sets execution, ${test_place}")
expect(fail "cryptocogs' build and test presets as they are" "${needles}"
       "-DSOURCE_DIR=${scratch}/cryptocogs_shape" "${host_arg}" "-DKINDS=${cc_kinds}" -DSANITIZE_OPTION=SAMPLE_SANITIZE)

# ── R7: what CMake lists ─────────────────────────────────────────────────────
set(needles
    "R7: on ${other_system}, cmake lists the configure preset 'debug-${this_host}', which is no pair for this host"
    "R7: on ${other_system}, cmake does not list the test preset 'debug-${other_host}'")
expect(fail "the other OS's system name" "${needles}"
       "-DSOURCE_DIR=${scratch}/flywheel_dag" "-DHOST_SYSTEM_NAME=${other_system}" "-DKINDS=${fd_kinds}"
       -DSANITIZE_OPTION=EXAMPLE_SANITIZE -DDOCS=README.md)
set(j "${fd_json}")
set_member(j build "debug-${this_host}" condition "{ \"type\": \"const\", \"value\": false }")
fd_refuses("a preset of this host that its own condition hides" listed_hidden "${j}"
           "R7: on ${CMAKE_HOST_SYSTEM_NAME}, cmake does not list the build preset 'debug-${this_host}'")
set(j "${fd_json}")
set_member(j configure "debug-${this_host}" displayName "\"two\\nlines\"")
fd_refuses("a line of the listing that cannot be read" listed_line "${j}"
           "R7: cmake --list-presets=all prints a line that this check cannot read: 'lines'")

# ── R8: the documents ────────────────────────────────────────────────────────
set(needles
    "R8: README.md:${line_1}: names 'macos-arm64', which is a hidden preset"
    "R8: README.md:${line_2}: names 'debug', which is a hidden preset")
fd_refuses("a README that names a hidden preset" readme_hidden "${fd_json}" "${needles}"
           "${fd_readme}cmake --preset macos-arm64\ncmake --build --preset=debug\n")
set(needles
    "R8: README.md:${line_1}: names 'relwithdebinfo-macos-arm65', which is no configure preset"
    "R8: README.md:${line_2}: names 'bin', which is no configure preset")
fd_refuses("a README that names no preset" readme_unknown "${fd_json}" "${needles}"
           "${fd_readme}ctest --preset relwithdebinfo-macos-arm65\n./build/bin/quickstart\n")
set(needles
    "R8: README.md:${line_1}: -B build configures build itself"
    "R8: README.md:${line_1}: --build build builds build itself"
    "R8: README.md:${line_2}: --install build installs build itself"
    "R8: README.md:${line_3}: --test-dir build tests build itself")
fd_refuses("a README that builds in build" readme_flat "${fd_json}" "${needles}"
           "${fd_readme}cmake -B build && cmake --build build\ncmake --install build --prefix /opt/example\nctest --test-dir build\n")
set(needles
    "R8: README.md:${line_1}: -B build configures build itself"
    "R8: README.md:${line_2}: -B build configures build itself"
    "R8: README.md:${line_3}: --build build builds build itself")
fd_refuses("a README that builds in build, spelled otherwise" readme_spellings "${fd_json}" "${needles}"
           "${fd_readme}cmake -S . -B ./build\ncmake -Bbuild\ncmake --build build/ -j8\n")
set(needles
    "R8: README.md:${line_1}: cd build enters build itself"
    "R8: README.md:${line_2}: -B build configures build itself"
    "R8: README.md:${line_3}: cd build enters build itself"
    "R8: README.md:${line_3}: --build build builds build itself")
string(CONCAT readme "${fd_readme}mkdir build && cd build && cmake .. && cmake --build .\n" "cmake -B \"build\"\n"
                     "cd './build/' && cmake --build 'build'\n")
fd_refuses("a README that enters build, or quotes it" readme_entered "${fd_json}" "${needles}" "${readme}")
fd_refuses("a README that names a tree below another directory's build" readme_nested "${fd_json}"
           "R8: README.md:${line_1}: names 'x64-Debug', which is no configure preset"
           "${fd_readme}cmake --build out/build/x64-Debug\n")
file(MAKE_DIRECTORY "${scratch}/flywheel_dag/guide")
expect(fail "a document that is not there, and one that is a directory" "R8: NOTES.md cannot be read;R8: guide cannot be read"
       "-DSOURCE_DIR=${scratch}/flywheel_dag" "${host_arg}" "-DKINDS=${fd_kinds}" -DSANITIZE_OPTION=EXAMPLE_SANITIZE
       "-DDOCS=README.md;NOTES.md;guide")
write_tree(second_doc "${fd_json}" "${fd_readme}")
file(WRITE "${scratch}/second_doc/guide/building.md" "Build a sanitizer tree with `cmake --preset tsan`.\n")
expect(fail "a second document's problem" "R8: guide/building.md:1: names 'tsan', which is a hidden preset"
       "-DSOURCE_DIR=${scratch}/second_doc" "${host_arg}" "-DKINDS=${fd_kinds}" -DSANITIZE_OPTION=EXAMPLE_SANITIZE
       "-DDOCS=README.md;guide/building.md")

# ── every problem in one run ─────────────────────────────────────────────────
string(JSON j SET "${fd_json}" version 2)
set_member(j configure base binaryDir "\"\${sourceDir}/out\"")
set_member(j configure asan cacheVariables CMAKE_CXX_FLAGS "\"-O1\"")
set_member(j configure release-linux-arm64 cacheVariables "{ \"EXAMPLE\": \"1\" }")
set_member(j test tsan-linux-arm64 execution "{ \"timeout\": 60 }")
set(needles
    "R1: version is 2"
    "R2: 'base' has binaryDir '\${sourceDir}/out'"
    "R4: the kind preset 'asan' sets the cache variable CMAKE_CXX_FLAGS"
    "R5: 'release-linux-arm64' sets cacheVariables of its own"
    "R6: the test preset 'tsan-linux-arm64' sets execution"
    "R8: README.md:${line_1}: names 'macos-arm64', which is a hidden preset")
fd_refuses("several problems" several "${j}" "${needles}" "${fd_readme}cmake --preset macos-arm64\n")

# ── the parameters ───────────────────────────────────────────────────────────
set(tree "-DSOURCE_DIR=${scratch}/flywheel_dag")
expect(fail "no parameter" "SOURCE_DIR is not set;HOST_SYSTEM_NAME is not set;KINDS is not set;usage: cmake -DSOURCE_DIR=<dir>")
expect(fail "no SOURCE_DIR" "SOURCE_DIR is not set" "${host_arg}" "-DKINDS=${fd_kinds}" -DSANITIZE_OPTION=EXAMPLE_SANITIZE)
expect(fail "no HOST_SYSTEM_NAME" "HOST_SYSTEM_NAME is not set" "${tree}" "-DKINDS=${fd_kinds}" -DSANITIZE_OPTION=EXAMPLE_SANITIZE)
expect(fail "no KINDS" "KINDS is not set" "${tree}" "${host_arg}")
expect(fail "a SOURCE_DIR that is no directory" "SOURCE_DIR is '${scratch}/gone', which is not a directory"
       "-DSOURCE_DIR=${scratch}/gone" "${host_arg}" -DKINDS=debug:Debug)
expect(fail "a HOST_SYSTEM_NAME that is no host's system"
       "HOST_SYSTEM_NAME is 'Windows', which is not Darwin or Linux, the systems of the hosts that the presets are for"
       "${tree}" -DHOST_SYSTEM_NAME=Windows "-DKINDS=${fd_kinds}" -DSANITIZE_OPTION=EXAMPLE_SANITIZE)
set(needles
    "KINDS has 'debug', which is not <kind>:<build-type> or <kind>:<build-type>:<mode>"
    "KINDS has 'debug:Debug:asan:x', which is not"
    "KINDS has 'Debug:Debug', whose kind 'Debug' is not one lower-case word"
    "KINDS has 'rel-with:Debug', whose kind 'rel-with' is not one lower-case word"
    "KINDS has '2fast:Release', whose kind '2fast' is not one lower-case word"
    "KINDS has 'release:', whose build type '' is not one word"
    "KINDS has 'release:Release:', whose mode is empty"
    "KINDS has an empty entry"
    "KINDS has 'base:Debug': base is the preset that sets the tree's directory, and no kind")
expect(fail "malformed KINDS" "${needles}" "${tree}" "${host_arg}"
       "-DKINDS=debug;debug:Debug:asan:x;Debug:Debug;rel-with:Debug;2fast:Release;release:;release:Release:;;base:Debug")
expect(fail "a kind twice" "KINDS names the kind 'debug' twice"
       "${tree}" "${host_arg}" "-DKINDS=debug:Debug;release:Release;debug:Release")
expect(fail "an asan kind without its mode"
       "KINDS has 'asan:RelWithDebInfo': the guard refuses a tree named for the asan sanitizer that is not configured for it"
       "${tree}" "${host_arg}" "-DKINDS=debug:Debug;asan:RelWithDebInfo" -DSANITIZE_OPTION=EXAMPLE_SANITIZE)
expect(fail "a tsan kind with another mode"
       "KINDS has 'tsan:RelWithDebInfo:asan': the guard refuses a tree named for the tsan sanitizer that is not configured for it"
       "${tree}" "${host_arg}" "-DKINDS=debug:Debug;tsan:RelWithDebInfo:asan" -DSANITIZE_OPTION=EXAMPLE_SANITIZE)
expect(fail "a mode without SANITIZE_OPTION"
       "KINDS gives the kind 'asan' the mode 'asan', and a mode needs SANITIZE_OPTION"
       "${tree}" "${host_arg}" "-DKINDS=${fd_kinds}" -DDOCS=README.md)
expect(fail "an empty SANITIZE_OPTION" "SANITIZE_OPTION is '', which is not the name of a cache variable"
       "${tree}" "${host_arg}" "-DKINDS=${fd_kinds}" "-DSANITIZE_OPTION=")
expect(fail "a SANITIZE_OPTION that is no name" "SANITIZE_OPTION is '2X', which is not the name of a cache variable"
       "${tree}" "${host_arg}" "-DKINDS=${fd_kinds}" -DSANITIZE_OPTION=2X)
expect(fail "a mode that the module refuses" "EXAMPLE_SANITIZE='adress' is not a sanitizer mode"
       "${tree}" "${host_arg}" "-DKINDS=debug:Debug;sanitized:RelWithDebInfo:adress" -DSANITIZE_OPTION=EXAMPLE_SANITIZE)
expect(fail "an empty DOCS" "DOCS is empty: name a file, or leave it out"
       "${tree}" "${host_arg}" "-DKINDS=${fd_kinds}" -DSANITIZE_OPTION=EXAMPLE_SANITIZE "-DDOCS=")
expect(fail "an empty entry of DOCS" "DOCS has an empty entry"
       "${tree}" "${host_arg}" "-DKINDS=${fd_kinds}" -DSANITIZE_OPTION=EXAMPLE_SANITIZE "-DDOCS=README.md;")
expect(fail "an absolute path in DOCS"
       "DOCS names '${scratch}/flywheel_dag/README.md', which is not a path relative to SOURCE_DIR"
       "${tree}" "${host_arg}" "-DKINDS=${fd_kinds}" -DSANITIZE_OPTION=EXAMPLE_SANITIZE
       "-DDOCS=${scratch}/flywheel_dag/README.md")

file(MAKE_DIRECTORY "${scratch}/no_file")
expect(fail "no CMakePresets.json" "presets: ${scratch}/no_file/CMakePresets.json cannot be read"
       "-DSOURCE_DIR=${scratch}/no_file" "${host_arg}" -DKINDS=debug:Debug)
write_tree(not_json "{ \"version\": 3,\n")
expect(fail "a file that is not JSON" "presets: ${scratch}/not_json/CMakePresets.json is not JSON that CMake can read"
       "-DSOURCE_DIR=${scratch}/not_json" "${host_arg}" -DKINDS=debug:Debug)
write_tree(not_object "[ 3 ]\n")
expect(fail "a file that is no object" "presets: ${scratch}/not_object/CMakePresets.json holds a JSON ARRAY, not an object"
       "-DSOURCE_DIR=${scratch}/not_object" "${host_arg}" -DKINDS=debug:Debug)

get_property(failures GLOBAL PROPERTY PRESETS_FIXTURE_FAILURES)
get_property(cases GLOBAL PROPERTY PRESETS_FIXTURE_CASES)
if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_presets_fixtures failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_presets_fixtures: ok (${cases} cases)")
