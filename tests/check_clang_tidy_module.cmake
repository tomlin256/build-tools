# check_clang_tidy_module.cmake — test_clang_tidy_module: the functions of modules/build_tools_clang_tidy.cmake that read no
# target, and the refusals that a script or a stub project with no compiler reaches.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> -P check_clang_tidy_module.cmake
#
# The functions that give a value are called here, as a configure calls them, and each value is compared as one string, so that the
# order of a list counts as well as what it holds. A FATAL_ERROR ends the process that meets it, so each case that must meet one, and
# each that reads what a call of build_tools_add_clang_tidy_tests set, is a script of its own, written under SCRATCH_DIR and run as a
# child cmake -P that includes SOURCE_DIR's module, as a project does. A refusal's output is read with each run of white space as one
# space, since CMake wraps a long message. Such a script is the top level of the call that it makes, its working directory the root;
# one that must get past the checks of the testing and of CXX sets what a configure that enables them has. A call below the top
# level, and the header's example, are stub roots with no language, configured with GENERATOR and the strict flags. The file that is
# not a program is made in a new directory under the host's temporary directory (TMPDIR, else /tmp) just before the cases that use
# it, each a child, and removed just after them, so that no case that stops this script leaves it there. None of it needs clang-tidy,
# a compiler or a network. test_clang_tidy_wiring holds the walk of the targets, what a configure with a tool registers, and the
# canaries.
#
# What it holds:
#
#   - the tool: an empty value gives an empty tool under any generator, and a command on PATH or a path the program's absolute path
#     under a Makefiles generator and Ninja. Every other value is refused, naming the option and the value and saying to leave it
#     empty: each value that if() reads as false, OFF, FALSE, NO, 0, NOTFOUND and a -NOTFOUND among them, under any generator, since
#     only the empty value is off; each that it reads as true, ON, YES and TRUE in three cases each, Y, y, and numbers other than 0,
#     1, 2, -1, 0.5, 1e3, 0x10, inf, nan and 1 after a space among them, since the option names a clang-tidy and is no switch; a
#     command that no host has, a directory, a file that is not a program, a list, and a command that no host has where the caller
#     has a variable of the name that the search uses; and a tool under Xcode, Visual Studio, Ninja Multi-Config and an empty
#     generator, which write no entries of one configuration. A call without <out>, REQUESTED, GENERATOR or OPTION_NAME, with a
#     keyword that has no value, or with an argument that it does not know, is refused, naming the call's form;
#   - the encoding of the characters that a list gives a meaning to, and its decoding, one value and a list; and the bracket
#     argument that holds a text as it is, ] and ]=] at its end among them;
#   - the SDK: none for a target that is not Apple's or whose sysroot is set, and what xcrun prints for an Apple target with none,
#     from a stand-in xcrun that is the whole PATH and, on an Apple host, from the real one. An xcrun that is not there, that fails
#     after printing a path, or that prints nothing gives no SDK and a problem that says how to name one;
#   - a unit's arguments: the root's .clang-tidy, the gate's two, the SDK as --extra-arg-before and the caller's, in that order, less
#     the caller's empty items, for a root spelt with a dot-dot segment and a separator at its end, and for an encoded root;
#   - a unit's test name: its path below the root without its last extension and with / as _, for a root spelt with a separator at its
#     end or with dot segments, and an encoded root. A unit outside the root, or beside it under a longer name, is refused, naming
#     the paths as they are;
#   - a file's last extension, as CMake reads it;
#   - the selection, over invented paths: the extensions, with case, as the call passes them, and fewer; the root, the build tree,
#     the _deps directories, a path's spelling, the order, two directories with files of one name, the excluded directories, each
#     relative, absolute or spelt with dot segments; paths that hold a [, a ], a \ or a ;, encoded, each one item; and each problem:
#     no root, no build tree or no extensions, an excluded directory that is not below the root, no unit, which names the
#     extensions and the causes, a unit named as each of the gate's six tests, as a canary, as a later fixed test of the gate or as
#     a reserved test, and two units of one name, each naming the files and the way out, which for a unit at the root is to move or
#     rename it;
#   - the call, each refusal naming the call's form: an argument that it does not know, TOOL missing or unquoted and empty, MAJOR
#     missing or not a whole number, OWN_HEADER_DIR missing, empty, absolute, with a dot segment, a separator at an end, a \ or a ;,
#     EXCLUDE with no directory, an empty one alone or beside another, one with a ;, one outside the root, the root itself, one
#     that is not there and a file, RESERVE with no name, an empty one alone or beside another, one that does not begin with
#     clang_tidy_ or is no more than that, and one that is the gate's, each of its six tests and a name of its canaries or of its
#     later fixed tests, each prefix alone and one that holds a ; among them, ARGS_OUT with no name, and a TOOL that is not the
#     absolute path of a program, a name that a file of the working directory has among them; each of those that does not need a
#     tool is refused with TOOL empty. Accepted with TOOL empty: ARGS with no argument, EXCLUDE of directories that are there,
#     RESERVE, of names that only begin like the gate's too, and ARGS_OUT, which it empties. With a tool: testing that is not
#     enabled, no CXX or only Objective-C's extensions, a root that holds a ;, a copy of build-tools that has no units check and one
#     that has no outside canary, an Apple target with no sysroot whose xcrun names no SDK, and an argument of ARGS_OUT that a list
#     cannot hold, in a root that opens a bracket, and from ARGS, ending with \ or closing a bracket that it does not open. A call in
#     a subdirectory with TOOL empty, and one in a subproject's top level with a tool, are refused, naming the directory, the second
#     saying to guard the call with if(PROJECT_IS_TOP_LEVEL); the call at the top level is not;
#   - the header's example, the run of indented lines that ends the module's header: as the root CMakeLists.txt of a project after its
#     project(), with directories src, tests and tests/canaries and a copy of build-tools in cmake/shared that is SOURCE_DIR's VERSION
#     and modules, it configures with the gate off, refuses MY_CLANG_TIDY=OFF, naming it, and with a tool gets past the check of the
#     testing to the check of CXX, which the stub has not enabled; as a parent's subproject it includes no module, and configures with
#     MY_CLANG_TIDY=OFF.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the module and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR GENERATOR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> "
                            "-P check_clang_tidy_module.cmake")
    endif()
endforeach()
set(module "${SOURCE_DIR}/modules/build_tools_clang_tidy.cmake")
if(NOT EXISTS "${module}")
    message(FATAL_ERROR "test_clang_tidy_module: ${module} does not exist")
endif()
include("${module}")

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
file(MAKE_DIRECTORY "${SCRATCH_DIR}/run-${suffix}")
file(REAL_PATH "${SCRATCH_DIR}/run-${suffix}" scratch)

# The cases are counted and the failures kept in global properties, so that a function called from another records them too.
set_property(GLOBAL PROPERTY CASES 0)
set_property(GLOBAL PROPERTY FAILURES "")
set_property(GLOBAL PROPERTY SCRIPTS 0)

function(count_case)
    get_property(n GLOBAL PROPERTY CASES)
    math(EXPR n "${n} + 1")
    set_property(GLOBAL PROPERTY CASES ${n})
endfunction()

function(fail label detail)
    set_property(GLOBAL APPEND_STRING PROPERTY FAILURES "\n  ${label}: ${detail}")
endfunction()

# expect_equal(<label> <got> <want>): a value, compared as one string.
function(expect_equal label got want)
    count_case()
    if(NOT "${got}" STREQUAL "${want}")
        fail("${label}" "'${got}', want '${want}'")
    endif()
endfunction()

# run_script(<body> [IN <dir>] [MODULE <file>]): writes a cmake -P script that includes MODULE, SOURCE_DIR's module unless it names
# another, then runs <body>, which is CMake source, then writes the file went_on; and runs it in <dir>, its own directory unless IN
# names another. An empty IN or MODULE names none. Sets r_rc, its exit status; r_text, its output and error output with each run of
# white space as one space; r_went_on, whether it went on past the body; and r_dir, its own directory, where the body may write
# what it saw.
function(run_script body)
    cmake_parse_arguments(PARSE_ARGV 1 arg "" "IN;MODULE" "")
    get_property(n GLOBAL PROPERTY SCRIPTS)
    math(EXPR n "${n} + 1")
    set_property(GLOBAL PROPERTY SCRIPTS ${n})
    set(dir "${scratch}/script-${n}")
    set(work "${dir}")
    if(NOT "${arg_IN}" STREQUAL "")
        set(work "${arg_IN}")
    endif()
    set(included "${module}")
    if(NOT "${arg_MODULE}" STREQUAL "")
        set(included "${arg_MODULE}")
    endif()
    file(WRITE "${dir}/case.cmake" "cmake_minimum_required(VERSION 4.0)\ninclude(\"\${MODULE}\")\n${body}\n"
                                   "file(WRITE \"\${OUT}/went_on\" \"\")\n")
    execute_process(COMMAND "${CMAKE_COMMAND}" "-DMODULE=${included}" "-DOUT=${dir}" -P "${dir}/case.cmake"
        WORKING_DIRECTORY "${work}" RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
    set(went_on FALSE)
    if(EXISTS "${dir}/went_on")
        set(went_on TRUE)
    endif()
    set(r_rc "${rc}" PARENT_SCOPE)
    set(r_text "${text}" PARENT_SCOPE)
    set(r_went_on ${went_on} PARENT_SCOPE)
    set(r_dir "${dir}" PARENT_SCOPE)
endfunction()

# refused(<label> <body> [IN <dir>] [MODULE <file>] SAYS <needle>...): the script of <body> stops, goes no further than the body, and
# its refusal says each needle. The needles are read from ARGV, each as it was passed, so that one that holds a [ is one needle.
function(refused label body)
    cmake_parse_arguments(PARSE_ARGV 2 arg "" "IN;MODULE" "SAYS")
    run_script("${body}" IN "${arg_IN}" MODULE "${arg_MODULE}")
    count_case()
    if(r_rc EQUAL 0)
        fail("${label}" "passed, want a refusal: ${r_text}")
        return()
    endif()
    if(r_went_on)
        fail("${label}" "the script went on past the call, which must stop it: ${r_text}")
    endif()
    set(saying FALSE)
    math(EXPR last "${ARGC} - 1")
    foreach(i RANGE 2 ${last})
        if(saying)
            string(FIND "${r_text}" "${ARGV${i}}" at)
            if(at EQUAL -1)
                fail("${label}" "the refusal does not say '${ARGV${i}}': ${r_text}")
            endif()
        elseif("${ARGV${i}}" STREQUAL "SAYS")
            set(saying TRUE)
        endif()
    endforeach()
endfunction()

# accepted(<label> <body> [IN <dir>]): the script of <body> goes past the body and exits 0.
function(accepted label body)
    cmake_parse_arguments(PARSE_ARGV 2 arg "" "IN" "")
    run_script("${body}" IN "${arg_IN}")
    count_case()
    if(NOT r_rc EQUAL 0 OR NOT r_went_on)
        fail("${label}" "stopped, want it to go on: ${r_text}")
    endif()
    set(r_dir "${r_dir}" PARENT_SCOPE)
endfunction()

# make_not_a_program() and remove_not_a_program(): the file that is not a program, in a new directory under the host's temporary
# directory, the host's own filesystem: a container's bind mount of a host's files can answer that any file there may be executed
# (Docker Desktop's does), though running one is refused. It is made just before the cases that use it, each a child, and removed
# just after them.
if(DEFINED ENV{TMPDIR} AND IS_DIRECTORY "$ENV{TMPDIR}")
    set(temp_root "$ENV{TMPDIR}")
else()
    set(temp_root /tmp)
endif()
string(REGEX REPLACE "(.)/+\$" "\\1" temp_root "${temp_root}")
set(temp_dir "${temp_root}/build_tools_clang_tidy_module-${suffix}")
set(not_a_program "${temp_dir}/not_a_program")
function(make_not_a_program)
    file(MAKE_DIRECTORY "${temp_dir}")
    file(WRITE "${not_a_program}" "#!/bin/sh\nexit 0\n")
    if(IS_EXECUTABLE "${not_a_program}")
        file(REMOVE_RECURSE "${temp_dir}")
        message(FATAL_ERROR "test_clang_tidy_module: ${not_a_program}, which has no execute permission, reads as a program: its "
                            "filesystem answers that any file may be executed, so the cases of a file that is not a program "
                            "cannot be held there; set TMPDIR to a directory of the host's own filesystem")
    endif()
endfunction()
function(remove_not_a_program)
    file(REMOVE_RECURSE "${temp_dir}")
endfunction()

# ── the tool ─────────────────────────────────────────────────────────────────
# Each value refused names the option and the value, and says to leave the option empty. A call's own refusals name its form.
set(option STUB_CLANG_TIDY)
set(tool_form "build_tools_get_clang_tidy(<out> REQUESTED <value> GENERATOR <name> OPTION_NAME <name>)")

# tool(<label> <value> <generator> <want>): the call gives <want>, over a value that <out> had.
function(tool label value generator want)
    set(got "the value before the call")
    build_tools_get_clang_tidy(got REQUESTED "${value}" GENERATOR "${generator}" OPTION_NAME ${option})
    expect_equal("tool: ${label}" "${got}" "${want}")
endfunction()

# An empty value is off, and is never refused, whatever the generator: the default configure does not notice the module.
tool("an empty value" "" "Unix Makefiles" "")
tool("an empty value under a generator that writes no database" "" "Xcode" "")
tool("an empty value under Ninja Multi-Config" "" "Ninja Multi-Config" "")
tool("an empty value under an empty generator" "" "" "")

# A command on PATH gives the absolute path of the program that it names, under a Makefiles generator and Ninja; a path is itself.
foreach(generator IN ITEMS "Unix Makefiles" "Ninja" "MinGW Makefiles")
    set(got "")
    build_tools_get_clang_tidy(got REQUESTED sh GENERATOR "${generator}" OPTION_NAME ${option})
    count_case()
    cmake_path(GET got FILENAME leaf)
    if(NOT IS_ABSOLUTE "${got}" OR NOT EXISTS "${got}" OR NOT leaf STREQUAL "sh")
        fail("tool: sh under ${generator}" "'${got}', want the absolute path of a program called sh")
    endif()
endforeach()
tool("a path" "${CMAKE_COMMAND}" "Unix Makefiles" "${CMAKE_COMMAND}")

# Only the empty value is off: each other value that if() reads as false is refused under any generator, FALSE too, which a
# filesystem that ignores case finds as false.
foreach(value IN ITEMS OFF Off off FALSE false NO N n 0 IGNORE NOTFOUND CLANG_TIDY-NOTFOUND)
    refused("tool: ${value}"
        "build_tools_get_clang_tidy(tool REQUESTED \"${value}\" GENERATOR \"Ninja Multi-Config\" OPTION_NAME ${option})"
        SAYS "${option}=${value} is a false value of CMake, and only an empty ${option} turns the gate off"
             "Leave ${option} empty for no clang_tidy_ tests")
endforeach()
# Each value that if() reads as true is refused under a generator that writes a database: true and yes are programs of every host,
# and TRUE and YES of a filesystem that ignores case.
foreach(value IN ITEMS ON On on YES Yes yes TRUE True true Y y 1 2 -1 0.5 1e3 0x10 inf nan " 1")
    refused("tool: '${value}'"
        "build_tools_get_clang_tidy(tool REQUESTED \"${value}\" GENERATOR \"Unix Makefiles\" OPTION_NAME ${option})"
        SAYS "${option}=${value} is a true value of CMake, and ${option} names a clang-tidy, not a switch"
             "or leave ${option} empty for no clang_tidy_ tests")
endforeach()
# A value that names no program: a command that no host has, a directory, and a file that is not a program.
foreach(value IN ITEMS no-such-clang-tidy-of-build-tools "${scratch}")
    refused("tool: ${value}"
        "build_tools_get_clang_tidy(tool REQUESTED \"${value}\" GENERATOR \"Unix Makefiles\" OPTION_NAME ${option})"
        SAYS "${option}=${value} is not a command or a path that this host can run" "or leave ${option} empty")
endforeach()
make_not_a_program()
refused("tool: a file that is not a program"
    "build_tools_get_clang_tidy(tool REQUESTED \"${not_a_program}\" GENERATOR \"Unix Makefiles\" OPTION_NAME ${option})"
    SAYS "${option}=${not_a_program} is not a command or a path that this host can run" "or leave ${option} empty")
remove_not_a_program()
# find_program does not search where its variable is set already, and a function sees its caller's variables: a caller's variable of
# the name that the search uses stands in for no search.
string(CONCAT body "set(_build_tools_clang_tidy_found \"${CMAKE_COMMAND}\")\n"
                   "build_tools_get_clang_tidy(tool REQUESTED no-such-clang-tidy-of-build-tools GENERATOR Ninja OPTION_NAME ${option})")
refused("tool: a caller's variable of the name that the search uses" "${body}"
    SAYS "${option}=no-such-clang-tidy-of-build-tools is not a command or a path that this host can run")
# A list is one name to the search, which no program has, and not a list of names of which it takes the first that it finds.
refused("tool: a list whose second item is a command"
    "build_tools_get_clang_tidy(tool REQUESTED \"OFF;sh\" GENERATOR \"Unix Makefiles\" OPTION_NAME ${option})"
    SAYS "${option}=OFF" "sh is not a command or a path that this host can run" "or leave ${option} empty")
# Xcode and Visual Studio write no database, and Ninja Multi-Config the entries of each configuration.
foreach(generator IN ITEMS "Xcode" "Visual Studio 17 2022" "Ninja Multi-Config" "")
    refused("tool: a tool under the generator '${generator}'"
        "build_tools_get_clang_tidy(tool REQUESTED sh GENERATOR \"${generator}\" OPTION_NAME ${option})"
        SAYS "${option}=sh needs a generator that writes the entries of one configuration in compile_commands.json"
             "this tree's is '${generator}'" "or leave ${option} empty")
endforeach()

set(out_first "build_tools_get_clang_tidy: needs <out> first, the name of the variable that gets the tool: ${tool_form}")
refused("tool: no argument" "build_tools_get_clang_tidy()" SAYS "${out_first}")
refused("tool: no <out>" "build_tools_get_clang_tidy(REQUESTED sh GENERATOR Ninja OPTION_NAME ${option})" SAYS "${out_first}")
refused("tool: an empty <out>" "build_tools_get_clang_tidy(\"\" REQUESTED sh GENERATOR Ninja OPTION_NAME ${option})"
    SAYS "${out_first}")
set(quoted "with the value and the generator quoted, so that an empty one is a value")
refused("tool: an argument that it does not know"
    "build_tools_get_clang_tidy(tool REQUESTED sh GENERATOR Ninja OPTION_NAME ${option} EXTRA)"
    SAYS "build_tools_get_clang_tidy: unknown argument 'EXTRA'; the call is ${tool_form}, ${quoted}")
refused("tool: an unquoted empty value"
    "build_tools_get_clang_tidy(tool REQUESTED \${EMPTY} GENERATOR Ninja OPTION_NAME ${option})"
    SAYS "build_tools_get_clang_tidy: REQUESTED has no value; the call is ${tool_form}, ${quoted}")
refused("tool: no REQUESTED" "build_tools_get_clang_tidy(tool GENERATOR Ninja OPTION_NAME ${option})"
    SAYS "build_tools_get_clang_tidy: needs REQUESTED; the call is ${tool_form}, ${quoted}")
refused("tool: no GENERATOR" "build_tools_get_clang_tidy(tool REQUESTED sh OPTION_NAME ${option})"
    SAYS "build_tools_get_clang_tidy: needs GENERATOR; the call is ${tool_form}, ${quoted}")
string(CONCAT needs_option "build_tools_get_clang_tidy: needs OPTION_NAME <name>, the name of the project's option that holds the "
                           "tool, so that a refusal can name it: ${tool_form}")
refused("tool: no OPTION_NAME" "build_tools_get_clang_tidy(tool REQUESTED sh GENERATOR Ninja)" SAYS "${needs_option}")
refused("tool: an empty OPTION_NAME" "build_tools_get_clang_tidy(tool REQUESTED sh GENERATOR Ninja OPTION_NAME \"\")"
    SAYS "${needs_option}")

# ── the encoding ─────────────────────────────────────────────────────────────
_build_tools_clang_tidy_encode(got [=[a\b[c]d;e]=])
expect_equal("encode: one value" "${got}" "a<backslash>b<lbracket>c<rbracket>d<semicolon>e")
_build_tools_clang_tidy_encode(got [=[/r[/a.cpp;/r[/b\.cpp;/s]/c.cpp]=] ITEMS)
expect_equal("encode: a list keeps its ;" "${got}" "/r<lbracket>/a.cpp;/r<lbracket>/b<backslash>.cpp;/s<rbracket>/c.cpp")
list(LENGTH got items)
expect_equal("encode: a list's items, each one item" "${items}" "3")
_build_tools_clang_tidy_decode(got "a<backslash>b<lbracket>c<rbracket>d<semicolon>e")
expect_equal("decode" "${got}" [=[a\b[c]d;e]=])
# Each bracket argument, read back by CMake, is the text that it was made from.
foreach(text IN ITEMS "plain" "x]" "]" "a]=]b" "]=" "[[" "a;b" "a<lbracket>b<rbracket>")
    _build_tools_clang_tidy_bracket(bracket "${text}")
    cmake_language(EVAL CODE "set(read ${bracket})")
    _build_tools_clang_tidy_decode(want "${text}")
    expect_equal("bracket: '${text}' as ${bracket}" "${read}" "${want}")
endforeach()

# ── the SDK ──────────────────────────────────────────────────────────────────
# stub_xcrun(<mode> <dir-out>): a stand-in xcrun in a directory of its own, which a case makes the whole PATH, so that each way the
# real one can answer is tried on every host. prints answers with a path; fails prints a path and exits 1, so that output left by a
# failure is not taken for an answer; silent exits 0 and prints nothing; absent is an empty directory, not an empty PATH, which would
# mean the C library's default and find the real one.
function(stub_xcrun mode dir_out)
    set(dir "${scratch}/xcrun_${mode}")
    file(MAKE_DIRECTORY "${dir}")
    if(mode STREQUAL "prints")
        file(WRITE "${dir}/xcrun" "#!/bin/sh\necho /the/stub/sdk\n")
    elseif(mode STREQUAL "fails")
        file(WRITE "${dir}/xcrun" "#!/bin/sh\necho /partial/sdk\nexit 1\n")
    elseif(mode STREQUAL "silent")
        file(WRITE "${dir}/xcrun" "#!/bin/sh\nexit 0\n")
    endif()
    if(EXISTS "${dir}/xcrun")
        file(CHMOD "${dir}/xcrun" PERMISSIONS OWNER_READ OWNER_WRITE OWNER_EXECUTE)
    endif()
    set(${dir_out} "${dir}" PARENT_SCOPE)
endfunction()

# sdk(<label> <apple> <sysroot> <want> <problem>): the SDK is <want>, and the problem holds <problem>, or is empty where it is.
function(sdk label apple sysroot want problem_text)
    set(got "the value before the call")
    set(problem "the value before the call")
    _build_tools_clang_tidy_sdk(got problem "${apple}" "${sysroot}")
    expect_equal("sdk: ${label}" "${got}" "${want}")
    count_case()
    if("${problem_text}" STREQUAL "")
        if(NOT "${problem}" STREQUAL "")
            fail("sdk: ${label}" "a problem: ${problem}")
        endif()
    else()
        string(FIND "${problem}" "${problem_text}" at)
        if(at EQUAL -1)
            fail("sdk: ${label}" "the problem '${problem}' lacks '${problem_text}'")
        endif()
    endif()
endfunction()

sdk("not Apple" FALSE "" "" "")
sdk("not Apple, with a sysroot" FALSE "/some/sdk" "" "")
sdk("Apple with a sysroot, which the compile commands name" TRUE "/some/sdk" "" "")
set(path_before "$ENV{PATH}")
stub_xcrun(prints dir)
set(ENV{PATH} "${dir}")
sdk("Apple with no sysroot, and xcrun answers" TRUE "" "/the/stub/sdk" "")
set(ENV{PATH} "${path_before}")
string(CONCAT no_sdk "xcrun --show-sdk-path names no SDK, and a clang-tidy that is not Apple's needs one on this host to find the "
                     "headers of the system. Install the Command Line Tools, or set CMAKE_OSX_SYSROOT to an SDK")
foreach(mode IN ITEMS absent fails silent)
    stub_xcrun(${mode} dir)
    set(ENV{PATH} "${dir}")
    sdk("Apple with no sysroot, and xcrun ${mode}" TRUE "" "" "${no_sdk}")
    set(ENV{PATH} "${path_before}")
endforeach()
if(CMAKE_HOST_APPLE)
    # The real one, on the host that has it.
    execute_process(COMMAND xcrun --show-sdk-path OUTPUT_VARIABLE oracle OUTPUT_STRIP_TRAILING_WHITESPACE)
    sdk("Apple with no sysroot, and the real xcrun" TRUE "" "${oracle}" "")
    count_case()
    if(NOT IS_DIRECTORY "${oracle}")
        fail("sdk: Apple with no sysroot, and the real xcrun" "'${oracle}' is not a directory")
    endif()
endif()

# ── a unit's arguments ───────────────────────────────────────────────────────
# Their order is the contract: the gate's own, the root's .clang-tidy first, then the SDK, which clang-tidy puts before the compile
# command's own arguments, then the caller's.
set(gate "--config-file=/r/.clang-tidy;--warnings-as-errors=*;--extra-arg=-Wno-error=deprecated-declarations")
set(sysroot "--extra-arg-before=-isysroot;--extra-arg-before=/the/sdk")
_build_tools_clang_tidy_args(got "/r" "" "")
expect_equal("args: none" "${got}" "${gate}")
_build_tools_clang_tidy_args(got "/r" "" "--first;--second=2")
expect_equal("args: the caller's" "${got}" "${gate};--first;--second=2")
_build_tools_clang_tidy_args(got "/r" "/the/sdk" "")
expect_equal("args: an SDK" "${got}" "${gate};${sysroot}")
_build_tools_clang_tidy_args(got "/r" "/the/sdk" "--first;--extra-arg=-isysroot;--extra-arg=/mine")
expect_equal("args: an SDK and the caller's, which come last" "${got}"
    "${gate};${sysroot};--first;--extra-arg=-isysroot;--extra-arg=/mine")
_build_tools_clang_tidy_args(got "/x/../r/" "" "")
expect_equal("args: a root with a dot-dot segment and a separator at its end" "${got}" "${gate}")
_build_tools_clang_tidy_args(got "/r" "" ";--first;;")
expect_equal("args: the caller's empty items" "${got}" "${gate};--first")
_build_tools_clang_tidy_args(got "/r<lbracket>" "/s<lbracket>" "--first")
expect_equal("args: an encoded root and SDK" "${got}"
    "--config-file=/r<lbracket>/.clang-tidy;--warnings-as-errors=*;--extra-arg=-Wno-error=deprecated-declarations;--extra-arg-before=-isysroot;--extra-arg-before=/s<lbracket>;--first")

# ── a unit's test name ───────────────────────────────────────────────────────
_build_tools_clang_tidy_test_name(got "/r" "/r/src/net/auth.cpp")
expect_equal("test name: a library's source" "${got}" "clang_tidy_src_net_auth")
_build_tools_clang_tidy_test_name(got "/r" "/r/tests/examples/client/client_example.cpp")
expect_equal("test name: a nested directory" "${got}" "clang_tidy_tests_examples_client_client_example")
_build_tools_clang_tidy_test_name(got "/r" "/r/tests/unit/test_signature.cxx")
expect_equal("test name: a test's source" "${got}" "clang_tidy_tests_unit_test_signature")
_build_tools_clang_tidy_test_name(got "/r/" "/r/src/./net/auth.cpp")
expect_equal("test name: a separator at the root's end and a dot segment" "${got}" "clang_tidy_src_net_auth")
_build_tools_clang_tidy_test_name(got "/x/../r/." "/r/src/net/auth.cpp")
expect_equal("test name: a root with a dot-dot and a dot segment" "${got}" "clang_tidy_src_net_auth")
_build_tools_clang_tidy_test_name(got "/r" "/r/tests/a.b.cc")
expect_equal("test name: a dotted file name keeps its dot" "${got}" "clang_tidy_tests_a.b")
_build_tools_clang_tidy_test_name(got "/r" "/r/main.cpp")
expect_equal("test name: a unit at the root" "${got}" "clang_tidy_main")
_build_tools_clang_tidy_test_name(got "/r<lbracket>" "/r<lbracket>/src/x<rbracket>.cpp")
expect_equal("test name: an encoded root and unit" "${got}" "clang_tidy_src_x<rbracket>")
refused("test name: a unit outside the root" [[_build_tools_clang_tidy_test_name(name "/r" "/elsewhere/x.cpp")]]
    SAYS "the clang-tidy unit /elsewhere/x.cpp is not below the root /r")
refused("test name: a unit beside the root under a longer name" [[_build_tools_clang_tidy_test_name(name "/r" "/r2/x.cpp")]]
    SAYS "the clang-tidy unit /r2/x.cpp is not below the root /r")
refused("test name: a unit outside an encoded root"
    [[_build_tools_clang_tidy_test_name(name "/r<lbracket>" "/elsewhere/x<lbracket>.cpp")]]
    SAYS "the clang-tidy unit /elsewhere/x[.cpp is not below the root /r[")

# ── a file's last extension ──────────────────────────────────────────────────
foreach(pair IN ITEMS a.cpp:cpp /d/a.b.CPP:CPP /d/a:: /d.x/a:: /d/a.:: /d/.cpp:cpp /d/a.c++:c++)
    string(REGEX MATCH "^[^:]*" path "${pair}")
    string(REGEX REPLACE "^[^:]*:" "" want "${pair}")
    string(REGEX REPLACE ":$" "" want "${want}")
    _build_tools_clang_tidy_extension(got "${path}")
    expect_equal("extension: ${path}" "${got}" "${want}")
endforeach()

# ── the selection ────────────────────────────────────────────────────────────
# The extensions that the call passes where CMake 4 makes CMAKE_CXX_SOURCE_FILE_EXTENSIONS, its list less m, mm and M, and no
# reserved name, unless a case sets its own.
set(cxx_extensions "C;c++;cc;cpp;cxx;mpp;CPP;ixx;cppm;ccm;cxxm;c++m")
set(select_extensions "${cxx_extensions}")
set(select_reserved "")

# expect_units(<label> <root> <build> <candidates> <exclude> <want>): the units are <want> and there is no problem.
function(expect_units label root build candidates exclude want)
    set(got "the value before the call")
    set(problem "the value before the call")
    _build_tools_clang_tidy_select(got problem "${root}" "${build}" "${candidates}" "${exclude}" "${select_extensions}"
                                   "${select_reserved}")
    count_case()
    if(NOT "${problem}" STREQUAL "")
        fail("select: ${label}" "refused: ${problem}")
    elseif(NOT "${got}" STREQUAL "${want}")
        fail("select: ${label}" "'${got}', want '${want}'")
    endif()
endfunction()

# expect_problem(<label> <root> <build> <candidates> <exclude> <text>...): no unit, and a problem that holds each <text>.
function(expect_problem label root build candidates exclude)
    set(got "the value before the call")
    set(problem "")
    _build_tools_clang_tidy_select(got problem "${root}" "${build}" "${candidates}" "${exclude}" "${select_extensions}"
                                   "${select_reserved}")
    count_case()
    if("${problem}" STREQUAL "")
        fail("select: ${label}" "no problem, and the units were '${got}'")
        return()
    endif()
    if(NOT "${got}" STREQUAL "")
        fail("select: ${label}" "the units '${got}' came with the problem")
    endif()
    foreach(text IN LISTS ARGN)
        string(FIND "${problem}" "${text}" at)
        if(at EQUAL -1)
            fail("select: ${label}" "the problem '${problem}' lacks '${text}'")
        endif()
    endforeach()
endfunction()

set(tree /repo/build/tree)
expect_units("extensions: each of CMake's for C++ is a unit, with case; headers, C, Objective-C and build files are not" /repo
    ${tree}
    "/repo/tests/a.cpp;/repo/tests/b.cc;/repo/tests/c.cxx;/repo/tests/d.hpp;/repo/tests/e.inl;/repo/tests/f.c;/repo/tests/CMakeLists.txt;/repo/tests/g.c++;/repo/tests/h.CPP;/repo/tests/i.C;/repo/tests/j.cppm;/repo/tests/k.Cpp;/repo/tests/l.CC;/repo/tests/m.mm;/repo/tests/n.m;/repo/tests/o.M;/repo/tests/p.h;/repo/tests/q.cpp.in;/repo/tests/r.ixx"
    "" "/repo/tests/a.cpp;/repo/tests/b.cc;/repo/tests/c.cxx;/repo/tests/g.c++;/repo/tests/h.CPP;/repo/tests/i.C;/repo/tests/j.cppm;/repo/tests/r.ixx")
set(select_extensions cpp)
expect_units("extensions: only those passed" /repo ${tree} "/repo/tests/a.cpp;/repo/tests/b.cc;/repo/tests/c.CPP" ""
    "/repo/tests/a.cpp")
set(select_extensions "")
expect_problem("extensions: none" /repo ${tree} "/repo/tests/a.cpp" ""
    "the unit filter needs the extensions of the units, and was given none")
set(select_extensions "${cxx_extensions}")
expect_units("root: a path outside it, or beside it under a longer name, is not below it" /repo ${tree}
    "/repo/tests/a.cpp;/other/x.cpp;/repo2/x.cpp;/repo.cpp" "" "/repo/tests/a.cpp")
expect_units("root: a separator at its end changes nothing" /repo/ ${tree} "/repo/tests/a.cpp" "" "/repo/tests/a.cpp")
expect_units("build tree: what is generated below it is not a unit, what is below a longer-named tree is" /repo ${tree}
    "/repo/build/tree/gen/g.cpp;/repo/build/tree2/h.cpp;/repo/tests/a.cpp" "" "/repo/build/tree2/h.cpp;/repo/tests/a.cpp")
expect_units("build tree: one outside the root drops nothing of the root's" /repo /elsewhere/tree
    "/repo/tests/a.cpp;/elsewhere/tree/g.cpp" "" "/repo/tests/a.cpp")
expect_units("_deps: a dependency below any _deps below the root is not a unit, this tree's or another's" /repo ${tree}
    "/repo/tests/a.cpp;/repo/build/other/_deps/dep-src/src/s.cpp;/repo/third/_deps/y.cpp;/repo/_deps/z.cpp" ""
    "/repo/tests/a.cpp")
expect_units("_deps: a name that only holds _deps is a unit" /repo ${tree}
    "/repo/tests/my_deps/a.cpp;/repo/tests/_deps_b.cpp;/repo/tests/deps/c.cpp" ""
    "/repo/tests/_deps_b.cpp;/repo/tests/deps/c.cpp;/repo/tests/my_deps/a.cpp")
expect_units("_deps: a root that is itself below a _deps is not held against its own sources" /work/_deps/proj
    /work/_deps/proj/build "/work/_deps/proj/tests/a.cpp" "" "/work/_deps/proj/tests/a.cpp")
expect_units("paths: dot segments and doubled separators are the file that they name" /repo ${tree}
    "/repo/tests/../tests/a.cpp;/repo/./tests/b.cpp;/repo//tests//c.cpp" ""
    "/repo/tests/a.cpp;/repo/tests/b.cpp;/repo/tests/c.cpp")
expect_units("order: sorted, and each unit once" /repo ${tree}
    "/repo/tests/b.cpp;/repo/tests/a.cpp;/repo/tests/b.cpp;/repo/examples/c.cpp" ""
    "/repo/examples/c.cpp;/repo/tests/a.cpp;/repo/tests/b.cpp")
expect_units("names: a dotted file name keeps its dot, so a.b.cpp and a.cpp are two tests" /repo ${tree}
    "/repo/tests/a.b.cpp;/repo/tests/a.cpp" "" "/repo/tests/a.b.cpp;/repo/tests/a.cpp")
expect_units("names: two directories with files of one name are two tests, since a unit is named by its path" /repo ${tree}
    "/repo/tests/a.cpp;/repo/examples/a.cpp" "" "/repo/examples/a.cpp;/repo/tests/a.cpp")
string(CONCAT no_unit_causes "a gate over no file passes on nothing. Where the candidates are a compile database's, a unity build "
                             "gives the batches that it compiles in place of their sources (configure with CMAKE_UNITY_BUILD off), "
                             "and a target made before CMAKE_EXPORT_COMPILE_COMMANDS is set gives none (set it ON before the first "
                             "target of the root CMakeLists.txt)")
set(shown_extensions ".C, .c++, .cc, .cpp, .cxx, .mpp, .CPP, .ixx, .cppm, .ccm, .cxxm, .c++m")
expect_problem("none: no candidate at all" /repo ${tree} "" ""
    "found no C++ source under /repo among 0 candidate(s), a file with an extension of ${shown_extensions} outside the build tree"
    "${no_unit_causes}")
expect_problem("none: no candidate is a unit" /repo ${tree} "/repo/tests/a.hpp;/other/b.cpp;/repo/build/tree/c.cpp" ""
    "found no C++ source under /repo among 3 candidate(s)" "${no_unit_causes}")
expect_problem("arguments: no root" "" ${tree} "/repo/tests/a.cpp" "" "needs a root and a build tree")
expect_problem("arguments: no build tree" /repo "" "/repo/tests/a.cpp" "" "needs a root and a build tree")

# One list with every kind of candidate: C++ sources in the three common spellings of the extension; one listed twice, and one
# listed again by a path that normalises to it; a header and a template body; a C file; a dependency's sources below a _deps, in the
# build tree and not; a directory whose name only holds _deps; two fixture directories that the call leaves out; a directory beside
# the root that only shares its spelling; and a file elsewhere.
set(candidates
    "/r/tests/unit/test_y.cpp"
    "/r/src/net/types.cpp"
    "/r/src/net/auth.cpp"
    "/r/src/net/auth.cpp"
    "/r/src/./net/../net/types.cpp"
    "/r/tests/examples/client/e.cc"
    "/r/tests/unit/test_x.cxx"
    "/r/include/lib/common/types.hpp"
    "/r/src/lib/common/client.inl"
    "/r/src/legacy.c"
    "/r/build/debug/_deps/x-src/x.cpp"
    "/r/third_party/_deps/y.cpp"
    "/r/src/my_deps/a.cpp"
    "/r/tests/tidy/canaries/canary.cpp"
    "/r/tests/sanitize/canaries/canary_asan.cpp"
    "/r2/src/elsewhere.cpp"
    "/elsewhere/x.cpp")
set(fixtures "tests/tidy/canaries;tests/sanitize/canaries")
set(want "/r/src/my_deps/a.cpp;/r/src/net/auth.cpp;/r/src/net/types.cpp;/r/tests/examples/client/e.cc;/r/tests/unit/test_x.cxx;/r/tests/unit/test_y.cpp")
expect_units("every kind: sources below the root, sorted, each once, less the excluded fixtures" /r /r/build/debug
    "${candidates}" "${fixtures}" "${want}")
expect_units("every kind: the same below a root with a separator at its end" /r/ /r/build/debug "${candidates}" "${fixtures}"
    "${want}")
expect_units("every kind: the same below a root with a dot-dot and a dot segment" /x/../r/. /r/build/debug "${candidates}"
    "${fixtures}" "${want}")
expect_problem("none: no candidate at all, with fixtures excluded" /r /r/build "" "${fixtures}"
    "found no C++ source under /r among 0 candidate(s)")
expect_problem("none: only a header, an excluded fixture and a file elsewhere" /r /r/build
    "/r/include/a.hpp;/r/tests/tidy/canaries/canary.cpp;/elsewhere/x.cpp" "${fixtures}"
    "found no C++ source under /r among 3 candidate(s)")

# Two units of one name, and the way out: a unit at the root cannot be left out, so it is moved or renamed.
expect_problem("two units of one name: a_b/c.cpp and a/b_c.cpp" /r /r/build "/r/a_b/c.cpp;/r/a/b_c.cpp" ""
    "/r/a/b_c.cpp and /r/a_b/c.cpp would both be the test clang_tidy_a_b_c: rename one of the files, or leave its directory out with EXCLUDE")
expect_problem("two units of one name: one name, two extensions, below the root" /r /r/build "/r/tests/a.cpp;/r/tests/a.cc" ""
    "/r/tests/a.cc and /r/tests/a.cpp would both be the test clang_tidy_tests_a: rename one of the files")
expect_problem("two units of one name: both at the root" /r /r/build "/r/a.cpp;/r/a.cc" ""
    "/r/a.cc and /r/a.cpp would both be the test clang_tidy_a: move or rename one of the files, since EXCLUDE cannot leave out the root")
expect_problem("two units of one name: one at the root" /r /r/build "/r/a_b.cpp;/r/a/b.cpp" ""
    "/r/a/b.cpp and /r/a_b.cpp would both be the test clang_tidy_a_b: move or rename one of the files, or leave the directory of /r/a/b.cpp out with EXCLUDE")

# The directories that the call leaves out: a unit below one is left out, one below a directory whose name only begins with it is
# not, and the directory is the same written relative, absolute, or with a dot segment and a separator at its end.
set(fixture_candidates "/r/tests/fixtures/bad.cpp;/r/tests/fixtures/deeper/worse.cpp;/r/tests/fixtures2/good.cpp;/r/tests/good.cpp")
foreach(exclude IN ITEMS tests/fixtures /r/tests/fixtures tests/./fixtures/)
    expect_units("EXCLUDE ${exclude}: a directory with units" /r /r/build "${fixture_candidates}" "${exclude}"
        "/r/tests/fixtures2/good.cpp;/r/tests/good.cpp")
endforeach()
foreach(exclude IN ITEMS ../elsewhere /elsewhere . /r/)
    expect_problem("EXCLUDE ${exclude}: not below the root" /r /r/build "${fixture_candidates}" "${exclude}"
        "EXCLUDE '${exclude}' is not a directory below the root /r")
endforeach()

# A unit whose test would have the name of one of the gate's six tests, at the root and below it.
foreach(entry IN ITEMS units.cpp:clang_tidy_units:root version.cc:clang_tidy_version:root checks.cxx:clang_tidy_checks:root
                       canary/source.cpp:clang_tidy_canary_source:below canary_own/header.cpp:clang_tidy_canary_own_header:below
                       canary_dependency_header.cpp:clang_tidy_canary_dependency_header:root)
    string(REPLACE ":" ";" entry "${entry}")
    list(GET entry 0 unit)
    list(GET entry 1 name)
    list(GET entry 2 where)
    set(remedy "rename the file, or leave its directory out with EXCLUDE")
    if(where STREQUAL "root")
        set(remedy "move or rename the file, since EXCLUDE cannot leave out the root")
    endif()
    expect_problem("a unit named as the gate's ${name}" /r /r/build "/r/src/a.cpp;/r/${unit}" ""
        "/r/${unit} would be the test ${name}, which the gate registers for itself: ${remedy}")
endforeach()
# A unit whose test would begin as the canaries' do, below the root and at it.
expect_problem("a unit named as a canary" /r /r/build "/r/src/a.cpp;/r/canary/other.cpp" ""
    "/r/canary/other.cpp would be the test clang_tidy_canary_other, and the gate keeps the names that begin with clang_tidy_canary_ for its canaries: rename the file, or leave its directory out with EXCLUDE")
expect_problem("a unit at the root named as a canary" /r /r/build "/r/canary_x.cpp" ""
    "/r/canary_x.cpp would be the test clang_tidy_canary_x, and the gate keeps the names" "move or rename the file")
# A unit whose test would begin as the gate's later fixed tests do, below the root and at it.
expect_problem("a unit named as a later fixed test of the gate" /r /r/build "/r/src/a.cpp;/r/gate/other.cpp" ""
    "/r/gate/other.cpp would be the test clang_tidy_gate_other, and the gate keeps the names that begin with clang_tidy_gate_ for the fixed tests that its later releases add: rename the file, or leave its directory out with EXCLUDE")
expect_problem("a unit at the root named as a later fixed test of the gate" /r /r/build "/r/src/a.cpp;/r/gate_x.cpp" ""
    "/r/gate_x.cpp would be the test clang_tidy_gate_x, and the gate keeps the names that begin with clang_tidy_gate_" "move or rename the file")
expect_units("names that only begin like the gate's are units" /r /r/build
    "/r/units/a.cpp;/r/canaries/other.cpp;/r/canary.cpp;/r/gates/b.cpp;/r/gate.cpp" ""
    "/r/canaries/other.cpp;/r/canary.cpp;/r/gate.cpp;/r/gates/b.cpp;/r/units/a.cpp")
# A unit whose test the project reserves, below the root and at it, and one whose name only begins like a reserved one.
set(select_reserved "clang_tidy_tests_own;clang_tidy_mine")
expect_problem("a unit named as a reserved test" /r /r/build "/r/src/a.cpp;/r/tests/own.cpp" ""
    "/r/tests/own.cpp would be the test clang_tidy_tests_own, which the project registers for itself, as RESERVE says: rename the file, or leave its directory out with EXCLUDE")
expect_problem("a unit at the root named as a reserved test" /r /r/build "/r/src/a.cpp;/r/mine.cpp" ""
    "/r/mine.cpp would be the test clang_tidy_mine, which the project registers for itself" "move or rename the file")
expect_units("names that only begin like a reserved one are units" /r /r/build "/r/tests/own2.cpp;/r/mine/a.cpp" ""
    "/r/mine/a.cpp;/r/tests/own2.cpp")
set(select_reserved "")

# Paths that hold a character that a list gives a meaning to, encoded: each is one item, and a problem names them encoded.
expect_units("brackets: a root that opens a bracket, whose units are two" "/r<lbracket>" "/r<lbracket>/build"
    "/r<lbracket>/a.cpp;/r<lbracket>/b.cpp" "" "/r<lbracket>/a.cpp;/r<lbracket>/b.cpp")
expect_units("brackets: a ], a \\ and a ; in a unit's path, and a directory of EXCLUDE that opens a bracket" /r /r/build
    "/r/x<rbracket>/c.cpp;/r/y<backslash>z/d.cpp;/r/s<semicolon>t/e.cpp;/r/f<lbracket>/g.cpp;/r/h.cpp" "/r/f<lbracket>"
    "/r/h.cpp;/r/s<semicolon>t/e.cpp;/r/x<rbracket>/c.cpp;/r/y<backslash>z/d.cpp")
expect_problem("brackets: two units of one name below a root that opens a bracket" "/r<lbracket>" "/r<lbracket>/build"
    "/r<lbracket>/t/a.cpp;/r<lbracket>/t/a.cc" ""
    "/r<lbracket>/t/a.cc and /r<lbracket>/t/a.cpp would both be the test clang_tidy_t_a")

# ── the call ─────────────────────────────────────────────────────────────────
# A script is the top level of its call, and runs in call_root, which holds the directories that EXCLUDE names, a file, and files
# called sh and bin/sh that are programs, so that a TOOL of those names is refused for being relative alone.
set(call_root "${scratch}/call_root")
file(MAKE_DIRECTORY "${call_root}/tests/fixtures" "${call_root}/tests/more")
file(WRITE "${call_root}/tests/a_file" "")
foreach(program IN ITEMS sh bin/sh)
    file(WRITE "${call_root}/${program}" "#!/bin/sh\nexit 0\n")
    file(CHMOD "${call_root}/${program}" PERMISSIONS OWNER_READ OWNER_WRITE OWNER_EXECUTE)
endforeach()
string(CONCAT form "build_tools_add_clang_tidy_tests(TOOL <path> MAJOR <n> OWN_HEADER_DIR <dir> [ARGS <arg>...] "
                   "[EXCLUDE <dir>...] [RESERVE <name>...] [ARGS_OUT <var>])")
set(at "build_tools_add_clang_tidy_tests:")
set(off [[TOOL "" MAJOR 23 OWN_HEADER_DIR my]])
# What a configure has where its top level enables testing and CXX, with the extensions that CMake 4 gives CXX beside C.
string(CONCAT enabled "set(CMAKE_TESTING_ENABLED 1)\n"
                      "set(CMAKE_CXX_SOURCE_FILE_EXTENSIONS C M c++ cc cpp cxx mm mpp CPP ixx cppm ccm cxxm c++m)\n")
set(with_tool "TOOL \"${CMAKE_COMMAND}\" MAJOR 23 OWN_HEADER_DIR my")

refused("call: an argument that it does not know" "build_tools_add_clang_tidy_tests(${off} EXTRA)" IN "${call_root}"
    SAYS "${at} unknown argument 'EXTRA'; the call is ${form}")
refused("call: no TOOL" "build_tools_add_clang_tidy_tests(MAJOR 23 OWN_HEADER_DIR my)" IN "${call_root}"
    SAYS "${at} needs TOOL <path>" "quoted, so that an empty one, which registers nothing, is a value: ${form}")
refused("call: an unquoted empty TOOL" "build_tools_add_clang_tidy_tests(TOOL \${EMPTY} MAJOR 23 OWN_HEADER_DIR my)"
    IN "${call_root}"
    SAYS "${at} TOOL has no value; the call is ${form}, with the tool quoted, so that an empty one, which registers nothing, is a value")
refused("call: no MAJOR" [[build_tools_add_clang_tidy_tests(TOOL "" OWN_HEADER_DIR my)]] IN "${call_root}"
    SAYS "${at} needs MAJOR <n>, the LLVM major that clang_tidy_version holds the tool to: ${form}")
refused("call: an empty MAJOR" [[build_tools_add_clang_tidy_tests(TOOL "" MAJOR "" OWN_HEADER_DIR my)]] IN "${call_root}"
    SAYS "${at} needs MAJOR <n>")
foreach(major IN ITEMS 23.1 x 0 023 -23)
    refused("call: MAJOR ${major}" "build_tools_add_clang_tidy_tests(TOOL \"\" MAJOR ${major} OWN_HEADER_DIR my)" IN "${call_root}"
        SAYS "${at} MAJOR is '${major}', and it is an LLVM major, a whole number such as 23: ${form}")
endforeach()
refused("call: no OWN_HEADER_DIR" [[build_tools_add_clang_tidy_tests(TOOL "" MAJOR 23)]] IN "${call_root}"
    SAYS "${at} needs OWN_HEADER_DIR <dir>, the directory below include/ that holds the project's headers")
refused("call: an empty OWN_HEADER_DIR" [[build_tools_add_clang_tidy_tests(TOOL "" MAJOR 23 OWN_HEADER_DIR "")]]
    IN "${call_root}" SAYS "${at} needs OWN_HEADER_DIR <dir>")
# Each value goes to the script in a bracket argument, so that a backslash in it is no escape.
foreach(own IN ITEMS /abs abs/ /abs/ .. ../my my/.. my/../other ./my my/. my//sub [[my\sub]] "my\;sub")
    string(REPLACE "\\;" ";" shown "${own}")
    refused("call: OWN_HEADER_DIR ${shown}" "build_tools_add_clang_tidy_tests(TOOL \"\" MAJOR 23 OWN_HEADER_DIR [==[${shown}]==])"
        IN "${call_root}" SAYS "${at} OWN_HEADER_DIR is '${shown}', which is no directory below include/" "${form}")
endforeach()
refused("call: EXCLUDE with no directory" "build_tools_add_clang_tidy_tests(${off} EXCLUDE)" IN "${call_root}"
    SAYS "${at} EXCLUDE has no value; the call is ${form}")
foreach(exclude IN ITEMS [["" tests/fixtures]] [[tests/fixtures ""]] [[""]])
    refused("call: EXCLUDE ${exclude}" "build_tools_add_clang_tidy_tests(${off} EXCLUDE ${exclude})" IN "${call_root}"
        SAYS "${at} EXCLUDE holds an empty directory, which would be the root: ${form}")
endforeach()
refused("call: EXCLUDE of a directory with a ;" "build_tools_add_clang_tidy_tests(${off} EXCLUDE tests/fixtures \"tests/a;b\")"
    IN "${call_root}"
    SAYS "${at} EXCLUDE tests/a;b holds a ;, and clang_tidy_units is given the directories of EXCLUDE as one list" "${form}")
foreach(exclude IN ITEMS ../elsewhere . "${call_root}")
    refused("call: EXCLUDE ${exclude}" "build_tools_add_clang_tidy_tests(${off} EXCLUDE \"${exclude}\")" IN "${call_root}"
        SAYS "${at} EXCLUDE '${exclude}' is not a directory below the root ${call_root}" "${form}")
endforeach()
refused("call: EXCLUDE of a directory that is not there" "build_tools_add_clang_tidy_tests(${off} EXCLUDE tests/fixtures tests/none)"
    IN "${call_root}" SAYS "${at} EXCLUDE tests/none: ${call_root}/tests/none is not a directory" "each must exist: ${form}")
refused("call: EXCLUDE of a file" "build_tools_add_clang_tidy_tests(${off} EXCLUDE tests/a_file)" IN "${call_root}"
    SAYS "${at} EXCLUDE tests/a_file: ${call_root}/tests/a_file is not a directory")
refused("call: RESERVE with no name" "build_tools_add_clang_tidy_tests(${off} RESERVE)" IN "${call_root}"
    SAYS "${at} RESERVE has no value; the call is ${form}")
foreach(reserve IN ITEMS [[""]] [["" clang_tidy_mine]] [[clang_tidy_mine ""]])
    refused("call: RESERVE ${reserve}" "build_tools_add_clang_tidy_tests(${off} RESERVE ${reserve})" IN "${call_root}"
        SAYS "${at} RESERVE holds an empty name, which no test has: ${form}")
endforeach()
foreach(name IN ITEMS mine clang_tidy_ Clang_tidy_mine my_clang_tidy_x)
    refused("call: RESERVE ${name}" "build_tools_add_clang_tidy_tests(${off} RESERVE clang_tidy_ok ${name})" IN "${call_root}"
        SAYS "${at} RESERVE ${name} does not begin with clang_tidy_, as a unit's test does, so no unit could take it" "${form}")
endforeach()
# A name of RESERVE that is the gate's: each of its six tests, and the names that it keeps for its canaries and for the fixed tests
# that its later releases add, each prefix alone among them.
set(reserve_tail "RESERVE names the clang_tidy_ tests that the project registers itself, under names that are not the gate's: ${form}")
foreach(name IN ITEMS clang_tidy_units clang_tidy_version clang_tidy_checks clang_tidy_canary_source clang_tidy_canary_own_header
                      clang_tidy_canary_dependency_header)
    refused("call: RESERVE ${name}, a test of the gate's" "build_tools_add_clang_tidy_tests(${off} RESERVE clang_tidy_ok ${name})"
        IN "${call_root}" SAYS "${at} RESERVE ${name} is the gate's, which the gate registers for itself: ${reserve_tail}")
endforeach()
foreach(name IN ITEMS clang_tidy_canary_ clang_tidy_canary_mine)
    refused("call: RESERVE ${name}, a name of the gate's canaries"
        "build_tools_add_clang_tidy_tests(${off} RESERVE ${name} clang_tidy_ok)" IN "${call_root}"
        SAYS "${at} RESERVE ${name} is the gate's, and the gate keeps the names that begin with clang_tidy_canary_ for its canaries: ${reserve_tail}")
endforeach()
foreach(name IN ITEMS clang_tidy_gate_ clang_tidy_gate_mine)
    refused("call: RESERVE ${name}, a name of the gate's later fixed tests"
        "build_tools_add_clang_tidy_tests(${off} RESERVE clang_tidy_ok ${name})" IN "${call_root}"
        SAYS "${at} RESERVE ${name} is the gate's, and the gate keeps the names that begin with clang_tidy_gate_ for the fixed tests that its later releases add: ${reserve_tail}")
endforeach()
refused("call: RESERVE of a name of the gate's that holds a ;, named as it was passed"
    "build_tools_add_clang_tidy_tests(${off} RESERVE clang_tidy_ok \"clang_tidy_gate_a;b\")" IN "${call_root}"
    SAYS "${at} RESERVE clang_tidy_gate_a;b is the gate's, and the gate keeps the names that begin with clang_tidy_gate_" "${form}")
refused("call: ARGS_OUT with no name" "build_tools_add_clang_tidy_tests(${off} ARGS_OUT)" IN "${call_root}"
    SAYS "${at} ARGS_OUT has no value; the call is ${form}")
refused("call: an empty ARGS_OUT" "build_tools_add_clang_tidy_tests(${off} ARGS_OUT \"\")" IN "${call_root}"
    SAYS "${at} ARGS_OUT is empty; it names the variable that gets a unit's arguments: ${form}")
foreach(tool IN ITEMS sh bin/sh "${scratch}" "${scratch}/no_such_tool")
    refused("call: TOOL ${tool}" "build_tools_add_clang_tidy_tests(TOOL \"${tool}\" MAJOR 23 OWN_HEADER_DIR my)" IN "${call_root}"
        SAYS "${at} TOOL is '${tool}', which is not the absolute path of a program" "${form}")
endforeach()
make_not_a_program()
refused("call: TOOL a file that is not a program"
    "build_tools_add_clang_tidy_tests(TOOL \"${not_a_program}\" MAJOR 23 OWN_HEADER_DIR my)" IN "${call_root}"
    SAYS "${at} TOOL is '${not_a_program}', which is not the absolute path of a program" "${form}")
remove_not_a_program()

# With TOOL empty the call registers nothing, and goes on: ARGS with no argument, as an empty list of the project's gives, EXCLUDE of
# directories that are there, relative and absolute, RESERVE, and ARGS_OUT, which it empties over the value that it had. Testing
# and CXX are not enabled: the gate off asks for neither.
accepted("call: TOOL empty, with ARGS of no argument, EXCLUDE of directories that are there and RESERVE"
    "build_tools_add_clang_tidy_tests(${off} ARGS \${EMPTY} EXCLUDE tests/fixtures \"${call_root}/tests/more/\" RESERVE clang_tidy_mine clang_tidy_other)"
    IN "${call_root}")
accepted("call: TOOL empty, with RESERVE of names that only begin like the gate's"
    "build_tools_add_clang_tidy_tests(${off} RESERVE clang_tidy_canary clang_tidy_gate clang_tidy_gates_x clang_tidy_units_x clang_tidy_checks2)"
    IN "${call_root}")
# A function sees its caller's variables: a caller's variable of the name that holds the values of RESERVE adds none to them.
accepted("call: TOOL empty, with RESERVE, where the caller has a variable of the name that holds its values"
    "set(values_RESERVE not_a_test_name)\nbuild_tools_add_clang_tidy_tests(${off} RESERVE clang_tidy_mine)" IN "${call_root}")
string(CONCAT body "set(args_out before)\nbuild_tools_add_clang_tidy_tests(${off} ARGS --first ARGS_OUT args_out)\n"
                   "if(DEFINED args_out)\n    file(WRITE \"\${OUT}/args_out\" \"\${args_out}\")\nendif()")
accepted("call: TOOL empty, with ARGS_OUT" "${body}" IN "${call_root}")
set(got "ARGS_OUT not set")
if(EXISTS "${r_dir}/args_out")
    file(READ "${r_dir}/args_out" got)
endif()
expect_equal("call: TOOL empty empties ARGS_OUT" "${got}" "")

# With a tool, what the configure must have enabled: testing at the top level, which ctest needs to see a test, and CXX, whose
# extensions name the units.
refused("call: a tool, and testing not enabled" "build_tools_add_clang_tidy_tests(${with_tool})" IN "${call_root}"
    SAYS "${at} testing is not enabled at the top level of ${call_root}, so ctest would see none of the gate's tests"
         "call enable_testing(), or include(CTest) with BUILD_TESTING on, in ${call_root}/CMakeLists.txt before this call: ${form}")
string(CONCAT no_cxx "${at} CMAKE_CXX_SOURCE_FILE_EXTENSIONS names no extension of C++ but Objective-C's, so no source can be a "
                     "unit: enable CXX in the project() of ${call_root} before this call: ${form}")
refused("call: a tool, and CXX not enabled" "set(CMAKE_TESTING_ENABLED 1)\nbuild_tools_add_clang_tidy_tests(${with_tool})"
    IN "${call_root}" SAYS "${no_cxx}")
refused("call: a tool, and only Objective-C's extensions"
    "set(CMAKE_TESTING_ENABLED 1)\nset(CMAKE_CXX_SOURCE_FILE_EXTENSIONS m mm M)\nbuild_tools_add_clang_tidy_tests(${with_tool})"
    IN "${call_root}" SAYS "${no_cxx}")
set(semicolon_root "${scratch}/semi;colon")
file(MAKE_DIRECTORY "${semicolon_root}")
refused("call: a tool, in a root that holds a ;" "${enabled}build_tools_add_clang_tidy_tests(${with_tool})" IN "${semicolon_root}"
    SAYS "${at} the root ${semicolon_root} holds a ;, and clang_tidy_units is given the units as one list" "${form}")

# A tool, with a copy of build-tools that has VERSION and modules and no checks: the call names the units check that the copy lacks;
# and with a copy that has all but the outside canary, that canary.
set(bare "${scratch}/bare_copy")
file(COPY "${SOURCE_DIR}/VERSION" "${SOURCE_DIR}/modules" DESTINATION "${bare}")
refused("call: a copy with no units check" "${enabled}build_tools_add_clang_tidy_tests(${with_tool})" IN "${call_root}"
    MODULE "${bare}/modules/build_tools_clang_tidy.cmake"
    SAYS "${at} the copy of build-tools in ${bare}, which this configure included first, has no ${bare}/checks/check_clang_tidy_units.cmake: write the copy with tools/vendor.cmake of build-tools: ${form}")
set(partial "${scratch}/copy_without_the_outside_canary")
file(COPY "${SOURCE_DIR}/VERSION" "${SOURCE_DIR}/modules" "${SOURCE_DIR}/checks" DESTINATION "${partial}")
file(REMOVE "${partial}/checks/clang_tidy_canary/canary_outside.hpp")
refused("call: a copy with no outside canary" "${enabled}build_tools_add_clang_tidy_tests(${with_tool})" IN "${call_root}"
    MODULE "${partial}/modules/build_tools_clang_tidy.cmake"
    SAYS "${at} the copy of build-tools in ${partial}, which this configure included first, has no ${partial}/checks/clang_tidy_canary/canary_outside.hpp")

# An Apple target with no sysroot, on a host whose xcrun names no SDK.
stub_xcrun(absent dir)
string(CONCAT body "${enabled}set(APPLE 1)\nset(CMAKE_OSX_SYSROOT \"\")\nset(ENV{PATH} \"${dir}\")\n"
                   "build_tools_add_clang_tidy_tests(${with_tool})")
refused("call: an Apple target with no sysroot, and no xcrun" "${body}" IN "${call_root}"
    SAYS "${at} ${no_sdk}, which the compile commands then name: ${form}")

# ARGS_OUT, with an argument that a list cannot hold: the root's .clang-tidy in a root that opens a bracket, and an argument of ARGS
# that ends with \ or closes a bracket that it does not open. The refusal comes before the walk of the targets, which a script has
# none of.
set(open_root "${scratch}/open[root")
file(MAKE_DIRECTORY "${open_root}")
refused("call: ARGS_OUT in a root that opens a bracket"
    "${enabled}build_tools_add_clang_tidy_tests(${with_tool} ARGS_OUT args)" IN "${open_root}"
    SAYS "${at} ARGS_OUT cannot hold the argument '--config-file=${open_root}/.clang-tidy' as an item of a list: it holds 1 [ and 0 ]"
         "Leave ARGS_OUT out, or give the root and ARGS paths whose [ and ] are as many: ${form}")
refused("call: ARGS_OUT, and an argument that ends with \\"
    "${enabled}build_tools_add_clang_tidy_tests(${with_tool} ARGS --first [==[--extra-arg=-Ia\\]==] --last ARGS_OUT args)"
    IN "${call_root}" SAYS "${at} ARGS_OUT cannot hold the argument '--extra-arg=-Ia\\' as an item of a list" "${form}")
refused("call: ARGS_OUT, and an argument that closes a bracket that it does not open"
    "${enabled}build_tools_add_clang_tidy_tests(${with_tool} ARGS [==[--extra-arg=-Ia]]==] ARGS_OUT args)"
    IN "${call_root}" SAYS "${at} ARGS_OUT cannot hold the argument '--extra-arg=-Ia]' as an item of a list: it holds 0 [ and 1 ]")

# configure(<dir> [<argument>...]): configures the stub root in <dir> into <dir>/tree, with GENERATOR, the strict flags and the
# arguments. Sets r_rc and r_text.
function(configure dir)
    execute_process(COMMAND "${CMAKE_COMMAND}" -S "${dir}" -B "${dir}/tree" -G "${GENERATOR}" -Werror=author -Werror=deprecated
                            ${ARGN}
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
    set(r_rc "${rc}" PARENT_SCOPE)
    set(r_text "${text}" PARENT_SCOPE)
endfunction()

# expect_configure(<label> <dir> <want> [SAYS <needle>...] [NOT <needle>...] [ARGS <argument>...]): configures the stub root in <dir>,
# and requires <want>, PASS or FAIL, and an output that says each needle of SAYS and none of NOT.
function(expect_configure label dir want)
    cmake_parse_arguments(PARSE_ARGV 3 arg "" "" "SAYS;NOT;ARGS")
    configure("${dir}" ${arg_ARGS})
    count_case()
    if(want STREQUAL "PASS" AND NOT r_rc EQUAL 0)
        fail("${label}" "refused, and it must configure: ${r_text}")
        return()
    elseif(want STREQUAL "FAIL" AND r_rc EQUAL 0)
        fail("${label}" "configured, and it must be refused")
        return()
    endif()
    foreach(needle IN LISTS arg_SAYS)
        string(FIND "${r_text}" "${needle}" found)
        if(found EQUAL -1)
            fail("${label}" "the output does not say '${needle}': ${r_text}")
        endif()
    endforeach()
    foreach(needle IN LISTS arg_NOT)
        string(FIND "${r_text}" "${needle}" found)
        if(NOT found EQUAL -1)
            fail("${label}" "the output says '${needle}', and it must not: ${r_text}")
        endif()
    endforeach()
endfunction()

# A call below the top level is refused with TOOL empty, and with a tool before anything else; the same call at the top level is not.
# A subproject's top level is told to guard its call with if(PROJECT_IS_TOP_LEVEL), and a subdirectory is not.
set(root_lines "cmake_minimum_required(VERSION 4.0)\nproject(stub NONE)\ninclude(\"${module}\")\n")
set(guard "guard the call with if(PROJECT_IS_TOP_LEVEL), as the module's example does")
set(stub "${scratch}/below_in_a_subdirectory")
file(WRITE "${stub}/CMakeLists.txt" "${root_lines}add_subdirectory(sub)\n")
file(WRITE "${stub}/sub/CMakeLists.txt" "build_tools_add_clang_tidy_tests(${off})\n")
expect_configure("call: in a subdirectory, TOOL empty" "${stub}" FAIL
    SAYS "${at} called in ${stub}/sub, below the top level of ${stub}" "${form}" NOT "${guard}")
set(stub "${scratch}/below_in_a_subproject")
file(WRITE "${stub}/CMakeLists.txt" "${root_lines}add_subdirectory(sub)\n")
file(WRITE "${stub}/sub/CMakeLists.txt" "project(sub NONE)\nbuild_tools_add_clang_tidy_tests(${with_tool})\n")
expect_configure("call: in a subproject's top level, with a tool" "${stub}" FAIL
    SAYS "${at} called in ${stub}/sub, the top level of the project sub, which ${stub} adds below its own top level" "${guard}"
         "${form}")
set(stub "${scratch}/at_the_top_level")
file(WRITE "${stub}/CMakeLists.txt" "${root_lines}add_subdirectory(sub)\nbuild_tools_add_clang_tidy_tests(${off})\n")
file(WRITE "${stub}/sub/CMakeLists.txt" "")
expect_configure("call: at the top level, TOOL empty" "${stub}" PASS)

# ── the header's example ─────────────────────────────────────────────────────
# The example is the run of lines that the header indents by five spaces and that ends it, just before the module's first command.
file(READ "${module}" module_text)
count_case()
if(NOT module_text MATCHES "\n((#     [^\n]*\n)+)\n[^#\n]")
    fail("the header's example" "the module's header does not end with one, a run of lines indented by five spaces")
else()
    string(REGEX REPLACE "(^|\n)#     " "\\1" example "${CMAKE_MATCH_1}")
    set(example_dir "${scratch}/example")
    file(COPY "${SOURCE_DIR}/VERSION" "${SOURCE_DIR}/modules" DESTINATION "${example_dir}/cmake/shared")
    file(WRITE "${example_dir}/src/CMakeLists.txt" "")
    file(WRITE "${example_dir}/tests/CMakeLists.txt" "")
    file(MAKE_DIRECTORY "${example_dir}/tests/canaries")
    file(WRITE "${example_dir}/CMakeLists.txt" "cmake_minimum_required(VERSION 4.0)\nproject(example LANGUAGES NONE)\n${example}")
    expect_configure("the header's example, the gate off" "${example_dir}" PASS)
    file(REMOVE_RECURSE "${example_dir}/tree")
    expect_configure("the header's example, MY_CLANG_TIDY=OFF" "${example_dir}" FAIL
        SAYS "MY_CLANG_TIDY=OFF is a false value of CMake, and only an empty MY_CLANG_TIDY turns the gate off"
        ARGS -DMY_CLANG_TIDY=OFF)
    # With a tool, the example's testing is enabled, so the call gets as far as CXX, which this stub, with no language, lacks.
    file(REMOVE_RECURSE "${example_dir}/tree")
    expect_configure("the header's example, a tool" "${example_dir}" FAIL
        SAYS "${at} CMAKE_CXX_SOURCE_FILE_EXTENSIONS names no extension of C++" NOT "testing is not enabled"
        ARGS "-DMY_CLANG_TIDY=${CMAKE_COMMAND}")

    # As a parent's subproject, the example includes no module and makes no call: the parent's tree is the parent's.
    set(parent_dir "${scratch}/parent")
    file(WRITE "${parent_dir}/CMakeLists.txt"
        "cmake_minimum_required(VERSION 4.0)\nproject(parent LANGUAGES NONE)\nadd_subdirectory(\"${example_dir}\" example)\n")
    expect_configure("the header's example as a parent's subproject, MY_CLANG_TIDY=OFF" "${parent_dir}" PASS
        ARGS -DMY_CLANG_TIDY=OFF)
endif()

get_property(cases GLOBAL PROPERTY CASES)
get_property(failures GLOBAL PROPERTY FAILURES)
if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_clang_tidy_module failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_clang_tidy_module: ok (${cases} cases)")
