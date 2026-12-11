# check_platform.cmake — test_platform: build_tools_get_platform and build_tools_check_tree_name
# (modules/build_tools_platform.cmake) over a table, the refusal of each call that the module's three functions cannot use, and
# build_tools_guard_tree over trees of this host, in cmake -P scripts and in the configure of a stub root.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_platform.cmake
#
# The table calls the two pure functions here, with hosts of its own, so that it does not depend on the host it runs on, and holds
# each answer to the whole text that it must be. A FATAL_ERROR ends the process that meets it, so each case that must meet one, and
# each case of build_tools_guard_tree, is a script of its own, written under SCRATCH_DIR and run as a child cmake -P: it includes
# SOURCE_DIR's module, as a project does, makes its call, and then writes the variables that the call set, changed or removed, the
# cache entry EXAMPLE_TREE_PLATFORM and the call's out variable, result, to files that this reads. A script that cmake -P runs has
# its working directory for CMAKE_BINARY_DIR, the host's system name and machine, and a cache that a -D on its command line writes
# to as a configure's: so a child run in a directory named for a tree guards that tree on this host. The child gives
# CMAKE_SOURCE_DIR a directory beside the tree, as a configure has. A refusal's output is read with each run of white space as one
# space, since CMake wraps a long message. A cmake -P script keeps no cache, so what a refused configure leaves in its cache is read
# from a stub root that this writes and configures with no language, the guard before project() as in a project's root: CMake
# saves the cache of a configure that fails.
#
# What it holds:
#
#   - the platform: the six hosts Darwin arm64 and x86_64, Linux aarch64, x86_64 and AMD64, and Windows AMD64, each spelled
#     <os>-<arch>; only the system name Darwin is macos, and any other system name and any other machine are lower-cased as they
#     stand; an empty system name or machine, and one argument or two after the machine, are refused;
#   - the tree names, in a project with a sanitizer option, this test's EXAMPLE_SANITIZE, and in one with none (NO_OPTION below):
#     truthful trees, with no kind, a kind of letters and digits, a word after a dash that follows the architecture, and in mixed
#     case; names that claim no platform and are not examined, whatever the host: no OS of the two, an OS that runs on into a
#     word, and a first word that is no kind (a digit first, an underscore, two words before the OS); names that claim another
#     platform: another OS or architecture, an OS with no architecture or another word after it, an architecture followed by
#     something other than a dash, and this host's platform after a second word; trees of this host whose kind is asan or tsan,
#     configured for their mode, for none, for another, or for theirs in capitals, and in a project with no sanitizer option;
#     trees not named for asan or tsan, of which nothing more is required, whatever their mode: kinds that only start or end like
#     asan, another sanitizer's, and a sanitizer after the architecture; and trees that recorded this platform or another. A
#     refusal is held to its whole text: the platform that a name claims, read after its kind and up to the next dash, the name
#     of the tree's own kind for this host, and the mode quoted, with no project's name. Rows that break two rules at once hold
#     the order of the rules;
#   - the calls: SANITIZE without SANITIZE_OPTION, with a mode and with an empty one, and the reverse, a keyword with no value and
#     two, the first of which is named, an empty SANITIZE_OPTION, an argument that a function does not know, two of them, an empty
#     one, an empty platform, and build_tools_guard_tree without RECORD or with an empty one, are each refused, naming what is
#     wrong and the call's form, and the script goes no further than the call; a refusal of SANITIZE with no value says to quote
#     the mode, and that of another keyword does not; the two pure functions set <out>, an accepted tree's to empty over the value
#     it had, and no other variable;
#   - the guard, in a child run in a directory named for a tree: a truthful tree of this host passes and records this host's
#     platform, INTERNAL, setting no other variable, and one whose record holds the platform keeps it; a tree named for the other
#     architecture, one that recorded it, and an asan tree whose mode is off, another mode, or not given for want of a
#     SANITIZE_OPTION, are refused with the text of their problem; the name is the tree's, not the source directory's, the record
#     is the cache entry, whatever a variable of its name holds, and the mode is the call's SANITIZE, which a root takes from a -D
#     on the command line, not the option's cache entry; a record that -D<entry>= left empty is written, and one that
#     -D<entry>=<platform> gave becomes INTERNAL;
#   - a refused configure: the stub root, configured twice into a tree whose name claims nothing and whose cache recorded the
#     other architecture, is refused each time before project(), and the cache keeps the record.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the module and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_platform.cmake")
    endif()
endforeach()
set(module "${SOURCE_DIR}/modules/build_tools_platform.cmake")
if(NOT EXISTS "${module}")
    message(FATAL_ERROR "test_platform: ${module} does not exist")
endif()
include("${module}")

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${SCRATCH_DIR}/run-${suffix}")
set(failures "")
set(cases 0)

# The texts of the problems, whole, as the module words them: <claimed> is the platform that the name claims and <suggested> the
# name that the text gives for this host; <wanted> is the sanitizer of the name, and <shown> the mode as the text shows it.
set(use "A build tree belongs to one OS and one architecture: use")
set(presets "under build/ (cmake --list-presets shows the presets for this host).")
set(must "A tree named for a sanitizer must be configured for it, or its tests run uninstrumented and pass for nothing:")
function(claim_text out name platform claimed suggested)
    string(CONCAT text "the build directory \"${name}\" is for ${claimed}, but this host is ${platform}. ${use} \"${suggested}\" "
                       "${presets}")
    set(${out} "${text}" PARENT_SCOPE)
endfunction()
function(record_text out name platform recorded)
    string(CONCAT text "the build directory \"${name}\" was first configured on ${recorded}, but this host is ${platform}. ${use} "
                       "\"<kind>-${platform}\" ${presets}")
    set(${out} "${text}" PARENT_SCOPE)
endfunction()
function(mode_text out name wanted shown)
    string(CONCAT text "the build directory \"${name}\" is named for the ${wanted} sanitizer, but EXAMPLE_SANITIZE is '${shown}'. "
                       "${must} use -DEXAMPLE_SANITIZE=${wanted}, or name the tree for what it is.")
    set(${out} "${text}" PARENT_SCOPE)
endfunction()
function(no_option_text out name wanted)
    string(CONCAT text "the build directory \"${name}\" is named for the ${wanted} sanitizer, but this project has no sanitizer "
                       "mode (no SANITIZE_OPTION is given). ${must} name the tree for what it is.")
    set(${out} "${text}" PARENT_SCOPE)
endfunction()

# ── the platform ─────────────────────────────────────────────────────────────
# tag(<system-name> <machine> <platform>): build_tools_get_platform spells the host so.
function(tag system machine want)
    build_tools_get_platform(got "${system}" "${machine}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(NOT "${got}" STREQUAL "${want}")
        set(failures "${failures}\n  the platform of ${system} ${machine}: '${got}', want '${want}'" PARENT_SCOPE)
    endif()
endfunction()

# The six hosts.
tag(Darwin  arm64   macos-arm64)
tag(Darwin  x86_64  macos-x86_64)
tag(Linux   aarch64 linux-arm64)
tag(Linux   x86_64  linux-x86_64)
tag(Linux   AMD64   linux-x86_64)
tag(Windows AMD64   windows-x86_64)
# Only CMake's own spelling of the system name, Darwin, is macos; any other spelling, and any other system, is lower-cased as it
# stands.
tag(darwin  arm64   darwin-arm64)
tag(DARWIN  arm64   darwin-arm64)
tag(FreeBSD amd64   freebsd-x86_64)
# The machine is lower-cased before it is renamed, and one that is not renamed is lower-cased as it stands.
tag(Linux   AARCH64 linux-arm64)
tag(Linux   arm64   linux-arm64)
tag(Windows ARM64   windows-arm64)
tag(Linux   i686    linux-i686)

# ── the tree names ───────────────────────────────────────────────────────────
# check_name(<name> <platform> <recorded> <mode> <want>): build_tools_check_tree_name gives <want>, the whole text of a problem or
# empty, for a tree called <name> on a host of <platform> that recorded <recorded>. <mode> is the value of the project's option
# EXAMPLE_SANITIZE, which the call names as SANITIZE_OPTION, or NO_OPTION for a project with no sanitizer option, which passes
# neither SANITIZE nor SANITIZE_OPTION.
function(check_name name platform recorded mode want)
    if("${mode}" STREQUAL "NO_OPTION")
        build_tools_check_tree_name(got "${name}" "${platform}" "${recorded}")
        set(label "${name} on ${platform}, recorded '${recorded}', no SANITIZE_OPTION")
    else()
        build_tools_check_tree_name(got "${name}" "${platform}" "${recorded}" SANITIZE "${mode}" SANITIZE_OPTION EXAMPLE_SANITIZE)
        set(label "${name} on ${platform}, recorded '${recorded}', EXAMPLE_SANITIZE '${mode}'")
    endif()
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if("${got}" STREQUAL "${want}")
        return()
    elseif("${want}" STREQUAL "")
        string(APPEND failures "\n  ${label}: refused, want it accepted: ${got}")
    elseif("${got}" STREQUAL "")
        string(APPEND failures "\n  ${label}: accepted, want it refused: ${want}")
    else()
        string(APPEND failures "\n  ${label}:\n    the text: ${got}\n    want:     ${want}")
    endif()
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

# The rows, by the text that they want.
macro(accepted name platform recorded mode)
    check_name("${name}" "${platform}" "${recorded}" "${mode}" "")
endmacro()
macro(claim_refused name platform recorded mode claimed suggested)
    claim_text(want "${name}" "${platform}" "${claimed}" "${suggested}")
    check_name("${name}" "${platform}" "${recorded}" "${mode}" "${want}")
endmacro()
macro(record_refused name platform recorded mode)
    record_text(want "${name}" "${platform}" "${recorded}")
    check_name("${name}" "${platform}" "${recorded}" "${mode}" "${want}")
endmacro()
macro(mode_refused name platform recorded mode wanted shown)
    mode_text(want "${name}" "${wanted}" "${shown}")
    check_name("${name}" "${platform}" "${recorded}" "${mode}" "${want}")
endmacro()
macro(no_option_refused name platform recorded wanted)
    no_option_text(want "${name}" "${wanted}")
    check_name("${name}" "${platform}" "${recorded}" NO_OPTION "${want}")
endmacro()

# ── accepted ─────────────────────────────────────────────────────────────────
# Truthful platform trees: with a kind, a suffix after the architecture, no kind, and a kind of letters and digits; with the
# option and without one.
foreach(mode IN ITEMS "" NO_OPTION)
    foreach(tree IN ITEMS relwithdebinfo-linux-arm64 release-linux-arm64 release-linux-arm64-gcc13 debug-linux-arm64-gcc13
                          linux-arm64 gcc13-linux-arm64)
        accepted("${tree}" linux-arm64 "" "${mode}")
    endforeach()
    accepted(bench-macos-arm64 macos-arm64 "" "${mode}")
    accepted(release-macos-x86_64 macos-x86_64 "" "${mode}")
endforeach()

# A sanitizer tree configured for the mode in its name, with a suffix, and in any case.
accepted(asan-linux-arm64       linux-arm64 "" asan)
accepted(asan-linux-arm64-gcc13 linux-arm64 "" asan)
accepted(tsan-macos-arm64       macos-arm64 "" tsan)
accepted(Asan-Linux-Arm64       linux-arm64 "" asan)
accepted(ASAN-Linux-ARM64       linux-arm64 "" asan)
# Nothing else is required of a sanitizer tree: a sanitizer in a tree that is not named for one; and, with the option and without
# one, a kind that only starts or ends like a sanitizer's, another sanitizer's kind, and a sanitizer's name after the architecture.
accepted(release-linux-arm64 linux-arm64 "" asan)
accepted(debug-macos-arm64   macos-arm64 "" tsan)
accepted(linux-arm64         linux-arm64 "" tsan)
foreach(mode IN ITEMS "" NO_OPTION)
    foreach(tree IN ITEMS asanx-linux-arm64 xasan-linux-arm64 ubsan-linux-arm64 release-linux-arm64-tsan-gcc13)
        accepted("${tree}" linux-arm64 "" "${mode}")
    endforeach()
endforeach()

# Names that claim no platform are not examined, whatever the host is, and a sanitizer's name is no exception. The OS is macos or
# linux, and a kind is a letter and then letters and digits, so a name whose first word starts with a digit or holds an underscore,
# or whose OS comes after two words, claims no platform.
foreach(host IN ITEMS linux-arm64 macos-arm64)
    foreach(mode IN ITEMS "" NO_OPTION)
        foreach(tree IN ITEMS build scratch vscode build-vscode build-asan cmake-build-debug release-linuxbrew asan tsan
                              asan-scratch release-windows-x86_64 2025-macos-arm64 2025-linux-x86_64 9lives-linux-arm64
                              9lives-macos-x86_64 2025-linux rel_dbg-linux-x86_64 cmake-build-linux-x86_64 cmake-build-macos-arm64)
            accepted("${tree}" ${host} "" "${mode}")
        endforeach()
    endforeach()
endforeach()

# A tree that recorded the platform of this host.
accepted(build               linux-arm64 linux-arm64 "")
accepted(scratch             linux-arm64 linux-arm64 NO_OPTION)
accepted(release-linux-arm64 linux-arm64 linux-arm64 "")
accepted(asan-linux-arm64    linux-arm64 linux-arm64 asan)

# ── refused: a name that claims another platform ─────────────────────────────
claim_refused(release-linux-x86_64  linux-arm64 "" "" linux-x86_64  release-linux-arm64)
claim_refused(linux-x86_64          linux-arm64 "" "" linux-x86_64  linux-arm64)
claim_refused(debug-macos-arm64     linux-arm64 "" "" macos-arm64   debug-linux-arm64)
claim_refused(release-linux-aarch64 linux-arm64 "" "" linux-aarch64 release-linux-arm64)
claim_refused(release-linux-arm64x  linux-arm64 "" "" linux-arm64x  release-linux-arm64)
# What follows the architecture is free only after a dash, and the claim is read up to the next dash.
claim_refused(debug-macos-arm64.old macos-arm64 "" "" macos-arm64.old debug-macos-arm64)
claim_refused(Release-Linux-X86_64  linux-arm64 "" "" linux-x86_64  release-linux-arm64)
claim_refused(release-linux-arm64   macos-arm64 "" "" linux-arm64   release-macos-arm64)
claim_refused(debug-macos-arm64     macos-x86_64 "" NO_OPTION macos-arm64 debug-macos-x86_64)
# A kind of letters and digits, and a kind of one letter, are kinds, so their claim is read.
claim_refused(gcc13-linux-x86_64 linux-arm64 "" "" linux-x86_64 gcc13-linux-arm64)
claim_refused(x-macos-arm64      linux-arm64 "" "" macos-arm64  x-linux-arm64)
# The claim is read after the kind, so a kind that starts with an OS's name is not taken for it.
claim_refused(macosx-linux-x86_64  linux-arm64 "" "" linux-x86_64 macosx-linux-arm64)
claim_refused(linuxdev-macos-arm64 linux-arm64 "" "" macos-arm64  linuxdev-linux-arm64)
# An OS and no architecture, and an OS and another word.
claim_refused(release-linux      linux-arm64 "" "" linux      release-linux-arm64)
claim_refused(release-linux-asan linux-arm64 "" "" linux-asan release-linux-arm64)
claim_refused(linux              linux-arm64 "" "" linux      linux-arm64)
# A kind is one word, and the claim follows it: the OS, and after the OS's dash what comes before the next one. This host's
# platform later in the name does not make the claim this host's.
claim_refused(debug-linux-macos-arm64       linux-arm64 "" "" linux-macos debug-linux-arm64)
claim_refused(debug-macos-arm64-linux-arm64 linux-arm64 "" "" macos-arm64 debug-linux-arm64)
# The platform is the first rule: a sanitizer tree for another platform is refused for that, with its mode, without it and with no
# option, and so is a tree that also recorded another platform.
claim_refused(asan-linux-x86_64 linux-arm64 ""          asan      linux-x86_64 asan-linux-arm64)
claim_refused(asan-linux-x86_64 linux-arm64 ""          ""        linux-x86_64 asan-linux-arm64)
claim_refused(asan-macos-arm64  linux-arm64 ""          ""        macos-arm64  asan-linux-arm64)
claim_refused(asan-macos-arm64  linux-arm64 ""          NO_OPTION macos-arm64  asan-linux-arm64)
claim_refused(debug-macos-arm64 linux-arm64 macos-arm64 ""        macos-arm64  debug-linux-arm64)

# ── refused: a tree that recorded another platform ───────────────────────────
record_refused(build               linux-arm64 macos-arm64  "")
record_refused(scratch             linux-arm64 macos-arm64  NO_OPTION)
record_refused(release-linux-arm64 linux-arm64 linux-x86_64 "")
# A name that claims no platform is not examined, and its tree still recorded one.
record_refused(2025-macos-arm64    linux-arm64 macos-arm64  "")
# A truthful sanitizer tree configured for its mode.
record_refused(asan-linux-arm64    linux-arm64 macos-arm64  asan)

# ── refused: a tree named for a sanitizer that it is not configured for ──────
mode_refused(asan-linux-arm64       linux-arm64 "" ""   asan OFF)
mode_refused(asan-linux-arm64       linux-arm64 "" OFF  asan OFF)
mode_refused(asan-linux-arm64       linux-arm64 "" tsan asan tsan)
mode_refused(tsan-macos-arm64       macos-arm64 "" asan tsan asan)
mode_refused(asan-macos-arm64       macos-arm64 "" ""   asan OFF)
mode_refused(asan-linux-arm64-gcc13 linux-arm64 "" ""   asan OFF)
mode_refused(Asan-Linux-Arm64       linux-arm64 "" ""   asan OFF)
mode_refused(TSAN-macos-arm64       macos-arm64 "" ""   tsan OFF)
mode_refused(tsan-linux-arm64       linux-arm64 "" OFF  tsan OFF)
# The mode is compared exactly, as the option compares it, and shown as it is.
mode_refused(asan-linux-arm64       linux-arm64 "" ASAN asan ASAN)
mode_refused(asan-linux-arm64       linux-arm64 "" off  asan off)
# The mode is the second rule, before the record.
mode_refused(asan-linux-arm64       linux-arm64 macos-arm64 "" asan OFF)

# A project with no sanitizer option refuses every platform tree of this host whose kind is asan or tsan, before the record.
no_option_refused(asan-linux-arm64       linux-arm64 ""          asan)
no_option_refused(tsan-macos-arm64       macos-arm64 ""          tsan)
no_option_refused(Asan-Linux-Arm64       linux-arm64 ""          asan)
no_option_refused(asan-linux-arm64-gcc13 linux-arm64 ""          asan)
no_option_refused(asan-linux-arm64       linux-arm64 macos-arm64 asan)

# ── the child cases ──────────────────────────────────────────────────────────
# The script of a child case. @SEED@ runs before the call and @CALL@ is the call, as CMake source; MODULE and OUT come from its
# command line. Each variable that the script sees is copied to before_<name> just before the call, and after it the script writes
# the names of those that the call set, changed or removed, the cache entry EXAMPLE_TREE_PLATFORM as <value>|<type>, and the value
# of result, the out variable of a call that has one. The comparison matches no regular expression, which would set
# CMAKE_MATCH_COUNT and the CMAKE_MATCH_<n> as it reads them.
set(child_script [=[
cmake_minimum_required(VERSION 4.0)
# As in a configure, the source directory is not the tree: it is one beside it, whose name claims no platform.
set(CMAKE_SOURCE_DIR "${CMAKE_BINARY_DIR}/../checkout")
set(CMAKE_CURRENT_SOURCE_DIR "${CMAKE_SOURCE_DIR}")
include("${MODULE}")
@SEED@
get_cmake_property(before_names VARIABLES)
foreach(name IN LISTS before_names)
    set("before_${name}" "${${name}}")
endforeach()
@CALL@
get_cmake_property(after_names VARIABLES)
set(changed "")
foreach(name IN LISTS before_names after_names)
    string(FIND "${name}" "before_" at)
    if(NOT at EQUAL 0 AND (NOT DEFINED "before_${name}" OR NOT DEFINED "${name}"
                           OR NOT "${${name}}" STREQUAL "${before_${name}}"))
        list(APPEND changed "${name}")
    endif()
endforeach()
list(REMOVE_DUPLICATES changed)
set(record "")
if(DEFINED CACHE{EXAMPLE_TREE_PLATFORM})
    get_property(type CACHE EXAMPLE_TREE_PLATFORM PROPERTY TYPE)
    set(record "$CACHE{EXAMPLE_TREE_PLATFORM}|${type}")
endif()
file(WRITE "${OUT}/changed" "${changed}")
file(WRITE "${OUT}/record" "${record}")
file(WRITE "${OUT}/result" "${result}")
]=])

# run_child(<tree> <arguments> <seed> <call>): writes the script of a case and runs it with <arguments>, a list, on its command
# line, in a new directory called <tree>. Sets r_rc, its exit status; r_text, its output and error output with each run of white
# space as one space; r_went_on, whether it went on past the call; r_changed, the variables that the call set, changed or removed;
# r_record, the cache entry EXAMPLE_TREE_PLATFORM as <value>|<type>, or empty; and r_result, the value of result.
function(run_child tree arguments seed call)
    math(EXPR n "${cases} + 1")
    set(dir "${scratch}/child-${n}")
    string(REPLACE "@SEED@" "${seed}" text "${child_script}")
    string(REPLACE "@CALL@" "${call}" text "${text}")
    file(WRITE "${dir}/case.cmake" "${text}")
    file(MAKE_DIRECTORY "${dir}/${tree}")
    execute_process(COMMAND "${CMAKE_COMMAND}" "-DMODULE=${module}" "-DOUT=${dir}" ${arguments} -P "${dir}/case.cmake"
        WORKING_DIRECTORY "${dir}/${tree}"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " flat "${out} ${err}")
    set(went_on FALSE)
    foreach(file IN ITEMS changed record result)
        set(${file} "")
        if(EXISTS "${dir}/${file}")
            set(went_on TRUE)
            file(READ "${dir}/${file}" ${file})
        endif()
    endforeach()
    set(r_rc "${rc}" PARENT_SCOPE)
    set(r_text "${flat}" PARENT_SCOPE)
    set(r_went_on ${went_on} PARENT_SCOPE)
    set(r_changed "${changed}" PARENT_SCOPE)
    set(r_record "${record}" PARENT_SCOPE)
    set(r_result "${result}" PARENT_SCOPE)
endfunction()

# passes(<label> <tree> <arguments> <seed> <call> <record> <changed> <result>): the child goes on past the call, with the cache
# entry EXAMPLE_TREE_PLATFORM as <record>, <value>|<type> or empty, the variables that the call set, changed or removed exactly
# <changed>, and result as <result>.
function(passes label tree arguments seed call want_record want_changed want_result)
    run_child("${tree}" "${arguments}" "${seed}" "${call}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(NOT r_rc EQUAL 0 OR NOT r_went_on)
        string(APPEND failures "\n  ${label}: stopped at the call, want it to go on: ${r_text}")
    else()
        if(NOT "${r_record}" STREQUAL "${want_record}")
            string(APPEND failures "\n  ${label}: the cache entry EXAMPLE_TREE_PLATFORM is '${r_record}', want '${want_record}'")
        endif()
        if(NOT "${r_changed}" STREQUAL "${want_changed}")
            string(APPEND failures "\n  ${label}: the call set, changed or removed '${r_changed}', want '${want_changed}'")
        endif()
        if(NOT "${r_result}" STREQUAL "${want_result}")
            string(APPEND failures "\n  ${label}: result is '${r_result}', want '${want_result}'")
        endif()
    endif()
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

# refused(<label> <tree> <arguments> <seed> <call> <needle>... [WITHOUT <text>...]): the call stops the child, which goes no
# further, and the refusal says each needle and none of the texts after WITHOUT. The arguments are read with PARSE_ARGV, so that a
# needle that holds a semicolon is one needle.
function(refused label tree arguments seed call)
    cmake_parse_arguments(PARSE_ARGV 5 arg "" "" "WITHOUT")
    run_child("${tree}" "${arguments}" "${seed}" "${call}")
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(r_rc EQUAL 0)
        string(APPEND failures "\n  ${label}: passed, want a refusal")
    else()
        if(r_went_on)
            string(APPEND failures "\n  ${label}: the script went on past the call, which must stop it: ${r_text}")
        endif()
        foreach(needle IN LISTS arg_UNPARSED_ARGUMENTS)
            string(FIND "${r_text}" "${needle}" at)
            if(at EQUAL -1)
                string(APPEND failures "\n  ${label}: the refusal does not say '${needle}': ${r_text}")
            endif()
        endforeach()
        foreach(unwanted IN LISTS arg_WITHOUT)
            string(FIND "${r_text}" "${unwanted}" at)
            if(NOT at EQUAL -1)
                string(APPEND failures "\n  ${label}: the refusal says '${unwanted}', which it must not: ${r_text}")
            endif()
        endforeach()
    endif()
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

# ── the calls ────────────────────────────────────────────────────────────────
set(platform_form "build_tools_get_platform(<out> <system-name> <machine>)")
set(check_form "build_tools_check_tree_name(<out> <name> <platform> <recorded> [SANITIZE <mode> SANITIZE_OPTION <option>])")
set(guard_form "build_tools_guard_tree(RECORD <cache-entry> [SANITIZE <mode> SANITIZE_OPTION <option>])")
set(quoted "with the mode quoted, so that an empty one is a value")
string(CONCAT needs_option "SANITIZE needs SANITIZE_OPTION <option>, the name of the project's option that holds the mode, so that "
                           "a refusal can name it")
set(needs_mode "SANITIZE_OPTION needs SANITIZE <mode>, the mode that the option holds, quoted, so that an empty one is a value")
set(empty_option "SANITIZE_OPTION has an empty name; it names the project's option that holds the mode")

refused("build_tools_get_platform, an empty system name" scratch "" "" [[build_tools_get_platform(result "" arm64)]]
        "build_tools_get_platform: the system name is empty; pass CMAKE_HOST_SYSTEM_NAME" "${platform_form}")
refused("build_tools_get_platform, an empty machine" scratch "" "" [[build_tools_get_platform(result Darwin "")]]
        "build_tools_get_platform: the machine is empty; pass what cmake_host_system_information(QUERY OS_PLATFORM) gives"
        "${platform_form}")
refused("build_tools_get_platform, an argument after the machine" scratch "" "" [[build_tools_get_platform(result Darwin arm64 x)]]
        "build_tools_get_platform: unknown argument 'x'" "${platform_form}")
refused("build_tools_get_platform, an empty argument after the machine" scratch "" ""
        [[build_tools_get_platform(result Darwin arm64 "")]] "build_tools_get_platform: unknown argument ''" "${platform_form}")
refused("build_tools_get_platform, two arguments after the machine" scratch "" ""
        [[build_tools_get_platform(result Darwin arm64 x y)]] "build_tools_get_platform: unknown argument 'x' 'y'"
        "${platform_form}")

set(check "build_tools_check_tree_name(result release-linux-arm64 linux-arm64 \"\"")
refused("build_tools_check_tree_name, SANITIZE without SANITIZE_OPTION" scratch "" "" "${check} SANITIZE \"asan\")"
        "build_tools_check_tree_name: ${needs_option}" "${check_form}")
refused("build_tools_check_tree_name, an empty SANITIZE without SANITIZE_OPTION" scratch "" "" "${check} SANITIZE \"\")"
        "build_tools_check_tree_name: ${needs_option}" "${check_form}")
refused("build_tools_check_tree_name, SANITIZE_OPTION without SANITIZE" scratch "" ""
        "${check} SANITIZE_OPTION EXAMPLE_SANITIZE)" "build_tools_check_tree_name: ${needs_mode}" "${check_form}")
# An empty mode, unquoted, is no argument, and leaves SANITIZE with no value: its refusal alone says to quote the mode.
refused("build_tools_check_tree_name, an unquoted empty mode" scratch "" ""
        "${check} SANITIZE \${EXAMPLE_SANITIZE} SANITIZE_OPTION EXAMPLE_SANITIZE)"
        "build_tools_check_tree_name: SANITIZE has no value; the call is ${check_form}, ${quoted}")
refused("build_tools_check_tree_name, SANITIZE_OPTION with no value" scratch "" "" "${check} SANITIZE \"asan\" SANITIZE_OPTION)"
        "build_tools_check_tree_name: SANITIZE_OPTION has no value; the call is ${check_form}" WITHOUT "${quoted}")
# Of two keywords with no value, the refusal names the first.
refused("build_tools_check_tree_name, two keywords with no value" scratch "" "" "${check} SANITIZE SANITIZE_OPTION)"
        "build_tools_check_tree_name: SANITIZE has no value; the call is ${check_form}, ${quoted}")
refused("build_tools_check_tree_name, an empty SANITIZE_OPTION" scratch "" "" "${check} SANITIZE \"asan\" SANITIZE_OPTION \"\")"
        "build_tools_check_tree_name: ${empty_option}" "${check_form}")
refused("build_tools_check_tree_name, an argument that it does not know" scratch "" ""
        "${check} SANITIZE \"asan\" SANITIZE_OPTION EXAMPLE_SANITIZE EXTRA)"
        "build_tools_check_tree_name: unknown argument 'EXTRA'; the call is ${check_form}")
refused("build_tools_check_tree_name, an empty argument" scratch "" "" "${check} \"\")"
        "build_tools_check_tree_name: unknown argument ''; the call is ${check_form}")
refused("build_tools_check_tree_name, an empty platform" scratch "" "" [[build_tools_check_tree_name(result build "" "")]]
        "build_tools_check_tree_name: the platform is empty; pass the host's, as build_tools_get_platform spells it"
        "${check_form}")

# The pure functions set <out> and no other variable, an accepted tree's to empty over the value it had.
passes("build_tools_get_platform sets <out> alone" scratch "" "" [[build_tools_get_platform(result Linux aarch64)]]
       "" result linux-arm64)
claim_text(want debug-macos-arm64 linux-arm64 macos-arm64 debug-linux-arm64)
passes("build_tools_check_tree_name sets <out> alone, to the problem" scratch "" ""
       [[build_tools_check_tree_name(result debug-macos-arm64 linux-arm64 "" SANITIZE "" SANITIZE_OPTION EXAMPLE_SANITIZE)]]
       "" result "${want}")
passes("build_tools_check_tree_name sets <out> alone, to empty" scratch "" "set(result earlier)"
       [[build_tools_check_tree_name(result asan-linux-arm64 linux-arm64 "" SANITIZE "asan" SANITIZE_OPTION EXAMPLE_SANITIZE)]]
       "" result "")

# ── the guard ────────────────────────────────────────────────────────────────
# This host's platform is worked out here, not by the module under test, and the same OS on the other architecture is the lie.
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
    message(FATAL_ERROR "test_platform: ${CMAKE_HOST_SYSTEM_NAME} is not a host that platform trees are named for (macos or "
                        "linux)")
endif()
if(arch STREQUAL "x86_64")
    set(other_arch arm64)
else()
    set(other_arch x86_64)
endif()
set(host "${os}-${arch}")
set(other "${os}-${other_arch}")

set(guard "build_tools_guard_tree(RECORD EXAMPLE_TREE_PLATFORM")
set(with_mode [[SANITIZE "${EXAMPLE_SANITIZE}" SANITIZE_OPTION EXAMPLE_SANITIZE)]])

# A call that the guard cannot use is refused in a tree that it would pass.
string(CONCAT needs_record "build_tools_guard_tree: needs RECORD <cache-entry>, the cache entry in which a tree records the "
                           "platform of its first configure")
refused("build_tools_guard_tree, no RECORD" "debug-${host}" "" "" "build_tools_guard_tree()" "${needs_record}" "${guard_form}")
refused("build_tools_guard_tree, no RECORD and a mode" "debug-${host}" "" "" "build_tools_guard_tree(${with_mode}"
        "build_tools_guard_tree: needs RECORD <cache-entry>" "${guard_form}")
refused("build_tools_guard_tree, an empty RECORD" "debug-${host}" "" "" [[build_tools_guard_tree(RECORD "")]]
        "build_tools_guard_tree: needs RECORD <cache-entry>" "${guard_form}")
refused("build_tools_guard_tree, RECORD with no value" "debug-${host}" "" "" "build_tools_guard_tree(RECORD)"
        "build_tools_guard_tree: RECORD has no value; the call is ${guard_form}" WITHOUT "${quoted}")
refused("build_tools_guard_tree, SANITIZE without SANITIZE_OPTION" "debug-${host}" "" "" "${guard} SANITIZE \"asan\")"
        "build_tools_guard_tree: ${needs_option}" "${guard_form}")
refused("build_tools_guard_tree, an empty SANITIZE without SANITIZE_OPTION" "debug-${host}" "" "" "${guard} SANITIZE \"\")"
        "build_tools_guard_tree: ${needs_option}" "${guard_form}")
refused("build_tools_guard_tree, SANITIZE_OPTION without SANITIZE" "debug-${host}" "" ""
        "${guard} SANITIZE_OPTION EXAMPLE_SANITIZE)" "build_tools_guard_tree: ${needs_mode}" "${guard_form}")
refused("build_tools_guard_tree, an argument that it does not know" "debug-${host}" "" "" "${guard} EXTRA)"
        "build_tools_guard_tree: unknown argument 'EXTRA'; the call is ${guard_form}")
refused("build_tools_guard_tree, two arguments that it does not know" "debug-${host}" "" "" "${guard} A B)"
        "build_tools_guard_tree: unknown argument 'A' 'B'; the call is ${guard_form}")

passes("the guard, a truthful tree" "debug-${host}" "" "" "${guard})" "${host}|INTERNAL" EXAMPLE_TREE_PLATFORM "")
passes("the guard, a tree that recorded this host" scratch "" "set(EXAMPLE_TREE_PLATFORM ${host} CACHE INTERNAL \"\")"
       "${guard})" "${host}|INTERNAL" "" "")
passes("the guard, a record that -D left empty" scratch "-DEXAMPLE_TREE_PLATFORM=" "" "${guard})" "${host}|INTERNAL"
       EXAMPLE_TREE_PLATFORM "")
# -D gives an entry no type, and the guard gives it INTERNAL.
passes("the guard, a record of this host that -D gave" scratch "-DEXAMPLE_TREE_PLATFORM=${host}" "" "${guard})"
       "${host}|INTERNAL" "" "")
passes("the guard, an asan tree with the mode" "asan-${host}" "-DEXAMPLE_SANITIZE=asan" "" "${guard} ${with_mode}"
       "${host}|INTERNAL" EXAMPLE_TREE_PLATFORM "")
# The mode is SANITIZE's, not what the cache holds for the option.
passes("the guard, an asan tree with the mode that SANITIZE gives and no -D" "asan-${host}" "" ""
       "${guard} SANITIZE \"asan\" SANITIZE_OPTION EXAMPLE_SANITIZE)" "${host}|INTERNAL" EXAMPLE_TREE_PLATFORM "")

claim_text(want "debug-${other}" "${host}" "${other}" "debug-${host}")
refused("the guard, a tree named for the other architecture" "debug-${other}" "" "" "${guard})" "${want}")
record_text(want scratch "${host}" "${other}")
refused("the guard, a tree that recorded the other architecture" scratch ""
        "set(EXAMPLE_TREE_PLATFORM ${other} CACHE INTERNAL \"\")" "${guard})" "${want}")
refused("the guard, a record that -D gave the other architecture" scratch "-DEXAMPLE_TREE_PLATFORM=${other}" "" "${guard})"
        "${want}")
refused("the guard, a record of the other architecture beside a variable of its name" scratch ""
        "set(EXAMPLE_TREE_PLATFORM ${other} CACHE INTERNAL \"\")\nset(EXAMPLE_TREE_PLATFORM ${host})" "${guard})" "${want}")
mode_text(want "asan-${host}" asan OFF)
refused("the guard, an asan tree with no mode" "asan-${host}" "" "" "${guard} ${with_mode}" "${want}")
mode_text(want "asan-${host}" asan tsan)
refused("the guard, an asan tree with another mode" "asan-${host}" "-DEXAMPLE_SANITIZE=tsan" "" "${guard} ${with_mode}" "${want}")
no_option_text(want "asan-${host}" asan)
refused("the guard, an asan tree with no SANITIZE_OPTION" "asan-${host}" "-DEXAMPLE_SANITIZE=asan" "" "${guard})" "${want}")

# ── a refused configure ──────────────────────────────────────────────────────
# CMake saves the cache of a configure that fails, so a guard that wrote the record, or removed it, before it refused would accept
# the next configure of the tree. The stub root has the guard before project(), as a project's root has it, and no language; the
# tree's name claims nothing, and its cache holds the record that the guard writes on the other architecture. Each of two
# configures must be refused before project(), and leave the record as it was.
set(stub "${scratch}/stub")
file(WRITE "${stub}/CMakeLists.txt" "cmake_minimum_required(VERSION 4.0)\ninclude(\"${module}\")\n"
                                    "build_tools_guard_tree(RECORD EXAMPLE_TREE_PLATFORM)\nproject(x LANGUAGES NONE)\n")
set(tree "${scratch}/stub-trees/scratch")
set(kept "EXAMPLE_TREE_PLATFORM:INTERNAL=${other}")
file(WRITE "${tree}/CMakeCache.txt" "${kept}\n")
record_text(want scratch "${host}" "${other}")
foreach(attempt IN ITEMS first second)
    set(label "the guard, the ${attempt} configure of a stub root in a tree that recorded the other architecture")
    execute_process(COMMAND "${CMAKE_COMMAND}" -S "${stub}" -B "${tree}" RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " flat "${out} ${err}")
    file(STRINGS "${tree}/CMakeCache.txt" record REGEX "^EXAMPLE_TREE_PLATFORM:")
    file(STRINGS "${tree}/CMakeCache.txt" project_name REGEX "^CMAKE_PROJECT_NAME:")
    math(EXPR cases "${cases} + 1")
    if(rc EQUAL 0)
        string(APPEND failures "\n  ${label}: passed, want a refusal")
    else()
        string(FIND "${flat}" "${want}" at)
        if(at EQUAL -1)
            string(APPEND failures "\n  ${label}: the refusal does not say '${want}': ${flat}")
        endif()
        if(NOT "${project_name}" STREQUAL "")
            string(APPEND failures "\n  ${label}: project() ran, and the cache holds ${project_name}")
        endif()
    endif()
    if(NOT "${record}" STREQUAL "${kept}")
        string(APPEND failures "\n  ${label}: the cache holds '${record}', want '${kept}'")
    endif()
endforeach()

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_platform failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_platform: ok (${cases} cases)")
