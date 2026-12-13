# check_workflow_options_fixtures.cmake — test_workflow_options_fixtures: checks/check_workflow_options.cmake refuses each line of a
# workflow, or of a local action that one uses, that names an option outside a comment of YAML's, naming the file, the line, the
# option and the line's text, and each uses: and each file that it cannot read; reads the tree's cache where it is given one; and
# accepts every other line.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_workflow_options_fixtures.cmake
#
# It writes checkouts and trees under SCRATCH_DIR and runs SOURCE_DIR/checks/check_workflow_options.cmake over each, from
# SCRATCH_DIR, with GITHUB_ACTIONS set or unset for each case, since CI sets it. A refusal's report is compared whole, a line for
# each problem, in order.
#
# What it holds:
#
#   - accepts: workflows that name the option in YAML's comments only, beside longer names, after each kind of node and in each
#     place a comment may stand (a plain or quoted scalar with escapes, a flow collection, an anchor, an alias, a tag, a block
#     scalar's header and the line that ends the block, a document's start and end, a byte order mark, a tab at a line's start),
#     a comment line between a key and its block's header, a plain scalar's next line that starts with --- and a quote, a shell's
#     escapes and a quote left open before a # in a plain scalar, whose comment YAML drops before a shell reads the run, a .yaml
#     workflow with no last line break; and files that are not workflows: at the top, in .github, in a subdirectory, a README,
#     ci.yml.off, xyml, and a directory named dir.yml;
#   - rejects: each line that names the option in code: a key, a quoted scalar's # in each kind of quote, a -D, a -U, a -D with a
#     space, a :BOOL, a ${{ env }}, an a#b, a NAME.OLD, a quote after a , in a flow collection, a block scalar's lines (a shell's
#     comment, a \ that joins the next line, a quote that an earlier line left open, a shell's escapes), the extent of a block
#     (with an indentation indicator, with its header on the next line, after an anchored key, after a flow sequence as its key,
#     past a blank line, as a document's root), white space shown as one space, the extensions .yaml, .YAML and .Yml, and line
#     ends in CR LF, in a lone CR and in a CR before a CR LF; files refused unread for a NEL, a LS, a PS and a NUL byte; and what
#     the report says to do;
#   - read whole: the lines after a quoted scalar or a flow collection that does not close on its line, a tab that indents a node,
#     text after a node, glued to it or after a document's end, and a block's header whose key the check cannot find, as at its
#     key's column; the word uses in such a line;
#   - two options, in each order, and an option given twice, which is reported once;
#   - no workflow: a checkout with none, a workflows directory that holds none, and .github or workflows in another case;
#   - the usage: SOURCE_DIR not set, empty, not there, a file, or relative; OPTIONS not set, empty, or with an entry that is no name;
#     BINARY_DIR empty;
#   - local actions: a local uses: followed to action.yml and action.yaml, its value plain, quoted or with white space around it in
#     quotes, its key in another case, with an escape, explicit, or an alias; a key in single quotes with a \, which is no uses; an
#     action that uses another and itself, and a reusable workflow, each read once; a uses: refused for a path that is not there,
#     holds no action (with an Action.yml, or an action.yml that is a directory), is in another case, holds .., is a file, starts
#     with no ./, holds an escape or an @, or a value that is not a scalar on the key's line, and for a next line that may go on its
#     value; and the status line with one action, with a key at its uses:'s column after it, and with two;
#   - the tree: each false value refused in GitHub Actions, and each true one accepted; GITHUB_ACTIONS unset, false or TRUE, which
#     reads no value, and GitHub Actions with no BINARY_DIR; each form of an entry as CMake reads it, a line just after a help line
#     among them, the last one of two, and lines that are no entry beside one; a cache with no entry and a tree with no cache,
#     refused in any environment; two options; a relative BINARY_DIR; and a workflow's problem and the tree's in one run;
#   - the shapes: a workflow of the shapes that projects' workflows have (env at each level, a matrix, ${{ env }}, a long run with
#     shell comments), with a name in six places, accepted where it is not the option and refused at each where it is;
#   - a long workflow, whose naming line lies past its first 4 KiB.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the script and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_workflow_options_fixtures.cmake")
    endif()
endforeach()
set(script "${SOURCE_DIR}/checks/check_workflow_options.cmake")
if(NOT EXISTS "${script}")
    message(FATAL_ERROR "test_workflow_options_fixtures: ${script} does not exist")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${SCRATCH_DIR}/run-${suffix}")
file(MAKE_DIRECTORY "${scratch}")
set(failures "")
set(cases 0)

set(tab "\t")
string(ASCII 194 133 nel)
string(ASCII 226 128 168 ls)
string(ASCII 226 128 169 ps)
string(ASCII 239 187 191 bom)

# put(<checkout> <file> <text> [<line end>]): the file <scratch>/<checkout>/<file>, holding the text with each <tab>, <nel>, <ls>,
# <ps> and <bom> the character it names, and each line feed the <line end> where one is given. The text is one argument, so a
# semicolon or a bracket in it stays where it is.
function(put checkout file text)
    foreach(mark IN ITEMS tab nel ls ps bom)
        string(REPLACE "<${mark}>" "${${mark}}" text "${text}")
    endforeach()
    if(ARGC GREATER 3)
        string(REPLACE "\n" "${ARGV3}" text "${text}")
    endif()
    get_filename_component(directory "${scratch}/${checkout}/${file}" DIRECTORY)
    file(MAKE_DIRECTORY "${directory}")
    file(WRITE "${scratch}/${checkout}/${file}" "${text}")
endfunction()

# check(<prefix> <env> <argument>...): the check, run from the scratch directory with each <argument> passed as one, so that the
# semicolons of a list stay in it, and with GITHUB_ACTIONS set to <env>, or unset where <env> is -. Sets <prefix>_rc,
# <prefix>_text, the output and the error output as they are, and <prefix>_flat, the same with each run of white space as one space.
function(check prefix env)
    if(env STREQUAL "-")
        set(environment --unset=GITHUB_ACTIONS)
    else()
        set(environment "GITHUB_ACTIONS=${env}")
    endif()
    set(arguments "")
    foreach(i RANGE 2 ${ARGC})
        if(i LESS ARGC)
            string(REPLACE ";" "\\;" argument "${ARGV${i}}")
            list(APPEND arguments "${argument}")
        endif()
    endforeach()
    execute_process(COMMAND "${CMAKE_COMMAND}" -E env ${environment} "${CMAKE_COMMAND}" ${arguments} -P "${script}"
        WORKING_DIRECTORY "${scratch}" RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " flat "${out} ${err}")
    set(${prefix}_rc "${rc}" PARENT_SCOPE)
    set(${prefix}_text "${out}\n${err}" PARENT_SCOPE)
    set(${prefix}_flat "${flat}" PARENT_SCOPE)
endfunction()

# over(<prefix> <checkout> <options>): the check over <scratch>/<checkout> with OPTIONS=<options>, a list, and GITHUB_ACTIONS unset.
function(over prefix checkout options)
    check(r - "-DSOURCE_DIR=${scratch}/${checkout}" "-DOPTIONS=${options}")
    foreach(part IN ITEMS rc text flat)
        set(${prefix}_${part} "${r_${part}}" PARENT_SCOPE)
    endforeach()
endfunction()

# encode(<out> <text>): the text with the characters that a list gives meaning to written as others, which a report never holds.
function(encode out text)
    string(REPLACE "\\" "<backslash>" text "${text}")
    string(REPLACE ";" "<semicolon>" text "${text}")
    string(REPLACE "[" "<lbracket>" text "${text}")
    string(REPLACE "]" "<rbracket>" text "${text}")
    set(${out} "${text}" PARENT_SCOPE)
endfunction()

# report_lines(<out> <text>): the lines of a refusal that name a problem, which the check indents and CMake indents again, each
# encoded, in order, as one list.
function(report_lines out text)
    encode(text "${text}")
    string(REPLACE "\n" ";" lines "${text}")
    set(found "")
    foreach(line IN LISTS lines)
        if(line MATCHES "^    ([^ ].*)$")
            list(APPEND found "${CMAKE_MATCH_1}")
        endif()
    endforeach()
    set(${out} "${found}" PARENT_SCOPE)
endfunction()

# expect_pass(<label> <prefix> <status>): the run whose results are <prefix>_* passed, and its status line says <status>.
function(expect_pass label prefix status)
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(NOT ${prefix}_rc EQUAL 0)
        set(failures "${failures}\n  ${label}: refused, want a pass: ${${prefix}_flat}" PARENT_SCOPE)
        return()
    endif()
    string(FIND "${${prefix}_flat}" "${status}" at)
    if(at EQUAL -1)
        set(failures "${failures}\n  ${label}: the status line does not say '${status}': ${${prefix}_flat}" PARENT_SCOPE)
    endif()
endfunction()

# expect_report(<label> <prefix> <line>...): the run whose results are <prefix>_* refused, and the lines of its report are exactly
# <line>..., in order.
function(expect_report label prefix)
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    report_lines(got "${${prefix}_text}")
    set(want "")
    foreach(i RANGE 2 ${ARGC})
        if(i LESS ARGC)
            encode(line "${ARGV${i}}")
            list(APPEND want "${line}")
        endif()
    endforeach()
    if(${prefix}_rc EQUAL 0)
        set(failures "${failures}\n  ${label}: passed, want a refusal" PARENT_SCOPE)
    elseif(NOT "${got}" STREQUAL "${want}")
        string(REPLACE ";" "\n      " want_text "${want}")
        string(REPLACE ";" "\n      " got_text "${got}")
        set(failure "\n  ${label}: the report is not the lines that the checkout holds.\n    want:\n      ${want_text}\n")
        string(APPEND failure "    got:\n      ${got_text}")
        set(failures "${failures}${failure}" PARENT_SCOPE)
    endif()
endfunction()

# expect_refused(<label> <prefix> <needles>): the run whose results are <prefix>_* refused, saying each of <needles>, a list.
function(expect_refused label prefix needles)
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(${prefix}_rc EQUAL 0)
        set(failures "${failures}\n  ${label}: passed, want a refusal" PARENT_SCOPE)
        return()
    endif()
    set(missing "")
    foreach(needle IN LISTS needles)
        string(FIND "${${prefix}_flat}" "${needle}" at)
        if(at EQUAL -1)
            string(APPEND missing "\n  ${label}: the refusal does not say '${needle}': ${${prefix}_flat}")
        endif()
    endforeach()
    set(failures "${failures}${missing}" PARENT_SCOPE)
endfunction()

# ── accepts ──────────────────────────────────────────────────────────────────
# The option in comments only, and longer names beside it, so that each line is read.
put(accepts .github/workflows/ci.yml [=[
# FOO_WERROR is not passed here: the project's default sets it.
name: CI

on:
  push:
    branches: [ "main" ]  # FOO_WERROR stays at its default

env:
  PRESET: release-linux-x86_64 # -DFOO_WERROR=OFF would relax it
  FOO_WERROR_X: "a longer name" # beside FOO_WERROR in a comment
  MY_FOO_WERROR: '-DFOO_WERRORX=1' # FOO_WERROR
  FOO_WERROR2: -D2FOO_WERROR -DDFOO_WERROR -XFOO_WERROR # FOO_WERROR
  aFOO_WERROR: FOO_WERRORb # FOO_WERROR
  NOTE: a plain scalar, whose next line
    --- "starts with dashes # FOO_WERROR, in a comment, since a quote in a plain scalar is a letter

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
    - uses: actions/checkout@v6
      # An indented comment: -DFOO_WERROR=OFF.
    - name: Configure
      run: cmake --preset x -DFOO_WERROR_X=OFF -UMY_FOO_WERROR # not -DFOO_WERROR=OFF
    - name: Build
      run: "cmake --build --preset x" # FOO_WERROR, after a double-quoted scalar
    - name: Test
      run: 'ctest --preset x'<tab># -UFOO_WERROR, after a single-quoted scalar and a tab
    - run: ctest --preset x<tab># -UFOO_WERROR, after a plain scalar and a tab
    - run: echo it's # -DFOO_WERROR=OFF, after a ' that YAML reads as a letter
    - run: cmake --preset x -DNOTE=a\ # -DFOO_WERROR=OFF, in a comment of YAML's, which it drops before a shell reads the run
    - run: cmake --preset x -DNOTE=\"x" # " -DFOO_WERROR=OFF, likewise
    - run: cmake --preset x -DNOTE=$'a\' # ' -DFOO_WERROR=OFF, likewise
    - run: "echo \"a\" a\\" # FOO_WERROR, after a double-quoted scalar with escapes
    - run: 'echo ''a'' "b' # FOO_WERROR, after a single-quoted scalar with a ' doubled
    - run: cmake --preset x "-DNOTE=a
        b # " -DFOO_WERROR=OFF, on a plain scalar's next line, whose comment YAML drops
    - run: | # FOO_WERROR, after a block scalar's header
        cmake --preset x
      # A comment at the column of the block's key ends the block: -DFOO_WERROR=OFF.
    - run:
        # A comment between a key and its block scalar's header, which is on a line of its own.
        |
        echo a
      # FOO_WERROR, after the block, at the column of its key
    - name: Flow
      with: { a: 1, b: "x # y", c: [ 'p # q' ] } # FOO_WERROR, after a flow collection
]=])
put(accepts .github/workflows/forms.yml [=[
--- # FOO_WERROR, after a document's start
on: [push] # FOO_WERROR
jobs:
  x:
    steps:
    - &step { run: "true" } # FOO_WERROR, after an anchor and a flow mapping
    - *step # FOO_WERROR, after an alias
    - !!map { run: "true" } # FOO_WERROR, after a tag
    - run: >- # FOO_WERROR, after a folded block scalar's header
        echo a
    # FOO_WERROR, after the block, at the column of the - before its key
    - &anchored run: | # FOO_WERROR, after the header of a block whose key has an anchor
        echo a
      # FOO_WERROR, after the block, at the column of the anchor that starts its key
<tab># FOO_WERROR, a comment after a tab
    list:
    - |
      echo a
    # FOO_WERROR, after the block, at the column of the - whose value it is
... # FOO_WERROR, after a document's end
]=])
put(accepts .github/workflows/bom.yml "<bom># FOO_WERROR, after a byte order mark\non: [push]\njobs: {}\n")
put(accepts .github/workflows/lint.yaml [=[
# A .yaml workflow, which names FOO_WERROR in comments only, and whose last line has no line break.
on: [push]
jobs:
  lint:
    runs-on: ubuntu-latest
    steps:
    - run: echo lint # -DFOO_WERROR=OFF]=])
# Files that are not workflows: GitHub runs a file directly in .github/workflows, whose name ends in .yml or .yaml, and no other.
put(accepts ci.yml "jobs: { x: { steps: [ { run: cmake -DFOO_WERROR=OFF } ] } }\n")
put(accepts .github/dependabot.yml "FOO_WERROR: OFF\n")
put(accepts .github/workflows/old/ci.yml "    - run: cmake -DFOO_WERROR=OFF\n")
put(accepts .github/workflows/README.md "A workflow never passes -DFOO_WERROR=OFF.\n")
put(accepts .github/workflows/ci.yml.off "    - run: cmake -DFOO_WERROR=OFF\n")
put(accepts .github/workflows/xyml "    - run: cmake -DFOO_WERROR=OFF\n")
put(accepts .github/workflows/dir.yml/ci.yml "    - run: cmake -DFOO_WERROR=OFF\n")
over(r accepts FOO_WERROR)
expect_pass("accepts" r "no line of the 4 workflows (bom.yml, ci.yml, forms.yml, lint.yaml) names FOO_WERROR, comments aside")

# ── rejects ──────────────────────────────────────────────────────────────────
# Line numbers are those of the texts below.
put(rejects .github/workflows/ci.yml [=[
name: CI
# FOO_WERROR in a comment, which is not reported.
on: [push]
env:
  FOO_WERROR: "OFF"
  CMAKE_ARGS: -DFOO_WERROR=OFF -DFOO_WERROR_X=ON
  SINGLE: '-DNOTE=a # b -DFOO_WERROR=OFF'
  DOUBLE: "-DNOTE=a # b -DFOO_WERROR=OFF"
  ESCAPED: "-DNOTE=\" # \" -DFOO_WERROR=OFF"
  DOUBLED: 'it''s # -DFOO_WERROR=OFF'
  TAGGED: !!str &a '# -DFOO_WERROR=OFF'
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
    - run: cmake --preset x -DFOO_WERROR=OFF
    - run: cmake --preset x -UFOO_WERROR
    - run: cmake --preset x -D FOO_WERROR=OFF
    - run: cmake --preset x -DFOO_WERROR:BOOL=OFF
    - run: echo ${{ env.FOO_WERROR }}
    - run: cmake --preset x -DNOTE=a#b -DFOO_WERROR=OFF
    - run: "cmake --preset x -DNOTE='a # b' -DFOO_WERROR=OFF"
    - run: 'cmake --preset x -DNOTE="a # b" -DFOO_WERROR=OFF'
    - run: cmake --preset x -DFOO_WERROR.OLD=ON
    - run: |
        cmake --preset x \
          -DFOO_WERROR=OFF
        # A shell's comment is the run's text: -DFOO_WERROR=OFF
        cmake --preset x -DNOTE=a\
        # -DFOO_WERROR=OFF
    - run: >
        cmake --preset x -DNOTE=a\
        # -DFOO_WERROR=OFF
    - run: |-
        cmake --preset x "-DNOTE=a
        b # " -DFOO_WERROR=OFF
        cmake --preset x -DNOTE=a\ # -DFOO_WERROR=OFF
        cmake --preset x -DNOTE=\"x" # " -DFOO_WERROR=OFF
        cmake --preset x -DNOTE=$'a\' # ' -DFOO_WERROR=OFF
      # FOO_WERROR in a comment at the column of the block's key, which ends the block.
    - run: >2
          cmake --preset x
       # -DFOO_WERROR=OFF, less indented than the block's first line and more than its key
    - run:
        |
        cmake --preset x -DFOO_WERROR=OFF
    - &anchored run: |
       # -DFOO_WERROR=OFF, more indented than the anchor that starts the key
    - run: ctest # -DFOO_WERROR=OFF, in a comment
]=])
put(rejects .github/workflows/nightly.yaml [=[
# The name at the start of a line, and in a matrix.
FOO_WERROR: "OFF"
jobs:
  nightly:
    strategy:
      matrix:
        flags: [ "-DFOO_WERROR=OFF", "" ]
    steps:
    - run: cmake --preset x ${{ matrix.flags }}
]=])
put(rejects .github/workflows/upper.YAML [=[
# An extension in upper case.
jobs: { x: { steps: [ { run: "cmake -DFOO_WERROR=OFF" } ] } }
]=])
put(rejects .github/workflows/mixed.Yml "# An extension in mixed case.\nenv: { FOO_WERROR: \"OFF\" }\n")
put(rejects .github/workflows/document.yml "--- |\n  # -DFOO_WERROR=OFF, and the word uses, in the document's block scalar\n")
put(rejects .github/workflows/flowkey.yml "[ a, b ]: |\n  # -DFOO_WERROR=OFF, a line of a block whose key is a flow sequence\n")
put(rejects .github/workflows/comma.yml "env: { A: [ a,\"b # -DFOO_WERROR=OFF\" ] }\n")
put(rejects .github/workflows/blank.yml
    "jobs:\n  x:\n    steps:\n    - run: |\n        echo a\n\n        # -DFOO_WERROR=OFF, after a blank line of the block\n")
put(rejects .github/workflows/spaces.yml "jobs:\n  x:\n    steps:\n    - run:   cmake  --preset x<tab>-DFOO_WERROR=OFF\n")
# Lines that end in CR LF, and in a lone CR, which YAML reads as line breaks too.
set(ends [=[
# FOO_WERROR in a comment, in a file whose lines end in CR LF or in a lone CR.
on: [push]
jobs:
  x:
    steps:
    - run: cmake -DFOO_WERROR=OFF
]=])
put(rejects .github/workflows/crlf.yml "${ends}" "\r\n")
put(rejects .github/workflows/cr.yml "${ends}" "\r")
# A CR before a CR LF, two line breaks to YAML, after the first line.
string(REPLACE "on: [push]\n" "on: [push]\r\n" text "${ends}")
put(rejects .github/workflows/crcrlf.yml "${text}" "\r\n")
# Files that the check cannot read line by line as GitHub does. Each hides the option from a check that reads it: behind a comment
# that GitHub ends at the line break, or past a NUL byte, at which a regular expression ends. cmake -P writes no NUL byte but in an
# archive.
foreach(mark IN ITEMS nel ls ps)
    put(rejects .github/workflows/${mark}.yml
        "on: [push] # a comment, which a <${mark}> ends in YAML 1.1<${mark}>env: { FOO_WERROR: \"OFF\" }\n")
endforeach()
put(rejects archived/ci.yml "jobs: { x: { steps: [ { run: cmake -DFOO_WERROR=OFF } ] } }\n")
file(ARCHIVE_CREATE OUTPUT "${scratch}/rejects/.github/workflows/nul.yml" PATHS "${scratch}/rejects/archived/ci.yml" FORMAT gnutar)
over(r rejects FOO_WERROR)
expect_report("rejects" r
    [=[.github/workflows/blank.yml:7: FOO_WERROR: # -DFOO_WERROR=OFF, after a blank line of the block]=]
    [=[.github/workflows/ci.yml:5: FOO_WERROR: FOO_WERROR: "OFF"]=]
    [=[.github/workflows/ci.yml:6: FOO_WERROR: CMAKE_ARGS: -DFOO_WERROR=OFF -DFOO_WERROR_X=ON]=]
    [=[.github/workflows/ci.yml:7: FOO_WERROR: SINGLE: '-DNOTE=a # b -DFOO_WERROR=OFF']=]
    [=[.github/workflows/ci.yml:8: FOO_WERROR: DOUBLE: "-DNOTE=a # b -DFOO_WERROR=OFF"]=]
    [=[.github/workflows/ci.yml:9: FOO_WERROR: ESCAPED: "-DNOTE=\" # \" -DFOO_WERROR=OFF"]=]
    [=[.github/workflows/ci.yml:10: FOO_WERROR: DOUBLED: 'it''s # -DFOO_WERROR=OFF']=]
    [=[.github/workflows/ci.yml:11: FOO_WERROR: TAGGED: !!str &a '# -DFOO_WERROR=OFF']=]
    [=[.github/workflows/ci.yml:16: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF]=]
    [=[.github/workflows/ci.yml:17: FOO_WERROR: - run: cmake --preset x -UFOO_WERROR]=]
    [=[.github/workflows/ci.yml:18: FOO_WERROR: - run: cmake --preset x -D FOO_WERROR=OFF]=]
    [=[.github/workflows/ci.yml:19: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR:BOOL=OFF]=]
    [=[.github/workflows/ci.yml:20: FOO_WERROR: - run: echo ${{ env.FOO_WERROR }}]=]
    [=[.github/workflows/ci.yml:21: FOO_WERROR: - run: cmake --preset x -DNOTE=a#b -DFOO_WERROR=OFF]=]
    [=[.github/workflows/ci.yml:22: FOO_WERROR: - run: "cmake --preset x -DNOTE='a # b' -DFOO_WERROR=OFF"]=]
    [=[.github/workflows/ci.yml:23: FOO_WERROR: - run: 'cmake --preset x -DNOTE="a # b" -DFOO_WERROR=OFF']=]
    [=[.github/workflows/ci.yml:24: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR.OLD=ON]=]
    [=[.github/workflows/ci.yml:27: FOO_WERROR: -DFOO_WERROR=OFF]=]
    [=[.github/workflows/ci.yml:28: FOO_WERROR: # A shell's comment is the run's text: -DFOO_WERROR=OFF]=]
    [=[.github/workflows/ci.yml:30: FOO_WERROR: # -DFOO_WERROR=OFF]=]
    [=[.github/workflows/ci.yml:33: FOO_WERROR: # -DFOO_WERROR=OFF]=]
    [=[.github/workflows/ci.yml:36: FOO_WERROR: b # " -DFOO_WERROR=OFF]=]
    [=[.github/workflows/ci.yml:37: FOO_WERROR: cmake --preset x -DNOTE=a\ # -DFOO_WERROR=OFF]=]
    [=[.github/workflows/ci.yml:38: FOO_WERROR: cmake --preset x -DNOTE=\"x" # " -DFOO_WERROR=OFF]=]
    [=[.github/workflows/ci.yml:39: FOO_WERROR: cmake --preset x -DNOTE=$'a\' # ' -DFOO_WERROR=OFF]=]
    [=[.github/workflows/ci.yml:43: FOO_WERROR: # -DFOO_WERROR=OFF, less indented than the block's first line and more than its key]=]
    [=[.github/workflows/ci.yml:46: FOO_WERROR: cmake --preset x -DFOO_WERROR=OFF]=]
    [=[.github/workflows/ci.yml:48: FOO_WERROR: # -DFOO_WERROR=OFF, more indented than the anchor that starts the key]=]
    [=[.github/workflows/comma.yml:1: FOO_WERROR: env: { A: [ a,"b # -DFOO_WERROR=OFF" ] }]=]
    [=[.github/workflows/cr.yml:6: FOO_WERROR: - run: cmake -DFOO_WERROR=OFF]=]
    [=[.github/workflows/crcrlf.yml:7: FOO_WERROR: - run: cmake -DFOO_WERROR=OFF]=]
    [=[.github/workflows/crlf.yml:6: FOO_WERROR: - run: cmake -DFOO_WERROR=OFF]=]
    [=[.github/workflows/document.yml:2: FOO_WERROR: # -DFOO_WERROR=OFF, and the word uses, in the document's block scalar]=]
    [=[.github/workflows/flowkey.yml:2: FOO_WERROR: # -DFOO_WERROR=OFF, a line of a block whose key is a flow sequence]=]
    [=[.github/workflows/ls.yml: holds a NEL, a LS or a PS, which YAML 1.1 reads as a line break and YAML 1.2 does not, so that the check cannot say which of its lines GitHub reads]=]
    [=[.github/workflows/mixed.Yml:2: FOO_WERROR: env: { FOO_WERROR: "OFF" }]=]
    [=[.github/workflows/nel.yml: holds a NEL, a LS or a PS, which YAML 1.1 reads as a line break and YAML 1.2 does not, so that the check cannot say which of its lines GitHub reads]=]
    [=[.github/workflows/nightly.yaml:2: FOO_WERROR: FOO_WERROR: "OFF"]=]
    [=[.github/workflows/nightly.yaml:7: FOO_WERROR: flags: [ "-DFOO_WERROR=OFF", "" ]]=]
    [=[.github/workflows/nul.yml: holds a NUL byte, as a file in UTF-16 does, and the check reads UTF-8 alone]=]
    [=[.github/workflows/ps.yml: holds a NEL, a LS or a PS, which YAML 1.1 reads as a line break and YAML 1.2 does not, so that the check cannot say which of its lines GitHub reads]=]
    [=[.github/workflows/spaces.yml:4: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF]=]
    [=[.github/workflows/upper.YAML:2: FOO_WERROR: jobs: { x: { steps: [ { run: "cmake -DFOO_WERROR=OFF" } ] } }]=])
expect_refused("rejects: what to do" r "a comment of YAML's may name it;a shell's comment in a run is the run's text")

# ── read whole ───────────────────────────────────────────────────────────────
# Each line after one whose YAML the check does not follow is read whole, to the end of the file.
put(whole .github/workflows/quoted.yml [=[
jobs:
  x:
    steps:
    - run: "cmake --preset x -DNOTE=a\
        # -DFOO_WERROR=OFF"
    - run: ctest # FOO_WERROR
]=])
put(whole .github/workflows/single.yml "env:\n  NOTE: 'a\n    # FOO_WERROR'\n")
put(whole .github/workflows/flow.yml "on: [push,\n  pull_request] # FOO_WERROR\n# FOO_WERROR\n")
put(whole .github/workflows/tab.yml "jobs:\n<tab>x: 1 # FOO_WERROR\n# FOO_WERROR\n    uses: actions/checkout@v6\n")
put(whole .github/workflows/after.yml "env:\n  NOTE: \"a\" b # FOO_WERROR, uses\n# FOO_WERROR\n")
put(whole .github/workflows/header.yml "env:\n  NOTE: a\n    |\n    # FOO_WERROR\n")
put(whole .github/workflows/glued.yml "env:\n  NOTE: \"a\"#FOO_WERROR\n")
put(whole .github/workflows/flow2.yml "env: [ a,\n  b, \"c # -DFOO_WERROR=OFF\" ]\n")
put(whole .github/workflows/ended.yml "on: [push]\n... a # FOO_WERROR\n")
put(whole .github/workflows/pend.yml "env:\n  NOTE:\n  |\n  # FOO_WERROR\n# FOO_WERROR\n")
over(r whole FOO_WERROR)
expect_report("read whole" r
    [=[.github/workflows/after.yml:2: FOO_WERROR: NOTE: "a" b # FOO_WERROR, uses]=]
    [=[.github/workflows/after.yml:2: uses: the word uses, in text that the check reads whole: NOTE: "a" b # FOO_WERROR, uses]=]
    [=[.github/workflows/after.yml:3: FOO_WERROR: # FOO_WERROR]=]
    [=[.github/workflows/ended.yml:2: FOO_WERROR: ... a # FOO_WERROR]=]
    [=[.github/workflows/flow.yml:2: FOO_WERROR: pull_request] # FOO_WERROR]=]
    [=[.github/workflows/flow.yml:3: FOO_WERROR: # FOO_WERROR]=]
    [=[.github/workflows/flow2.yml:2: FOO_WERROR: b, "c # -DFOO_WERROR=OFF" ]]=]
    [=[.github/workflows/glued.yml:2: FOO_WERROR: NOTE: "a"#FOO_WERROR]=]
    [=[.github/workflows/header.yml:4: FOO_WERROR: # FOO_WERROR]=]
    [=[.github/workflows/pend.yml:4: FOO_WERROR: # FOO_WERROR]=]
    [=[.github/workflows/pend.yml:5: FOO_WERROR: # FOO_WERROR]=]
    [=[.github/workflows/quoted.yml:5: FOO_WERROR: # -DFOO_WERROR=OFF"]=]
    [=[.github/workflows/quoted.yml:6: FOO_WERROR: - run: ctest # FOO_WERROR]=]
    [=[.github/workflows/single.yml:3: FOO_WERROR: # FOO_WERROR']=]
    [=[.github/workflows/tab.yml:2: FOO_WERROR: x: 1 # FOO_WERROR]=]
    [=[.github/workflows/tab.yml:3: FOO_WERROR: # FOO_WERROR]=]
    [=[.github/workflows/tab.yml:4: uses: the word uses, in text that the check reads whole: uses: actions/checkout@v6]=])

# ── two options ──────────────────────────────────────────────────────────────
put(two .github/workflows/ci.yml [=[
on: [push]
jobs:
  x:
    steps:
    - run: cmake --preset x -DBAR2_SANITIZE=address
    - run: cmake --preset x -DFOO_WERROR=OFF -DBAR2_SANITIZE=thread
    - run: ctest # BAR2_SANITIZE and FOO_WERROR, in a comment
]=])
over(r two "FOO_WERROR;BAR2_SANITIZE")
expect_report("two options" r
    [=[.github/workflows/ci.yml:5: BAR2_SANITIZE: - run: cmake --preset x -DBAR2_SANITIZE=address]=]
    [=[.github/workflows/ci.yml:6: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF -DBAR2_SANITIZE=thread]=]
    [=[.github/workflows/ci.yml:6: BAR2_SANITIZE: - run: cmake --preset x -DFOO_WERROR=OFF -DBAR2_SANITIZE=thread]=])
over(r two "BAR2_SANITIZE;FOO_WERROR")
expect_report("two options, the other way round" r
    [=[.github/workflows/ci.yml:5: BAR2_SANITIZE: - run: cmake --preset x -DBAR2_SANITIZE=address]=]
    [=[.github/workflows/ci.yml:6: BAR2_SANITIZE: - run: cmake --preset x -DFOO_WERROR=OFF -DBAR2_SANITIZE=thread]=]
    [=[.github/workflows/ci.yml:6: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF -DBAR2_SANITIZE=thread]=])
over(r two "FOO_WERROR;FOO_WERROR")
expect_report("an option given twice" r
    [=[.github/workflows/ci.yml:6: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF -DBAR2_SANITIZE=thread]=])
expect_refused("an option given twice: the report names it once" r "only the project's default may set (FOO_WERROR) outside")

# ── no workflow ──────────────────────────────────────────────────────────────
put(bare README.md "A checkout with no workflow.\n")
put(bare ci.yml "    - run: cmake -DFOO_WERROR=OFF\n")
put(bare .github/dependabot.yml "version: 2\n")
put(empty .github/workflows/README.md "No workflow here.\n")
put(empty .github/workflows/old/ci.yml "    - run: cmake -DFOO_WERROR=OFF\n")
put(empty .github/workflows/ci.yml.off "    - run: cmake -DFOO_WERROR=OFF\n")
# GitHub reads .github/workflows in exact case. Where the file system ignores case, these are the same directories as it to a path,
# and the check must still find no workflow.
put(other_case_github .GitHub/workflows/ci.yml "    - run: cmake --preset x\n")
put(other_case_workflows .github/Workflows/ci.yml "    - run: cmake --preset x\n")
foreach(checkout IN ITEMS bare empty other_case_github other_case_workflows)
    over(r ${checkout} FOO_WERROR)
    expect_refused("no workflow: ${checkout}" r "found no workflow;in ${scratch}/${checkout}: a check of the workflows")
endforeach()

# ── the usage ────────────────────────────────────────────────────────────────
set(usage_text "usage: cmake -DSOURCE_DIR=<dir> -DOPTIONS=<name>;... [-DBINARY_DIR=<tree>]")
set(here "-DSOURCE_DIR=${scratch}/two")
check(u - -DOPTIONS=FOO_WERROR)
expect_refused("no SOURCE_DIR" u "SOURCE_DIR is not set;${usage_text}")
check(u - -DSOURCE_DIR= -DOPTIONS=FOO_WERROR)
expect_refused("an empty SOURCE_DIR" u "SOURCE_DIR is not set;${usage_text}")
check(u - "-DSOURCE_DIR=${scratch}/gone" -DOPTIONS=FOO_WERROR)
expect_refused("a SOURCE_DIR that is not there" u "SOURCE_DIR ${scratch}/gone is not a directory;${usage_text}")
check(u - "-DSOURCE_DIR=${scratch}/two/.github/workflows/ci.yml" -DOPTIONS=FOO_WERROR)
expect_refused("a SOURCE_DIR that is a file" u "workflows/ci.yml is not a directory;${usage_text}")
# A relative SOURCE_DIR is the directory below the one that the check runs in, and its files are named as below any other.
check(u - -DSOURCE_DIR=two -DOPTIONS=FOO_WERROR)
expect_report("a relative SOURCE_DIR" u
    [=[.github/workflows/ci.yml:6: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF -DBAR2_SANITIZE=thread]=])
expect_refused("a relative SOURCE_DIR: the report names it whole" u "the workflows of ${scratch}/two, or the local actions")
check(u - "${here}")
expect_refused("no OPTIONS" u "OPTIONS is not set;${usage_text}")
check(u - "${here}" -DOPTIONS=)
expect_refused("an empty OPTIONS" u "OPTIONS is not set;${usage_text}")
check(u - "${here}" "-DOPTIONS=FOO_WERROR;")
expect_refused("an empty entry at the end of OPTIONS" u "these are not: '';${usage_text}")
check(u - "${here}" "-DOPTIONS=;FOO_WERROR")
expect_refused("an empty entry at the start of OPTIONS" u "these are not: '';${usage_text}")
check(u - "${here}" "-DOPTIONS=;")
expect_refused("OPTIONS of empty entries" u "these are not: '' '';${usage_text}")
foreach(entry IN ITEMS "FOO-BAR" "-DFOO" "FOO=OFF" "FOO BAR" "FOO.BAR" "\${FOO}")
    check(u - "${here}" "-DOPTIONS=FOO_WERROR;${entry}")
    expect_refused("an entry '${entry}'" u "these are not: '${entry}';${usage_text}")
endforeach()
check(u - "${here}" -DOPTIONS=FOO_WERROR -DBINARY_DIR=)
expect_refused("an empty BINARY_DIR" u "BINARY_DIR is empty: name the project's tree, or leave BINARY_DIR out;${usage_text}")

# ── local actions ────────────────────────────────────────────────────────────
put(actions README.md "A file, which is no action.\n")
put(actions .github/workflows/ci.yml [=[
on: [push]
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
    - uses: actions/checkout@v6
    - uses: ./.github/actions/setup
    - uses: './.github/actions/quoted'
    - uses: "./.github/actions/yaml"
    - name: Both files
      uses: ./.github/actions/both # a comment after the value
    - USES: ./.github/actions/upper
    - "u\x73es": ./.github/actions/escaped
    - uses: ./.github/actions/gone
    - uses: ./.github/actions/empty
    - uses: ./.github/Actions/setup
    - uses: ./.github/actions/../actions/setup
    - uses: ./README.md
    - uses: .github/actions/setup
    - uses: "./.github/actions/\x73etup"
    - uses: ./.github/actions/setup@main
    - uses:
        ./.github/actions/setup
    - uses: [ ./.github/actions/setup ]
    - uses: *setup
    - uses: !!str ./.github/actions/setup
    - uses: |
        ./.github/actions/setup
    - uses: ./.github/actions/setup
        /more
    - ? uses
      : ./.github/actions/explicit
    - *key : ./.github/actions/alias
    - uses: ./.github/actions/capital
    - uses: ./.github/actions/dirs
    - 'u\ses': ./.github/actions/gone
    - uses: ' ./.github/actions/spaced '
    - uses: docker://alpine:3
  call:
    uses: ./.github/workflows/reuse.yml
]=])
put(actions .github/workflows/reuse.yml [=[
on: workflow_call
jobs:
  x:
    runs-on: ubuntu-latest
    steps:
    - run: cmake --preset x -DFOO_WERROR=OFF
]=])
set(composite "runs:\n  using: composite\n  steps:\n  - run: cmake --preset x -DFOO_WERROR=OFF\n    shell: bash\n")
put(actions .github/actions/setup/action.yml [=[
name: Setup
runs:
  using: composite
  steps:
  - run: cmake --preset x -DFOO_WERROR=OFF
    shell: bash
  - uses: ./.github/actions/nested
  - uses: ./.github/actions/setup
]=])
put(actions .github/actions/nested/action.yml [=[
runs:
  using: composite
  steps:
  - run: echo ${{ env.FOO_WERROR }}
    shell: bash
  - uses: ./.github/actions/setup
]=])
foreach(file IN ITEMS quoted/action.yml yaml/action.yaml both/action.yml both/action.yaml upper/action.yml escaped/action.yml
                      explicit/action.yml alias/action.yml spaced/action.yml)
    put(actions .github/actions/${file} "${composite}")
endforeach()
put(actions .github/actions/empty/README.md "A directory with no action.yml or action.yaml.\n")
put(actions .github/actions/capital/Action.yml "${composite}")
put(actions .github/actions/dirs/action.yml/README.md "A directory named action.yml, which is no action's file.\n")
over(r actions FOO_WERROR)
set(unread "a value that the check does not read")
expect_report("local actions" r
    [=[.github/workflows/ci.yml:14: uses: the checkout has no .github/actions/gone, spelled so: - uses: ./.github/actions/gone]=]
    [=[.github/workflows/ci.yml:15: uses: ./.github/actions/empty holds no action.yml or action.yaml: - uses: ./.github/actions/empty]=]
    [=[.github/workflows/ci.yml:16: uses: the checkout has no .github/Actions, spelled so: - uses: ./.github/Actions/setup]=]
    [=[.github/workflows/ci.yml:17: uses: a path that holds .., which the check does not follow: - uses: ./.github/actions/../actions/setup]=]
    [=[.github/workflows/ci.yml:18: uses: README.md is a file, and no workflow that the check reads: - uses: ./README.md]=]
    ".github/workflows/ci.yml:19: uses: ${unread}: - uses: .github/actions/setup"
    ".github/workflows/ci.yml:20: uses: ${unread}: - uses: \"./.github/actions/\\x73etup\""
    ".github/workflows/ci.yml:21: uses: ${unread}: - uses: ./.github/actions/setup@main"
    ".github/workflows/ci.yml:22: uses: ${unread}: - uses:"
    ".github/workflows/ci.yml:24: uses: ${unread}: - uses: [ ./.github/actions/setup ]"
    ".github/workflows/ci.yml:25: uses: ${unread}: - uses: *setup"
    ".github/workflows/ci.yml:26: uses: ${unread}: - uses: !!str ./.github/actions/setup"
    ".github/workflows/ci.yml:27: uses: ${unread}: - uses: |"
    [=[.github/workflows/ci.yml:30: uses: a line that may go on the local value of a uses: above it: /more]=]
    [=[.github/workflows/ci.yml:34: uses: ./.github/actions/capital holds no action.yml or action.yaml: - uses: ./.github/actions/capital]=]
    [=[.github/workflows/ci.yml:35: uses: ./.github/actions/dirs holds no action.yml or action.yaml: - uses: ./.github/actions/dirs]=]
    [=[.github/workflows/reuse.yml:6: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF]=]
    [=[.github/actions/setup/action.yml:5: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF]=]
    [=[.github/actions/quoted/action.yml:4: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF]=]
    [=[.github/actions/yaml/action.yaml:4: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF]=]
    [=[.github/actions/both/action.yml:4: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF]=]
    [=[.github/actions/both/action.yaml:4: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF]=]
    [=[.github/actions/upper/action.yml:4: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF]=]
    [=[.github/actions/escaped/action.yml:4: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF]=]
    [=[.github/actions/explicit/action.yml:4: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF]=]
    [=[.github/actions/alias/action.yml:4: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF]=]
    [=[.github/actions/spaced/action.yml:4: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF]=]
    [=[.github/actions/nested/action.yml:4: FOO_WERROR: - run: echo ${{ env.FOO_WERROR }}]=])
# A local action that names the option in a comment only; the status line names its file, and one workflow.
put(one_action .github/workflows/ci.yml
    "jobs:\n  x:\n    steps:\n    - uses: ./ # the action at the top of the checkout\n      with: { a: 1 }\n")
put(one_action action.yml "runs:\n  using: composite\n  steps:\n  - run: ctest # -DFOO_WERROR=OFF\n    shell: bash\n")
over(r one_action FOO_WERROR)
expect_pass("one local action" r
    "no line of the 1 workflow (ci.yml) and the 1 file of a local action (action.yml) names FOO_WERROR, comments aside")
put(two_actions .github/workflows/ci.yml "jobs:\n  x:\n    steps:\n    - uses: ./.github/actions/a\n    - uses: ./.github/actions/b\n")
put(two_actions .github/workflows/lint.yml "jobs:\n  x:\n    steps:\n    - uses: ./.github/actions/a\n")
put(two_actions .github/actions/a/action.yml "runs:\n  using: node20\n  main: index.js\n")
put(two_actions .github/actions/b/action.yaml "runs:\n  using: docker\n  image: Dockerfile\n")
over(r two_actions FOO_WERROR)
expect_pass("two local actions" r
    "no line of the 2 workflows (ci.yml, lint.yml) and the 2 files of local actions (.github/actions/a/action.yml, .github/actions/b/action.yaml) names FOO_WERROR, comments aside")

# ── the tree ─────────────────────────────────────────────────────────────────
put(tree .github/workflows/ci.yml "on: [push]\njobs:\n  x:\n    steps:\n    - run: ctest --preset x\n")
set(trees 0)
# with_cache(<prefix> <env> <cache> [<options>]): the check over the tree checkout, with OPTIONS=<options> or FOO_WERROR, and
# BINARY_DIR a new tree whose CMakeCache.txt holds <cache>, with GITHUB_ACTIONS as check() takes it. Sets tree_dir to the tree.
function(with_cache prefix env cache)
    set(options FOO_WERROR)
    if(ARGC GREATER 3)
        set(options "${ARGV3}")
    endif()
    math(EXPR n "${trees} + 1")
    set(trees ${n} PARENT_SCOPE)
    file(WRITE "${scratch}/trees/${n}/CMakeCache.txt" "${cache}")
    check(r ${env} "-DSOURCE_DIR=${scratch}/tree" "-DOPTIONS=${options}" "-DBINARY_DIR=${scratch}/trees/${n}")
    foreach(part IN ITEMS rc text flat)
        set(${prefix}_${part} "${r_${part}}" PARENT_SCOPE)
    endforeach()
    set(tree_dir "${scratch}/trees/${n}" PARENT_SCOPE)
endfunction()

set(header "# This is the CMakeCache file.\n//No help, just an entry.\n")
# shown(<out> <entry>): the entry for a case's label, its line breaks and tabs written as \n, \r and \t.
function(shown out entry)
    string(REPLACE "\n" "\\n" entry "${entry}")
    string(REPLACE "\r" "\\r" entry "${entry}")
    string(REPLACE "\t" "\\t" entry "${entry}")
    set(${out} "${entry}" PARENT_SCOPE)
endfunction()
foreach(value IN ITEMS OFF off 0 FALSE NO N IGNORE NOTFOUND X-NOTFOUND "")
    with_cache(t true "${header}FOO_WERROR:BOOL=${value}\n")
    expect_report("the tree in GitHub Actions: '${value}'" t "FOO_WERROR: '${value}'")
endforeach()
with_cache(t true "${header}FOO_WERROR:BOOL=OFF\n")
expect_refused("the tree in GitHub Actions: what to do" t
    "in this run of GitHub Actions, the tree ${tree_dir} has off an option;Find what sets it")
foreach(value IN ITEMS ON on 1 YES TRUE Y 2 notfound x-notfound "  " "ON=OFF")
    with_cache(t true "${header}FOO_WERROR:BOOL=${value}\n")
    expect_pass("the tree in GitHub Actions: '${value}'" t "; in this run of GitHub Actions, ${tree_dir} has each on")
endforeach()
foreach(env IN ITEMS - false TRUE)
    with_cache(t ${env} "${header}FOO_WERROR:BOOL=OFF\n")
    expect_pass("the tree, GITHUB_ACTIONS '${env}'" t "; ${tree_dir} has an entry for each, whose value is read in GitHub Actions")
endforeach()
check(t true "-DSOURCE_DIR=${scratch}/tree" -DOPTIONS=FOO_WERROR)
expect_pass("GitHub Actions, with no BINARY_DIR" t "no line of the 1 workflow (ci.yml) names FOO_WERROR, comments aside")
# An entry as CMake reads one, off in each. The header ends in a help line, so that an entry's line comes just after one; a line
# with white space before it is the option's entry where it does not, and another name's where it does.
foreach(entry IN ITEMS "FOO_WERROR=OFF" "\"FOO_WERROR\":BOOL=OFF" "\"FOO_WERROR\"=OFF" "FOO_WERROR:BOOL=ON\n \tFOO_WERROR:BOOL=OFF"
                       "FOO_WERROR:BOOL='OFF'" "FOO_WERROR:BOOL=OFF \t" "FOO_WERROR:BOOL=ON\nFOO_WERROR:BOOL=OFF"
                       "FOO_WERROR:BOOL=OFF\r" "FOO_WERROR:BOOL=OFF\n//help\n \tFOO_WERROR:BOOL=ON"
                       "FOO_WERROR:BOOL=OFF\n//help\n//more help\r\n FOO_WERROR:BOOL=ON")
    with_cache(t true "${header}${entry}\n")
    shown(label "${entry}")
    expect_report("an entry that is off: '${label}'" t "FOO_WERROR: 'OFF'")
endforeach()
# The last of two entries, and lines after one that is on that are not the option's entry.
foreach(entry IN ITEMS "FOO_WERROR:BOOL=OFF\nFOO_WERROR:BOOL=ON" "FOO_WERROR:BOOL=ON\n//FOO_WERROR:BOOL=OFF"
                       "FOO_WERROR:BOOL=ON\n# FOO_WERROR:BOOL=OFF" "FOO_WERROR:BOOL=ON\nXFOO_WERROR:BOOL=OFF"
                       "FOO_WERROR:BOOL=ON\nFOO_WERROR-ADVANCED:INTERNAL=0" "FOO_WERROR:BOOL=ON\nFOO_WERROR_X:BOOL=OFF"
                       "FOO_WERROR:BOOL=ON\nFOO_WERROR :BOOL=OFF")
    with_cache(t true "${header}${entry}\n")
    shown(label "${entry}")
    expect_pass("an entry that is on: '${label}'" t "in this run of GitHub Actions")
endforeach()
foreach(env IN ITEMS - true)
    with_cache(t ${env} "${header}FOO_WERROR-ADVANCED:INTERNAL=1\nFOO_WERROR_X:BOOL=ON\n")
    expect_refused("a cache with no entry, GITHUB_ACTIONS '${env}'" t "the cache of ${tree_dir} has no entry for FOO_WERROR:")
    with_cache(t ${env} "${header} FOO_WERROR:BOOL=ON\n")
    expect_refused("a cache whose one line of the name is just after a help line, GITHUB_ACTIONS '${env}'" t
        "the cache of ${tree_dir} has no entry for FOO_WERROR:")
    check(t ${env} "-DSOURCE_DIR=${scratch}/tree" -DOPTIONS=FOO_WERROR "-DBINARY_DIR=${scratch}/tree")
    expect_refused("a BINARY_DIR with no cache, GITHUB_ACTIONS '${env}'" t
        "BINARY_DIR ${scratch}/tree is not a tree: it holds no CMakeCache.txt;${usage_text}")
endforeach()
with_cache(t true "${header}FOO_WERROR:BOOL=ON\nBAR_SANITIZE:STRING=\n" "FOO_WERROR;BAR_SANITIZE")
expect_report("two options, one off" t "BAR_SANITIZE: ''")
with_cache(t true "${header}FOO_WERROR:BOOL=ON\n" "FOO_WERROR;BAR_SANITIZE")
expect_refused("two options, one with no entry" t "has no entry for BAR_SANITIZE:")
file(WRITE "${scratch}/relative/CMakeCache.txt" "FOO_WERROR:BOOL=OFF\n")
check(t true "-DSOURCE_DIR=${scratch}/tree" -DOPTIONS=FOO_WERROR -DBINARY_DIR=relative)
expect_report("a relative BINARY_DIR" t "FOO_WERROR: 'OFF'")
expect_refused("a relative BINARY_DIR: the report names it whole" t "the tree ${scratch}/relative has off")
file(WRITE "${scratch}/trees/both/CMakeCache.txt" "FOO_WERROR:BOOL=OFF\n")
check(t true "-DSOURCE_DIR=${scratch}/two" "-DOPTIONS=FOO_WERROR" "-DBINARY_DIR=${scratch}/trees/both")
expect_report("a workflow's problem and the tree's, in one run" t
    [=[.github/workflows/ci.yml:6: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF -DBAR2_SANITIZE=thread]=]
    "FOO_WERROR: 'OFF'")

# ── the shapes ───────────────────────────────────────────────────────────────
# A workflow of the shapes that a project's have, with <name> in six places, at the line numbers that the report names.
set(shapes [=[
name: Shapes
on:
  push:
    branches: [ main ]
  pull_request:
env:
  PRESET: release
  <name>: "OFF"
jobs:
  build:
    runs-on: ${{ matrix.os }}
    env:
      CTEST_OUTPUT_ON_FAILURE: 1
      <name>: "OFF"
    strategy:
      fail-fast: false
      matrix:
        os: [ ubuntu-latest, macos-latest ]
        preset: [ release, debug ]
        include:
          - os: ubuntu-latest
            extra: -D<name>=OFF
    steps:
      - uses: actions/checkout@v6
      - name: Configure
        env:
          CC: clang
          <name>: "OFF"
        run: |
          # Configure the preset that the matrix names, with what the job's env: holds.
          set -euo pipefail
          echo "preset ${{ matrix.preset }} on ${{ matrix.os }}"
          cmake --preset "${{ matrix.preset }}" ${{ matrix.extra }} \
            -DCMAKE_C_COMPILER="$CC"     # the compiler of the step's env:
          # Build what was configured, then say where it went.
          cmake --build --preset "${{ matrix.preset }}" --parallel
          ls "build/${{ matrix.preset }}"
          # A shell's comment after a command: echo done.
          echo done
          cmake --preset "${{ matrix.preset }}" -D<name>=OFF
      - name: Test
        run: ctest --preset ${{ env.PRESET }} -D ${{ env.<name> }} # FOO_WERROR, in a comment
]=])
string(REPLACE "<name>" "NOTE" text "${shapes}")
put(shapes_note .github/workflows/shapes.yml "${text}")
over(r shapes_note FOO_WERROR)
expect_pass("the shapes, with a name that is not an option" r "no line of the 1 workflow (shapes.yml) names FOO_WERROR")
string(REPLACE "<name>" "FOO_WERROR" text "${shapes}")
put(shapes .github/workflows/shapes.yml "${text}")
over(r shapes FOO_WERROR)
expect_report("the shapes, with the option" r
    [=[.github/workflows/shapes.yml:8: FOO_WERROR: FOO_WERROR: "OFF"]=]
    [=[.github/workflows/shapes.yml:14: FOO_WERROR: FOO_WERROR: "OFF"]=]
    [=[.github/workflows/shapes.yml:22: FOO_WERROR: extra: -DFOO_WERROR=OFF]=]
    [=[.github/workflows/shapes.yml:28: FOO_WERROR: FOO_WERROR: "OFF"]=]
    [=[.github/workflows/shapes.yml:40: FOO_WERROR: cmake --preset "${{ matrix.preset }}" -DFOO_WERROR=OFF]=]
    [=[.github/workflows/shapes.yml:42: FOO_WERROR: run: ctest --preset ${{ env.PRESET }} -D ${{ env.FOO_WERROR }}]=])
# A long workflow, whose naming line lies past its first 4 KiB.
set(text "on: [push]\njobs:\n  x:\n    runs-on: ubuntu-latest\n    steps:\n    - run: |\n")
foreach(i RANGE 1 60)
    string(APPEND text "        echo \"line ${i} of a long run, which takes the file past its first 4 KiB\"\n")
endforeach()
string(LENGTH "${text}" length)
if(length LESS 4096)
    message(FATAL_ERROR "test_workflow_options_fixtures: the long workflow's naming line starts at byte ${length}, within its first "
                        "4 KiB")
endif()
string(APPEND text "    - run: cmake --preset x -DFOO_WERROR=OFF\n")
put(long .github/workflows/long.yml "${text}")
over(r long FOO_WERROR)
expect_report("a long workflow" r [=[.github/workflows/long.yml:67: FOO_WERROR: - run: cmake --preset x -DFOO_WERROR=OFF]=])

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_workflow_options_fixtures failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_workflow_options_fixtures: ok (${cases} cases)")
