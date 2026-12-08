# build-tools' own tests: a cmake -P script for each module and check, with the cases it must accept and refuse. A script takes its
# subject as a parameter, so that a hand-made change to a scratch copy must fail it.

# VERSION is one line X.Y.Z that says what project() read.
add_test(NAME test_version
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
        -DPROJECT_VERSION=${PROJECT_VERSION}
        -DSCRATCH_DIR=${CMAKE_CURRENT_BINARY_DIR}/version
        -P ${CMAKE_CURRENT_SOURCE_DIR}/check_version.cmake)
