# check_clang_tidy_config_fixtures.cmake — test_clang_tidy_config_fixtures: checks/check_clang_tidy_config.cmake accepts checkouts
# in the shapes of flywheel-dag and cryptocogs, and refuses each one that breaks a rule, naming what is wrong.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_clang_tidy_config_fixtures.cmake
#
# It writes checkouts under SCRATCH_DIR, each a .clang-tidy, a .clangd, a root CMakeLists.txt and headers, and runs
# SOURCE_DIR/checks/check_clang_tidy_config.cmake over each, with the HEADER_DIRS and OWN_HEADER_DIR of its shape. The two shapes
# are build-tools' own text: four directories of headers and an own header directory below include/, as flywheel-dag has, and three
# directories, one of which holds no header, with nested headers below include/, as cryptocogs has. Each case changes one of them,
# and a change is made only where the text that it replaces is there once.
#
# What it holds:
#
#   - accepted: each shape; the first with a call and an add_subdirectory in other cases; and with an add_subdirectory after the
#     call only in a line comment, a bracket comment, a quoted argument and a bracket argument whose close needs its = signs,
#     where a call cannot be; with files below HEADER_DIRS that the filter does not admit and whose names end in .HPP, .H, .Hxx
#     and .INL, which are not headers on any host; with a .clangd whose database is in quotes, set in a flow mapping and in a
#     second document, and whose comment of its own line says ClangTidy after a ,; with a filter that admits the own header's
#     canary by its place in the tree, and not the canary outside; whose three files break their lines with CRLF, whose
#     .clang-tidy and .clangd break theirs with a CR alone, and with an add_subdirectory after the call past a CR in a line
#     comment;
#   - refused, each named: no .clang-tidy, no .clangd and no root; a header of each of the four kinds that the filter does not
#     admit, one of the project's own below a _deps, which the exclusion keeps out, and an empty filter, which admits none; a
#     filter anchored at the checkout's top, which admits no absolute path; no header below HEADER_DIRS; an own header's canary
#     that the filter does not admit, and one that only a filter anchored at the checkout's top admits; a filter that admits every
#     header, and one with a part that a directory above the tree matches, each of which admits the canary outside the project's
#     directories; no exclusion, another one, and two; no filter, two, and one in double quotes; no Checks, and Checks only in a
#     comment; a WarningsAsErrors, and one at an indent; the call before an add_subdirectory, and the same with a call after it in
#     a comment; the call only in a line comment, a bracket comment whose close needs its = signs, a quoted argument and a bracket
#     argument; the call only by the name that it does not have; an add_subdirectory after the call past two comments that hold a
#     quote each, past an escaped quote, past a quoted argument that holds an escaped quote, past a [[ in an unquoted argument,
#     which opens no bracket argument, and on the line after a line comment; the call only past a CR in a line comment; an
#     add_subdirectory after the call in capitals, with a space before its parenthesis, and with a CR before it; a .clangd without
#     its database, with it only in a comment of its own line and in one after a key, with an empty one, with None, None in quotes
#     and Ancestors, and with None in a second document; a .clangd with a ClangTidy section, one in a flow mapping after a { and
#     after a ,, and one whose key is in quotes; every problem of a checkout in one run;
#   - the parameters: no SOURCE_DIR, one that is no directory, no HEADER_DIRS, one that names no directory and one with .., no
#     OWN_HEADER_DIR and one with an absolute path, each refused, naming it.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the check and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_clang_tidy_config_fixtures.cmake")
    endif()
endforeach()
set(script "${SOURCE_DIR}/checks/check_clang_tidy_config.cmake")
if(NOT EXISTS "${script}")
    message(FATAL_ERROR "test_clang_tidy_config_fixtures: ${script} does not exist")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${SCRATCH_DIR}/run-${suffix}")
set(failures "")
set(cases 0)

# ── the shapes ───────────────────────────────────────────────────────────────
set(two_tidy [=[
# The checks that the editor's clangd shows and that the clang_tidy_ tests hold the code to: the one list.
# WarningsAsErrors: none here, since clangd would show each finding as an error; the tests pass --warnings-as-errors=* themselves.
Checks: >-
  -*,
  bugprone-*,
  -bugprone-easily-swappable-parameters,
  -bugprone-narrowing-conversions,
  performance-*,
  cppcoreguidelines-pro-type-member-init

# HeaderFilterRegex: the project's own headers. ExcludeHeaderFilterRegex: every dependency's, which sit under _deps, even where a
# dependency has a tests/ of its own.
HeaderFilterRegex: '/(include/stub|tests|examples|benchmarks)/'
ExcludeHeaderFilterRegex: '/_deps/'

CheckOptions:
  bugprone-signed-bitwise.IgnorePositiveIntegerLiterals: true
]=])
set(two_clangd [=[
CompileFlags:
  # The editing host's tree; another host names its own.
  CompilationDatabase: build/relwithdebinfo-macos-arm64

# ClangTidy: none here, since .clang-tidy holds the one list.

InlayHints:
  Enabled: Yes
  ParameterNames: Yes
]=])
set(two_root [=[
cmake_minimum_required(VERSION 4.0)
project(stub LANGUAGES CXX)

# The gate's tool, resolved before any dependency is fetched; empty leaves the clang_tidy_ tests out.
set(STUB_CLANG_TIDY "" CACHE STRING "clang-tidy for the clang_tidy_ tests; empty leaves them out")
include(${CMAKE_CURRENT_LIST_DIR}/cmake/shared/modules/build_tools_clang_tidy.cmake)
build_tools_get_clang_tidy(_stub_clang_tidy REQUESTED "${STUB_CLANG_TIDY}" GENERATOR "${CMAKE_GENERATOR}"
                           OPTION_NAME STUB_CLANG_TIDY)
set(STUB_CLANG_TIDY_MAJOR 23)

add_subdirectory(tests)
if(STUB_BUILD_EXAMPLES)
    add_subdirectory(examples)
endif()
if(STUB_BUILD_BENCHMARKS)
    add_subdirectory(benchmarks)
endif()

# The gate, after the last add_subdirectory(): its units are the sources of the targets made above.
if(_stub_clang_tidy)
    build_tools_add_clang_tidy_tests(TOOL "${_stub_clang_tidy}" MAJOR ${STUB_CLANG_TIDY_MAJOR} OWN_HEADER_DIR stub
                                     EXCLUDE tests/sanitizer_canary ARGS_OUT _stub_clang_tidy_args)
endif()
]=])
set(two_dirs "include;tests;examples;benchmarks")

set(one_tidy [=[
# The one list of checks, which the editor reads too.
Checks: >-
  -*,
  bugprone-*,
  -bugprone-easily-swappable-parameters,
  -bugprone-narrowing-conversions,
  performance-*,
  cppcoreguidelines-pro-type-member-init

# The public headers and the tests' own; every dependency sits under _deps, which the exclusion keeps out.
HeaderFilterRegex: '/(include/lib|tests)/'
ExcludeHeaderFilterRegex: '/_deps/'

CheckOptions:
  bugprone-signed-bitwise.IgnorePositiveIntegerLiterals: true
]=])
set(one_clangd [=[
CompileFlags:
  # The editing host's tree, the Mac's debug one. Another host edits this line.
  CompilationDatabase: build/debug-macos-arm64

# The checks are in .clang-tidy, which clangd reads too: one list serves the editor and the gate.

InlayHints:
  Enabled: Yes
  BlockEnd: Yes
]=])
set(one_root [=[
cmake_minimum_required(VERSION 4.0)
project(lib VERSION 1.0.0 LANGUAGES CXX)

option(LIB_BUILD_TESTS "Build the tests" ON)
option(LIB_BUILD_BENCHMARKS "Build the benchmarks" OFF)
set(LIB_CLANG_TIDY "" CACHE STRING "clang-tidy for the clang_tidy_ tests; empty leaves them out")
set(_lib_clang_tidy "")
if(PROJECT_IS_TOP_LEVEL)
    include(${CMAKE_CURRENT_SOURCE_DIR}/cmake/shared/modules/build_tools_clang_tidy.cmake)
    build_tools_get_clang_tidy(_lib_clang_tidy REQUESTED "${LIB_CLANG_TIDY}" GENERATOR "${CMAKE_GENERATOR}"
                               OPTION_NAME LIB_CLANG_TIDY)
endif()

add_subdirectory(src)
if(LIB_BUILD_TESTS)
  enable_testing()
  add_subdirectory(tests)
endif()
if(LIB_BUILD_TESTS AND LIB_BUILD_BENCHMARKS)
    add_subdirectory(tests/benchmarks)
endif()

# Registered after the last directory is added: the units are the sources of the targets.
if(_lib_clang_tidy)
    build_tools_add_clang_tidy_tests(TOOL "${_lib_clang_tidy}" MAJOR 23 OWN_HEADER_DIR lib
                                     EXCLUDE tests/sanitize_checks/canaries)
endif()
]=])
set(one_dirs "include;src;tests")

# put(<dir> <path> <text>) writes <text> to <dir>/<path>; drop(<dir> <path>) removes it.
function(put dir path text)
    file(WRITE "${dir}/${path}" "${text}")
endfunction()
function(drop dir path)
    file(REMOVE "${dir}/${path}")
endfunction()

# edit(<dir> <path> <old> <new>): <new> in place of <old>, which <dir>/<path> must hold once.
function(edit dir path old new)
    file(READ "${dir}/${path}" text)
    string(FIND "${text}" "${old}" first)
    string(FIND "${text}" "${old}" last REVERSE)
    if(first EQUAL -1 OR NOT first EQUAL last)
        message(FATAL_ERROR "test_clang_tidy_config_fixtures: ${dir}/${path} does not hold this once:\n${old}")
    endif()
    string(REPLACE "${old}" "${new}" text "${text}")
    file(WRITE "${dir}/${path}" "${text}")
endfunction()

# two(<name>) and one(<name>): a checkout of the shape, in a directory of its own under the run's, whose path they set in <name>.
function(two name)
    set(dir "${scratch}/${name}")
    put("${dir}" .clang-tidy "${two_tidy}")
    put("${dir}" .clangd "${two_clangd}")
    put("${dir}" CMakeLists.txt "${two_root}")
    put("${dir}" include/stub/graph.hpp "#pragma once\n")
    put("${dir}" include/stub/detail/graph_impl.inl "// the graph's templates\n")
    put("${dir}" tests/helpers.hpp "#pragma once\n")
    put("${dir}" tests/unit/fixture.h "#pragma once\n")
    put("${dir}" tests/unit/test_graph.cpp "int main() { return 0; }\n")
    put("${dir}" tests/sanitizer_canary/canary.cpp "int main() { return 0; }\n")
    put("${dir}" examples/example_support.hxx "#pragma once\n")
    put("${dir}" examples/main.cpp "int main() { return 0; }\n")
    put("${dir}" benchmarks/bench.hpp "#pragma once\n")
    # A tree's dependency, below no directory of HEADER_DIRS, is not read.
    put("${dir}" build/relwithdebinfo-macos-arm64/_deps/dep-src/include/dep.hpp "#pragma once\n")
    set(${name} "${dir}" PARENT_SCOPE)
endfunction()
function(one name)
    set(dir "${scratch}/${name}")
    put("${dir}" .clang-tidy "${one_tidy}")
    put("${dir}" .clangd "${one_clangd}")
    put("${dir}" CMakeLists.txt "${one_root}")
    put("${dir}" include/lib/client.hpp "#pragma once\n")
    put("${dir}" include/lib/rest/types.hpp "#pragma once\n")
    put("${dir}" include/lib/ws/types.hpp "#pragma once\n")
    put("${dir}" include/lib/detail/parse.inl "// the parser's templates\n")
    put("${dir}" src/client.cpp "int f() { return 0; }\n")
    put("${dir}" src/rest/types.cpp "int g() { return 0; }\n")
    put("${dir}" tests/unit/helpers.hpp "#pragma once\n")
    put("${dir}" tests/unit/mock_types.h "#pragma once\n")
    put("${dir}" tests/unit/test_client.cpp "int main() { return 0; }\n")
    put("${dir}" tests/examples/example.hxx "#pragma once\n")
    set(${name} "${dir}" PARENT_SCOPE)
endfunction()

# ── running the check ────────────────────────────────────────────────────────
# run(<first> <last> <arguments>...): the check with the arguments ARGV<first> to ARGV<last> of the function that calls it, each
# passed as one, a list among them. Sets r_rc and r_text, the output and the error output with each run of white space as one space,
# in the scope of that function.
macro(run first last)
    set(r_arguments "")
    if(${last} GREATER_EQUAL ${first})
        foreach(r_i RANGE ${first} ${last})
            string(REPLACE ";" "\\;" r_argument "${ARGV${r_i}}")
            list(APPEND r_arguments "${r_argument}")
        endforeach()
    endif()
    execute_process(COMMAND "${CMAKE_COMMAND}" ${r_arguments} -P "${script}"
        RESULT_VARIABLE r_rc OUTPUT_VARIABLE r_out ERROR_VARIABLE r_err)
    string(REGEX REPLACE "[ \t\r\n]+" " " r_text "${r_out} ${r_err}")
endmacro()

# expect_pass(<label> <arguments>...) and expect_fail(<label> <needles> <arguments>...): <needles> is a list, each of which the
# refusal must say.
function(expect_pass label)
    math(EXPR last "${ARGC} - 1")
    run(1 ${last})
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(NOT r_rc EQUAL 0)
        set(failures "${failures}\n  ${label}: refused, want a pass: ${r_text}" PARENT_SCOPE)
    elseif(NOT r_text MATCHES "admits all [0-9]+ headers")
        set(failures "${failures}\n  ${label}: passed without its status line: ${r_text}" PARENT_SCOPE)
    endif()
endfunction()
function(expect_fail label needles)
    math(EXPR last "${ARGC} - 1")
    run(2 ${last})
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(r_rc EQUAL 0)
        set(failures "${failures}\n  ${label}: passed, want a refusal: ${r_text}" PARENT_SCOPE)
        return()
    endif()
    foreach(needle IN LISTS needles)
        string(FIND "${r_text}" "${needle}" at)
        if(at EQUAL -1)
            set(failures "${failures}\n  ${label}: the refusal does not say '${needle}': ${r_text}" PARENT_SCOPE)
        endif()
    endforeach()
endfunction()

# check_two(<label> <dir> [<needles>]) and check_one(...): the check over a checkout with its shape's parameters. It passes where no
# needles are given.
function(check_two label dir)
    if(ARGC GREATER 2)
        expect_fail("${label}" "${ARGV2}" "-DSOURCE_DIR=${dir}" "-DHEADER_DIRS=${two_dirs}" "-DOWN_HEADER_DIR=stub")
    else()
        expect_pass("${label}" "-DSOURCE_DIR=${dir}" "-DHEADER_DIRS=${two_dirs}" "-DOWN_HEADER_DIR=stub")
    endif()
    set(cases ${cases} PARENT_SCOPE)
    set(failures "${failures}" PARENT_SCOPE)
endfunction()
function(check_one label dir)
    if(ARGC GREATER 2)
        expect_fail("${label}" "${ARGV2}" "-DSOURCE_DIR=${dir}" "-DHEADER_DIRS=${one_dirs}" "-DOWN_HEADER_DIR=lib")
    else()
        expect_pass("${label}" "-DSOURCE_DIR=${dir}" "-DHEADER_DIRS=${one_dirs}" "-DOWN_HEADER_DIR=lib")
    endif()
    set(cases ${cases} PARENT_SCOPE)
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

set(never "never calls build_tools_add_clang_tidy_tests(), comments and strings aside")
set(above "calls build_tools_add_clang_tidy_tests() above its last add_subdirectory()")
set(call_text [=[
if(_stub_clang_tidy)
    build_tools_add_clang_tidy_tests(TOOL "${_stub_clang_tidy}" MAJOR ${STUB_CLANG_TIDY_MAJOR} OWN_HEADER_DIR stub
                                     EXCLUDE tests/sanitizer_canary ARGS_OUT _stub_clang_tidy_args)
endif()
]=])
set(in_quotes [=[
message(STATUS "the gate is off; with a tool, the root calls
build_tools_add_clang_tidy_tests(TOOL clang-tidy MAJOR 23 OWN_HEADER_DIR stub)")
]=])
set(in_brackets [=[
file(WRITE "${CMAKE_BINARY_DIR}/note.txt" [==[
build_tools_add_clang_tidy_tests(TOOL clang-tidy MAJOR 23 OWN_HEADER_DIR stub)
]==])
]=])
set(after_in_text [===[
# add_subdirectory(extra) here would leave its units out.
#[[
add_subdirectory(in_a_bracket_comment)
]]
message(STATUS "a directory added after the call, with
add_subdirectory(in_a_quoted_argument), has its units left out")
file(WRITE "${CMAKE_BINARY_DIR}/note.txt" [==[ a ]] does not close this argument
add_subdirectory(in_a_bracket_argument)
]==])
]===])

# ── accepted ─────────────────────────────────────────────────────────────────
two(accept_two)
check_two("a checkout of four directories of headers" "${accept_two}")
one(accept_one)
check_one("a checkout with a directory of no header and nested headers" "${accept_one}")

two(accept_case)
edit("${accept_case}" CMakeLists.txt "add_subdirectory(tests)" "ADD_SUBDIRECTORY(tests)")
edit("${accept_case}" CMakeLists.txt "    build_tools_add_clang_tidy_tests(TOOL"
                                     "    Build_Tools_Add_Clang_Tidy_Tests (TOOL")
check_two("a call and an add_subdirectory in other cases" "${accept_case}")

two(accept_text)
file(APPEND "${accept_text}/CMakeLists.txt" "${after_in_text}")
check_two("an add_subdirectory after the call only in a comment, a quoted argument and a bracket argument" "${accept_text}")

# The filter admits nothing below include/other, so the check passes only where none of these is a header: a glob of *.hpp finds
# X.HPP on a file system that ignores case.
two(accept_cases_of_names)
put("${accept_cases_of_names}" include/other/X.HPP "#pragma once\n")
put("${accept_cases_of_names}" include/other/y.H "#pragma once\n")
put("${accept_cases_of_names}" include/other/z.Hxx "#pragma once\n")
put("${accept_cases_of_names}" include/other/w.INL "// templates\n")
check_two("files whose names end in .HPP, .H, .Hxx and .INL, which are not headers" "${accept_cases_of_names}")

one(accept_clangd)
put("${accept_clangd}" .clangd [=[
# The checks, ClangTidy: none, are in .clang-tidy, which clangd reads too.
CompileFlags: {Add: [-Wall], CompilationDatabase: "build/debug-macos-arm64"}
---
If:
  PathMatch: tests/.*
CompileFlags:
  CompilationDatabase: 'build/debug-macos-arm64' # the same tree
]=])
check_one("a .clangd with its database in quotes, in a flow mapping and in a second document" "${accept_clangd}")

# Line breaks of other forms: YAML reads a CRLF and a CR alone as a line break, and CMake reads a CRLF as one and a CR alone as a
# space, so that the add_subdirectory past a CR in a line comment is in the comment.
two(accept_crlf)
foreach(crlf_path IN ITEMS .clang-tidy .clangd CMakeLists.txt)
    file(READ "${accept_crlf}/${crlf_path}" crlf_text)
    string(REPLACE "\n" "\r\n" crlf_text "${crlf_text}")
    put("${accept_crlf}" "${crlf_path}" "${crlf_text}")
endforeach()
check_two("a checkout whose three files break their lines with CRLF" "${accept_crlf}")
one(accept_cr)
foreach(cr_path IN ITEMS .clang-tidy .clangd)
    file(READ "${accept_cr}/${cr_path}" cr_text)
    string(REPLACE "\n" "\r" cr_text "${cr_text}")
    put("${accept_cr}" "${cr_path}" "${cr_text}")
endforeach()
check_one("a .clang-tidy and a .clangd that break their lines with a CR alone" "${accept_cr}")
two(accept_cr_comment)
file(APPEND "${accept_cr_comment}/CMakeLists.txt" "# nothing yet\radd_subdirectory(late)\n")
check_two("an add_subdirectory after the call past a CR in a line comment" "${accept_cr_comment}")

# ── refused: the files ───────────────────────────────────────────────────────
two(no_tidy)
drop("${no_tidy}" .clang-tidy)
check_two("no .clang-tidy" "${no_tidy}" "${no_tidy}/.clang-tidy does not exist")
two(no_clangd)
drop("${no_clangd}" .clangd)
check_two("no .clangd" "${no_clangd}" "${no_clangd}/.clangd does not exist")
two(no_root)
drop("${no_root}" CMakeLists.txt)
check_two("no root" "${no_root}" "${no_root}/CMakeLists.txt does not exist")

# ── refused: the headers ─────────────────────────────────────────────────────
two(outside)
put("${outside}" include/other/a.hpp "#pragma once\n")
put("${outside}" include/other/b.h "#pragma once\n")
put("${outside}" include/other/c.hxx "#pragma once\n")
put("${outside}" include/other/d.inl "// templates\n")
check_two("a header of each kind that the filter does not admit" "${outside}"
          ".clang-tidy does not admit these headers;include/other/a.hpp (HeaderFilterRegex);include/other/b.h (HeaderFilterRegex);include/other/c.hxx (HeaderFilterRegex);include/other/d.inl (HeaderFilterRegex);HeaderFilterRegex is '/(include/stub|tests|examples|benchmarks)/'")

two(own_deps)
put("${own_deps}" tests/_deps/vendored.hpp "#pragma once\n")
check_two("a header of the project's own below a _deps" "${own_deps}"
          "tests/_deps/vendored.hpp (ExcludeHeaderFilterRegex)")

two(empty_filter)
edit("${empty_filter}" .clang-tidy "HeaderFilterRegex: '/(include/stub|tests|examples|benchmarks)/'" "HeaderFilterRegex: ''")
check_two("an empty filter" "${empty_filter}"
          "include/stub/graph.hpp (HeaderFilterRegex);tests/helpers.hpp (HeaderFilterRegex);does not admit the own header's canary")

one(no_header)
expect_fail("no header below HEADER_DIRS" "found no header (.hpp, .h, .hxx or .inl) below HEADER_DIRS (src)"
            "-DSOURCE_DIR=${no_header}" "-DHEADER_DIRS=src" "-DOWN_HEADER_DIR=lib")

one(canary)
expect_fail("an own header's canary that the filter does not admit"
            "does not admit the own header's canary at /checkout/build/tree/clang_tidy_canary/include/other/canary_own.hpp (HeaderFilterRegex)"
            "-DSOURCE_DIR=${canary}" "-DHEADER_DIRS=${one_dirs}" "-DOWN_HEADER_DIR=other")

# clang-tidy matches the absolute path, so a filter anchored at the checkout's top admits nothing.
one(anchored)
edit("${anchored}" .clang-tidy "HeaderFilterRegex: '/(include/lib|tests)/'"
                               "HeaderFilterRegex: '^/(include/lib|tests)/|/clang_tidy_canary/include/'")
check_one("a filter anchored at the checkout's top" "${anchored}"
          "include/lib/client.hpp (HeaderFilterRegex);tests/unit/helpers.hpp (HeaderFilterRegex)")
one(anchored_canary)
edit("${anchored_canary}" .clang-tidy "HeaderFilterRegex: '/(include/lib|tests)/'"
                                      "HeaderFilterRegex: '/(include/lib|tests)/|^/build/'")
expect_fail("an own header's canary that only a filter anchored at the checkout's top admits"
            "does not admit the own header's canary at /checkout/build/tree/clang_tidy_canary/include/other/canary_own.hpp"
            "-DSOURCE_DIR=${anchored_canary}" "-DHEADER_DIRS=${one_dirs}" "-DOWN_HEADER_DIR=other")

# The canary outside the project's directories, which a filter must not admit.
set(admits_outside "admits /checkout/build/tree/clang_tidy_canary/outside/canary_outside.hpp, a header of the tree below no directory")
two(admits_all)
edit("${admits_all}" .clang-tidy "HeaderFilterRegex: '/(include/stub|tests|examples|benchmarks)/'" "HeaderFilterRegex: '.*'")
check_two("a filter that admits every header" "${admits_all}" "${admits_outside};so that canary cannot then fail")
one(admits_tree)
edit("${admits_tree}" .clang-tidy "HeaderFilterRegex: '/(include/lib|tests)/'" "HeaderFilterRegex: '/(include/lib|tests|build)/'")
check_one("a filter with a part that a directory above the tree matches" "${admits_tree}" "${admits_outside}")
one(canary_by_place)
edit("${canary_by_place}" .clang-tidy "HeaderFilterRegex: '/(include/lib|tests)/'"
                                      "HeaderFilterRegex: '/(include/lib|tests)/|/clang_tidy_canary/include/'")
check_one("a filter that admits the own header's canary by its place in the tree, and not the canary outside"
          "${canary_by_place}")

# ── refused: the filter and the exclusion ────────────────────────────────────
one(no_exclusion)
edit("${no_exclusion}" .clang-tidy "ExcludeHeaderFilterRegex: '/_deps/'\n" "")
check_one("no exclusion" "${no_exclusion}" ".clang-tidy has no ExcludeHeaderFilterRegex: it must be '/_deps/'")
one(other_exclusion)
edit("${other_exclusion}" .clang-tidy "ExcludeHeaderFilterRegex: '/_deps/'" "ExcludeHeaderFilterRegex: '/third_party/'")
check_one("another exclusion" "${other_exclusion}" ".clang-tidy's ExcludeHeaderFilterRegex is '/third_party/', not '/_deps/'")
one(two_exclusions)
edit("${two_exclusions}" .clang-tidy "ExcludeHeaderFilterRegex: '/_deps/'\n"
                                     "ExcludeHeaderFilterRegex: '/_deps/'\nExcludeHeaderFilterRegex: '/vendor/'\n")
check_one("two exclusions" "${two_exclusions}" ".clang-tidy sets ExcludeHeaderFilterRegex on 2 lines")
one(no_filter)
edit("${no_filter}" .clang-tidy "HeaderFilterRegex: '/(include/lib|tests)/'\n" "")
check_one("no filter" "${no_filter}" ".clang-tidy has no HeaderFilterRegex of the form '<regex>'")
one(two_filters)
edit("${two_filters}" .clang-tidy "HeaderFilterRegex: '/(include/lib|tests)/'\n"
                                  "HeaderFilterRegex: '/(include/lib|tests)/'\nHeaderFilterRegex: '/include/'\n")
check_one("two filters" "${two_filters}" ".clang-tidy sets HeaderFilterRegex on 2 lines")
one(double_quoted)
edit("${double_quoted}" .clang-tidy "HeaderFilterRegex: '/(include/lib|tests)/'" "HeaderFilterRegex: \"/(include/lib|tests)/\"")
check_one("a filter in double quotes" "${double_quoted}" ".clang-tidy has no HeaderFilterRegex of the form '<regex>'")

# ── refused: the checks ──────────────────────────────────────────────────────
two(no_checks)
edit("${no_checks}" .clang-tidy "Checks: >-\n" "Lint: >-\n")
check_two("no Checks" "${no_checks}" ".clang-tidy has no Checks")
two(checks_in_a_comment)
edit("${checks_in_a_comment}" .clang-tidy "Checks: >-\n" "# Checks: >-\nLint: >-\n")
check_two("Checks only in a comment" "${checks_in_a_comment}" ".clang-tidy has no Checks")
two(as_errors)
edit("${as_errors}" .clang-tidy "\nCheckOptions:" "\nWarningsAsErrors: '*'\n\nCheckOptions:")
check_two("a WarningsAsErrors" "${as_errors}" ".clang-tidy has WarningsAsErrors")
two(as_errors_indented)
edit("${as_errors_indented}" .clang-tidy "\nCheckOptions:" "\n  WarningsAsErrors: '*'\n\nCheckOptions:")
check_two("a WarningsAsErrors at an indent" "${as_errors_indented}" ".clang-tidy has WarningsAsErrors")

# ── refused: the root ────────────────────────────────────────────────────────
two(early)
edit("${early}" CMakeLists.txt "${call_text}" "")
edit("${early}" CMakeLists.txt "add_subdirectory(tests)\n" "${call_text}add_subdirectory(tests)\n")
check_two("the call before an add_subdirectory" "${early}" "${above}")

two(early_commented)
edit("${early_commented}" CMakeLists.txt "${call_text}" "")
edit("${early_commented}" CMakeLists.txt "add_subdirectory(tests)\n" "${call_text}add_subdirectory(tests)\n")
file(APPEND "${early_commented}/CMakeLists.txt" "#[[\nbuild_tools_add_clang_tidy_tests(TOOL x MAJOR 23 OWN_HEADER_DIR stub)\n]]\n")
check_two("the call before an add_subdirectory, and after it in a comment" "${early_commented}" "${above}")

two(line_comment)
edit("${line_comment}" CMakeLists.txt "    build_tools_add_clang_tidy_tests(TOOL" "    # build_tools_add_clang_tidy_tests(TOOL")
edit("${line_comment}" CMakeLists.txt "                                     EXCLUDE" "    # EXCLUDE")
check_two("the call only in a line comment" "${line_comment}" "${never}")

two(bracket_comment)
edit("${bracket_comment}" CMakeLists.txt "${call_text}" "#[==[ the gate is off here: a ]] does not close this comment\n${call_text}]==]\n")
check_two("the call only in a bracket comment whose close needs its = signs" "${bracket_comment}" "${never}")

two(quoted)
edit("${quoted}" CMakeLists.txt "${call_text}" "${in_quotes}")
check_two("the call only in a quoted argument" "${quoted}" "${never}")

two(bracket_argument)
edit("${bracket_argument}" CMakeLists.txt "${call_text}" "${in_brackets}")
check_two("the call only in a bracket argument" "${bracket_argument}" "${never}")

two(quoted_comments)
file(APPEND "${quoted_comments}/CMakeLists.txt" "# a \"late directory\nadd_subdirectory(late)\n# that ends here\"\n")
check_two("an add_subdirectory after the call past two comments that hold a quote each" "${quoted_comments}" "${above}")

two(escaped_quote)
file(APPEND "${escaped_quote}/CMakeLists.txt" "set(quote \\\")\nadd_subdirectory(late)\nmessage(STATUS \"done\")\n")
check_two("an add_subdirectory after the call past an escaped quote" "${escaped_quote}" "${above}")

two(escaped_in_quotes)
file(APPEND "${escaped_in_quotes}/CMakeLists.txt" "message(STATUS \"say \\\"hi\\\"\")\nadd_subdirectory(late)\n")
check_two("an add_subdirectory after the call past a quoted argument that holds an escaped quote" "${escaped_in_quotes}"
          "${above}")

two(open_bracket)
file(APPEND "${open_bracket}/CMakeLists.txt" "set(word a[[b)\nadd_subdirectory(late)\nset(other c]]d)\n")
check_two("an add_subdirectory after the call past a [[ in an unquoted argument" "${open_bracket}" "${above}")

two(after_line_comment)
file(APPEND "${after_line_comment}/CMakeLists.txt" "if(STUB_LATE)\nendif() # nothing yet\nadd_subdirectory(late)\n")
check_two("an add_subdirectory after the call on the line after a line comment" "${after_line_comment}" "${above}")

two(old_name)
edit("${old_name}" CMakeLists.txt "    build_tools_add_clang_tidy_tests(TOOL" "    build_tools_clang_tidy_add_tests(TOOL")
check_two("the call only by the name that it does not have" "${old_name}" "${never}")

two(capitals)
file(APPEND "${capitals}/CMakeLists.txt" "ADD_SUBDIRECTORY(late)\n")
check_two("an add_subdirectory after the call in capitals" "${capitals}" "${above}")

two(spaced)
file(APPEND "${spaced}/CMakeLists.txt" "add_subdirectory (late)\n")
check_two("an add_subdirectory after the call with a space before its parenthesis" "${spaced}" "${above}")

# CMake reads a CR alone as a space: the call past one in a line comment is in the comment, and one before a parenthesis is a
# call.
two(call_past_cr)
edit("${call_past_cr}" CMakeLists.txt "    build_tools_add_clang_tidy_tests(TOOL" "    # the gate\rbuild_tools_add_clang_tidy_tests(TOOL")
edit("${call_past_cr}" CMakeLists.txt "                                     EXCLUDE" "    # EXCLUDE")
check_two("the call only past a CR in a line comment" "${call_past_cr}" "${never}")
two(cr_spaced)
file(APPEND "${cr_spaced}/CMakeLists.txt" "add_subdirectory\r(late)\n")
check_two("an add_subdirectory after the call with a CR before its parenthesis" "${cr_spaced}" "${above}")

# ── refused: .clangd ─────────────────────────────────────────────────────────
two(no_database)
edit("${no_database}" .clangd "  CompilationDatabase: build/relwithdebinfo-macos-arm64\n" "  Add: [-Wall]\n")
check_two("a .clangd without its database" "${no_database}" ".clangd names no CompilationDatabase")
two(database_in_a_comment)
edit("${database_in_a_comment}" .clangd "  CompilationDatabase: build/relwithdebinfo-macos-arm64\n"
                                        "#CompilationDatabase: build/relwithdebinfo-macos-arm64, CompilationDatabase: build\n  Add: [-Wall]\n")
check_two("a .clangd with its database only in a comment of its own line" "${database_in_a_comment}"
          ".clangd names no CompilationDatabase")
two(database_after_a_key)
edit("${database_after_a_key}" .clangd "  CompilationDatabase: build/relwithdebinfo-macos-arm64\n"
                                       "  Add: [-Wall] # or {CompilationDatabase: build/relwithdebinfo-macos-arm64}\n")
check_two("a .clangd with its database only in a comment after a key" "${database_after_a_key}"
          ".clangd names no CompilationDatabase")
two(empty_database)
edit("${empty_database}" .clangd "CompilationDatabase: build/relwithdebinfo-macos-arm64" "CompilationDatabase:")
check_two("a .clangd with an empty database" "${empty_database}" ".clangd sets CompilationDatabase to '', which names no directory")
foreach(value IN ITEMS None "'None'" "\"None\"" Ancestors)
    string(MAKE_C_IDENTIFIER "database_${value}" name)
    two(${name})
    edit("${${name}}" .clangd "CompilationDatabase: build/relwithdebinfo-macos-arm64" "CompilationDatabase: ${value}")
    string(REGEX REPLACE "^[\"']|[\"']$" "" bare "${value}")
    check_two("a .clangd whose database is ${value}" "${${name}}"
              ".clangd sets CompilationDatabase to '${bare}', which names no directory")
endforeach()
two(database_none_later)
file(APPEND "${database_none_later}/.clangd" "---\nIf:\n  PathMatch: tests/.*\nCompileFlags: {CompilationDatabase: None}\n")
check_two("a .clangd whose second document sets its database to None" "${database_none_later}"
          ".clangd sets CompilationDatabase to 'None', which names no directory")
two(clangd_list)
file(APPEND "${clangd_list}/.clangd" "\nDiagnostics:\n  ClangTidy:\n    Add: [bugprone-*]\n")
check_two("a .clangd with a ClangTidy section" "${clangd_list}" ".clangd has a ClangTidy section")
two(clangd_flow)
file(APPEND "${clangd_flow}/.clangd" "\nDiagnostics: {ClangTidy: {Add: [modernize-*]}}\n")
check_two("a .clangd with a ClangTidy section in a flow mapping, after a {" "${clangd_flow}" ".clangd has a ClangTidy section")
two(clangd_flow_later)
file(APPEND "${clangd_flow_later}/.clangd" "\nDiagnostics: {Suppress: [unused-includes], ClangTidy: {Add: [modernize-*]}}\n")
check_two("a .clangd with a ClangTidy section in a flow mapping, after a ," "${clangd_flow_later}"
          ".clangd has a ClangTidy section")
two(clangd_quoted)
file(APPEND "${clangd_quoted}/.clangd" "\nDiagnostics:\n  \"ClangTidy\":\n    Add: [bugprone-*]\n")
check_two("a .clangd with a ClangTidy section whose key is in quotes" "${clangd_quoted}" ".clangd has a ClangTidy section")

two(everything)
put("${everything}" include/other/a.hpp "#pragma once\n")
edit("${everything}" .clang-tidy "ExcludeHeaderFilterRegex: '/_deps/'" "ExcludeHeaderFilterRegex: '/vendor/'")
edit("${everything}" .clang-tidy "\nCheckOptions:" "\nWarningsAsErrors: '*'\n\nCheckOptions:")
file(APPEND "${everything}/CMakeLists.txt" "add_subdirectory(late)\n")
file(APPEND "${everything}/.clangd" "\nDiagnostics:\n  ClangTidy:\n    Add: [bugprone-*]\n")
check_two("every problem of a checkout" "${everything}"
          "include/other/a.hpp (HeaderFilterRegex);is '/vendor/', not '/_deps/';has WarningsAsErrors;${above};.clangd has a ClangTidy section")

# ── refused: the parameters ──────────────────────────────────────────────────
two(parameters)
expect_fail("no SOURCE_DIR" "SOURCE_DIR is not set" "-DHEADER_DIRS=${two_dirs}" "-DOWN_HEADER_DIR=stub")
expect_fail("a SOURCE_DIR that is no directory" "is not a directory"
            "-DSOURCE_DIR=${parameters}/CMakeLists.txt" "-DHEADER_DIRS=${two_dirs}" "-DOWN_HEADER_DIR=stub")
expect_fail("no HEADER_DIRS" "HEADER_DIRS is not set" "-DSOURCE_DIR=${parameters}" "-DOWN_HEADER_DIR=stub")
expect_fail("a HEADER_DIRS that names no directory" "'gone' is not a directory of"
            "-DSOURCE_DIR=${parameters}" "-DHEADER_DIRS=include;gone" "-DOWN_HEADER_DIR=stub")
expect_fail("a HEADER_DIRS with .." "'include/../tests' is not a path relative to SOURCE_DIR"
            "-DSOURCE_DIR=${parameters}" "-DHEADER_DIRS=include/../tests" "-DOWN_HEADER_DIR=stub")
expect_fail("no OWN_HEADER_DIR" "OWN_HEADER_DIR is not set" "-DSOURCE_DIR=${parameters}" "-DHEADER_DIRS=${two_dirs}")
expect_fail("an absolute OWN_HEADER_DIR" "OWN_HEADER_DIR is '/stub', not a path below include/"
            "-DSOURCE_DIR=${parameters}" "-DHEADER_DIRS=${two_dirs}" "-DOWN_HEADER_DIR=/stub")

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_clang_tidy_config_fixtures failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_clang_tidy_config_fixtures: ok (${cases} cases)")
