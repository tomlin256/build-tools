# check_tree_name_fixtures.cmake — test_tree_name_fixtures: checks/check_tree_name.cmake passes a root that guards its build trees
# as build_tools_guard_tree does, before project() and at the top level only, and fails one that does not, naming the case that
# shows it.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> -P check_tree_name_fixtures.cmake
#
# It writes stub roots under SCRATCH_DIR, each a project with no language, so that no configure needs a compiler, and each with
# SOURCE_DIR's modules/build_tools_platform.cmake included by its path; and it runs SOURCE_DIR/checks/check_tree_name.cmake over
# each, as a child cmake -P, with GENERATOR, RECORD=EXAMPLE_TREE_PLATFORM and KIND=debug. A stub with a sanitizer mode keeps it in
# EXAMPLE_SANITIZE, which the check is given as SANITIZE_OPTION where the run says so. Every stub stops a configure that lacks two
# arguments, -DSTUB_OPTION=on and -DSTUB_SOURCES=here, which the check is given as CONFIGURE_ARGS, or whose generator is not the one
# that the run names; each run is in an environment whose CMAKE_GENERATOR names another generator, so that a configure without -G is
# seen. One root has names of its own for all of these, below. The host, and the same OS on the other architecture, are read here as
# the check reads them, to name its cases.
#
# What it holds:
#
#   - a root that keeps every rule passes, in 15 cases with a sanitizer mode and SANITIZE_OPTION, and in 14 without either;
#   - the check configures with the value of each parameter that it is given: a root that keeps every rule with names of its own,
#     its record OTHER_TREE_PLATFORM, its mode OTHER_SANITIZE, the argument -DOTHER_ARG=yes that it needs, and trees of kind
#     release, for it stops a configure in a tree of kind debug, passes when the check is given those and CONFIGURE_ARGS that also
#     set the mode OFF, which a case's own mode must override. It runs with GENERATOR, and again, where its tool is found, with a
#     second generator: Ninja, or where GENERATOR is Ninja, Unix Makefiles. A GENERATOR that names no generator fails, the check
#     saying that the configure of its first case failed, with a text that names the generator;
#   - a root with a mode, checked without SANITIZE_OPTION, and one that does not pass its mode to the guard, checked with it, fail;
#   - with a mode and SANITIZE_OPTION, and without either: a root whose guard comes after project(), one that writes no record, one
#     that guards below the top level too, and one with no guard, each fail;
#   - a refusal is a configure that fails in its configure step: a root that only warns of a problem and returns before project(),
#     whose refused configure passes with Unix Makefiles and fails at its generate step with Ninja, and one that also adds a target
#     that depends on one that does not exist, so that its refused configure fails at its generate step with every generator, each
#     fail;
#   - a root whose cache names no project, as one whose project() never runs: it runs project() and removes CMAKE_PROJECT_NAME from
#     its cache, since with Ninja a root whose project() never runs fails at its generate step; one that refuses every tree that
#     holds a record, its own host's too; and one that records the platform as a STRING entry: each fails;
#   - a refused tree keeps its record. CMake saves the cache of a failed configure, so a root that writes the record before its
#     guard's check, one that removes it first, and one that marks a tree before its guard runs and guards no tree that holds the
#     mark, each refuse the tree that recorded the other platform once and accept it the next time: each fails, and the last only
#     where the check configures that tree a second time. One that writes the record before its guard's check only where the tree
#     holds none leaves it in a new tree that it refuses, and fails;
#   - the run's directory: a passing run removes the run-* that an earlier run left in its SCRATCH_DIR, and its own, and leaves
#     run.log; with a SCRATCH_DIR named s[ab] it removes the earlier run there, and the run-* of sa and sb, which s[ab] matches as a
#     pattern, stay; a failing run keeps its run-*, which holds its trees and which its report names;
#   - each failure names the case that shows the defect and says why it does not hold;
#   - the usage: each required parameter missing, an empty SANITIZE_OPTION or CONFIGURE_ARGS, a RECORD or SANITIZE_OPTION that is no
#     name, a KIND that is no kind (in upper case, starting with a digit, with a dash or with an underscore) or is a sanitizer's,
#     and a SOURCE_DIR with no CMakeLists.txt, are each refused, naming it, with the usage, before any configure.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the check and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR GENERATOR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> -P "
                            "check_tree_name_fixtures.cmake")
    endif()
endforeach()
get_filename_component(source "${SOURCE_DIR}" ABSOLUTE)
set(check "${source}/checks/check_tree_name.cmake")
set(module "${source}/modules/build_tools_platform.cmake")
foreach(file IN ITEMS "${check}" "${module}")
    if(NOT EXISTS "${file}")
        message(FATAL_ERROR "test_tree_name_fixtures: ${file} does not exist")
    endif()
endforeach()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
get_filename_component(scratch "${SCRATCH_DIR}/run-${suffix}" ABSOLUTE)
set(failures "")
set(cases 0)

# ── the host, as the check reads it ──────────────────────────────────────────
cmake_host_system_information(RESULT machine QUERY OS_PLATFORM)
string(TOLOWER "${machine}" arch)
if(arch STREQUAL "aarch64")
    set(arch arm64)
elseif(arch STREQUAL "amd64")
    set(arch x86_64)
endif()
if(CMAKE_HOST_SYSTEM_NAME STREQUAL "Darwin")
    set(os macos)
elseif(CMAKE_HOST_SYSTEM_NAME STREQUAL "Linux")
    set(os linux)
else()
    message(FATAL_ERROR "test_tree_name_fixtures: ${CMAKE_HOST_SYSTEM_NAME} is not a host that build trees are named for (macos "
                        "or linux)")
endif()
if(arch STREQUAL "x86_64")
    set(other_arch arm64)
else()
    set(other_arch x86_64)
endif()
set(host "${os}-${arch}")
set(other "${os}-${other_arch}")

# A second generator, where its tool is found: Ninja, or where GENERATOR is Ninja, Unix Makefiles. The root with names of its own
# runs with it too.
if(GENERATOR STREQUAL "Ninja")
    set(second "Unix Makefiles")
    find_program(second_tool NAMES make gmake NO_CACHE)
else()
    set(second Ninja)
    find_program(second_tool NAMES ninja ninja-build NO_CACHE)
endif()

# ── the stubs ────────────────────────────────────────────────────────────────
# The parts of a stub's root. @MODULE@ is SOURCE_DIR's module, @MODE@ the guard's sanitizer arguments or nothing, and @GENERATOR@
# the generator that each configure must take.
set(mode_arguments [=[ SANITIZE "${EXAMPLE_SANITIZE}" SANITIZE_OPTION EXAMPLE_SANITIZE]=])

# The guard as a root calls it: at the top level only, before project().
set(guard [=[
if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
    include("@MODULE@")
    build_tools_guard_tree(RECORD EXAMPLE_TREE_PLATFORM@MODE@)
endif()
]=])

# A guard made by hand from the module's two pure functions, which reads the record before its check; @FIRST@ is what it does
# between the two, and @THEN@ what it does with a problem.
set(hand_guard [=[
if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
    include("@MODULE@")
    cmake_host_system_information(RESULT machine QUERY OS_PLATFORM)
    build_tools_get_platform(platform "${CMAKE_HOST_SYSTEM_NAME}" "${machine}")
    cmake_path(GET CMAKE_BINARY_DIR FILENAME name)
    set(recorded "$CACHE{EXAMPLE_TREE_PLATFORM}")
@FIRST@    build_tools_check_tree_name(problem "${name}" "${platform}" "${recorded}"@MODE@)
@THEN@endif()
]=])

# What every stub but the one with names of its own takes from the check: the two arguments of CONFIGURE_ARGS, and the generator
# that the run names.
set(needs [=[
if(NOT "${STUB_OPTION}" STREQUAL "on" OR NOT "${STUB_SOURCES}" STREQUAL "here")
    message(FATAL_ERROR "stub: STUB_OPTION is '${STUB_OPTION}' and STUB_SOURCES is '${STUB_SOURCES}', want on and here, which "
                        "CONFIGURE_ARGS gives")
endif()
if(NOT CMAKE_GENERATOR STREQUAL "@GENERATOR@")
    message(FATAL_ERROR "stub: the generator is ${CMAKE_GENERATOR}, want @GENERATOR@, which GENERATOR names")
endif()
]=])

# stub(<name> <mode> <before> <after> [<generator>]): a root, <scratch>/stubs/<name>/CMakeLists.txt, of a project <name> with no
# language: the floor, then <before>, project() and <after>. <mode> is ON where the root has a sanitizer mode, which @MODE@ passes
# to the guard; @GENERATOR@ is <generator>, or GENERATOR.
function(stub name mode before after)
    set(generator "${GENERATOR}")
    if(ARGC GREATER 4)
        set(generator "${ARGV4}")
    endif()
    set(arguments "")
    if(mode)
        set(arguments "${mode_arguments}")
    endif()
    set(text "cmake_minimum_required(VERSION 4.0)\n${before}project(${name} LANGUAGES NONE)\n${after}")
    string(REPLACE "@MODULE@" "${module}" text "${text}")
    string(REPLACE "@MODE@" "${arguments}" text "${text}")
    string(REPLACE "@GENERATOR@" "${generator}" text "${text}")
    file(WRITE "${scratch}/stubs/${name}/CMakeLists.txt" "${text}")
endfunction()

set(fatal [=[
    if(NOT problem STREQUAL "")
        message(FATAL_ERROR "${problem}")
    endif()
]=])
set(warn [=[
    if(NOT problem STREQUAL "")
        message(WARNING "${problem}")
        return()
    endif()
]=])
# A warning, as above, and a target that depends on one that does not exist, which CMake reports at its generate step with every
# generator.
set(warn_and_fail_at_generate [=[
    if(NOT problem STREQUAL "")
        message(WARNING "${problem}")
        add_custom_target(stub_generate_fails)
        add_dependencies(stub_generate_fails stub_no_such_target)
        return()
    endif()
]=])
set(write_record [=[
    set(EXAMPLE_TREE_PLATFORM "${platform}" CACHE INTERNAL "The platform this build tree was first configured on")
]=])
set(write_new_record [=[
    if(NOT DEFINED CACHE{EXAMPLE_TREE_PLATFORM})
        set(EXAMPLE_TREE_PLATFORM "${platform}" CACHE INTERNAL "The platform this build tree was first configured on")
    endif()
]=])
# hand_guard_of(<out> <first> <then>): the guard made by hand, with <first> and <then> in it.
function(hand_guard_of out first then)
    string(REPLACE "@FIRST@" "${first}" text "${hand_guard}")
    string(REPLACE "@THEN@" "${then}" text "${text}")
    set(${out} "${text}" PARENT_SCOPE)
endfunction()
hand_guard_of(no_record "" "${fatal}")
hand_guard_of(warns "" "${warn}${write_record}")
hand_guard_of(fails_at_generate "" "${warn_and_fail_at_generate}${write_record}")
hand_guard_of(writes_first "${write_record}" "${fatal}")
hand_guard_of(writes_when_new "${write_new_record}" "${fatal}${write_record}")
hand_guard_of(unsets_first "    unset(EXAMPLE_TREE_PLATFORM CACHE)\n" "${fatal}${write_record}")
set(guards_once [=[
if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR AND NOT DEFINED CACHE{EXAMPLE_GUARDED})
    set(EXAMPLE_GUARDED ON CACHE INTERNAL "The guard has run on this tree")
    include("@MODULE@")
    build_tools_guard_tree(RECORD EXAMPLE_TREE_PLATFORM@MODE@)
endif()
]=])
set(own_record [=[
if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
    include("@MODULE@")
    if(NOT "$CACHE{EXAMPLE_TREE_PLATFORM}" STREQUAL "")
        message(FATAL_ERROR "the build directory is configured already, on $CACHE{EXAMPLE_TREE_PLATFORM}")
    endif()
    build_tools_guard_tree(RECORD EXAMPLE_TREE_PLATFORM@MODE@)
endif()
]=])
set(string_record [=[
if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
    include("@MODULE@")
    build_tools_guard_tree(RECORD EXAMPLE_TREE_PLATFORM@MODE@)
    set(platform "$CACHE{EXAMPLE_TREE_PLATFORM}")
    unset(EXAMPLE_TREE_PLATFORM CACHE)
    set(EXAMPLE_TREE_PLATFORM "${platform}" CACHE STRING "The platform this build tree was first configured on")
endif()
]=])
set(everywhere [=[
include("@MODULE@")
build_tools_guard_tree(RECORD EXAMPLE_TREE_PLATFORM@MODE@)
]=])
# A root that keeps every rule with names of its own: its record is OTHER_TREE_PLATFORM and its mode OTHER_SANITIZE, it needs
# -DOTHER_ARG=yes, and its trees are of kind release, so that it stops a configure in a tree of kind debug.
set(other_guard [=[
if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
    include("@MODULE@")
    build_tools_guard_tree(RECORD OTHER_TREE_PLATFORM SANITIZE "${OTHER_SANITIZE}" SANITIZE_OPTION OTHER_SANITIZE)
endif()
]=])
set(other_needs [=[
if(NOT "${OTHER_ARG}" STREQUAL "yes")
    message(FATAL_ERROR "stub: OTHER_ARG is '${OTHER_ARG}', want yes, which CONFIGURE_ARGS gives")
endif()
if(NOT CMAKE_GENERATOR STREQUAL "@GENERATOR@")
    message(FATAL_ERROR "stub: the generator is ${CMAKE_GENERATOR}, want @GENERATOR@, which GENERATOR names")
endif()
cmake_path(GET CMAKE_BINARY_DIR FILENAME tree)
if(tree MATCHES "^debug-")
    message(FATAL_ERROR "stub: the tree ${tree} is of kind debug, want release, which KIND names")
endif()
]=])

foreach(mode IN ITEMS ON OFF)
    stub(keeps_${mode}           ${mode} "${guard}"      "${needs}")
    stub(after_project_${mode}   ${mode} ""              "${guard}${needs}")
    stub(no_record_${mode}       ${mode} "${no_record}"  "${needs}")
    stub(below_top_level_${mode} ${mode} "${everywhere}" "${needs}")
endforeach()
stub(other_names       OFF "${other_guard}"           "${other_needs}")
if(second_tool)
    stub(other_names_second OFF "${other_guard}"      "${other_needs}" "${second}")
endif()
stub(no_guard          OFF "include(\"${module}\")\n" "${needs}")
stub(warns             OFF "${warns}"                 "${needs}")
stub(fails_at_generate OFF "${fails_at_generate}"     "${needs}")
stub(no_project_name   OFF "${guard}"                 "unset(CMAKE_PROJECT_NAME CACHE)\n${needs}")
stub(own_record        OFF "${own_record}"            "${needs}")
stub(string_record     OFF "${string_record}"         "${needs}")
stub(writes_first      OFF "${writes_first}"          "${needs}")
stub(writes_when_new   OFF "${writes_when_new}"       "${needs}")
stub(unsets_first      OFF "${unsets_first}"          "${needs}")
stub(guards_once       OFF "${guards_once}"           "${needs}")
# A source directory with no root.
file(MAKE_DIRECTORY "${scratch}/stubs/empty")

# ── running the check ────────────────────────────────────────────────────────
# run_check(<arguments>...): the check, as a child cmake -P with <arguments>, each passed as one, in an environment whose
# CMAKE_GENERATOR names another generator than the run's GENERATOR. Sets r_rc and r_text, the output and the error output with each
# run of white space as one space.
function(run_check)
    set(arguments "")
    set(decoy "Unix Makefiles")
    if(ARGC GREATER 0)
        math(EXPR last "${ARGC} - 1")
        foreach(i RANGE 0 ${last})
            if("${ARGV${i}}" STREQUAL "-DGENERATOR=Unix Makefiles")
                set(decoy Ninja)
            endif()
            string(REPLACE ";" "\\;" argument "${ARGV${i}}")
            list(APPEND arguments "${argument}")
        endforeach()
    endif()
    execute_process(COMMAND "${CMAKE_COMMAND}" -E env "CMAKE_GENERATOR=${decoy}" "${CMAKE_COMMAND}" ${arguments} -P "${check}"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
    set(r_rc "${rc}" PARENT_SCOPE)
    set(r_text "${text}" PARENT_SCOPE)
endfunction()

# says(<label> <needle>...): the last run's output says each needle.
macro(says label)
    foreach(needle IN ITEMS ${ARGN})
        string(FIND "${r_text}" "${needle}" at)
        if(at EQUAL -1)
            string(APPEND failures "\n  ${label}: the check does not say '${needle}': ${r_text}")
        endif()
    endforeach()
endmacro()

# expect(<label> <want> <needle>...): counts a case, the last run; <want> is pass or fail, and a failure says each needle.
macro(expect label want)
    math(EXPR cases "${cases} + 1")
    if("${want}" STREQUAL "pass" AND NOT r_rc EQUAL 0)
        string(APPEND failures "\n  ${label}: the check failed, want a pass: ${r_text}")
    elseif("${want}" STREQUAL "fail" AND r_rc EQUAL 0)
        string(APPEND failures "\n  ${label}: the check passed, want a failure: ${r_text}")
    else()
        says("${label}" ${ARGN})
    endif()
endmacro()

# next_run(<out>): sets <out> to a new directory for a run of the check, <scratch>/checks/<n>.
set(run_count 0)
macro(next_run out)
    math(EXPR run_count "${run_count} + 1")
    set(${out} "${scratch}/checks/${run_count}")
endmacro()

# over_in(<label> <stub> <option> <dir> <want> <needle>...): runs the check over <stub>, with SCRATCH_DIR <dir>, GENERATOR,
# RECORD=EXAMPLE_TREE_PLATFORM, KIND=debug, SANITIZE_OPTION=EXAMPLE_SANITIZE where <option> is ON, and the arguments that every stub
# needs; as expect.
macro(over_in label stub option dir want)
    set(sanitize "")
    if(${option})
        set(sanitize "-DSANITIZE_OPTION=EXAMPLE_SANITIZE")
    endif()
    run_check("-DSOURCE_DIR=${scratch}/stubs/${stub}" "-DSCRATCH_DIR=${dir}" "-DGENERATOR=${GENERATOR}"
              -DRECORD=EXAMPLE_TREE_PLATFORM -DKIND=debug ${sanitize} "-DCONFIGURE_ARGS=-DSTUB_OPTION=on;-DSTUB_SOURCES=here")
    expect("${label}" ${want} ${ARGN})
endmacro()

# over(<label> <stub> <option> <want> <needle>...): over_in, in a new directory.
macro(over label stub option want)
    next_run(over_dir)
    over_in("${label}" ${stub} ${option} "${over_dir}" ${want} ${ARGN})
endmacro()

# usage(<label> <needle> <arguments>...): the check refuses <arguments>, saying the needle and the usage, and configures nothing:
# its SCRATCH_DIR, if it is given one, is not made.
macro(usage label needle)
    math(EXPR cases "${cases} + 1")
    run_check(${ARGN})
    if(r_rc EQUAL 0)
        string(APPEND failures "\n  ${label}: the check passed, want a refusal: ${r_text}")
    else()
        says("${label}" "${needle}" "usage: cmake -DSOURCE_DIR=<dir> -DSCRATCH_DIR=<dir> -DGENERATOR=<name>")
    endif()
    if(EXISTS "${scratch}/usage")
        string(APPEND failures "\n  ${label}: the check made its SCRATCH_DIR, ${scratch}/usage, before it refused the arguments")
        file(REMOVE_RECURSE "${scratch}/usage")
    endif()
endmacro()

# entries_in(<out> <dir> <glob>): the names of the entries of <dir> that match <glob>, <dir> taken as a path, not a pattern: each [,
# ], * and ? of it is put in brackets, where file(GLOB) matches it as itself.
function(entries_in out dir glob)
    string(REGEX REPLACE "([][*?])" "[\\1]" pattern "${dir}")
    file(GLOB found LIST_DIRECTORIES true RELATIVE "${dir}" "${pattern}/${glob}")
    set(${out} "${found}" PARENT_SCOPE)
endfunction()

# The cases of the check that show each defect, as it names them.
set(first "debug-${host} configures and records the platform")
set(again "debug-${host} configures again and keeps its record")
set(lie "debug-${other} is refused")
set(asan_with_mode "asan-${host}-gcc13 with EXAMPLE_SANITIZE=asan configures and records the platform")
set(asan_with_none "asan-${host} is refused, for the project has no sanitizer mode")
set(subproject "the root, added by a parent in debug-${other}, configures: the guard runs at the top level only")
set(recorded_lie "scratch, which recorded ${other}, is refused and keeps its record")
set(refused_again "scratch, refused once, is refused again and keeps its record")
set(lie_record "'EXAMPLE_TREE_PLATFORM:INTERNAL=${other}'")
set(passes "the configure passed, and the guard must refuse the tree")

# ── a root that keeps every rule ─────────────────────────────────────────────
over("a root with a mode, checked with SANITIZE_OPTION" keeps_ON ON pass "all 15 cases hold" "(host ${host}, lie ${other})")
over("a root with no mode, checked without SANITIZE_OPTION" keeps_OFF OFF pass "all 14 cases hold")

# ── each parameter's value ───────────────────────────────────────────────────
# names_of_its_own(<label> <stub> <generator>): the check over the root with names of its own, given its names, KIND=release and
# CONFIGURE_ARGS that set the mode OFF, which a case's own -DOTHER_SANITIZE=asan must override.
macro(names_of_its_own label stub generator)
    next_run(dir)
    run_check("-DSOURCE_DIR=${scratch}/stubs/${stub}" "-DSCRATCH_DIR=${dir}" "-DGENERATOR=${generator}"
              -DRECORD=OTHER_TREE_PLATFORM -DKIND=release -DSANITIZE_OPTION=OTHER_SANITIZE
              "-DCONFIGURE_ARGS=-DOTHER_ARG=yes;-DOTHER_SANITIZE=OFF")
    expect("${label}" pass "all 15 cases hold")
endmacro()
names_of_its_own("a root with names of its own, with ${GENERATOR}" other_names "${GENERATOR}")
if(second_tool)
    names_of_its_own("a root with names of its own, with ${second}" other_names_second "${second}")
endif()
# A GENERATOR that names no generator: each configure fails, and CMake's text names it. A check that configures with another
# generator than GENERATOR passes this run.
next_run(dir)
run_check("-DSOURCE_DIR=${scratch}/stubs/keeps_OFF" "-DSCRATCH_DIR=${dir}" "-DGENERATOR=No Such Generator"
          -DRECORD=EXAMPLE_TREE_PLATFORM -DKIND=debug "-DCONFIGURE_ARGS=-DSTUB_OPTION=on;-DSTUB_SOURCES=here")
expect("a GENERATOR that names no generator" fail "${first}: the configure failed" "No Such Generator")

# ── the mode ─────────────────────────────────────────────────────────────────
over("a root with a mode, checked without SANITIZE_OPTION" keeps_ON OFF fail
     "${asan_with_none}: the refusal does not say '\"asan-${host}\" is named for the asan sanitizer, but this project has no "
     "sanitizer mode'")
over("a root that does not pass its mode to the guard" keeps_OFF ON fail "${asan_with_mode}: the configure failed")

# ── the defects, with a mode and without ─────────────────────────────────────
foreach(mode IN ITEMS ON OFF)
    over("a guard after project(), mode ${mode}" after_project_${mode} ${mode} fail "${lie}: refused after project()")
    over("no record, mode ${mode}" no_record_${mode} ${mode} fail
         "${first}: the cache holds no EXAMPLE_TREE_PLATFORM, want EXAMPLE_TREE_PLATFORM:INTERNAL=${host}")
    over("a guard below the top level too, mode ${mode}" below_top_level_${mode} ${mode} fail "${subproject}: the configure failed")
    over("no guard, mode ${mode}" no_guard ${mode} fail "${lie}: ${passes}")
endforeach()

# ── a refusal is a configure step that fails ─────────────────────────────────
# A root that returns before project() configures with Unix Makefiles, and fails at its generate step with Ninja, which finds its
# tool in project(): either way the guard did not refuse the tree, and the check says so.
over("a root that only warns and returns before project()" warns OFF fail "${lie}: the configure "
     ", and the guard must refuse the tree")
over("a root that only warns, returns before project() and fails at its generate step" fails_at_generate OFF fail
     "${lie}: the configure failed (" "), but not in its configure step, and the guard must refuse the tree there")

# ── the cache ────────────────────────────────────────────────────────────────
over("a root whose cache names no project, as one whose project() never runs" no_project_name OFF fail
     "${first}: its cache names no project in CMAKE_PROJECT_NAME, so project() did not run")
over("a root that refuses its own record" own_record OFF fail "${again}: the configure failed")
over("a root that records a STRING" string_record OFF fail
     "${first}: the cache holds 'EXAMPLE_TREE_PLATFORM:STRING=${host}', want 'EXAMPLE_TREE_PLATFORM:INTERNAL=${host}'")

# ── a refused tree keeps its record ──────────────────────────────────────────
set(again_passes "${refused_again}: ${passes}")
over("a root that writes the record before its guard's check" writes_first OFF fail
     "${recorded_lie}: the refused configure left 'EXAMPLE_TREE_PLATFORM:INTERNAL=${host}' in the cache, which held ${lie_record}"
     "${again_passes}")
over("a root that removes the record before its guard's check" unsets_first OFF fail
     "${recorded_lie}: the refused configure left no EXAMPLE_TREE_PLATFORM in the cache, which held ${lie_record}"
     "${again_passes}")
over("a root that guards a tree's first configure only" guards_once OFF fail "${again_passes}")
string(CONCAT new_record "${lie}: the refused configure left 'EXAMPLE_TREE_PLATFORM:INTERNAL=${host}' in the cache, which held "
                         "no EXAMPLE_TREE_PLATFORM")
over("a root that writes the record before its guard's check where the tree holds none" writes_when_new OFF fail "${new_record}")

# ── the run's directory ──────────────────────────────────────────────────────
# A passing run removes the run-* that an earlier run left, and its own, and nothing else.
next_run(dir)
file(WRITE "${dir}/run-earlier/1/debug-${host}/CMakeCache.txt" "")
file(WRITE "${dir}/run.log" "")
over_in("a passing run" keeps_OFF OFF "${dir}" pass "all 14 cases hold")
entries_in(left "${dir}" "*")
if(NOT "${left}" STREQUAL "run.log")
    string(APPEND failures "\n  a passing run: ${dir} holds '${left}', want run.log alone: a passing run removes the run-* that "
                           "earlier runs left, and its own, and nothing else")
endif()

# SCRATCH_DIR is a path: s[ab], as a pattern, matches its siblings sa and sb, and not itself.
next_run(parent)
set(dir "${parent}/s[ab]")
file(WRITE "${dir}/run-earlier/1/debug-${host}/CMakeCache.txt" "")
foreach(sibling IN ITEMS sa sb)
    file(WRITE "${parent}/${sibling}/run-keepme/CMakeCache.txt" "")
endforeach()
over_in("a SCRATCH_DIR named s[ab]" keeps_OFF OFF "${dir}" pass "all 14 cases hold")
if(EXISTS "${dir}/run-earlier")
    string(APPEND failures "\n  a SCRATCH_DIR named s[ab]: ${dir}/run-earlier, which an earlier run left there, stays")
endif()
foreach(sibling IN ITEMS sa sb)
    if(NOT EXISTS "${parent}/${sibling}/run-keepme/CMakeCache.txt")
        string(APPEND failures "\n  a SCRATCH_DIR named s[ab]: ${parent}/${sibling}/run-keepme went, which s[ab] matches as a "
                               "pattern")
    endif()
endforeach()

# A failing run keeps its directory, with the trees, where its report says.
next_run(dir)
over_in("a failing run" no_guard OFF "${dir}" fail "${lie}: ${passes}")
entries_in(left "${dir}" "run-*")
list(LENGTH left count)
if(NOT count EQUAL 1)
    string(APPEND failures "\n  a failing run: ${dir} holds '${left}', want one run-*, which keeps the trees for a look")
elseif(NOT EXISTS "${dir}/${left}/1/debug-${host}/CMakeCache.txt")
    string(APPEND failures "\n  a failing run: ${dir}/${left} holds no tree 1/debug-${host}")
else()
    says("a failing run" "The trees are in ${dir}/${left}.")
endif()

# ── the usage ────────────────────────────────────────────────────────────────
set(given "-DSOURCE_DIR=${scratch}/stubs/keeps_OFF" "-DSCRATCH_DIR=${scratch}/usage" "-DGENERATOR=${GENERATOR}"
          -DRECORD=EXAMPLE_TREE_PLATFORM -DKIND=debug)
usage("no parameter" "SOURCE_DIR is not set SCRATCH_DIR is not set GENERATOR is not set RECORD is not set KIND is not set")
foreach(missing IN ITEMS SOURCE_DIR SCRATCH_DIR GENERATOR RECORD KIND)
    set(arguments "${given}")
    list(FILTER arguments EXCLUDE REGEX "^-D${missing}=")
    usage("no ${missing}" "${missing} is not set" ${arguments})
endforeach()
usage("an empty SANITIZE_OPTION" "SANITIZE_OPTION is empty" ${given} -DSANITIZE_OPTION=)
usage("an empty CONFIGURE_ARGS" "CONFIGURE_ARGS is empty" ${given} -DCONFIGURE_ARGS=)
usage("a RECORD that is no name" "RECORD is 'MY.RECORD', not the name of a cache entry" ${given} -DRECORD=MY.RECORD)
usage("a SANITIZE_OPTION that is no name" "SANITIZE_OPTION is 'MY-SANITIZE', not the name of an option" ${given}
      -DSANITIZE_OPTION=MY-SANITIZE)
usage("a KIND in upper case" "KIND is 'Debug', not a kind" ${given} -DKIND=Debug)
usage("a KIND that starts with a digit" "KIND is '2fast', not a kind" ${given} -DKIND=2fast)
# The guard reads a kind as a letter and then letters and digits: a tree named rel-debug-<lie> or rel_debug-<lie> claims no
# platform, and a root that keeps every rule accepts it.
usage("a KIND with a dash" "KIND is 'rel-debug', not a kind" ${given} -DKIND=rel-debug)
usage("a KIND with an underscore" "KIND is 'rel_debug', not a kind" ${given} -DKIND=rel_debug)
foreach(kind IN ITEMS asan tsan)
    usage("a KIND of ${kind}" "KIND is '${kind}', a sanitizer's" ${given} -DKIND=${kind})
endforeach()
usage("a SOURCE_DIR with no root" "SOURCE_DIR is '${scratch}/stubs/empty', which holds no CMakeLists.txt" ${given}
      "-DSOURCE_DIR=${scratch}/stubs/empty")

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_tree_name_fixtures failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_tree_name_fixtures: ok (${cases} cases, ${run_count} runs over stub roots; host ${host}, lie ${other})")
