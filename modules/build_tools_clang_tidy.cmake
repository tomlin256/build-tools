# build_tools_clang_tidy.cmake — the clang-tidy gate: a test that runs clang-tidy on each of a project's units, and the tests that
# show that the gate bites.
#
# A project offers the gate as one option whose value is a clang-tidy, empty by default. With a tool, its ctest runs the tool on each
# C++ source of its own, a test for each, beside six tests of the gate itself; empty, the gate registers nothing. Nothing is built for
# it: clang-tidy takes each unit's flags from the tree's compile database, compile_commands.json, so a project that turns the gate on
# sets CMAKE_EXPORT_COMPILE_COMMANDS, and its tree's generator is one that writes one entry for each file, a Makefiles generator or
# Ninja. Xcode and Visual Studio write no database, and Ninja Multi-Config writes an entry for each configuration.
#
# A unit is a .cpp, .cc or .cxx source of an executable, or of a static, shared, module or object library, that the tree makes, below
# the project's root and outside the build tree, outside every directory called _deps on the way from the root, which is where a
# dependency's sources sit wherever its build tree is, and outside each directory that the call leaves out. A header is no unit:
# clang-tidy reaches it through the units that include it, and the header filter of .clang-tidy says which headers are the project's.
# A unit's test is clang_tidy_<path>, the unit's path below the root without its last extension and with / as _: src/net/auth.cpp is
# clang_tidy_src_net_auth, so that two directories may hold files of one name. Two units of one name, and a unit named as one of the
# six tests below, stop the configure and name the files, where CMake would stop at the second test of a name and name no file.
#
# Each unit's test runs
#
#   <tool> -p <tree> --quiet --config-file=<root>/.clang-tidy --warnings-as-errors=* --extra-arg=-Wno-error=deprecated-declarations
#          [--extra-arg=-isysroot --extra-arg=<sdk>] [<arg>...] <unit>
#
# The arguments after --quiet are a unit's arguments. Every run that reads a source names the root's .clang-tidy, so that a .clang-tidy
# below the root cannot change a unit's checks, and the file whose checks clang_tidy_checks lists is the one that the units and the
# canaries read. --warnings-as-errors makes each finding an error, so that a unit is red or green; .clang-tidy leaves it out, since an
# editor that reads the file would show each hint as an error. A project that compiles with -Werror=deprecated-declarations would meet
# that error inside a header of the system or of a dependency, where a clang-tidy newer than the system's standard library reads a
# deprecation that the build's compiler does not report: -Wno-error=deprecated-declarations makes it a warning, which
# --warnings-as-errors makes an error again in the project's own files, and which the header filter drops in everyone else's. On an
# Apple target whose CMAKE_OSX_SYSROOT is empty, the compiler finds the SDK itself, so the compile commands carry no -isysroot, and a
# clang-tidy that is not Apple's takes an SDK of its own, or none: the run is given the SDK that xcrun --show-sdk-path names, and a
# host where it names none stops the configure. The caller's arguments come last, so that a caller's -isysroot wins.
#
# The six tests of the gate:
#
#   clang_tidy_units     cmake -P <copy>/checks/check_clang_tidy_units.cmake with -DSOURCE_DIR=<root>, -DBUILD_DIR=<tree>,
#                        -DREGISTERED=<unit>;... and, where the call leaves directories out, -DEXCLUDE=<dir>;..., each path
#                        absolute: the registered units are the units of the tree's compile database, both ways. A target made after
#                        the call, and a source inside a generator expression, which the walk of the targets cannot read, are built
#                        and not checked, and this test names them.
#   clang_tidy_version   <tool> --version prints LLVM version <MAJOR>., so that the hosts that run the gate cannot drift apart unseen.
#   clang_tidy_checks    <tool> --config-file=<root>/.clang-tidy --list-checks lists bugprone-use-after-move,
#                        cppcoreguidelines-pro-type-member-init and performance-unnecessary-value-param, which it prints in that
#                        order, and none of bugprone-easily-swappable-parameters, bugprone-narrowing-conversions, readability-* and
#                        modernize-*. The first and the last that it must list are the canaries' defects.
#   clang_tidy_canary_source, clang_tidy_canary_own_header and clang_tidy_canary_dependency_header
#                        one command, <tool> <a unit's arguments> <canary>/canary.cpp -- -std=c++23 -I<own> -I<dependency>, where
#                        <canary> is <tree>/clang_tidy_canary. The configure copies the copy's checks/clang_tidy_canary/ there:
#                        canary.cpp to <canary>/, canary_own.hpp to <own>, <canary>/include/<OWN_HEADER_DIR>/, and canary_dep.hpp to
#                        <dependency>, <canary>/_deps/canary-src/tests/; the unit includes each header by its name alone. The unit's
#                        bugprone-use-after-move must be reported, and so must its own header's performance-unnecessary-value-param,
#                        at the path of the project's own headers. The same defect in the dependency's header must not be: its path
#                        is inside a /tests/ directory, which a filter that admits a project's tests admits, so only the exclusion of
#                        /_deps/ keeps it out. Each finding must be an error, which is --warnings-as-errors biting. The canaries are
#                        in no target and no compile database, so no unit's test meets them.
#
# <copy> is the copy of build-tools that the configure included first, the directory that build_tools_copy.cmake records in
# BUILD_TOOLS_COPY_DIR, and not the directory of this file: a second copy whose module is this one byte for byte defines its functions
# again, and from then on their own directory would be the second copy's, whose checks and canaries the guard never compared. So this
# file reads CMAKE_CURRENT_LIST_DIR in its first command only, and test_one_copy holds every module to that.
#
# Including this file runs build_tools_copy.cmake, which stops the configure where this copy of build-tools has no VERSION, or where
# another copy was included first and its build_tools_clang_tidy.cmake is not, byte for byte, this one; then it defines the functions
# below and does nothing else. build-tools' test_clang_tidy_module (its tests/check_clang_tidy_module.cmake) holds the functions that
# need no clang-tidy and the refusals of the two calls.
#
# build_tools_clang_tidy_tool(<out> REQUESTED <value> GENERATOR <name> OPTION_NAME <name>)
#
#   Sets <out>, in the caller's scope, to the tool that the gate runs, for <value>, the value of the project's option, and the tree's
#   generator: an empty <value> gives an empty <out>, whatever the generator, and any other gives the absolute path of the program that
#   find_program finds for it, a command on PATH or a path. Only the empty value is off, since a gate that was asked for is never
#   silently absent: each other value that if() reads as false, OFF, NO, FALSE and the -NOTFOUND of a failed find_program among them,
#   stops the configure with a FATAL_ERROR, whatever a filesystem that ignores case finds for it; so does a value that names no program
#   this host can run, and a tool asked for under a generator whose name neither ends in Makefiles nor is Ninja. Each of those
#   refusals names <name>=<value> and the ways out. A project calls it at the top level, before the first dependency that it fetches,
#   so that a refusal needs no network. Pass <value> and the generator quoted, so that an empty one is still a value; a call without
#   one of the three keywords and its value, or with an argument that it does not know, is refused.
#
# build_tools_clang_tidy_add_tests(TOOL <path> MAJOR <n> OWN_HEADER_DIR <dir> [ARGS <arg>...] [EXCLUDE <dir>...] [ARGS_OUT <var>])
#
#   Registers each unit's test and the six above, for the tool that build_tools_clang_tidy_tool gave, and copies the canaries below the
#   tree. An empty TOOL, quoted, registers and copies nothing. The units are the sources of the targets that exist when it is called,
#   so a project calls it in its top-level CMakeLists.txt after its last add_subdirectory; a call in any other directory is refused,
#   whatever the tool.
#
#     MAJOR           the LLVM major of the tool, a whole number, which clang_tidy_version holds the tool to.
#     OWN_HEADER_DIR  the directory below include/ that holds the project's headers, as a relative path: the own header's canary goes
#                     there.
#     ARGS            the caller's arguments of every run that reads a source, after the gate's: the project's list of extra
#                     arguments, unquoted, so that an empty list is no argument.
#     EXCLUDE         directories whose units are left out, such as fixtures whose defects are deliberate: each relative to the
#                     root, or absolute, and each a directory below the root that exists.
#     ARGS_OUT        a variable that gets a unit's arguments, for a test of the project's own that runs the tool as a unit's test
#                     does; it gets an empty list where TOOL is empty.
#
#   Each refusal names the call's form. MAJOR, OWN_HEADER_DIR and EXCLUDE are checked whatever the tool, so that a call that cannot
#   work stops the configure that has the gate off. In a project's root CMakeLists.txt, after its project(), with its copy of
#   build-tools in cmake/shared:
#
#     set(CMAKE_EXPORT_COMPILE_COMMANDS ON)
#     set(MY_CLANG_TIDY "" CACHE STRING "clang-tidy for the clang_tidy_ tests; empty leaves them out")
#     set(MY_CLANG_TIDY_ARGS "" CACHE STRING "Extra arguments for every clang-tidy run, a list")
#     set(my_clang_tidy "")
#     if(PROJECT_IS_TOP_LEVEL)
#         include(${CMAKE_CURRENT_SOURCE_DIR}/cmake/shared/modules/build_tools_clang_tidy.cmake)
#         build_tools_clang_tidy_tool(my_clang_tidy REQUESTED "${MY_CLANG_TIDY}" GENERATOR "${CMAKE_GENERATOR}"
#                                     OPTION_NAME MY_CLANG_TIDY)
#     endif()
#     set(MY_LLVM_MAJOR 23)
#     add_subdirectory(src)
#     add_subdirectory(tests)
#     if(PROJECT_IS_TOP_LEVEL)
#         build_tools_clang_tidy_add_tests(TOOL "${my_clang_tidy}" MAJOR ${MY_LLVM_MAJOR} OWN_HEADER_DIR my
#                                          ARGS ${MY_CLANG_TIDY_ARGS} EXCLUDE tests/canaries)
#     endif()

include("${CMAKE_CURRENT_LIST_DIR}/build_tools_copy.cmake")

# _build_tools_clang_tidy_fixed_tests(<out>)
#
# Sets <out> to the names of the six tests that the gate registers beside the units' own, which no unit's test may take.
function(_build_tools_clang_tidy_fixed_tests out)
    set(${out} clang_tidy_units clang_tidy_version clang_tidy_checks clang_tidy_canary_source clang_tidy_canary_own_header
               clang_tidy_canary_dependency_header PARENT_SCOPE)
endfunction()

# _build_tools_clang_tidy_trimmed(<out> <path>)
#
# Sets <out> to <path> normalised, without a separator at its end unless it is the root of the filesystem.
function(_build_tools_clang_tidy_trimmed out path)
    cmake_path(SET trimmed NORMALIZE "${path}")
    if(trimmed MATCHES "^(.*[^/])/+$")
        set(trimmed "${CMAKE_MATCH_1}")
    endif()
    set(${out} "${trimmed}" PARENT_SCOPE)
endfunction()

# _build_tools_clang_tidy_sdk(<out> <apple> <sysroot>)
#
# Sets <out> to the SDK that a run is given, or to empty. Only an Apple target whose sysroot is empty gets one: <apple> is the
# target's APPLE and <sysroot> its CMAKE_OSX_SYSROOT. Its SDK is what xcrun --show-sdk-path prints, less the line break; an xcrun that
# is not there, that fails, or that prints nothing stops the configure with a FATAL_ERROR that says how to name an SDK instead.
function(_build_tools_clang_tidy_sdk out apple sysroot)
    set(sdk "")
    if(apple AND "${sysroot}" STREQUAL "")
        execute_process(COMMAND xcrun --show-sdk-path
                        OUTPUT_VARIABLE sdk OUTPUT_STRIP_TRAILING_WHITESPACE
                        RESULT_VARIABLE status ERROR_QUIET)
        if(NOT "${status}" STREQUAL "0" OR "${sdk}" STREQUAL "")
            message(FATAL_ERROR "xcrun --show-sdk-path names no SDK, and a clang-tidy that is not Apple's needs one on this host to "
                                "find the headers of the system. Install the Command Line Tools, or set CMAKE_OSX_SYSROOT to an "
                                "SDK, which the compile commands then name.")
        endif()
    endif()
    set(${out} "${sdk}" PARENT_SCOPE)
endfunction()

# _build_tools_clang_tidy_args(<out> <root> <sdk> <extra>)
#
# Sets <out> to a unit's arguments, in their order: the gate's own, --config-file=<root>/.clang-tidy, --warnings-as-errors=* and
# --extra-arg=-Wno-error=deprecated-declarations; then the SDK, where <sdk> is not empty; then <extra>, the caller's list, less its
# empty items.
function(_build_tools_clang_tidy_args out root sdk extra)
    cmake_path(SET config NORMALIZE "${root}/.clang-tidy")
    set(args "--config-file=${config}" "--warnings-as-errors=*" --extra-arg=-Wno-error=deprecated-declarations)
    if(NOT "${sdk}" STREQUAL "")
        list(APPEND args --extra-arg=-isysroot "--extra-arg=${sdk}")
    endif()
    list(APPEND args ${extra})
    set(${out} "${args}" PARENT_SCOPE)
endfunction()

# _build_tools_clang_tidy_test_name(<out> <root> <unit>)
#
# Sets <out> to the name of the test of <unit>, an absolute path: clang_tidy_ and the unit's path below <root>, both normalised,
# without its last extension and with / as _. A unit that is not below <root> stops with a FATAL_ERROR: the selection gives none.
function(_build_tools_clang_tidy_test_name out root unit)
    _build_tools_clang_tidy_trimmed(base "${root}")
    cmake_path(SET path NORMALIZE "${unit}")
    cmake_path(IS_PREFIX base "${path}" under)
    if(NOT under OR path STREQUAL base)
        message(FATAL_ERROR "the clang-tidy unit ${unit} is not below the root ${root}, so it has no test name")
    endif()
    cmake_path(RELATIVE_PATH path BASE_DIRECTORY "${base}")
    cmake_path(REMOVE_EXTENSION path LAST_ONLY)
    string(REPLACE "/" "_" name "${path}")
    set(${out} "clang_tidy_${name}" PARENT_SCOPE)
endfunction()

# _build_tools_clang_tidy_exclude(<dirs-out> <problem-out> <root> <exclude>)
#
# Sets <dirs-out> to each directory of <exclude>, a list whose items are each relative to <root> or absolute, as an absolute path,
# normalised and without a separator at its end, and <problem-out> to empty. Where an item is not strictly below <root>, the root
# itself and an empty item among them, <dirs-out> is empty and <problem-out> says which. It reads no disk.
function(_build_tools_clang_tidy_exclude dirs_out problem_out root exclude)
    set(${dirs_out} "" PARENT_SCOPE)
    set(${problem_out} "" PARENT_SCOPE)
    _build_tools_clang_tidy_trimmed(base "${root}")
    set(dirs "")
    foreach(item IN LISTS exclude)
        set(dir "${item}")
        cmake_path(ABSOLUTE_PATH dir BASE_DIRECTORY "${base}")
        _build_tools_clang_tidy_trimmed(dir "${dir}")
        cmake_path(IS_PREFIX base "${dir}" below)
        if(NOT below OR dir STREQUAL base)
            set(${problem_out} "EXCLUDE '${item}' is not a directory below the root ${root}" PARENT_SCOPE)
            return()
        endif()
        list(APPEND dirs "${dir}")
    endforeach()
    set(${dirs_out} "${dirs}" PARENT_SCOPE)
endfunction()

# _build_tools_clang_tidy_select(<units-out> <problem-out> <root> <build> <candidates> <exclude>)
#
# The one rule for what a unit is. Sets <units-out> to the units among <candidates>, a list of absolute paths: the .cpp, .cc and .cxx
# files below <root>, less those below <build>, the build tree, which holds generated sources and the dependencies fetched into it,
# less those below a directory called _deps on the way from <root>, a dependency's in this tree or another, and less those below a
# directory of <exclude>, as _build_tools_clang_tidy_exclude reads it. A path is normalised first, so a path with a dot segment is the
# file it names, and the units are sorted, each once. The test for _deps is for a name and not a substring, and is measured from
# <root>, so a checkout that is itself below a _deps is not held against its own sources. It reads no disk, so that a cmake -P script
# runs it as a configure does: the call over the sources of the targets, and the units check over the tree's compile database.
#
# Sets <problem-out> to empty, or to why the gate cannot use the answer, and then <units-out> is empty: a root or a build tree that is
# empty, since a missing value is never guessed; an item of <exclude> that is not below <root>; no unit at all, since a gate over no
# file passes on nothing; a unit whose test would be one of the six of the gate; and two units whose tests would have one name, as
# a_b/c.cpp and a/b_c.cpp would, or a.cpp and a.cc. The last two name the files.
function(_build_tools_clang_tidy_select units_out problem_out root build candidates exclude)
    set(${units_out} "" PARENT_SCOPE)
    set(${problem_out} "" PARENT_SCOPE)
    if("${root}" STREQUAL "" OR "${build}" STREQUAL "")
        set(${problem_out}
            "the unit filter needs a root and a build tree, and was given root '${root}' and build tree '${build}'" PARENT_SCOPE)
        return()
    endif()
    _build_tools_clang_tidy_trimmed(base "${root}")
    _build_tools_clang_tidy_trimmed(build_base "${build}")
    _build_tools_clang_tidy_exclude(excluded problem "${root}" "${exclude}")
    if(NOT "${problem}" STREQUAL "")
        set(${problem_out} "${problem}" PARENT_SCOPE)
        return()
    endif()

    set(selected "")
    foreach(candidate IN LISTS candidates)
        cmake_path(SET path NORMALIZE "${candidate}")
        cmake_path(GET path EXTENSION LAST_ONLY extension)
        if(NOT extension MATCHES "^\\.(cpp|cc|cxx)$")
            continue()
        endif()
        cmake_path(IS_PREFIX base "${path}" under_root)
        if(NOT under_root)
            continue()
        endif()
        cmake_path(IS_PREFIX build_base "${path}" under_build)
        if(under_build)
            continue()
        endif()
        set(relative "${path}")
        cmake_path(RELATIVE_PATH relative BASE_DIRECTORY "${base}")
        if("/${relative}/" MATCHES "/_deps/")
            continue()
        endif()
        set(left_out FALSE)
        foreach(dir IN LISTS excluded)
            cmake_path(IS_PREFIX dir "${path}" below)
            if(below)
                set(left_out TRUE)
            endif()
        endforeach()
        if(NOT left_out)
            list(APPEND selected "${path}")
        endif()
    endforeach()
    list(REMOVE_DUPLICATES selected)
    list(SORT selected)

    list(LENGTH selected found)
    if(found EQUAL 0)
        list(LENGTH candidates given)
        set(${problem_out}
            "found no .cpp, .cc or .cxx source under ${root} among ${given} candidate(s): a clang-tidy gate over no files passes on nothing"
            PARENT_SCOPE)
        return()
    endif()

    _build_tools_clang_tidy_fixed_tests(fixed)
    set(names "")
    set(owners "")
    foreach(unit IN LISTS selected)
        _build_tools_clang_tidy_test_name(name "${base}" "${unit}")
        if(name IN_LIST fixed)
            set(${problem_out} "${unit} would be the test ${name}, which the gate registers for itself: rename the file, or leave "
                               "its directory out with EXCLUDE" PARENT_SCOPE)
            return()
        endif()
        list(FIND names "${name}" at)
        if(NOT at EQUAL -1)
            list(GET owners ${at} owner)
            set(${problem_out} "${owner} and ${unit} would both be the test ${name}: rename one of the files, or leave its "
                               "directory out with EXCLUDE" PARENT_SCOPE)
            return()
        endif()
        list(APPEND names "${name}")
        list(APPEND owners "${unit}")
    endforeach()
    set(${units_out} "${selected}" PARENT_SCOPE)
endfunction()

# _build_tools_clang_tidy_walk(<out> <directory>)
#
# Sets <out> to the sources of the executable and of the static, shared, module and object library targets made in <directory> and in
# every directory below it, the dependencies' among them, each as an absolute, normalised path, a source named relative taken against
# its target's source directory, once for each target that lists it. Which of them are units is the selection's to say. Other targets
# are skipped, since nothing compiles a custom target's or an interface library's sources, and so is a source that holds a generator
# expression, which has no value before generation: it is in the compile database and not here, and clang_tidy_units names it. It
# reads the properties of directories and targets, so it needs a configure.
function(_build_tools_clang_tidy_walk out directory)
    set(pending "${directory}")
    set(sources "")
    while(NOT "${pending}" STREQUAL "")
        list(POP_FRONT pending current)
        get_property(targets DIRECTORY "${current}" PROPERTY BUILDSYSTEM_TARGETS)
        foreach(target IN LISTS targets)
            get_target_property(type ${target} TYPE)
            if(NOT type MATCHES "^(EXECUTABLE|STATIC_LIBRARY|SHARED_LIBRARY|MODULE_LIBRARY|OBJECT_LIBRARY)$")
                continue()
            endif()
            get_target_property(listed ${target} SOURCES)
            if(NOT listed)
                continue()
            endif()
            get_target_property(target_directory ${target} SOURCE_DIR)
            foreach(source IN LISTS listed)
                if(source MATCHES "\\$<")
                    continue()
                endif()
                cmake_path(ABSOLUTE_PATH source BASE_DIRECTORY "${target_directory}" NORMALIZE)
                list(APPEND sources "${source}")
            endforeach()
        endforeach()
        get_property(subdirectories DIRECTORY "${current}" PROPERTY SUBDIRECTORIES)
        list(APPEND pending ${subdirectories})
    endwhile()
    set(${out} "${sources}" PARENT_SCOPE)
endfunction()

# The function names no parameter, so that a call without <out> meets the refusal below, which names the call's form, and not CMake's
# own, which names only the function.
function(build_tools_clang_tidy_tool)
    set(call "build_tools_clang_tidy_tool(<out> REQUESTED <value> GENERATOR <name> OPTION_NAME <name>)")
    set(quoted "with the value and the generator quoted, so that an empty one is a value")
    set(out "${ARGV0}")
    if(ARGC EQUAL 0 OR "${out}" STREQUAL "" OR out MATCHES "^(REQUESTED|GENERATOR|OPTION_NAME)$")
        message(FATAL_ERROR "build_tools_clang_tidy_tool: needs <out> first, the name of the variable that gets the tool: ${call}")
    endif()
    cmake_parse_arguments(PARSE_ARGV 1 arg "" "REQUESTED;GENERATOR;OPTION_NAME" "")
    # An empty argument that is no keyword's value is unparsed too: the variable is then defined, and empty.
    if(DEFINED arg_UNPARSED_ARGUMENTS)
        string(REPLACE ";" "' '" words "${arg_UNPARSED_ARGUMENTS}")
        message(FATAL_ERROR "build_tools_clang_tidy_tool: unknown argument '${words}'; the call is ${call}, ${quoted}")
    endif()
    if(DEFINED arg_KEYWORDS_MISSING_VALUES)
        list(GET arg_KEYWORDS_MISSING_VALUES 0 keyword)
        message(FATAL_ERROR "build_tools_clang_tidy_tool: ${keyword} has no value; the call is ${call}, ${quoted}")
    endif()
    if("${arg_OPTION_NAME}" STREQUAL "")
        message(FATAL_ERROR "build_tools_clang_tidy_tool: needs OPTION_NAME <name>, the name of the project's option that holds "
                            "the tool, so that a refusal can name it: ${call}")
    endif()
    foreach(keyword IN ITEMS REQUESTED GENERATOR)
        if(NOT DEFINED arg_${keyword})
            message(FATAL_ERROR "build_tools_clang_tidy_tool: needs ${keyword}; the call is ${call}, ${quoted}")
        endif()
    endforeach()

    set(option "${arg_OPTION_NAME}")
    set(requested "${arg_REQUESTED}")
    set(generator "${arg_GENERATOR}")
    set(tool "")
    if(NOT "${requested}" STREQUAL "")
        # The variable, not its value, is the condition, so that if() reads the value as a project's own if(<option>) does. On a
        # filesystem that ignores case, FALSE names a program.
        if(NOT requested)
            message(FATAL_ERROR "${option}=${requested} is a false value of CMake, and only an empty ${option} turns the gate off. "
                                "Leave ${option} empty for no clang_tidy_ tests, or give a clang-tidy on PATH or the path of one.")
        endif()
        if(NOT generator MATCHES "Makefiles$|^Ninja$")
            message(FATAL_ERROR "${option}=${requested} needs a generator that writes one entry for each file in "
                                "compile_commands.json, which clang-tidy reads: a Makefiles generator or Ninja, and this tree's "
                                "is '${generator}'. Configure a tree with one of them, as -G Ninja, or leave ${option} empty for no "
                                "clang_tidy_ tests.")
        endif()
        # find_program does not search when its variable is set already, in this scope or an outer one, so it is unset first. The
        # value is one name, quoted, so that a list is a name that no program has, and not a list of names to try.
        unset(_build_tools_clang_tidy_found)
        find_program(_build_tools_clang_tidy_found NAMES "${requested}" NO_CACHE)
        if(NOT _build_tools_clang_tidy_found)
            message(FATAL_ERROR "${option}=${requested} is not a command or a path that this host can run. Give a clang-tidy on PATH "
                                "or the path of one, or leave ${option} empty, the one value that registers no clang_tidy_ tests.")
        endif()
        set(tool "${_build_tools_clang_tidy_found}")
    endif()
    set(${out} "${tool}" PARENT_SCOPE)
endfunction()

function(build_tools_clang_tidy_add_tests)
    string(CONCAT call "build_tools_clang_tidy_add_tests(TOOL <path> MAJOR <n> OWN_HEADER_DIR <dir> [ARGS <arg>...] "
                       "[EXCLUDE <dir>...] [ARGS_OUT <var>])")
    set(prefix "build_tools_clang_tidy_add_tests:")
    cmake_parse_arguments(PARSE_ARGV 0 arg "" "TOOL;MAJOR;OWN_HEADER_DIR;ARGS_OUT" "ARGS;EXCLUDE")
    if(DEFINED arg_UNPARSED_ARGUMENTS)
        string(REPLACE ";" "' '" words "${arg_UNPARSED_ARGUMENTS}")
        message(FATAL_ERROR "${prefix} unknown argument '${words}'; the call is ${call}")
    endif()
    # ARGS with nothing after it is an empty list, as the project's list of extra arguments gives by default.
    foreach(keyword IN LISTS arg_KEYWORDS_MISSING_VALUES)
        if(keyword STREQUAL "ARGS")
            continue()
        endif()
        set(hint "")
        if(keyword STREQUAL "TOOL")
            set(hint ", with the tool quoted, so that an empty one, which registers nothing, is a value")
        endif()
        message(FATAL_ERROR "${prefix} ${keyword} has no value; the call is ${call}${hint}")
    endforeach()
    if(NOT DEFINED arg_TOOL)
        message(FATAL_ERROR "${prefix} needs TOOL <path>, what build_tools_clang_tidy_tool gave, quoted, so that an empty one, "
                            "which registers nothing, is a value: ${call}")
    endif()
    if(DEFINED arg_ARGS_OUT AND "${arg_ARGS_OUT}" STREQUAL "")
        message(FATAL_ERROR "${prefix} ARGS_OUT is empty; it names the variable that gets a unit's arguments: ${call}")
    endif()
    if("${arg_MAJOR}" STREQUAL "")
        message(FATAL_ERROR "${prefix} needs MAJOR <n>, the LLVM major that clang_tidy_version holds the tool to: ${call}")
    endif()
    if(NOT arg_MAJOR MATCHES "^[1-9][0-9]*$")
        message(FATAL_ERROR "${prefix} MAJOR is '${arg_MAJOR}', and it is an LLVM major, a whole number such as 23: ${call}")
    endif()
    if("${arg_OWN_HEADER_DIR}" STREQUAL "")
        message(FATAL_ERROR "${prefix} needs OWN_HEADER_DIR <dir>, the directory below include/ that holds the project's headers, "
                            "where the own header's canary goes: ${call}")
    endif()
    set(own "${arg_OWN_HEADER_DIR}")
    if(IS_ABSOLUTE "${own}" OR NOT own MATCHES "^[^/\\\\]+(/[^/\\\\]+)*$" OR own MATCHES "(^|/)\\.\\.?(/|$)")
        message(FATAL_ERROR "${prefix} OWN_HEADER_DIR is '${own}', which is no directory below include/: give its path below "
                            "include/, as my or my/sub, without . or .. and with no separator at either end: ${call}")
    endif()

    if(NOT CMAKE_CURRENT_SOURCE_DIR STREQUAL CMAKE_SOURCE_DIR)
        message(FATAL_ERROR "${prefix} called in ${CMAKE_CURRENT_SOURCE_DIR}, below the top level of ${CMAKE_SOURCE_DIR}. The "
                            "units are the sources of the targets that exist at the call, so it is made in the top-level "
                            "CMakeLists.txt after its last add_subdirectory, whatever the tool: ${call}")
    endif()
    set(root "${CMAKE_SOURCE_DIR}")
    set(tree "${CMAKE_BINARY_DIR}")

    set(excluded "")
    if(DEFINED arg_EXCLUDE)
        if("" IN_LIST arg_EXCLUDE)
            message(FATAL_ERROR "${prefix} EXCLUDE holds an empty directory, which would be the root: ${call}")
        endif()
        _build_tools_clang_tidy_exclude(excluded problem "${root}" "${arg_EXCLUDE}")
        if(NOT "${problem}" STREQUAL "")
            message(FATAL_ERROR "${prefix} ${problem}: EXCLUDE names directories below it whose units are left out: ${call}")
        endif()
        foreach(item dir IN ZIP_LISTS arg_EXCLUDE excluded)
            if(NOT IS_DIRECTORY "${dir}")
                message(FATAL_ERROR "${prefix} EXCLUDE ${item}: ${dir} is not a directory. EXCLUDE names directories below the "
                                    "root whose units are left out, and each must exist: ${call}")
            endif()
        endforeach()
    endif()

    set(tool "${arg_TOOL}")
    if("${tool}" STREQUAL "")
        if(DEFINED arg_ARGS_OUT)
            set(${arg_ARGS_OUT} "" PARENT_SCOPE)
        endif()
        return()
    endif()
    if(NOT IS_ABSOLUTE "${tool}" OR IS_DIRECTORY "${tool}" OR NOT IS_EXECUTABLE "${tool}")
        message(FATAL_ERROR "${prefix} TOOL is '${tool}', which is not the absolute path of a program: pass what "
                            "build_tools_clang_tidy_tool gave, quoted: ${call}")
    endif()

    # The check and the canaries of the copy that the configure included first.
    get_property(copy GLOBAL PROPERTY BUILD_TOOLS_COPY_DIR)
    set(check "${copy}/checks/check_clang_tidy_units.cmake")
    set(canaries "${copy}/checks/clang_tidy_canary")
    foreach(file IN ITEMS "${check}" "${canaries}/canary.cpp" "${canaries}/canary_own.hpp" "${canaries}/canary_dep.hpp")
        if(NOT EXISTS "${file}")
            message(FATAL_ERROR "${prefix} the copy of build-tools in ${copy}, which this configure included first, has no "
                                "${file}: write the copy with tools/vendor.cmake of build-tools")
        endif()
    endforeach()

    _build_tools_clang_tidy_sdk(sdk "${APPLE}" "${CMAKE_OSX_SYSROOT}")
    _build_tools_clang_tidy_args(args "${root}" "${sdk}" "${arg_ARGS}")
    if(DEFINED arg_ARGS_OUT)
        set(${arg_ARGS_OUT} "${args}" PARENT_SCOPE)
    endif()

    _build_tools_clang_tidy_walk(candidates "${root}")
    _build_tools_clang_tidy_select(units problem "${root}" "${tree}" "${candidates}" "${excluded}")
    if(NOT "${problem}" STREQUAL "")
        message(FATAL_ERROR "the clang-tidy gate cannot list its units: ${problem}")
    endif()

    foreach(unit IN LISTS units)
        _build_tools_clang_tidy_test_name(name "${root}" "${unit}")
        add_test(NAME ${name} COMMAND "${tool}" -p "${tree}" --quiet ${args} "${unit}")
    endforeach()

    # A list in a quoted argument stays one argument of the command, so the script gets each list whole.
    if(NOT "${excluded}" STREQUAL "")
        add_test(NAME clang_tidy_units
                 COMMAND "${CMAKE_COMMAND}" "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${tree}" "-DREGISTERED=${units}"
                         "-DEXCLUDE=${excluded}" -P "${check}")
    else()
        add_test(NAME clang_tidy_units
                 COMMAND "${CMAKE_COMMAND}" "-DSOURCE_DIR=${root}" "-DBUILD_DIR=${tree}" "-DREGISTERED=${units}" -P "${check}")
    endif()

    add_test(NAME clang_tidy_version COMMAND "${tool}" --version)
    set_tests_properties(clang_tidy_version PROPERTIES PASS_REGULAR_EXPRESSION "LLVM version ${arg_MAJOR}\\.")

    # The list prints sorted, so one expression asks for a check of each family, in order.
    cmake_path(SET config NORMALIZE "${root}/.clang-tidy")
    add_test(NAME clang_tidy_checks COMMAND "${tool}" "--config-file=${config}" --list-checks)
    set_tests_properties(clang_tidy_checks PROPERTIES
        PASS_REGULAR_EXPRESSION
            "bugprone-use-after-move.*cppcoreguidelines-pro-type-member-init.*performance-unnecessary-value-param"
        FAIL_REGULAR_EXPRESSION "bugprone-easily-swappable-parameters|bugprone-narrowing-conversions|readability-|modernize-")

    # The three canaries run one command. A check's name is followed by a comma or the bracket, because --warnings-as-errors adds
    # ",-warnings-as-errors" to it, and the word is "error:", not "warning:".
    set(canary "${tree}/clang_tidy_canary")
    set(own_dir "${canary}/include/${own}")
    set(dependency_dir "${canary}/_deps/canary-src/tests")
    configure_file("${canaries}/canary.cpp" "${canary}/canary.cpp" COPYONLY)
    configure_file("${canaries}/canary_own.hpp" "${own_dir}/canary_own.hpp" COPYONLY)
    configure_file("${canaries}/canary_dep.hpp" "${dependency_dir}/canary_dep.hpp" COPYONLY)
    set(command "${tool}" ${args} "${canary}/canary.cpp" -- -std=c++23 "-I${own_dir}" "-I${dependency_dir}")
    string(REGEX REPLACE "([][.*+?^$()|])" "\\\\\\1" own_pattern "${own}")
    set(source_error "canary\\.cpp:[0-9]+:[0-9]+: error: [^\n]*\\[bugprone-use-after-move[],]")
    add_test(NAME clang_tidy_canary_source COMMAND ${command})
    set_tests_properties(clang_tidy_canary_source PROPERTIES PASS_REGULAR_EXPRESSION "${source_error}")
    add_test(NAME clang_tidy_canary_own_header COMMAND ${command})
    set_tests_properties(clang_tidy_canary_own_header PROPERTIES
        PASS_REGULAR_EXPRESSION
            "include/${own_pattern}/canary_own\\.hpp:[0-9]+:[0-9]+: error: [^\n]*\\[performance-unnecessary-value-param[],]")
    add_test(NAME clang_tidy_canary_dependency_header COMMAND ${command})
    set_tests_properties(clang_tidy_canary_dependency_header PROPERTIES
        PASS_REGULAR_EXPRESSION "${source_error}"
        FAIL_REGULAR_EXPRESSION "canary_dep\\.hpp")
endfunction()
