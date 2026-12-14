# build-tools — CMake modules and check scripts that C++ projects share.
#
# Nothing is built here. A configure makes the tree whose ctest holds each module and check; the tests hand this tree's compiler and
# generator to the stub projects that they configure, which is why the project names a language.
#
# A tree is build/<kind>-<os>-<arch>, for one platform, as CMakePresets.json names it. Where build-tools is the top-level project,
# the guard of modules/build_tools_platform.cmake runs before project(), so that a tree that it refuses is left with no compiler
# detected: it refuses a tree whose name claims another platform than this host's (build/debug-linux-arm64 on a Mac), one of this
# host's named for a sanitizer, since build-tools has no sanitizer mode, and one that recorded another platform in
# BUILD_TOOLS_TREE_PLATFORM, where a tree that it accepts records this host's. test_tree_name holds it.
cmake_minimum_required(VERSION 4.0)

# Before project() there is no PROJECT_IS_TOP_LEVEL: this file is the top level where its directory is CMAKE_SOURCE_DIR.
if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
    include("${CMAKE_CURRENT_SOURCE_DIR}/modules/build_tools_platform.cmake")
    build_tools_guard_tree(RECORD BUILD_TOOLS_TREE_PLATFORM)
endif()

# VERSION is the one place the version is written. It is part of what a project copies, and the copy's modules read it.
file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/VERSION" _build_tools_version LIMIT_COUNT 1)
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/VERSION")
project(BUILD_TOOLS VERSION "${_build_tools_version}" LANGUAGES CXX)

# BUILD_TOOLS_CLANG_TIDY names a clang-tidy of the LLVM major that tests/CMakeLists.txt states. With one, tests/CMakeLists.txt
# registers clang_tidy_gate, which runs the gate of modules/build_tools_clang_tidy.cmake with it over stub projects; empty, the
# default, leaves that test out, and no other test needs clang-tidy. That module's build_tools_get_clang_tidy refuses a value that
# it cannot read as a program, OFF and ON among them, and a generator that writes no compile database of one configuration.
set(BUILD_TOOLS_CLANG_TIDY "" CACHE STRING "clang-tidy for clang_tidy_gate; empty leaves the test out")
include("${CMAKE_CURRENT_SOURCE_DIR}/modules/build_tools_clang_tidy.cmake")
build_tools_get_clang_tidy(_build_tools_clang_tidy REQUESTED "${BUILD_TOOLS_CLANG_TIDY}" GENERATOR "${CMAKE_GENERATOR}"
                           OPTION_NAME BUILD_TOOLS_CLANG_TIDY)

include(CTest)
# clang_tidy_gate is one of the tests, so a tool with BUILD_TESTING off names a gate that never runs, and is refused.
# test_clang_tidy_option holds it.
if(NOT "${_build_tools_clang_tidy}" STREQUAL "" AND NOT BUILD_TESTING)
    message(FATAL_ERROR "BUILD_TOOLS_CLANG_TIDY names a clang-tidy, ${BUILD_TOOLS_CLANG_TIDY}, for clang_tidy_gate, which is one of "
                        "the tests, and BUILD_TESTING is off: turn BUILD_TESTING on, or leave BUILD_TOOLS_CLANG_TIDY empty")
endif()
if(BUILD_TESTING)
    add_subdirectory(tests)
endif()
