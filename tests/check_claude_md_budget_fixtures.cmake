# check_claude_md_budget_fixtures.cmake — test_claude_md_budget_fixtures: checks/check_claude_md_budget.cmake accepts the files that
# Claude Code loads when each is within its limit, and refuses the others, naming each.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_claude_md_budget_fixtures.cmake
#
# It writes small checkouts under a new directory below SCRATCH_DIR each run, and runs SOURCE_DIR/checks/check_claude_md_budget.cmake
# over each with ROOT_BYTES=40, FILE_CHARS=60 and IMPORT_BYTES=30 where a case does not say otherwise. The limits are small and differ
# from each other, so that a check that held a file to a number of its own in place of the parameter, or to another file's limit,
# fails here.
#
# What it holds:
#
#   - accepts, and its report is each file that it measured, in order, with its size: every limit met exactly, with SOURCE_DIR as
#     a whole path, as one relative to the working directory and as one that ends in a slash; a nested CLAUDE.md over the cap in
#     bytes and at it in characters; a top CLAUDE.md at its budget in bytes and at the cap in characters, both in multibyte
#     characters; files over every limit below each directory that the check skips (build*, cmake-build-*, .git, .claude and
#     .cache at the top, node_modules at any depth), none of which is in the report, and beside them a file at the top named
#     build.md, which is no such directory;
#   - refuses, and the problems that it names are exactly the tree's: a top CLAUDE.md one byte over, one over in bytes through
#     multibyte characters, and one over the cap in characters within its budget in bytes; a nested CLAUDE.md one character over,
#     single-byte and multibyte; a CLAUDE.md named in another case, claude.md at the top over its budget and docs/Claude.MD over
#     the cap, the same on every system, beside a name that only holds claude.md, which is not read; a CLAUDE.md over the cap below
#     a directory named as a skipped one, but not at the top; no CLAUDE.md at the top, alone and with other problems; an import one
#     byte over, one over in bytes through multibyte characters, a missing one and a directory; every problem of a tree in one run;
#   - the usage, each refusal naming what is wrong and the usage: IMPORTS without IMPORT_BYTES, and IMPORT_BYTES without IMPORTS; a
#     limit that is not set, or not a count; no SOURCE_DIR, an empty one, and one that is not a directory.
#
# Its multibyte texts are an em dash, three bytes, and "x—…ø", four characters in 1, 3, 3 and 2 bytes whose continuation bytes start
# with each hex digit from 8 to b.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the script and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_claude_md_budget_fixtures.cmake")
    endif()
endforeach()
set(script "${SOURCE_DIR}/checks/check_claude_md_budget.cmake")
if(NOT EXISTS "${script}")
    message(FATAL_ERROR "test_claude_md_budget_fixtures: ${script} does not exist")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${SCRATCH_DIR}/run-${suffix}")
file(MAKE_DIRECTORY "${scratch}")
set(failures "")
set(cases 0)

set(one_byte "x")
set(three_bytes "—")
set(mixed "x—…ø")

# put(<tree> <file> <unit> <count> [<tail>]): the file <scratch>/<tree>/<file>, holding <unit> <count> times and then <tail>.
function(put tree file unit count)
    string(REPEAT "${unit}" ${count} text)
    file(WRITE "${scratch}/${tree}/${file}" "${text}${ARGN}")
endfunction()

# lines_matching(<out> <text> <regex>): the first group of each line of <text> that matches <regex>, as a list. The characters that
# a CMake list gives meaning to are replaced first, so that a line can be an item of one.
function(lines_matching out text regex)
    string(REPLACE ";" "<semicolon>" text "${text}")
    string(REPLACE "[" "<lbracket>" text "${text}")
    string(REPLACE "]" "<rbracket>" text "${text}")
    string(REPLACE "\n" ";" lines "${text}")
    set(found "")
    foreach(line IN LISTS lines)
        if(line MATCHES "${regex}")
            list(APPEND found "${CMAKE_MATCH_1}")
        endif()
    endforeach()
    set(${out} "${found}" PARENT_SCOPE)
endfunction()

# run(<tree> <argument>...): the check over <scratch>/<tree>, or with no SOURCE_DIR when <tree> is empty, each argument passed as
# one, in the working directory <scratch>. Sets r_rc; r_report, the lines of the report that a pass prints, each a file and its
# size; r_problems, the problems that a refusal names, which CMake prints indented by four spaces since each line of them starts
# with white space; and r_text, the output and the error output with each run of white space as one space.
function(run tree)
    set(arguments "")
    if(NOT tree STREQUAL "")
        list(APPEND arguments "-DSOURCE_DIR=${scratch}/${tree}")
    endif()
    if(ARGC GREATER 1)
        math(EXPR last "${ARGC} - 1")
        foreach(i RANGE 1 ${last})
            string(REPLACE ";" "\\;" argument "${ARGV${i}}")
            list(APPEND arguments "${argument}")
        endforeach()
    endif()
    execute_process(COMMAND "${CMAKE_COMMAND}" ${arguments} -P "${script}" WORKING_DIRECTORY "${scratch}"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    lines_matching(report "${out}" "^  ([^ ].*)$")
    lines_matching(problems "${err}" "^    ([^ ].*)$")
    string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
    set(r_rc "${rc}" PARENT_SCOPE)
    set(r_report "${report}" PARENT_SCOPE)
    set(r_problems "${problems}" PARENT_SCOPE)
    set(r_text "${text}" PARENT_SCOPE)
endfunction()

# expect(<label> <verdict> <tree> <want> <argument>...): runs the check over <tree> with the arguments, as run() does. <verdict> is
#   PASS     it passes, and the lines of its report are <want>, a list, in order;
#   REFUSE   it fails, and the problems that it names are <want>, a list, in order;
#   USAGE    it fails, and what it prints says each of <want>, a list.
function(expect label verdict tree want)
    set(arguments "")
    if(ARGC GREATER 4)
        math(EXPR last "${ARGC} - 1")
        foreach(i RANGE 4 ${last})
            string(REPLACE ";" "\\;" argument "${ARGV${i}}")
            list(APPEND arguments "${argument}")
        endforeach()
    endif()
    run("${tree}" ${arguments})
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)

    set(failure "")
    set(got "")
    if(verdict STREQUAL "PASS")
        if(NOT r_rc EQUAL 0)
            set(failure "refused, want a pass: ${r_text}")
        else()
            set(got "${r_report}")
        endif()
    elseif(r_rc EQUAL 0)
        set(failure "passed, want a refusal: ${r_text}")
    elseif(verdict STREQUAL "REFUSE")
        set(got "${r_problems}")
    else()
        foreach(needle IN LISTS want)
            string(FIND "${r_text}" "${needle}" at)
            if(at EQUAL -1)
                string(APPEND failure "the refusal does not say '${needle}'. ")
            endif()
        endforeach()
        if(NOT failure STREQUAL "")
            string(APPEND failure "It says: ${r_text}")
        endif()
    endif()
    if(failure STREQUAL "" AND NOT verdict STREQUAL "USAGE" AND NOT "${got}" STREQUAL "${want}")
        string(REPLACE ";" "\n      " want_text "${want}")
        string(REPLACE ";" "\n      " got_text "${got}")
        set(failure "want:\n      ${want_text}\n    got:\n      ${got_text}\n    from: ${r_text}")
    endif()
    if(NOT failure STREQUAL "")
        set(failures "${failures}\n  ${label}: ${failure}" PARENT_SCOPE)
    endif()
endfunction()

set(limits -DROOT_BYTES=40 -DFILE_CHARS=60)

# ── accepts ──────────────────────────────────────────────────────────────────
# Each limit met exactly. A file is held to its own limit only: the nested CLAUDE.md is over the top one's budget in bytes.
put(at_the_limits CLAUDE.md "${one_byte}" 40)
put(at_the_limits docs/CLAUDE.md "${one_byte}" 60)
put(at_the_limits docs/rules.md "${one_byte}" 30)
set(want "CLAUDE.md: 40 bytes, 40 characters" "docs/CLAUDE.md: 60 bytes, 60 characters" "docs/rules.md: 30 bytes, an import")
expect("each limit met exactly" PASS at_the_limits "${want}" ${limits} -DIMPORTS=docs/rules.md -DIMPORT_BYTES=30)
# The same checkout, named relative to the working directory, and with a slash at the end.
foreach(source IN ITEMS at_the_limits "${scratch}/at_the_limits/")
    expect("each limit met exactly, SOURCE_DIR=${source}" PASS "" "${want}"
           "-DSOURCE_DIR=${source}" ${limits} -DIMPORTS=docs/rules.md -DIMPORT_BYTES=30)
endforeach()

# A CLAUDE.md is held to the cap in characters: 15 times the four-character text are 60 characters and 135 bytes.
put(nested_in_characters CLAUDE.md "${one_byte}" 10)
put(nested_in_characters sub/CLAUDE.md "${mixed}" 15)
set(want "CLAUDE.md: 10 bytes, 10 characters" "sub/CLAUDE.md: 135 bytes, 60 characters")
expect("a nested CLAUDE.md at the cap in characters and over it in bytes" PASS nested_in_characters "${want}" ${limits})

put(top_in_characters CLAUDE.md "${mixed}" 15)
expect("the top CLAUDE.md at its budget in bytes and at the cap in characters" PASS top_in_characters
       "CLAUDE.md: 135 bytes, 60 characters" -DROOT_BYTES=135 -DFILE_CHARS=60)

# A build tree, .git, a worktree under .claude and an editor's cache at the top, and node_modules at any depth, hold other projects'
# files or copies of this one, so a CLAUDE.md over every limit there is not read.
put(skipped CLAUDE.md "${one_byte}" 10)
put(skipped web/CLAUDE.md "${one_byte}" 10)
foreach(file IN ITEMS build/CLAUDE.md build/debug-macos-arm64/_deps/dep-src/CLAUDE.md build-linux/CLAUDE.md
                      cmake-build-debug/CLAUDE.md .git/CLAUDE.md .claude/worktrees/copy/CLAUDE.md .cache/clangd/CLAUDE.md
                      node_modules/package/CLAUDE.md web/node_modules/CLAUDE.md web/node_modules/package/CLAUDE.md)
    put(skipped "${file}" "${one_byte}" 100)
endforeach()
set(want "CLAUDE.md: 10 bytes, 10 characters" "web/CLAUDE.md: 10 bytes, 10 characters")
expect("files over every limit below the directories that the check skips" PASS skipped "${want}" ${limits})

# Only a directory at the top is a build tree: a file there named build.md is no such directory, and build-x/ is one.
put(build_names CLAUDE.md "${one_byte}" 10)
put(build_names build.md "${one_byte}" 100)
put(build_names build-x/CLAUDE.md "${one_byte}" 100)
expect("a file build.md at the top, and a directory build-x/ that is skipped" PASS build_names
       "CLAUDE.md: 10 bytes, 10 characters" ${limits})

# ── refuses ──────────────────────────────────────────────────────────────────
put(top_one_byte_over CLAUDE.md "${one_byte}" 41)
expect("the top CLAUDE.md one byte over" REFUSE top_one_byte_over
       "CLAUDE.md is 41 bytes, over the 40 that ROOT_BYTES allows" ${limits})

# The top CLAUDE.md is held in bytes, the unit that its cost is paid in: 14 em dashes are 42 bytes and 14 characters.
put(top_in_bytes CLAUDE.md "${three_bytes}" 14)
expect("the top CLAUDE.md over in bytes through multibyte characters" REFUSE top_in_bytes
       "CLAUDE.md is 42 bytes, over the 40 that ROOT_BYTES allows" ${limits})

# And to the cap in characters, as every CLAUDE.md is: 61 characters in 136 bytes, within a budget of 200 bytes.
put(top_over_the_cap CLAUDE.md "${mixed}" 15 "${one_byte}")
expect("the top CLAUDE.md over the cap in characters, within its budget in bytes" REFUSE top_over_the_cap
       "CLAUDE.md is 61 characters, over the 60 that FILE_CHARS allows" -DROOT_BYTES=200 -DFILE_CHARS=60)

put(nested_one_over CLAUDE.md "${one_byte}" 10)
put(nested_one_over a/b/CLAUDE.md "${one_byte}" 61)
expect("a nested CLAUDE.md one character over" REFUSE nested_one_over
       "a/b/CLAUDE.md is 61 characters, over the 60 that FILE_CHARS allows" ${limits})

# A multibyte character counts once, and an em dash after 60 characters is the 61st.
put(nested_one_over_multibyte CLAUDE.md "${one_byte}" 10)
put(nested_one_over_multibyte a/CLAUDE.md "${mixed}" 15 "${three_bytes}")
expect("a nested CLAUDE.md one multibyte character over" REFUSE nested_one_over_multibyte
       "a/CLAUDE.md is 61 characters, over the 60 that FILE_CHARS allows" ${limits})

# A CLAUDE.md is known by its name in any case, at the top and below it, on every system, and one at the top in any case is held to
# the top one's budget; a name that only holds claude.md is not one.
put(any_case claude.md "${one_byte}" 41)
put(any_case docs/Claude.MD "${one_byte}" 61)
put(any_case docs/claude.md.txt "${one_byte}" 100)
set(want
    "claude.md is 41 bytes, over the 40 that ROOT_BYTES allows"
    "docs/Claude.MD is 61 characters, over the 60 that FILE_CHARS allows")
expect("a CLAUDE.md named in another case, at the top and below it" REFUSE any_case "${want}" ${limits})

# Only the top of the checkout holds what is not its own: below it, a directory named as a skipped one is read.
put(skipped_at_the_top_only CLAUDE.md "${one_byte}" 10)
foreach(directory IN ITEMS .cache .claude .git build cmake-build-debug)
    put(skipped_at_the_top_only "docs/${directory}/CLAUDE.md" "${one_byte}" 61)
endforeach()
set(want
    "docs/.cache/CLAUDE.md is 61 characters, over the 60 that FILE_CHARS allows"
    "docs/.claude/CLAUDE.md is 61 characters, over the 60 that FILE_CHARS allows"
    "docs/.git/CLAUDE.md is 61 characters, over the 60 that FILE_CHARS allows"
    "docs/build/CLAUDE.md is 61 characters, over the 60 that FILE_CHARS allows"
    "docs/cmake-build-debug/CLAUDE.md is 61 characters, over the 60 that FILE_CHARS allows")
expect("a CLAUDE.md below a directory named as a skipped one, not at the top" REFUSE skipped_at_the_top_only "${want}" ${limits})

# A check that finds nothing to measure is a failure, not a pass, and it goes on to report the rest.
set(no_top "no CLAUDE.md at the top, which every session loads: a check that found nothing to measure would hold nothing")
put(no_top docs/CLAUDE.md "${one_byte}" 10)
expect("no CLAUDE.md at the top" REFUSE no_top "${no_top}" ${limits})
put(no_top_and_more a/CLAUDE.md "${one_byte}" 61)
set(want
    "${no_top}"
    "a/CLAUDE.md is 61 characters, over the 60 that FILE_CHARS allows"
    "docs/gone.md is missing, and IMPORTS names it")
expect("no CLAUDE.md at the top, with other problems" REFUSE no_top_and_more "${want}"
       ${limits} -DIMPORTS=docs/gone.md -DIMPORT_BYTES=30)

# An import is held in bytes: 11 em dashes are 33 bytes and 11 characters.
put(imports CLAUDE.md "${one_byte}" 10)
put(imports docs/at_the_limit.md "${one_byte}" 30)
put(imports docs/one_over.md "${one_byte}" 31)
put(imports docs/dashes.md "${three_bytes}" 11)
file(MAKE_DIRECTORY "${scratch}/imports/docs/directory")
expect("an import one byte over" REFUSE imports "docs/one_over.md is 31 bytes, over the 30 that IMPORT_BYTES allows"
       ${limits} "-DIMPORTS=docs/at_the_limit.md;docs/one_over.md" -DIMPORT_BYTES=30)
expect("an import over in bytes through multibyte characters" REFUSE imports
       "docs/dashes.md is 33 bytes, over the 30 that IMPORT_BYTES allows" ${limits} -DIMPORTS=docs/dashes.md -DIMPORT_BYTES=30)
expect("a missing import" REFUSE imports "docs/gone.md is missing, and IMPORTS names it"
       ${limits} "-DIMPORTS=docs/at_the_limit.md;docs/gone.md" -DIMPORT_BYTES=30)
expect("an import that is a directory" REFUSE imports "docs/directory is a directory, and IMPORTS names files"
       ${limits} -DIMPORTS=docs/directory -DIMPORT_BYTES=30)

# Every problem of a tree in one run: the top CLAUDE.md over both of its limits, a nested one over the cap, an import over its
# budget and one missing.
put(every_problem CLAUDE.md "${one_byte}" 61)
put(every_problem a/CLAUDE.md "${one_byte}" 61)
put(every_problem docs/rules.md "${one_byte}" 31)
set(want
    "CLAUDE.md is 61 bytes, over the 40 that ROOT_BYTES allows"
    "CLAUDE.md is 61 characters, over the 60 that FILE_CHARS allows"
    "a/CLAUDE.md is 61 characters, over the 60 that FILE_CHARS allows"
    "docs/rules.md is 31 bytes, over the 30 that IMPORT_BYTES allows"
    "docs/gone.md is missing, and IMPORTS names it")
expect("every problem in one run" REFUSE every_problem "${want}"
       ${limits} "-DIMPORTS=docs/rules.md;docs/gone.md" -DIMPORT_BYTES=30)

# ── the usage ────────────────────────────────────────────────────────────────
set(usage "usage: cmake -DSOURCE_DIR=<dir> -DROOT_BYTES=<n> -DFILE_CHARS=<n>")
expect("IMPORTS without IMPORT_BYTES" USAGE at_the_limits "IMPORT_BYTES is not set;${usage}" ${limits} -DIMPORTS=docs/rules.md)
expect("IMPORT_BYTES without IMPORTS" USAGE at_the_limits "IMPORTS names no file;${usage}" ${limits} -DIMPORT_BYTES=30)
expect("IMPORT_BYTES with IMPORTS of empty entries" USAGE at_the_limits "IMPORTS names no file;${usage}"
       ${limits} "-DIMPORTS=;" -DIMPORT_BYTES=30)

foreach(limit IN ITEMS ROOT_BYTES FILE_CHARS)
    set(given ${limits})
    list(FILTER given EXCLUDE REGEX "^-D${limit}=")
    expect("no ${limit}" USAGE at_the_limits "${limit} is not set;${usage}" ${given})
endforeach()
# Each value that is not a count of at least one, the ones that CMake's comparisons read as a number among them.
foreach(limit IN ITEMS ROOT_BYTES FILE_CHARS IMPORT_BYTES)
    foreach(value IN ITEMS "" 0 40k -40 4e1)
        set(given ${limits} -DIMPORTS=docs/rules.md -DIMPORT_BYTES=30)
        list(FILTER given EXCLUDE REGEX "^-D${limit}=")
        set(needle "${limit} is '${value}', not a count of at least one")
        if(value STREQUAL "")
            set(needle "${limit} is not set")
        endif()
        expect("${limit}='${value}'" USAGE at_the_limits "${needle};${usage}" ${given} "-D${limit}=${value}")
    endforeach()
endforeach()

expect("no SOURCE_DIR" USAGE "" "SOURCE_DIR is not set;${usage}" ${limits})
expect("an empty SOURCE_DIR" USAGE "" "SOURCE_DIR is not set;${usage}" -DSOURCE_DIR= ${limits})
foreach(tree IN ITEMS nowhere at_the_limits/CLAUDE.md)
    expect("a SOURCE_DIR that is not a directory: ${tree}" USAGE "${tree}"
           "SOURCE_DIR is '${scratch}/${tree}', which is not a directory;${usage}" ${limits})
endforeach()

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_claude_md_budget_fixtures failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_claude_md_budget_fixtures: ok (${cases} cases)")
