# check_workflow_options.cmake — no workflow of a checkout names an option that the project's default alone sets.
#
# Run by a project's ctest as
#
#   cmake -DSOURCE_DIR=<dir> -DOPTIONS=<name>;... -P check_workflow_options.cmake
#
# An option of OPTIONS is one that CI leaves at the project's default, so that CI builds and tests what the default builds: a
# workflow that turns off the option that makes warnings errors runs a leg that a warning cannot fail. So no line of a workflow names
# one, comments aside. The check reads every workflow, a file directly in .github/workflows whose name ends in .yml or .yaml, and
# refuses each line that names an option of OPTIONS outside a comment, naming the file, the line and the option, every one in one
# run. It fails too when it finds no workflow, so that a moved directory cannot pass by reading nothing.
#
# A line names an option where the option's name stands in it as a whole word, in exact case, as CMake reads a name: with no letter,
# digit or underscore before or after it, but for the D of -D and the U of -U before it. So -DNAME=OFF, -UNAME, NAME: OFF and
# ${{ env.NAME }} name NAME, and NAME_X and MY_NAME do not.
#
# It reads YAML only so far as to find its comments, and each line on its own. A comment starts at a # that begins the line's content
# or follows white space, outside quotes, and runs to the end of the line. A quote runs from a ' to the next ', or from a " to the
# next " that no backslash escapes, on its line, or to the end of the line where none closes it. A line of a block scalar (run: |)
# is read the same way, so that a comment of the shell there is a comment too. A quote is a quote wherever it stands, in a quoted
# scalar, in a plain one or in a shell command: so a ' that YAML reads as a letter, as in a plain scalar it's, hides a comment after
# it on its line, and an option named there is refused. A quoted scalar or a shell string that spans lines is read one line at a
# time, so that a stray quote reaches no further than its line, and a line of such a string that starts with a # is taken for a
# comment.
#
# Paths are matched in exact case, as git and GitHub hold them, so that a checkout gets one verdict on every system: the directory
# is .github/workflows, spelled so, and a workflow's extension, .yml or .yaml, is read in any case, so that no file that GitHub might
# run goes unread.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of a project and must fail here.

cmake_minimum_required(VERSION 4.0)

set(usage "usage: cmake -DSOURCE_DIR=<dir> -DOPTIONS=<name>;... -P check_workflow_options.cmake")
if("${SOURCE_DIR}" STREQUAL "")
    message(FATAL_ERROR "SOURCE_DIR is not set\n${usage}")
endif()
if("${OPTIONS}" STREQUAL "")
    message(FATAL_ERROR "OPTIONS is not set: it names the options that no workflow may name\n${usage}")
endif()
set(bad "")
foreach(option IN LISTS OPTIONS)
    if(NOT option MATCHES "^[A-Za-z0-9_]+$")
        string(APPEND bad " '${option}'")
    endif()
endforeach()
if(NOT bad STREQUAL "")
    message(FATAL_ERROR "OPTIONS is '${OPTIONS}', and an entry of it is an option's name, of letters, digits and underscores, "
                        "which these are not:${bad}\n${usage}")
endif()
if(NOT IS_DIRECTORY "${SOURCE_DIR}")
    message(FATAL_ERROR "SOURCE_DIR ${SOURCE_DIR} is not a directory\n${usage}")
endif()
# The files are named relative to it, which takes an absolute path.
get_filename_component(source "${SOURCE_DIR}" ABSOLUTE)
set(options ${OPTIONS})
list(REMOVE_DUPLICATES options)
string(JOIN ", " options_text ${options})

# A name, then where it stands as a whole word: after the start of the line, a character of no name, or -D or -U, and before one
# of no name or the end of the line.
set(before "(^|[^A-Za-z0-9_]|-[DU])")
set(after "([^A-Za-z0-9_]|$)")
string(JOIN "|" names ${options})
set(any_regex "${before}(${names})${after}")

# code_of(<line> <out>): the line less its comment.
function(code_of line out)
    set(code "")
    set(rest "${line}")
    set(spaced TRUE)                        # whether what is before rest ends in white space, as the start of a line does
    while(NOT rest STREQUAL "")
        if(rest MATCHES "^#")
            if(spaced)
                break()                     # a comment, to the end of the line
            endif()
            set(token "#")                  # a # inside a word
        elseif(rest MATCHES "^(\"([^\"\\\\]|\\\\.)*\"|'[^']*')")
            set(token "${CMAKE_MATCH_1}")   # a quote, and what it holds
        elseif(rest MATCHES "^[\"']")
            string(APPEND code "${rest}")   # a quote that none closes on its line runs to its end
            break()
        else()
            string(REGEX MATCH "^[^#\"']+" token "${rest}")
        endif()
        string(APPEND code "${token}")
        set(spaced FALSE)
        if(token MATCHES "[ \t]$")
            set(spaced TRUE)
        endif()
        string(LENGTH "${token}" length)
        string(SUBSTRING "${rest}" ${length} -1 rest)
    endwhile()
    set(${out} "${code}" PARENT_SCOPE)
endfunction()

# ── the workflows ────────────────────────────────────────────────────────────
# Each directory is found in a listing of the one above it, which spells its name as the file system holds it, so that a name in
# another case is not taken for it where the file system ignores case.
set(workflows "")
file(GLOB top RELATIVE "${source}" "${source}/*")
if(".github" IN_LIST top)
    file(GLOB github RELATIVE "${source}/.github" "${source}/.github/*")
    if("workflows" IN_LIST github)
        file(GLOB workflows LIST_DIRECTORIES false RELATIVE "${source}" "${source}/.github/workflows/*")
        list(FILTER workflows INCLUDE REGEX "\\.([Yy][Mm][Ll]|[Yy][Aa][Mm][Ll])$")
        list(SORT workflows)
    endif()
endif()
list(LENGTH workflows count)
if(count EQUAL 0)
    message(FATAL_ERROR "found no workflow, a .yml or .yaml file directly in .github/workflows, in ${source}: a check of the "
                        "workflows that reads none holds nothing")
endif()

# ── each line ────────────────────────────────────────────────────────────────
set(problems "")
foreach(workflow IN LISTS workflows)
    file(READ "${source}/${workflow}" text)
    if(NOT text MATCHES "${any_regex}")
        continue()                          # it names no option, in a comment or out of one
    endif()
    # The lines one by one. The text is never made a list, so that a semicolon, a bracket or a backslash in it stays as it is.
    set(rest "${text}\n")
    set(number 0)
    while(NOT rest STREQUAL "")
        string(FIND "${rest}" "\n" at)
        string(SUBSTRING "${rest}" 0 ${at} line)
        math(EXPR at "${at} + 1")
        string(SUBSTRING "${rest}" ${at} -1 rest)
        math(EXPR number "${number} + 1")
        if(NOT line MATCHES "${any_regex}")
            continue()
        endif()
        code_of("${line}" code)
        string(REGEX REPLACE "[ \t]+" " " shown "${code}")
        string(STRIP "${shown}" shown)
        foreach(option IN LISTS options)
            if(code MATCHES "${before}${option}${after}")
                string(APPEND problems "  ${workflow}:${number}: ${option}: ${shown}\n")
            endif()
        endforeach()
    endwhile()
endforeach()

if(NOT problems STREQUAL "")
    message(FATAL_ERROR "the workflows of ${source} name an option that only the project's default may set (${options_text}), "
                        "outside a comment:\n"
                        "${problems}"
                        "A workflow that passes such an option builds and tests a configuration other than the default's. Take the "
                        "option out of the line, so that the default is the one place that sets it; a comment may name it.")
endif()
set(names "")
foreach(workflow IN LISTS workflows)
    get_filename_component(base "${workflow}" NAME)
    list(APPEND names "${base}")
endforeach()
string(JOIN ", " names_text ${names})
set(workflows_word "workflows")
if(count EQUAL 1)
    set(workflows_word "workflow")
endif()
message(STATUS "workflow options: no line of the ${count} ${workflows_word} (${names_text}) names ${options_text}, comments aside")
