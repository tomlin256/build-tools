# check_clang_tidy_module.cmake — test_clang_tidy_module: the functions of modules/build_tools_clang_tidy.cmake that need no
# clang-tidy, and the refusals of its two calls.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -DGENERATOR=<generator> -P check_clang_tidy_module.cmake
#
# The functions that give a value are called here, as a configure calls them, and each value is compared as one string, so that the
# order of a list counts as well as what it holds. A FATAL_ERROR ends the process that meets it, so each case that must meet one, and
# each that reads what a call of build_tools_clang_tidy_add_tests set, is a script of its own, written under SCRATCH_DIR and run as a
# child cmake -P that includes SOURCE_DIR's module, as a project does. A refusal's output is read with each run of white space as one
# space, since CMake wraps a long message. Such a script is the top level of the call that it makes, its working directory the root;
# a call below the top level, and the header's example, are stub roots with no language, configured with GENERATOR and the strict
# flags. The file that is not a program is made in a new directory under the host's temporary directory (TMPDIR, else /tmp), and
# removed at the end. None of it needs clang-tidy, a compiler or a network.
#
# What it holds:
#
#   - the tool: an empty value gives an empty tool under any generator, and a command on PATH or a path the program's absolute path
#     under a Makefiles generator and Ninja. Every other value is refused, naming the option and the value and saying to leave it
#     empty: each value that if() reads as false, OFF, FALSE, NO, 0, NOTFOUND and a -NOTFOUND among them, under any generator, since
#     only the empty value is off; a command that no host has, ON and 1, a directory, a file that is not a program, a list, and a
#     command that no host has where the caller has a variable of the name that the search uses; and a tool under Xcode, Visual
#     Studio, Ninja Multi-Config and an empty generator. A call without <out>, REQUESTED, GENERATOR or OPTION_NAME, with a keyword
#     that has no value, or with an argument that it does not know, is refused, naming the call's form;
#   - the SDK: none for a target that is not Apple's or whose sysroot is set, and what xcrun prints for an Apple target with none,
#     from a stand-in xcrun that is the whole PATH and, on an Apple host, from the real one. An xcrun that is not there, that fails
#     after printing a path, or that prints nothing is refused, saying how to name an SDK;
#   - a unit's arguments: the root's .clang-tidy, the gate's two, the SDK and the caller's, in that order, less the caller's empty
#     items, for a root spelt with a dot-dot segment and a separator at its end too;
#   - a unit's test name: its path below the root without its last extension and with / as _, for a root spelt with a separator at its
#     end or with dot segments. A unit outside the root, or beside it under a longer name, is refused;
#   - the selection, over invented paths: the extensions, the root, the build tree, the _deps directories, a path's spelling, the
#     order, two directories with files of one name, the excluded directories, each relative, absolute or spelt with dot segments, and
#     each problem: no root or no build tree, an excluded directory that is not below the root, no unit, a unit named as each of the
#     gate's six tests, and two units of one name, each naming the files;
#   - the call: each refusal of an argument, naming the call's form: one that it does not know, TOOL missing or unquoted and empty,
#     MAJOR missing or not a whole number, OWN_HEADER_DIR missing, empty, absolute or with a dot segment or a separator at an end,
#     EXCLUDE with no directory, an empty one, one outside the root, the root itself, one that is not there and a file, ARGS_OUT with
#     no name, and a TOOL that is not the absolute path of a program; each of those that does not need a tool is refused with TOOL
#     empty. Accepted with TOOL empty: ARGS with no argument, EXCLUDE of directories that are there, and ARGS_OUT, which it empties. A
#     tool with a copy of build-tools that has no units check is refused, naming the file. A call in a subdirectory with TOOL empty,
#     and one in a subproject with a tool, are refused, naming the directory, and the call at the top level is not;
#   - the header's example, the run of indented lines that ends the module's header: as the root CMakeLists.txt of a project after its
#     project(), with directories src, tests and tests/canaries and a copy of build-tools in cmake/shared that is SOURCE_DIR's VERSION
#     and modules, it configures with the gate off and refuses MY_CLANG_TIDY=OFF, naming it; as a parent's subproject it includes no
#     module, and configures with MY_CLANG_TIDY=OFF.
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
# names another. Sets r_rc, its exit status; r_text, its output and error output with each run of white space as one space;
# r_went_on, whether it went on past the body; and r_dir, its own directory, where the body may write what it saw.
function(run_script body)
    cmake_parse_arguments(PARSE_ARGV 1 arg "" "IN;MODULE" "")
    get_property(n GLOBAL PROPERTY SCRIPTS)
    math(EXPR n "${n} + 1")
    set_property(GLOBAL PROPERTY SCRIPTS ${n})
    set(dir "${scratch}/script-${n}")
    set(work "${dir}")
    if(DEFINED arg_IN)
        set(work "${arg_IN}")
    endif()
    set(included "${module}")
    if(DEFINED arg_MODULE)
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
# its refusal says each needle.
function(refused label body)
    cmake_parse_arguments(PARSE_ARGV 2 arg "" "IN;MODULE" "SAYS")
    set(options "")
    foreach(keyword IN ITEMS IN MODULE)
        if(DEFINED arg_${keyword})
            list(APPEND options ${keyword} "${arg_${keyword}}")
        endif()
    endforeach()
    run_script("${body}" ${options})
    count_case()
    if(r_rc EQUAL 0)
        fail("${label}" "passed, want a refusal: ${r_text}")
        return()
    endif()
    if(r_went_on)
        fail("${label}" "the script went on past the call, which must stop it: ${r_text}")
    endif()
    foreach(needle IN LISTS arg_SAYS)
        string(FIND "${r_text}" "${needle}" at)
        if(at EQUAL -1)
            fail("${label}" "the refusal does not say '${needle}': ${r_text}")
        endif()
    endforeach()
endfunction()

# accepted(<label> <body> [IN <dir>]): the script of <body> goes past the body and exits 0.
function(accepted label body)
    cmake_parse_arguments(PARSE_ARGV 2 arg "" "IN" "")
    set(options "")
    if(DEFINED arg_IN)
        set(options IN "${arg_IN}")
    endif()
    run_script("${body}" ${options})
    count_case()
    if(NOT r_rc EQUAL 0 OR NOT r_went_on)
        fail("${label}" "stopped, want it to go on: ${r_text}")
    endif()
    set(r_dir "${r_dir}" PARENT_SCOPE)
endfunction()

# ── the tool ─────────────────────────────────────────────────────────────────
# Each value refused names the option and the value, and says to leave the option empty. A call's own refusals name its form.
set(option STUB_CLANG_TIDY)
set(tool_form "build_tools_clang_tidy_tool(<out> REQUESTED <value> GENERATOR <name> OPTION_NAME <name>)")

# tool(<label> <value> <generator> <want>): the call gives <want>, over a value that <out> had.
function(tool label value generator want)
    set(got "the value before the call")
    build_tools_clang_tidy_tool(got REQUESTED "${value}" GENERATOR "${generator}" OPTION_NAME ${option})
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
    build_tools_clang_tidy_tool(got REQUESTED sh GENERATOR "${generator}" OPTION_NAME ${option})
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
        "build_tools_clang_tidy_tool(tool REQUESTED \"${value}\" GENERATOR \"Ninja Multi-Config\" OPTION_NAME ${option})"
        SAYS "${option}=${value} is a false value of CMake, and only an empty ${option} turns the gate off"
             "Leave ${option} empty for no clang_tidy_ tests")
endforeach()
# A value that names no program: a command that no host has, true values that name none, a directory, and a file that is not a
# program. The file is made in a new directory under the host's temporary directory, the host's own filesystem: a container's bind
# mount of a host's files can answer that any file there may be executed (Docker Desktop's does), though running one is refused.
if(DEFINED ENV{TMPDIR} AND IS_DIRECTORY "$ENV{TMPDIR}")
    set(temp_root "$ENV{TMPDIR}")
else()
    set(temp_root /tmp)
endif()
string(REGEX REPLACE "(.)/+\$" "\\1" temp_root "${temp_root}")
set(temp_dir "${temp_root}/build_tools_clang_tidy_module-${suffix}")
file(MAKE_DIRECTORY "${temp_dir}")
file(REAL_PATH "${temp_dir}" temp_dir)
set(not_a_program "${temp_dir}/not_a_program")
file(WRITE "${not_a_program}" "#!/bin/sh\nexit 0\n")
if(IS_EXECUTABLE "${not_a_program}")
    file(REMOVE_RECURSE "${temp_dir}")
    message(FATAL_ERROR "test_clang_tidy_module: ${not_a_program}, which has no execute permission, reads as a program: its "
                        "filesystem answers that any file may be executed, so the cases of a file that is not a program "
                        "cannot be held there; set TMPDIR to a directory of the host's own filesystem")
endif()
foreach(value IN ITEMS no-such-clang-tidy-of-build-tools ON 1 "${scratch}" "${not_a_program}")
    refused("tool: ${value}"
        "build_tools_clang_tidy_tool(tool REQUESTED \"${value}\" GENERATOR \"Unix Makefiles\" OPTION_NAME ${option})"
        SAYS "${option}=${value} is not a command or a path that this host can run" "or leave ${option} empty")
endforeach()
# find_program does not search where its variable is set already, and a function sees its caller's variables: a caller's variable of
# the name that the search uses stands in for no search.
string(CONCAT body "set(_build_tools_clang_tidy_found \"${CMAKE_COMMAND}\")\n"
                   "build_tools_clang_tidy_tool(tool REQUESTED no-such-clang-tidy-of-build-tools GENERATOR Ninja OPTION_NAME ${option})")
refused("tool: a caller's variable of the name that the search uses" "${body}"
    SAYS "${option}=no-such-clang-tidy-of-build-tools is not a command or a path that this host can run")
# A list is one name to the search, which no program has, and not a list of names of which it takes the first that it finds.
refused("tool: a list whose second item is a command"
    "build_tools_clang_tidy_tool(tool REQUESTED \"OFF;sh\" GENERATOR \"Unix Makefiles\" OPTION_NAME ${option})"
    SAYS "${option}=OFF" "sh is not a command or a path that this host can run" "or leave ${option} empty")
# Xcode and Visual Studio write no database, and Ninja Multi-Config an entry for each configuration.
foreach(generator IN ITEMS "Xcode" "Visual Studio 17 2022" "Ninja Multi-Config" "")
    refused("tool: a tool under the generator '${generator}'"
        "build_tools_clang_tidy_tool(tool REQUESTED sh GENERATOR \"${generator}\" OPTION_NAME ${option})"
        SAYS "${option}=sh needs a generator that writes one entry for each file in compile_commands.json"
             "this tree's is '${generator}'" "or leave ${option} empty")
endforeach()

set(out_first "build_tools_clang_tidy_tool: needs <out> first, the name of the variable that gets the tool: ${tool_form}")
refused("tool: no argument" "build_tools_clang_tidy_tool()" SAYS "${out_first}")
refused("tool: no <out>" "build_tools_clang_tidy_tool(REQUESTED sh GENERATOR Ninja OPTION_NAME ${option})" SAYS "${out_first}")
refused("tool: an empty <out>" "build_tools_clang_tidy_tool(\"\" REQUESTED sh GENERATOR Ninja OPTION_NAME ${option})"
    SAYS "${out_first}")
set(quoted "with the value and the generator quoted, so that an empty one is a value")
refused("tool: an argument that it does not know"
    "build_tools_clang_tidy_tool(tool REQUESTED sh GENERATOR Ninja OPTION_NAME ${option} EXTRA)"
    SAYS "build_tools_clang_tidy_tool: unknown argument 'EXTRA'; the call is ${tool_form}, ${quoted}")
refused("tool: an unquoted empty value"
    "build_tools_clang_tidy_tool(tool REQUESTED \${EMPTY} GENERATOR Ninja OPTION_NAME ${option})"
    SAYS "build_tools_clang_tidy_tool: REQUESTED has no value; the call is ${tool_form}, ${quoted}")
refused("tool: no REQUESTED" "build_tools_clang_tidy_tool(tool GENERATOR Ninja OPTION_NAME ${option})"
    SAYS "build_tools_clang_tidy_tool: needs REQUESTED; the call is ${tool_form}, ${quoted}")
refused("tool: no GENERATOR" "build_tools_clang_tidy_tool(tool REQUESTED sh OPTION_NAME ${option})"
    SAYS "build_tools_clang_tidy_tool: needs GENERATOR; the call is ${tool_form}, ${quoted}")
string(CONCAT needs_option "build_tools_clang_tidy_tool: needs OPTION_NAME <name>, the name of the project's option that holds the "
                           "tool, so that a refusal can name it: ${tool_form}")
refused("tool: no OPTION_NAME" "build_tools_clang_tidy_tool(tool REQUESTED sh GENERATOR Ninja)" SAYS "${needs_option}")
refused("tool: an empty OPTION_NAME" "build_tools_clang_tidy_tool(tool REQUESTED sh GENERATOR Ninja OPTION_NAME \"\")"
    SAYS "${needs_option}")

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

_build_tools_clang_tidy_sdk(got FALSE "")
expect_equal("sdk: not Apple" "${got}" "")
_build_tools_clang_tidy_sdk(got FALSE "/some/sdk")
expect_equal("sdk: not Apple, with a sysroot" "${got}" "")
_build_tools_clang_tidy_sdk(got TRUE "/some/sdk")
expect_equal("sdk: Apple with a sysroot, which the compile commands name" "${got}" "")
stub_xcrun(prints dir)
set(path_before "$ENV{PATH}")
set(ENV{PATH} "${dir}")
_build_tools_clang_tidy_sdk(got TRUE "")
set(ENV{PATH} "${path_before}")
expect_equal("sdk: Apple with no sysroot, and xcrun answers" "${got}" "/the/stub/sdk")
if(CMAKE_HOST_APPLE)
    # The real one, on the host that has it.
    execute_process(COMMAND xcrun --show-sdk-path OUTPUT_VARIABLE oracle OUTPUT_STRIP_TRAILING_WHITESPACE)
    _build_tools_clang_tidy_sdk(got TRUE "")
    expect_equal("sdk: Apple with no sysroot, and the real xcrun" "${got}" "${oracle}")
    if(NOT IS_DIRECTORY "${got}")
        fail("sdk: Apple with no sysroot, and the real xcrun" "'${got}' is not a directory")
    endif()
endif()
foreach(mode IN ITEMS absent fails silent)
    stub_xcrun(${mode} dir)
    refused("sdk: Apple with no sysroot, and xcrun ${mode}"
        "set(ENV{PATH} \"${dir}\")\n_build_tools_clang_tidy_sdk(sdk TRUE \"\")"
        SAYS "xcrun --show-sdk-path names no SDK" "set CMAKE_OSX_SYSROOT to an SDK")
endforeach()

# ── a unit's arguments ───────────────────────────────────────────────────────
# Their order is the contract: the gate's own, the root's .clang-tidy first, then the SDK, then the caller's.
set(gate "--config-file=/r/.clang-tidy;--warnings-as-errors=*;--extra-arg=-Wno-error=deprecated-declarations")
set(sysroot "--extra-arg=-isysroot;--extra-arg=/the/sdk")
_build_tools_clang_tidy_args(got "/r" "" "")
expect_equal("args: none" "${got}" "${gate}")
_build_tools_clang_tidy_args(got "/r" "" "--first;--second=2")
expect_equal("args: the caller's" "${got}" "${gate};--first;--second=2")
_build_tools_clang_tidy_args(got "/r" "/the/sdk" "")
expect_equal("args: an SDK" "${got}" "${gate};${sysroot}")
_build_tools_clang_tidy_args(got "/r" "/the/sdk" "--first;-isysroot=/mine")
expect_equal("args: an SDK and the caller's, which come last" "${got}" "${gate};${sysroot};--first;-isysroot=/mine")
_build_tools_clang_tidy_args(got "/x/../r/" "" "")
expect_equal("args: a root with a dot-dot segment and a separator at its end" "${got}" "${gate}")
_build_tools_clang_tidy_args(got "/r" "" ";--first;;")
expect_equal("args: the caller's empty items" "${got}" "${gate};--first")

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
refused("test name: a unit outside the root" [[_build_tools_clang_tidy_test_name(name "/r" "/elsewhere/x.cpp")]]
    SAYS "the clang-tidy unit /elsewhere/x.cpp is not below the root /r")
refused("test name: a unit beside the root under a longer name" [[_build_tools_clang_tidy_test_name(name "/r" "/r2/x.cpp")]]
    SAYS "the clang-tidy unit /r2/x.cpp is not below the root /r")

# ── the selection ────────────────────────────────────────────────────────────
# expect_units(<label> <root> <build> <candidates> <exclude> <want>): the units are <want> and there is no problem.
function(expect_units label root build candidates exclude want)
    set(got "the value before the call")
    set(problem "the value before the call")
    _build_tools_clang_tidy_select(got problem "${root}" "${build}" "${candidates}" "${exclude}")
    count_case()
    if(NOT "${problem}" STREQUAL "")
        fail("select: ${label}" "refused: ${problem}")
    elseif(NOT "${got}" STREQUAL "${want}")
        fail("select: ${label}" "'${got}', want '${want}'")
    endif()
endfunction()

# expect_problem(<label> <root> <build> <candidates> <exclude> <text>): no unit, and a problem that holds <text>.
function(expect_problem label root build candidates exclude text)
    set(got "the value before the call")
    set(problem "")
    _build_tools_clang_tidy_select(got problem "${root}" "${build}" "${candidates}" "${exclude}")
    count_case()
    if("${problem}" STREQUAL "")
        fail("select: ${label}" "no problem, and the units were '${got}'")
        return()
    endif()
    if(NOT "${got}" STREQUAL "")
        fail("select: ${label}" "the units '${got}' came with the problem")
    endif()
    string(FIND "${problem}" "${text}" at)
    if(at EQUAL -1)
        fail("select: ${label}" "the problem '${problem}' lacks '${text}'")
    endif()
endfunction()

set(tree /repo/build/tree)
expect_units("extensions: .cpp, .cc and .cxx are units, headers, a C file and build files are not" /repo ${tree}
    "/repo/tests/a.cpp;/repo/tests/b.cc;/repo/tests/c.cxx;/repo/tests/d.hpp;/repo/tests/e.inl;/repo/tests/f.c;/repo/tests/CMakeLists.txt"
    "" "/repo/tests/a.cpp;/repo/tests/b.cc;/repo/tests/c.cxx")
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
expect_problem("none: no candidate at all" /repo ${tree} "" "" "found no .cpp, .cc or .cxx source under /repo among 0")
expect_problem("none: no candidate is a unit" /repo ${tree} "/repo/tests/a.hpp;/other/b.cpp;/repo/build/tree/c.cpp" ""
    "found no .cpp, .cc or .cxx source under /repo among 3")
expect_problem("two units of one name: one name, two extensions" /repo ${tree} "/repo/tests/a.cpp;/repo/tests/a.cc" ""
    "/repo/tests/a.cc and /repo/tests/a.cpp would both be the test clang_tidy_tests_a")
expect_problem("arguments: no root" "" ${tree} "/repo/tests/a.cpp" "" "needs a root and a build tree")
expect_problem("arguments: no build tree" /repo "" "/repo/tests/a.cpp" "" "needs a root and a build tree")

# One list with every kind of candidate: C++ sources in the three spellings of the extension; one listed twice, and one listed again
# by a path that normalises to it; a header and a template body; a C file; a dependency's sources below a _deps, in the build tree
# and not; a directory whose name only holds _deps; two fixture directories that the call leaves out; a directory beside the root
# that only shares its spelling; and a file elsewhere.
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
expect_problem("two units of one name: a_b/c.cpp and a/b_c.cpp" /r /r/build "/r/a_b/c.cpp;/r/a/b_c.cpp" ""
    "/r/a/b_c.cpp and /r/a_b/c.cpp would both be the test clang_tidy_a_b_c")
expect_problem("none: no candidate at all, with fixtures excluded" /r /r/build "" "${fixtures}"
    "found no .cpp, .cc or .cxx source under /r among 0")
expect_problem("none: only a header, an excluded fixture and a file elsewhere" /r /r/build
    "/r/include/a.hpp;/r/tests/tidy/canaries/canary.cpp;/elsewhere/x.cpp" "${fixtures}"
    "found no .cpp, .cc or .cxx source under /r among 3")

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

# A unit whose test would have the name of one of the gate's six tests, and two whose names only begin like theirs.
foreach(pair IN ITEMS units.cpp:clang_tidy_units version.cc:clang_tidy_version checks.cxx:clang_tidy_checks
                      canary/source.cpp:clang_tidy_canary_source canary_own/header.cpp:clang_tidy_canary_own_header
                      canary_dependency_header.cpp:clang_tidy_canary_dependency_header)
    string(REPLACE ":" ";" pair "${pair}")
    list(GET pair 0 unit)
    list(GET pair 1 name)
    expect_problem("a unit named as the gate's ${name}" /r /r/build "/r/src/a.cpp;/r/${unit}" ""
        "/r/${unit} would be the test ${name}, which the gate registers for itself")
endforeach()
expect_units("names that only begin like the gate's are units" /r /r/build "/r/units/a.cpp;/r/canary/other.cpp" ""
    "/r/canary/other.cpp;/r/units/a.cpp")

# ── the call ─────────────────────────────────────────────────────────────────
# A script is the top level of its call, and runs in call_root, which holds the directories that EXCLUDE names, and a file.
set(call_root "${scratch}/call_root")
file(MAKE_DIRECTORY "${call_root}/tests/fixtures" "${call_root}/tests/more")
file(WRITE "${call_root}/tests/a_file" "")
string(CONCAT form "build_tools_clang_tidy_add_tests(TOOL <path> MAJOR <n> OWN_HEADER_DIR <dir> [ARGS <arg>...] "
                   "[EXCLUDE <dir>...] [ARGS_OUT <var>])")
set(at "build_tools_clang_tidy_add_tests:")
set(off [[TOOL "" MAJOR 23 OWN_HEADER_DIR my]])

refused("call: an argument that it does not know" "build_tools_clang_tidy_add_tests(${off} EXTRA)" IN "${call_root}"
    SAYS "${at} unknown argument 'EXTRA'; the call is ${form}")
refused("call: no TOOL" "build_tools_clang_tidy_add_tests(MAJOR 23 OWN_HEADER_DIR my)" IN "${call_root}"
    SAYS "${at} needs TOOL <path>" "quoted, so that an empty one, which registers nothing, is a value: ${form}")
refused("call: an unquoted empty TOOL" "build_tools_clang_tidy_add_tests(TOOL \${EMPTY} MAJOR 23 OWN_HEADER_DIR my)"
    IN "${call_root}"
    SAYS "${at} TOOL has no value; the call is ${form}, with the tool quoted, so that an empty one, which registers nothing, is a value")
refused("call: no MAJOR" [[build_tools_clang_tidy_add_tests(TOOL "" OWN_HEADER_DIR my)]] IN "${call_root}"
    SAYS "${at} needs MAJOR <n>, the LLVM major that clang_tidy_version holds the tool to: ${form}")
refused("call: an empty MAJOR" [[build_tools_clang_tidy_add_tests(TOOL "" MAJOR "" OWN_HEADER_DIR my)]] IN "${call_root}"
    SAYS "${at} needs MAJOR <n>")
foreach(major IN ITEMS 23.1 x 0 023 -23)
    refused("call: MAJOR ${major}" "build_tools_clang_tidy_add_tests(TOOL \"\" MAJOR ${major} OWN_HEADER_DIR my)" IN "${call_root}"
        SAYS "${at} MAJOR is '${major}', and it is an LLVM major, a whole number such as 23: ${form}")
endforeach()
refused("call: no OWN_HEADER_DIR" [[build_tools_clang_tidy_add_tests(TOOL "" MAJOR 23)]] IN "${call_root}"
    SAYS "${at} needs OWN_HEADER_DIR <dir>, the directory below include/ that holds the project's headers")
refused("call: an empty OWN_HEADER_DIR" [[build_tools_clang_tidy_add_tests(TOOL "" MAJOR 23 OWN_HEADER_DIR "")]]
    IN "${call_root}" SAYS "${at} needs OWN_HEADER_DIR <dir>")
# Each value goes to the script in a bracket argument, so that a backslash in it is no escape.
foreach(own IN ITEMS /abs abs/ /abs/ .. ../my my/.. my/../other ./my my/. my//sub [[my\sub]])
    refused("call: OWN_HEADER_DIR ${own}" "build_tools_clang_tidy_add_tests(TOOL \"\" MAJOR 23 OWN_HEADER_DIR [==[${own}]==])"
        IN "${call_root}" SAYS "${at} OWN_HEADER_DIR is '${own}', which is no directory below include/" "${form}")
endforeach()
refused("call: EXCLUDE with no directory" "build_tools_clang_tidy_add_tests(${off} EXCLUDE)" IN "${call_root}"
    SAYS "${at} EXCLUDE has no value; the call is ${form}")
refused("call: EXCLUDE of an empty directory" "build_tools_clang_tidy_add_tests(${off} EXCLUDE tests/fixtures \"\")"
    IN "${call_root}" SAYS "${at} EXCLUDE holds an empty directory, which would be the root: ${form}")
foreach(exclude IN ITEMS ../elsewhere . "${call_root}")
    refused("call: EXCLUDE ${exclude}" "build_tools_clang_tidy_add_tests(${off} EXCLUDE \"${exclude}\")" IN "${call_root}"
        SAYS "${at} EXCLUDE '${exclude}' is not a directory below the root ${call_root}" "${form}")
endforeach()
refused("call: EXCLUDE of a directory that is not there" "build_tools_clang_tidy_add_tests(${off} EXCLUDE tests/fixtures tests/none)"
    IN "${call_root}" SAYS "${at} EXCLUDE tests/none: ${call_root}/tests/none is not a directory" "each must exist: ${form}")
refused("call: EXCLUDE of a file" "build_tools_clang_tidy_add_tests(${off} EXCLUDE tests/a_file)" IN "${call_root}"
    SAYS "${at} EXCLUDE tests/a_file: ${call_root}/tests/a_file is not a directory")
refused("call: ARGS_OUT with no name" "build_tools_clang_tidy_add_tests(${off} ARGS_OUT)" IN "${call_root}"
    SAYS "${at} ARGS_OUT has no value; the call is ${form}")
refused("call: an empty ARGS_OUT" "build_tools_clang_tidy_add_tests(${off} ARGS_OUT \"\")" IN "${call_root}"
    SAYS "${at} ARGS_OUT is empty; it names the variable that gets a unit's arguments: ${form}")
foreach(tool IN ITEMS sh bin/sh "${scratch}" "${scratch}/no_such_tool" "${not_a_program}")
    refused("call: TOOL ${tool}" "build_tools_clang_tidy_add_tests(TOOL \"${tool}\" MAJOR 23 OWN_HEADER_DIR my)" IN "${call_root}"
        SAYS "${at} TOOL is '${tool}', which is not the absolute path of a program" "${form}")
endforeach()

# With TOOL empty the call registers nothing, and goes on: ARGS with no argument, as an empty list of the project's gives, EXCLUDE of
# directories that are there, relative and absolute, and ARGS_OUT, which it empties over the value that it had.
accepted("call: TOOL empty, with ARGS of no argument and EXCLUDE of directories that are there"
    "build_tools_clang_tidy_add_tests(${off} ARGS \${EMPTY} EXCLUDE tests/fixtures \"${call_root}/tests/more/\")" IN "${call_root}")
string(CONCAT body "set(args_out before)\nbuild_tools_clang_tidy_add_tests(${off} ARGS --first ARGS_OUT args_out)\n"
                   "if(DEFINED args_out)\n    file(WRITE \"\${OUT}/args_out\" \"\${args_out}\")\nendif()")
accepted("call: TOOL empty, with ARGS_OUT" "${body}" IN "${call_root}")
set(got "ARGS_OUT not set")
if(EXISTS "${r_dir}/args_out")
    file(READ "${r_dir}/args_out" got)
endif()
expect_equal("call: TOOL empty empties ARGS_OUT" "${got}" "")

# A tool, with a copy of build-tools that has VERSION and modules and no checks: the call names the units check that the copy lacks.
set(bare "${scratch}/bare_copy")
file(COPY "${SOURCE_DIR}/VERSION" "${SOURCE_DIR}/modules" DESTINATION "${bare}")
refused("call: a copy with no units check"
    "build_tools_clang_tidy_add_tests(TOOL \"${CMAKE_COMMAND}\" MAJOR 23 OWN_HEADER_DIR my)" IN "${call_root}"
    MODULE "${bare}/modules/build_tools_clang_tidy.cmake"
    SAYS "${at} the copy of build-tools in ${bare}, which this configure included first, has no ${bare}/checks/check_clang_tidy_units.cmake")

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

# A call below the top level is refused with TOOL empty, and with a tool before anything else; the same call at the top level is not.
set(root_lines "cmake_minimum_required(VERSION 4.0)\nproject(stub NONE)\ninclude(\"${module}\")\n")
set(stub "${scratch}/below_in_a_subdirectory")
file(WRITE "${stub}/CMakeLists.txt" "${root_lines}add_subdirectory(sub)\n")
file(WRITE "${stub}/sub/CMakeLists.txt" "build_tools_clang_tidy_add_tests(${off})\n")
configure("${stub}")
count_case()
if(r_rc EQUAL 0)
    fail("call: in a subdirectory, TOOL empty" "configured, and it must be refused")
else()
    set(needle "${at} called in ${stub}/sub, below the top level of ${stub}")
    string(FIND "${r_text}" "${needle}" found)
    if(found EQUAL -1)
        fail("call: in a subdirectory, TOOL empty" "the refusal does not say '${needle}': ${r_text}")
    endif()
endif()
set(stub "${scratch}/below_in_a_subproject")
file(WRITE "${stub}/CMakeLists.txt" "${root_lines}add_subdirectory(sub)\n")
file(WRITE "${stub}/sub/CMakeLists.txt"
    "project(sub NONE)\nbuild_tools_clang_tidy_add_tests(TOOL \"${CMAKE_COMMAND}\" MAJOR 23 OWN_HEADER_DIR my)\n")
configure("${stub}")
count_case()
if(r_rc EQUAL 0)
    fail("call: in a subproject, with a tool" "configured, and it must be refused")
else()
    set(needle "${at} called in ${stub}/sub, below the top level of ${stub}")
    string(FIND "${r_text}" "${needle}" found)
    if(found EQUAL -1)
        fail("call: in a subproject, with a tool" "the refusal does not say '${needle}': ${r_text}")
    endif()
endif()
set(stub "${scratch}/at_the_top_level")
file(WRITE "${stub}/CMakeLists.txt" "${root_lines}add_subdirectory(sub)\nbuild_tools_clang_tidy_add_tests(${off})\n")
file(WRITE "${stub}/sub/CMakeLists.txt" "")
configure("${stub}")
count_case()
if(NOT r_rc EQUAL 0)
    fail("call: at the top level, TOOL empty" "refused, and it must configure: ${r_text}")
endif()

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
    configure("${example_dir}")
    if(NOT r_rc EQUAL 0)
        fail("the header's example, the gate off" "a project whose root it is does not configure: ${r_text}")
    endif()

    count_case()
    file(REMOVE_RECURSE "${example_dir}/tree")
    configure("${example_dir}" -DMY_CLANG_TIDY=OFF)
    set(needle "MY_CLANG_TIDY=OFF is a false value of CMake, and only an empty MY_CLANG_TIDY turns the gate off")
    string(FIND "${r_text}" "${needle}" found)
    if(r_rc EQUAL 0 OR found EQUAL -1)
        fail("the header's example, MY_CLANG_TIDY=OFF" "exit ${r_rc}, want a refusal that says '${needle}': ${r_text}")
    endif()

    # As a parent's subproject, the example includes no module and makes no call: the parent's tree is the parent's.
    count_case()
    set(parent_dir "${scratch}/parent")
    file(WRITE "${parent_dir}/CMakeLists.txt"
        "cmake_minimum_required(VERSION 4.0)\nproject(parent LANGUAGES NONE)\nadd_subdirectory(\"${example_dir}\" example)\n")
    configure("${parent_dir}" -DMY_CLANG_TIDY=OFF)
    if(NOT r_rc EQUAL 0)
        fail("the header's example as a parent's subproject, MY_CLANG_TIDY=OFF" "refused, and it must configure: ${r_text}")
    endif()
endif()

file(REMOVE_RECURSE "${temp_dir}")
get_property(cases GLOBAL PROPERTY CASES)
get_property(failures GLOBAL PROPERTY FAILURES)
if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_clang_tidy_module failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_clang_tidy_module: ok (${cases} cases)")
