# build-tools' own tests: a cmake -P script for each module and check, with the cases it must accept and refuse. A script takes its
# subject as a parameter, so that a hand-made change to a scratch copy must fail it.

# The LLVM major of the clang-tidy that build-tools' gate runs, stated once: clang_tidy_gate's stubs register their gate with it, so
# that their clang_tidy_version holds the tool to it, and test_ci_clang_tidy holds the workflow's LLVM_MAJOR to it.
set(BUILD_TOOLS_LLVM_MAJOR 23)

# VERSION is one line X.Y.Z that says what project() read.
add_test(NAME test_version
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DPROJECT_VERSION=${PROJECT_VERSION}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/version
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_version.cmake)

# A copy of a tag: tools/vendor.cmake writes it, and checks/check_copy.cmake and checks/check_copy_tag.cmake hold it to the tag. The
# test makes a git repository of its own and needs no network.
add_test(NAME test_copy
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/copy
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_copy_fixtures.cmake)

# One copy of build-tools in a configure: modules/build_tools_copy.cmake, which every module includes first.
add_test(NAME test_one_copy
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/one_copy
        -DGENERATOR=${CMAKE_GENERATOR}
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_one_copy.cmake)

# modules/build_tools_target_options.cmake, in stub projects that the test writes and configures with this tree's compiler and
# generator; it compiles nothing.
add_test(NAME test_target_options
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/target_options
        -DGENERATOR=${CMAKE_GENERATOR}
        -DCXX=${CMAKE_CXX_COMPILER}
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_target_options.cmake)

# No CMake file of build-tools calls a non-target directive. The exempt files hold the seven names as text: the check itself, its
# fixtures and the probes of test_cmake_diagnostics.
add_test(NAME test_non_target_directives
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DMIN_FILES=8
        "-DEXEMPT=checks/check_non_target_directives.cmake;tests/check_non_target_directives_fixtures.cmake;tests/check_cmake_diagnostics.cmake"
        -P ${PROJECT_SOURCE_DIR}/checks/check_non_target_directives.cmake)

add_test(NAME test_non_target_directives_fixtures
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/non_target_directives
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_non_target_directives_fixtures.cmake)

# The strict configure flags make an author warning, a deprecation and, from CMake 4.5, a non-target directive fail a configure.
add_test(NAME test_cmake_diagnostics
    COMMAND ${CMAKE_COMMAND}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/cmake_diagnostics
        -DGENERATOR=${CMAKE_GENERATOR}
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_cmake_diagnostics.cmake)

# checks/check_strict_flags.cmake, over a tree that the test writes.
add_test(NAME test_strict_flags
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/strict_flags
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_strict_flags_fixtures.cmake)

# The payload holds nothing that the checks of a project that takes it refuse. FLOOR is the CMake floor of those projects, which
# build-tools cannot read.
add_test(NAME test_payload
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DFLOOR=4.0
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_payload.cmake)

# tests/check_payload.cmake, over payloads that the test writes.
add_test(NAME test_payload_fixtures
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/payload
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_payload_fixtures.cmake)
# One CMake floor in build-tools: the root CMakeLists.txt states it, every other CMake file that states a minimum states the same, and
# the README says it.
add_test(NAME test_cmake_floor
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -P ${PROJECT_SOURCE_DIR}/checks/check_cmake_floor.cmake)

# checks/check_cmake_floor.cmake, over checkouts that the test writes.
add_test(NAME test_cmake_floor_fixtures
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/cmake_floor
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_cmake_floor_fixtures.cmake)
# build-tools' CLAUDE.md, which every session in this checkout loads, is at most 6000 bytes, and no CLAUDE.md of the checkout is over
# 38000 characters.
add_test(NAME test_claude_md_budget
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DROOT_BYTES=6000
        -DFILE_CHARS=38000
        -P ${PROJECT_SOURCE_DIR}/checks/check_claude_md_budget.cmake)

# checks/check_claude_md_budget.cmake, over checkouts that the test writes.
add_test(NAME test_claude_md_budget_fixtures
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/claude_md_budget
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_claude_md_budget_fixtures.cmake)
# checks/check_standard_guard.cmake, over headers that the test writes and that this tree's compiler preprocesses; it compiles
# nothing.
add_test(NAME test_standard_guard
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/standard_guard
        -DCXX=${CMAKE_CXX_COMPILER}
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_standard_guard_fixtures.cmake)
# checks/check_package_version.cmake, over version files that the test writes with write_basic_package_version_file.
add_test(NAME test_package_version
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/package_version
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_package_version_fixtures.cmake)
# What build-tools' CI ignores is a file that no test reads. The checks are scripts in tests/ and checks/. READS names what they read
# where no search for a name finds it: CLAUDE.md, through a glob, and LICENSE, through vendor.cmake's payload line (test_payload).
add_test(NAME test_ci_paths
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        "-DCHECK_DIRS=tests;checks"
        "-DREADS=CLAUDE.md;LICENSE"
        -P ${PROJECT_SOURCE_DIR}/checks/check_ci_paths.cmake)

# checks/check_ci_paths.cmake, over trees that the test writes.
add_test(NAME test_ci_paths_fixtures
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/ci_paths
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_ci_paths_fixtures.cmake)

# .github/workflows/clang-tidy.yml, which runs clang_tidy_gate, is a project's clang-tidy workflow as the copy's
# checks/check_clang_tidy_workflow.cmake holds one: its one leg, the major above, the root's option and the strict configure flags.
# Registered whatever the option, since it reads the workflow and needs no clang-tidy.
add_test(NAME test_ci_clang_tidy
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DWORKFLOW=.github/workflows/clang-tidy.yml
        -DOPTION_NAME=BUILD_TOOLS_CLANG_TIDY
        -DMAJOR=${BUILD_TOOLS_LLVM_MAJOR}
        -DLEGS=ubuntu-latest:debug-linux-x86_64
        "-DCONFIGURE_WITH=-Werror=author;-Werror=deprecated"
        -P ${PROJECT_SOURCE_DIR}/checks/check_clang_tidy_workflow.cmake)

# modules/build_tools_sanitizers.cmake: each sanitizer mode's options, in their order, and the refusal of any other mode, of a call
# without OPTION_NAME and of an argument that it does not know, each case in a cmake -P script that the test writes; and the example
# of its header, configured as a stub project's root with this tree's generator and no language.
add_test(NAME test_sanitizer_flags
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/sanitizer_flags
        -DGENERATOR=${CMAKE_GENERATOR}
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_sanitizer_flags.cmake)

# checks/check_sanitizer_canary.cmake, run on stand-ins for a canary that the test writes: sh scripts that print and exit, so that
# it needs no sanitizer.
add_test(NAME test_sanitizer_canary
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/sanitizer_canary
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_sanitizer_canary_fixtures.cmake)

# checks/check_sanitizer_coverage.cmake, over build trees that the test writes in the layouts of the Makefiles and Ninja generators,
# so that it needs no sanitizer and no compiler.
add_test(NAME test_sanitizer_coverage
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/sanitizer_coverage
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_sanitizer_coverage_fixtures.cmake)

# modules/build_tools_platform.cmake: the platform of a host and the problem with a tree's name over a table, the refusal of each
# call that its functions cannot use, and the guard over trees of this host, each in a cmake -P script that the test writes, and in
# a stub root that it configures with no language, where a refused configure must keep the tree's record.
add_test(NAME test_platform
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/platform
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_platform.cmake)

# checks/check_tree_name.cmake, over stub roots with no language that the test writes and configures with this tree's generator, and
# one of them with a second where its tool is found, each guarded by modules/build_tools_platform.cmake, or not, as its case says.
add_test(NAME test_tree_name_fixtures
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/tree_name_fixtures
        -DGENERATOR=${CMAKE_GENERATOR}
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_tree_name_fixtures.cmake)

# checks/check_presets.cmake, over CMakePresets.json files and documents that the test writes, of the kinds of flywheel-dag,
# cryptocogs and build-tools, a refusal for each rule among them; its R7 asks this host's cmake what each file lists.
add_test(NAME test_presets_fixtures
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/presets_fixtures
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_presets_fixtures.cmake)

# build-tools' CMakePresets.json has the shape that checks/check_presets.cmake holds, for its one kind, debug; README.md names only
# its visible configure presets, and runs no command on build itself.
add_test(NAME test_presets
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DHOST_SYSTEM_NAME=${CMAKE_HOST_SYSTEM_NAME}
        -DKINDS=debug:Debug
        -DDOCS=README.md
        -P ${PROJECT_SOURCE_DIR}/checks/check_presets.cmake)

# build-tools' root guards its trees as checks/check_tree_name.cmake holds: the check configures it, with this tree's generator and
# compiler and BUILD_TESTING off, into trees that it names for its cases, below this one.
add_test(NAME test_tree_name
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/tree_name
        -DGENERATOR=${CMAKE_GENERATOR}
        -DRECORD=BUILD_TOOLS_TREE_PLATFORM
        -DKIND=debug
        "-DCONFIGURE_ARGS=-DBUILD_TESTING=OFF;-DCMAKE_CXX_COMPILER=${CMAKE_CXX_COMPILER}"
        -P ${PROJECT_SOURCE_DIR}/checks/check_tree_name.cmake)

# modules/build_tools_warnings.cmake: the list of each compiler id over a table of ids and option values, and each refusal in a
# cmake -P script that the test writes; its header's example is a stub's root, configured with this tree's generator and compiler.
add_test(NAME test_warnings
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/warnings
        -DGENERATOR=${CMAKE_GENERATOR}
        -DCXX=${CMAKE_CXX_COMPILER}
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_warnings.cmake)

# modules/build_tools_clang_tidy.cmake: the tool, the SDK with a stand-in xcrun, a unit's arguments and test name, and the selection,
# over tables of values and invented paths; each refusal of its two calls in a cmake -P script that the test writes; and a call below
# the top level and the header's example, in stub roots with no language that it configures with this tree's generator. None of it
# needs clang-tidy.
add_test(NAME test_clang_tidy_module
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/clang_tidy_module
        -DGENERATOR=${CMAKE_GENERATOR}
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_clang_tidy_module.cmake)

# checks/check_clang_tidy_units.cmake, over compile databases that the test writes in the layout that CMake writes, so that it needs
# no clang-tidy and no compiler.
add_test(NAME test_clang_tidy_units_fixtures
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/clang_tidy_units_fixtures
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_clang_tidy_units_fixtures.cmake)

# modules/build_tools_clang_tidy.cmake given a tool, sh, which nothing runs: in a stub project with a target of every kind and a copy
# of build-tools that it configures with this tree's generator and compiler, the tests that the call registers, their commands and
# properties, the canaries that it lays out, and clang_tidy_units run over the stub's trees. None of it needs clang-tidy.
add_test(NAME test_clang_tidy_wiring
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/clang_tidy_wiring
        -DGENERATOR=${CMAKE_GENERATOR}
        -DCXX=${CMAKE_CXX_COMPILER}
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_clang_tidy_wiring.cmake)

# build-tools' root refuses BUILD_TOOLS_CLANG_TIDY that names a tool where BUILD_TESTING is off, and takes the tool with the tests on
# and the option empty with them off: the test configures the root with this tree's generator and compiler and sh as the tool, which
# nothing runs, into a tree of its own below this one.
add_test(NAME test_clang_tidy_option
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/clang_tidy_option
        -DGENERATOR=${CMAKE_GENERATOR}
        -DCXX=${CMAKE_CXX_COMPILER}
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_clang_tidy_option.cmake)

# modules/build_tools_clang_tidy.cmake with a real clang-tidy, the tool that the root resolved for BUILD_TOOLS_CLANG_TIDY, and
# registered only where it has one: stub projects that take this checkout's payload, configured with this tree's generator and
# compiler and the tool, register the gate with the major above, and each of their clang_tidy_ tests passes or fails as the stub
# says, so that a canary that does not bite fails here. Its scratch is below the tree and not below tests/, a directory that the
# stubs' header filter names, which would admit every header of their trees.
if(NOT "${_build_tools_clang_tidy}" STREQUAL "")
    add_test(NAME clang_tidy_gate
        COMMAND ${CMAKE_COMMAND}
            -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
            -DSCRATCH_DIR=${PROJECT_BINARY_DIR}/clang_tidy_gate
            -DGENERATOR=${CMAKE_GENERATOR}
            -DCXX=${CMAKE_CXX_COMPILER}
            -DCLANG_TIDY=${_build_tools_clang_tidy}
            -DMAJOR=${BUILD_TOOLS_LLVM_MAJOR}
            -P ${CMAKE_CURRENT_SOURCE_DIR}/check_clang_tidy_gate.cmake)
endif()

# checks/check_workflow_options.cmake, over checkouts and trees that the test writes: workflows, local actions and caches of its
# own, each run with GITHUB_ACTIONS set or unset as the case takes it.
add_test(NAME test_workflow_options_fixtures
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/workflow_options
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_workflow_options_fixtures.cmake)

# checks/check_clang_tidy_workflow.cmake, over checkouts that the test writes: a clang-tidy workflow of two legs and one of one, in
# the layout that the check holds, each with a CMakePresets.json, and a refusal for each rule.
add_test(NAME test_clang_tidy_workflow_fixtures
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/clang_tidy_workflow_fixtures
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_clang_tidy_workflow_fixtures.cmake)

# checks/check_clang_tidy_config.cmake, over checkouts that the test writes, each a .clang-tidy, a .clangd, a root CMakeLists.txt
# and headers, in the shapes of flywheel-dag and cryptocogs, and a refusal for each rule.
add_test(NAME test_clang_tidy_config_fixtures
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/clang_tidy_config_fixtures
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_clang_tidy_config_fixtures.cmake)

# checks/check_warning_flags.cmake, over the trees of a project and of a parent project that the test writes, each a
# compile_commands.json and a CMakeCache.txt, so that it needs no compiler.
add_test(NAME test_warning_flags_fixtures
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/warning_flags_fixtures
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_warning_flags_fixtures.cmake)

# tools/check_public_leaks.py, which audits what a push publishes against a private denylist: its unittest suite, run under the
# root's Pipfile, over lists, trees and git repositories that it writes with made-up names. Not payload: vendor.cmake copies no
# tool. pipenv is required wherever the tests are on.
find_program(BUILD_TOOLS_PIPENV pipenv)
if(NOT BUILD_TOOLS_PIPENV)
    message(FATAL_ERROR "test_check_public_leaks runs under pipenv, which is not on PATH: install it (pipx install pipenv), run "
                        "`pipenv sync` at the root, or set BUILD_TOOLS_PIPENV to its path")
endif()
add_test(NAME test_check_public_leaks
    COMMAND ${BUILD_TOOLS_PIPENV} run python3 ${CMAKE_CURRENT_SOURCE_DIR}/test_check_public_leaks.py
    WORKING_DIRECTORY ${PROJECT_SOURCE_DIR})
set_tests_properties(test_check_public_leaks PROPERTIES
    ENVIRONMENT "PIPENV_PIPFILE=${PROJECT_SOURCE_DIR}/Pipfile;PIPENV_VERBOSITY=-1")
