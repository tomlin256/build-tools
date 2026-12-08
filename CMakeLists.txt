# build-tools — CMake modules and check scripts that C++ projects share.
#
# Nothing is built here. A configure makes the tree whose ctest holds each module and check; the tests hand this tree's compiler and
# generator to the stub projects that they configure, which is why the project names a language.
cmake_minimum_required(VERSION 4.0)

# VERSION is the one place the version is written. It is part of what a project copies, and the copy's modules read it.
file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/VERSION" _build_tools_version LIMIT_COUNT 1)
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/VERSION")
project(BUILD_TOOLS VERSION "${_build_tools_version}" LANGUAGES CXX)

include(CTest)
if(BUILD_TESTING)
    add_subdirectory(tests)
endif()
