# check_payload.cmake — test_payload: the payload of build-tools holds nothing that the checks of a project that takes it refuse.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DFLOOR=<version> -P check_payload.cmake
#
# The payload is what tools/vendor.cmake copies into a project, and that project's own checks read every file of its checkout, the
# copy included. So this reads the payload as vendor.cmake names it, in its line set(payload <entry>...), so that one list says what
# a project receives: each entry, a file or a directory of SOURCE_DIR, must be there, and every file below a directory is read but
# .DS_Store, which git leaves out of a commit; a directory that holds no other file is refused. Each file is read whole, comments and
# strings included, in any case, and holds four rules:
#
#   an issue                    no # followed by a digit, which covers a reference to an issue of any repository and a bare one,
#                               and no address with /issues/ or /pull/ followed by a number;
#   the plans                   no docs/ followed by plans, the directory of a project's plans: a check that must name it spells it
#                               docs/[p]lans;
#   a FetchContent declaration  no FetchContent_Declare followed by an open parenthesis, with or without white space or line breaks
#                               between them;
#   the floor                   every call of cmake_minimum_required, with or without white space before its parenthesis, says
#                               VERSION <FLOOR> and nothing more: no range, no FATAL_ERROR. Each script, a .cmake file directly in
#                               checks/, makes one; a check's data, in a directory below checks/, need not. No file in modules/
#                               makes one: a module runs in the scope of the project that includes it, and the call would reset that
#                               project's policies.
#
# FLOOR is the CMake floor of the projects that take build-tools, which build-tools cannot read. Each problem is reported as
# <path>:<line>: <rule>: <what is there>, or <path>: <rule>: ... where there is no line, and every one in one run. It fails at once,
# naming what it looks for, when there is no tools/vendor.cmake, or it has no payload line, or more than one.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of build-tools and must fail here.

cmake_minimum_required(VERSION 4.0)

set(usage "usage: cmake -DSOURCE_DIR=<repo> -DFLOOR=<version> -P check_payload.cmake")
foreach(var IN ITEMS SOURCE_DIR FLOOR)
    if("${${var}}" STREQUAL "")
        message(FATAL_ERROR "${var} is not set\n${usage}")
    endif()
endforeach()
if(NOT FLOOR MATCHES "^[0-9]+\\.[0-9]+(\\.[0-9]+(\\.[0-9]+)?)?$")
    message(FATAL_ERROR "FLOOR is '${FLOOR}', not a version <major>.<minor>[.<patch>[.<tweak>]]\n${usage}")
endif()
get_filename_component(source "${SOURCE_DIR}" ABSOLUTE)

# hits(<out> <text> <regex>): each match of <regex> in <text>, in order, as <offset>/<length>/<line>: where it starts, in bytes, how
# long it is, and the line that it starts on. The text is never made a list, so a semicolon or a bracket in it stays where it is.
function(hits out text regex)
    set(found "")
    set(rest "${text}")
    set(offset 0)
    set(line 1)
    while(rest MATCHES "${regex}")
        set(match "${CMAKE_MATCH_0}")
        string(FIND "${rest}" "${match}" at)
        string(LENGTH "${match}" length)
        string(SUBSTRING "${rest}" 0 ${at} before)
        string(REGEX MATCHALL "\n" breaks "${before}")
        list(LENGTH breaks count)
        math(EXPR line "${line} + ${count}")
        math(EXPR start "${offset} + ${at}")
        list(APPEND found "${start}/${length}/${line}")
        string(REGEX MATCHALL "\n" breaks "${match}")
        list(LENGTH breaks count)
        math(EXPR line "${line} + ${count}")
        math(EXPR next "${at} + ${length}")
        math(EXPR offset "${offset} + ${next}")
        string(SUBSTRING "${rest}" ${next} -1 rest)
    endwhile()
    set(${out} "${found}" PARENT_SCOPE)
endfunction()

# shown(<what> <line> <text> <hit>): the text of a hit of hits(), with each run of white space as one space, and its line.
function(shown what_var line_var text hit)
    string(REPLACE "/" ";" parts "${hit}")
    list(GET parts 0 start)
    list(GET parts 1 length)
    list(GET parts 2 line)
    string(SUBSTRING "${text}" ${start} ${length} what)
    string(REGEX REPLACE "[ \t\r\n]+" " " what "${what}")
    set(${what_var} "${what}" PARENT_SCOPE)
    set(${line_var} "${line}" PARENT_SCOPE)
endfunction()

# ── the payload ──────────────────────────────────────────────────────────────
set(vendor "tools/vendor.cmake")
set(payload_line "set(payload <entry>...)")
if(NOT EXISTS "${source}/${vendor}" OR IS_DIRECTORY "${source}/${vendor}")
    message(FATAL_ERROR "${source} has no ${vendor}, whose line ${payload_line} says what a project receives")
endif()
file(READ "${source}/${vendor}" text)
# The line is one of its own, so that a comment that quotes it is not it. A line break goes before the first line, so that a hit,
# which starts at the break before the line, has the line's number.
hits(payload_hits "\n${text}" "\n[ \t]*set\\(payload[ \t]+[^ \t)\n][^)\n]*\\)")
list(LENGTH payload_hits payload_count)
if(payload_count EQUAL 0)
    message(FATAL_ERROR "${source}/${vendor} has no line ${payload_line}, from which this test reads what a project receives: its "
                        "entries, each a file or a directory, on that one line")
endif()
if(payload_count GREATER 1)
    set(numbers "")
    foreach(hit IN LISTS payload_hits)
        string(REGEX REPLACE "^.*/" "" number "${hit}")
        list(APPEND numbers "${number}")
    endforeach()
    list(JOIN numbers ", " numbers)
    message(FATAL_ERROR "${source}/${vendor} has ${payload_count} lines ${payload_line}, at lines ${numbers}, and this test reads "
                        "what a project receives from the one line that says it")
endif()
shown(payload_text payload_at "\n${text}" "${payload_hits}")
string(REGEX REPLACE "^ ?set\\(payload (.*)\\)$" "\\1" entries "${payload_text}")
string(STRIP "${entries}" entries)
string(REPLACE " " ";" entries "${entries}")
list(JOIN entries " " entries_text)

set(problems "")
set(files "")
foreach(entry IN LISTS entries)
    set(path "${source}/${entry}")
    if(NOT EXISTS "${path}")
        string(APPEND problems "  ${vendor}:${payload_at}: the payload: ${entry} is not there\n")
    elseif(IS_DIRECTORY "${path}")
        file(GLOB_RECURSE found RELATIVE "${source}" "${path}/*")
        list(FILTER found EXCLUDE REGEX "(^|/)\\.DS_Store$")
        if(found STREQUAL "")
            string(APPEND problems "  ${vendor}:${payload_at}: the payload: ${entry} holds no file\n")
        endif()
        list(SORT found)
        list(APPEND files ${found})
    else()
        list(APPEND files "${entry}")
    endif()
endforeach()
list(LENGTH files file_count)

# ── the four rules ───────────────────────────────────────────────────────────
# Each is matched in the text in lower case, which is as long as the text, so that a hit is shown as it is written. The names that a
# rule refuses are spelled here so that this file does not read as them.
set(issue_regex "[a-z0-9_.-]*#[0-9]+|/(issues|pull)/[0-9]+")
set(plans_regex "docs/[p]lans")
set(fetch_regex "fetchcontent_[d]eclare[ \t\r\n]*\\(")
set(call_name "cmake_minimum_required")
set(call_regex "${call_name}[ \t\r\n]*\\([^)]*\\)")

set(scripts 0)
set(modules 0)
foreach(file IN LISTS files)
    file(READ "${source}/${file}" text)
    string(TOLOWER "${text}" lower)

    hits(found "${lower}" "${issue_regex}")
    foreach(hit IN LISTS found)
        shown(what line "${text}" "${hit}")
        string(APPEND problems "  ${file}:${line}: an issue: ${what}\n")
    endforeach()

    hits(found "${lower}" "${plans_regex}")
    foreach(hit IN LISTS found)
        shown(what line "${text}" "${hit}")
        string(APPEND problems "  ${file}:${line}: the plans: ${what}\n")
    endforeach()

    hits(found "${lower}" "${fetch_regex}")
    foreach(hit IN LISTS found)
        shown(what line "${text}" "${hit}")
        string(APPEND problems "  ${file}:${line}: a FetchContent declaration: ${what}\n")
    endforeach()

    set(module FALSE)
    if(file MATCHES "^modules/")
        set(module TRUE)
        math(EXPR modules "${modules} + 1")
    endif()
    hits(found "${lower}" "${call_regex}")
    foreach(hit IN LISTS found)
        shown(call line "${text}" "${hit}")
        string(REGEX REPLACE "^[^(]*\\((.*)\\)$" "\\1" arguments "${call}")
        string(STRIP "${arguments}" arguments)
        if(module)
            string(APPEND problems "  ${file}:${line}: the floor: ${call}, in a module\n")
        elseif(NOT arguments STREQUAL "VERSION ${FLOOR}")
            string(APPEND problems "  ${file}:${line}: the floor: ${call}, not VERSION ${FLOOR}\n")
        endif()
    endforeach()
    if(file MATCHES "^checks/[^/]+\\.cmake$")
        math(EXPR scripts "${scripts} + 1")
        if(found STREQUAL "")
            string(APPEND problems "  ${file}: the floor: no call of ${call_name}, in a script\n")
        endif()
    endif()
endforeach()

if(NOT problems STREQUAL "")
    message(FATAL_ERROR "the payload of ${source} (${entries_text}, as ${vendor} names it) holds what the checks of a project that "
                        "takes it refuse:\n"
                        "${problems}"
                        "A project's checks read every file of its copy. So the payload cites no issue: a check that must match a "
                        "reference spells its hash [#]. It points into no plans directory: a check that must name one spells it "
                        "docs/[p]lans. Nothing in it, comments included, reads as a FetchContent declaration. Each script, a .cmake "
                        "file directly in checks/, requires VERSION ${FLOOR} and nothing more, and no file in modules/ requires a "
                        "version, since a module runs in the scope of the project that includes it.")
endif()
message(STATUS "payload: ${file_count} files of ${entries_text} cite no issue, point into no plans directory and hold no "
               "FetchContent declaration; scripts requiring VERSION ${FLOOR}: ${scripts}; modules requiring none: ${modules}")
