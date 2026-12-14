# check_clang_tidy_workflow.cmake — a project's clang-tidy workflow runs the whole gate, at the LLVM major that the project
# registers it with, on the legs that the project names.
#
# Run by a project's ctest as
#
#   cmake -DSOURCE_DIR=<dir> -DWORKFLOW=<path> -DOPTION_NAME=<name> -DMAJOR=<n> -DLEGS=<runner>:<preset>;...
#         [-DCONFIGURE_WITH=<arg>;...] -P check_clang_tidy_workflow.cmake
#
# A workflow cannot be run in a test, so this holds what a run would find out late, or not at all. WORKFLOW is the workflow's path
# relative to SOURCE_DIR; OPTION_NAME is the project's option that turns the gate on, and MAJOR the LLVM major that the project
# registers the gate with, the MAJOR of build_tools_clang_tidy_add_tests; LEGS are the legs that the workflow runs, each a runner
# and a preset; and CONFIGURE_WITH is what every configure passes besides, as the strict flags -Werror=author;-Werror=deprecated.
# It reads the workflow and SOURCE_DIR's CMakePresets.json, needs no clang-tidy and no build, and holds one layout: a job whose
# matrix's legs each name a runner (os:) and a preset (preset:), with an install step for each kind of runner. What it holds:
#
#   - The major. LLVM_MAJOR is set on one line, in the workflow's env, and is MAJOR, and no line writes a major where $LLVM_MAJOR
#     goes: no clang-tidy-<n> or clang-tidy <n>, as a package, a tool or a step's name says it, and no
#     llvm-toolchain-<codename>-<n>, apt.llvm.org's repository. A major moved in one place only is otherwise a red
#     clang_tidy_version after the push.
#   - The tool. A runner whose name starts with ubuntu is an apt leg, and one whose name starts with macos a Homebrew leg; LEGS
#     names no other. Where there is an apt leg, a line adds apt.llvm.org's source llvm-toolchain-<codename>-$LLVM_MAJOR, an apt-get
#     install line installs clang-tidy-$LLVM_MAJOR by that name, and a line writes CLANG_TIDY=clang-tidy-$LLVM_MAJOR to
#     $GITHUB_ENV; where there is a Homebrew leg, a line writes CLANG_TIDY=$(brew --prefix llvm)/bin/clang-tidy to it. Every line
#     that sets CLANG_TIDY writes one of the two to $GITHUB_ENV, exactly: with a prefix or a suffix it names another tool.
#   - The configure. Every cmake command that configures, which is each but cmake --build, --install, --open, -E, -P,
#     --find-package, --version, --help, --list-presets and --system-information, turns the gate on with
#     -D<OPTION_NAME>="$CLANG_TIDY" and passes every argument of CONFIGURE_WITH, each a word of its own, and there is one. Without
#     the option a leg selects no clang_tidy_ test, and without the strict flags a CMake warning cannot fail it.
#   - The run. Every ctest command selects the gate's tests with -R '^clang_tidy_', since nothing has built the rest; one of them
#     runs the tests, where the others may only list them (-N or --show-only), and no line that runs them holds a |: a pipe's
#     status is its last command's, so a failing run would pass.
#   - Nothing lets the job pass by failing: no continue-on-error, no || true and no || :.
#   - The legs. The job runs on ${{ matrix.os }}; the matrix's legs, its os: and preset: values paired in order, are exactly LEGS,
#     each once, in any order; each preset is the name of a configure preset and of a test preset of CMakePresets.json; and every
#     --preset says ${{ matrix.preset }}, so that the tree that is configured is the tree that is tested.
#
# It reads the workflow's code, not its comments: a line whose first character other than a space or a tab is # is dropped, and
# then a line that ends in \ goes on in the next, as the shell reads it. So a rule is not met by a comment, and a comment that
# mentions one does not break it. A variable of the env is read in the three forms that a workflow can write it, $NAME, ${NAME} and
# ${{ env.NAME }}. A command is the text of a run: a line that is not a YAML key, or the rest of a line after run:, split at &&,
# ||, |, & and ; outside quotes. Its program is its first word but any NAME=value and time, env, sudo, command or exec, and is
# cmake or ctest by its name after the last /; its words are what white space outside quotes divides, read with their double
# quotes dropped. What it does not hold: the triggers and their paths-ignore lists (check_ci_paths.cmake), a command that a script
# runs, a shell of a step's own, and a set +e.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of a project and must fail here.

cmake_minimum_required(VERSION 4.0)

string(CONCAT usage "usage: cmake -DSOURCE_DIR=<dir> -DWORKFLOW=<path> -DOPTION_NAME=<name> -DMAJOR=<n> "
                    "-DLEGS=<runner>:<preset>;... [-DCONFIGURE_WITH=<arg>;...] -P check_clang_tidy_workflow.cmake")
if("${SOURCE_DIR}" STREQUAL "")
    message(FATAL_ERROR "SOURCE_DIR is not set\n${usage}")
endif()
if(NOT IS_DIRECTORY "${SOURCE_DIR}")
    message(FATAL_ERROR "SOURCE_DIR ${SOURCE_DIR} is not a directory\n${usage}")
endif()
cmake_path(ABSOLUTE_PATH SOURCE_DIR NORMALIZE)
string(REGEX REPLACE "(.)/+$" "\\1" SOURCE_DIR "${SOURCE_DIR}")
if("${WORKFLOW}" STREQUAL "")
    message(FATAL_ERROR "WORKFLOW is not set: it is the workflow's path relative to SOURCE_DIR, as "
                        ".github/workflows/clang-tidy.yml\n${usage}")
endif()
if(IS_ABSOLUTE "${WORKFLOW}")
    message(FATAL_ERROR "WORKFLOW is ${WORKFLOW}, and it is the workflow's path relative to SOURCE_DIR\n${usage}")
endif()
if("${OPTION_NAME}" STREQUAL "")
    message(FATAL_ERROR "OPTION_NAME is not set: it names the project's option that turns the gate on\n${usage}")
endif()
if(NOT OPTION_NAME MATCHES "^[A-Za-z_][A-Za-z0-9_]*$")
    message(FATAL_ERROR "OPTION_NAME is '${OPTION_NAME}', not an option's name of letters, digits and underscores\n${usage}")
endif()
if("${MAJOR}" STREQUAL "")
    message(FATAL_ERROR "MAJOR is not set: it is the LLVM major that the project registers the gate with\n${usage}")
endif()
if(NOT MAJOR MATCHES "^[0-9]+$")
    message(FATAL_ERROR "MAJOR is '${MAJOR}', not a number\n${usage}")
endif()

# The legs, each <runner>:<preset>, and the kind of each runner: apt_legs and brew_legs.
set(legs "")
set(apt_legs "")
set(brew_legs "")
set(bad "")
foreach(leg IN LISTS LEGS)
    if(leg STREQUAL "")
        continue()
    endif()
    if(NOT leg MATCHES "^([A-Za-z0-9_.-]+):([A-Za-z0-9_.-]+)$")
        string(APPEND bad "\n  '${leg}' is not <runner>:<preset>")
        continue()
    endif()
    set(runner "${CMAKE_MATCH_1}")
    if(leg IN_LIST legs)
        string(APPEND bad "\n  '${leg}' is named twice")
        continue()
    endif()
    if(runner MATCHES "^ubuntu")
        list(APPEND apt_legs "${leg}")
    elseif(runner MATCHES "^macos")
        list(APPEND brew_legs "${leg}")
    else()
        string(APPEND bad "\n  '${leg}' runs on ${runner}, which is neither an Ubuntu runner, whose name starts with ubuntu, nor a "
                          "macOS one, whose name starts with macos: this check knows how each of those installs clang-tidy")
        continue()
    endif()
    list(APPEND legs "${leg}")
endforeach()
if(NOT bad STREQUAL "")
    message(FATAL_ERROR "LEGS names what this check cannot hold:${bad}\n${usage}")
endif()
if(legs STREQUAL "")
    message(FATAL_ERROR "LEGS is not set: it names the workflow's legs, each <runner>:<preset>\n${usage}")
endif()
set(configure_with "")
foreach(argument IN LISTS CONFIGURE_WITH)
    if(argument STREQUAL "")
        continue()
    endif()
    if(argument MATCHES "[ \t\"']")
        string(APPEND bad "\n  '${argument}' is not one word: it holds white space or a quote")
    endif()
    list(APPEND configure_with "${argument}")
endforeach()
if(NOT bad STREQUAL "")
    message(FATAL_ERROR "CONFIGURE_WITH names what a configure line cannot be held to:${bad}\n${usage}")
endif()

set(missing "")
foreach(file IN ITEMS "${SOURCE_DIR}/${WORKFLOW}" "${SOURCE_DIR}/CMakePresets.json")
    if(NOT EXISTS "${file}" OR IS_DIRECTORY "${file}")
        string(APPEND missing "\n  ${file} does not exist")
    endif()
endforeach()
if(NOT missing STREQUAL "")
    message(FATAL_ERROR "the clang-tidy workflow cannot be read:${missing}")
endif()

# ── the workflow's code ──────────────────────────────────────────────────────
file(READ "${SOURCE_DIR}/${WORKFLOW}" yaml)
string(REPLACE "\r\n" "\n" yaml "${yaml}")
string(REPLACE "\r" "\n" yaml "${yaml}")
# Whole-line comments go, then a line that ends in \ goes on in the next. Then the characters that a CMake list gives meaning to, so
# that a line, a command and a word can each be an item of one.
string(REGEX REPLACE "\n[ \t]*#[^\n]*" "\n" code "\n${yaml}")
string(REGEX REPLACE "\\\\\n[ \t]*" " " code "${code}")
string(REPLACE "\\" "<backslash>" code "${code}")
string(REPLACE ";" "<semicolon>" code "${code}")
string(REPLACE "[" "<lbracket>" code "${code}")
string(REPLACE "]" "<rbracket>" code "${code}")
string(REGEX MATCHALL "[^\n]+" lines "${code}")

# shown(<out> <text>): <text> as the workflow writes it, without the white space at its ends, for a message.
function(shown out text)
    string(REPLACE "<backslash>" "\\" text "${text}")
    string(REPLACE "<semicolon>" ";" text "${text}")
    string(REPLACE "<lbracket>" "[" text "${text}")
    string(REPLACE "<rbracket>" "]" text "${text}")
    string(STRIP "${text}" text)
    set(${out} "${text}" PARENT_SCOPE)
endfunction()

# env_reference(<name> <out>): a regular expression for a reference to a variable of the workflow's env, in the three forms that a
# workflow can write one.
function(env_reference name out)
    set(${out} "(\\$${name}|\\$\\{${name}\\}|\\$\\{\\{ *env\\.${name} *\\}\\})" PARENT_SCOPE)
endfunction()
env_reference(LLVM_MAJOR major_ref)
env_reference(CLANG_TIDY tool_ref)

# One character of a release's codename as the source line writes it: the letters of noble, or $VERSION_CODENAME, or
# ${VERSION_CODENAME}. The class ends in $ because CMake reads a $ followed by a name and { as a reference of a kind it lacks.
set(codename "[A-Za-z_{}$]")

# key_value(<line> <key> <out>): the value of <key> on a line that sets it, less a trailing comment and quotes.
function(key_value line key out)
    string(REGEX REPLACE "^[ \t]*(-[ \t]+)?${key}:[ \t]*" "" value "${line}")
    string(REGEX REPLACE "[ \t]+#.*$" "" value "${value}")
    string(STRIP "${value}" value)
    string(REGEX REPLACE "^\"(.*)\"$" "\\1" value "${value}")
    string(REGEX REPLACE "^'(.*)'$" "\\1" value "${value}")
    set(${out} "${value}" PARENT_SCOPE)
endfunction()

# key_values(<key> <out>): the values of <key> on the lines that set it, in order; a line of a leg of the matrix starts with - or
# not, as in `- os: ubuntu-latest` and `preset: debug-linux-x86_64`.
function(key_values key out)
    set(values "")
    foreach(line IN LISTS lines)
        if(line MATCHES "^[ \t]*(-[ \t]+)?${key}:([ \t]|$)")
            key_value("${line}" ${key} value)
            list(APPEND values "${value}")
        endif()
    endforeach()
    set(${out} "${values}" PARENT_SCOPE)
endfunction()

# run_text(<out> <line>): the shell text of a line: the rest of it after run:, or all of it where it is not a YAML key; nothing
# where it is a key other than run, or run: with a block scalar's header.
function(run_text out line)
    if(line MATCHES "^[ \t]*(-[ \t]+)?([A-Za-z0-9_-]+):([ \t]+(.*))?$")
        set(rest "${CMAKE_MATCH_4}")
        if(CMAKE_MATCH_2 STREQUAL "run" AND NOT rest MATCHES "^[|>]")
            set(${out} "${rest}" PARENT_SCOPE)
        else()
            set(${out} "" PARENT_SCOPE)
        endif()
    else()
        set(${out} "${line}" PARENT_SCOPE)
    endif()
endfunction()

# commands(<out> <text>): the shell commands of <text>, a list: a command ends at &&, ||, |, & or ; outside quotes.
function(commands out text)
    string(REGEX MATCHALL "<backslash>.|'[^']*'|\"[^\"]*\"|&&|[|][|]|[|]|&|<semicolon>|[^'\"&|<]+|." tokens "${text}")
    set(found "")
    set(command "")
    foreach(token IN LISTS tokens)
        if(token MATCHES "^(&&|[|][|]|[|]|&|<semicolon>)$")
            string(STRIP "${command}" command)
            if(NOT command STREQUAL "")
                list(APPEND found "${command}")
            endif()
            set(command "")
        else()
            string(APPEND command "${token}")
        endif()
    endforeach()
    string(STRIP "${command}" command)
    if(NOT command STREQUAL "")
        list(APPEND found "${command}")
    endif()
    set(${out} "${found}" PARENT_SCOPE)
endfunction()

# words(<out> <command>): the words of a command, each with its double quotes dropped.
function(words out command)
    string(REGEX MATCHALL "([^ \t'\"]|'[^']*'|\"[^\"]*\")+" found "${command}")
    set(bare "")
    foreach(word IN LISTS found)
        string(REPLACE "\"" "" word "${word}")
        list(APPEND bare "${word}")
    endforeach()
    set(${out} "${bare}" PARENT_SCOPE)
endfunction()

set(failures "")

# ── the major ────────────────────────────────────────────────────────────────
key_values(LLVM_MAJOR llvm_majors)
list(LENGTH llvm_majors major_count)
if(NOT major_count EQUAL 1)
    string(APPEND failures "\n  LLVM_MAJOR is set on ${major_count} lines of the workflow, and must be set once, in its env")
elseif(NOT llvm_majors MATCHES "^[0-9]+$")
    string(APPEND failures "\n  LLVM_MAJOR is '${llvm_majors}', not a number")
elseif(NOT "${llvm_majors}" STREQUAL "${MAJOR}")
    string(APPEND failures "\n  LLVM_MAJOR is ${llvm_majors} and MAJOR is ${MAJOR}, the major that the project registers the gate "
                           "with: clang_tidy_version would fail the run, so move both in one commit")
endif()

# No line writes a major where $LLVM_MAJOR goes, so that there is one place to move.
foreach(line IN LISTS lines)
    shown(text "${line}")
    if(line MATCHES "clang-tidy[ -][0-9]")
        string(APPEND failures "\n  a line names the tool with a literal major, where it must say clang-tidy-$LLVM_MAJOR or leave the "
                               "major out:\n      ${text}")
    endif()
    if(line MATCHES "llvm-toolchain-${codename}*-[0-9]")
        string(APPEND failures "\n  a line names apt.llvm.org's repository with a literal major, where it must say "
                               "llvm-toolchain-<codename>-$LLVM_MAJOR:\n      ${text}")
    endif()
endforeach()

# ── the tool ─────────────────────────────────────────────────────────────────
string(REPLACE ";" ", " apt_text "${apt_legs}")
string(REPLACE ";" ", " brew_text "${brew_legs}")
if(NOT apt_legs STREQUAL "")
    if(NOT code MATCHES "llvm-toolchain-${codename}*-${major_ref}")
        string(APPEND failures "\n  no line adds apt.llvm.org's source llvm-toolchain-<codename>-$LLVM_MAJOR, from which the apt legs "
                               "(${apt_text}) install the tool")
    endif()
    # The package's name, after a space or a quote, and before what cannot go on a package's name.
    if(NOT code MATCHES "apt-get install[^\n]*[ \t\"']clang-tidy-${major_ref}([^A-Za-z0-9_.+-]|$)")
        string(APPEND failures "\n  no 'apt-get install' line installs clang-tidy-$LLVM_MAJOR, which the apt legs (${apt_text}) run, "
                               "by that name")
    endif()
endif()

set(apt_tool "^clang-tidy-${major_ref}$")
set(brew_tool "$(brew --prefix llvm)/bin/clang-tidy")
set(apt_writes 0)
set(brew_writes 0)
set(configures 0)
set(ctests 0)
set(runs 0)
foreach(line IN LISTS lines)
    run_text(run "${line}")
    if(run STREQUAL "")
        continue()
    endif()
    shown(text "${line}")
    commands(line_commands "${run}")
    set(line_runs FALSE)
    foreach(command IN LISTS line_commands)
        words(bare "${command}")

        # A line that sets CLANG_TIDY writes one of the two tools to $GITHUB_ENV, exactly.
        foreach(word IN LISTS bare)
            if(NOT word MATCHES "^CLANG_TIDY=(.*)$")
                continue()
            endif()
            set(value "${CMAKE_MATCH_1}")
            if(NOT line MATCHES "GITHUB_ENV")
                string(APPEND failures "\n  a line sets CLANG_TIDY other than by writing it to $GITHUB_ENV, so the configure step "
                                       "would not see it:\n      ${text}")
            elseif(value MATCHES "${apt_tool}")
                math(EXPR apt_writes "${apt_writes} + 1")
            elseif(value STREQUAL brew_tool)
                math(EXPR brew_writes "${brew_writes} + 1")
            else()
                shown(value_text "${value}")
                string(APPEND failures "\n  a line sets CLANG_TIDY to '${value_text}', which is neither clang-tidy-$LLVM_MAJOR, an "
                                       "apt leg's tool, nor ${brew_tool}, a Homebrew leg's, exactly:\n      ${text}")
            endif()
        endforeach()

        # The program, after the words that set a variable for it or run it.
        set(program "")
        foreach(word IN LISTS bare)
            if(word MATCHES "^[A-Za-z_][A-Za-z0-9_]*=" OR word MATCHES "^(time|env|sudo|command|exec)$")
                continue()
            endif()
            string(REGEX REPLACE "^.*/" "" program "${word}")
            break()
        endforeach()

        if(program STREQUAL "cmake")
            set(mode "")
            foreach(word IN LISTS bare)
                if(word MATCHES "^(--build|--install|--open|-E|-P|--find-package|--version|--system-information|--list-presets(=.*)?|--help(-.*)?)$")
                    set(mode "${word}")
                    break()
                endif()
            endforeach()
            if(NOT mode STREQUAL "")
                continue()
            endif()
            math(EXPR configures "${configures} + 1")
            set(gate FALSE)
            foreach(word IN LISTS bare)
                if(word MATCHES "^-D${OPTION_NAME}=${tool_ref}$")
                    set(gate TRUE)
                endif()
            endforeach()
            if(NOT gate)
                string(APPEND failures "\n  a configure does not turn the gate on with -D${OPTION_NAME}=\"$CLANG_TIDY\", so its leg "
                                       "would select no clang_tidy_ test:\n      ${text}")
            endif()
            foreach(argument IN LISTS configure_with)
                if(NOT "${argument}" IN_LIST bare)
                    string(APPEND failures "\n  a configure does not pass ${argument}, which CONFIGURE_WITH names:\n      ${text}")
                endif()
            endforeach()
        elseif(program STREQUAL "ctest")
            math(EXPR ctests "${ctests} + 1")
            if(NOT command MATCHES "(^|[ \t])-R[ \t]+'\\^clang_tidy_'([ \t]|$)")
                string(APPEND failures "\n  a ctest command does not select the gate's tests with -R '^clang_tidy_':\n      ${text}")
            endif()
            set(lists FALSE)
            foreach(word IN LISTS bare)
                if(word MATCHES "^(-N|--show-only(=.*)?)$")
                    set(lists TRUE)
                endif()
            endforeach()
            if(NOT lists)
                math(EXPR runs "${runs} + 1")
                set(line_runs TRUE)
            endif()
        endif()
    endforeach()
    if(line_runs AND run MATCHES "[|]")
        string(APPEND failures "\n  a line that runs the tests holds a |, and a pipe's status is its last command's, so a failing "
                               "run would pass:\n      ${text}")
    endif()
endforeach()

if(NOT apt_legs STREQUAL "" AND apt_writes EQUAL 0)
    string(APPEND failures "\n  no line writes CLANG_TIDY=clang-tidy-$LLVM_MAJOR to $GITHUB_ENV, the tool of the apt legs "
                           "(${apt_text})")
endif()
if(NOT brew_legs STREQUAL "" AND brew_writes EQUAL 0)
    string(APPEND failures "\n  no line writes CLANG_TIDY=${brew_tool} to $GITHUB_ENV, the tool of the Homebrew legs "
                           "(${brew_text})")
endif()

# ── the configure and the run ────────────────────────────────────────────────
if(configures EQUAL 0)
    string(APPEND failures "\n  no cmake command of the workflow configures a tree, so no leg turns the gate on")
endif()
if(ctests EQUAL 0)
    string(APPEND failures "\n  the workflow never runs ctest")
elseif(runs EQUAL 0)
    string(APPEND failures "\n  every ctest command only lists tests (-N or --show-only): none runs them")
endif()

# ── nothing lets the job pass by failing ─────────────────────────────────────
foreach(line IN LISTS lines)
    shown(text "${line}")
    if(line MATCHES "continue-on-error")
        string(APPEND failures "\n  the workflow says continue-on-error, and a step that cannot fail gates nothing:\n      ${text}")
    endif()
    if(line MATCHES "[|][|][ \t]*(true|:)")
        string(APPEND failures "\n  a line says '|| true' or '|| :', and a command that cannot fail gates nothing:\n      ${text}")
    endif()
endforeach()

# ── the legs ─────────────────────────────────────────────────────────────────
key_values(runs-on runners)
list(LENGTH runners runner_count)
if(runner_count EQUAL 0)
    string(APPEND failures "\n  the workflow has no runs-on")
endif()
foreach(runner IN LISTS runners)
    if(NOT runner MATCHES "^\\$\\{\\{ *matrix\\.os *\\}\\}$")
        shown(runner_text "${runner}")
        string(APPEND failures "\n  a job runs on '${runner_text}', not on its leg's runner, \${{ matrix.os }}")
    endif()
endforeach()

key_values(os oses)
key_values(preset matrix_presets)
list(LENGTH oses os_count)
list(LENGTH matrix_presets preset_count)
set(matrix_legs "")
if(os_count EQUAL 0 AND preset_count EQUAL 0)
    string(APPEND failures "\n  the matrix has no leg: no line says os: or preset:")
elseif(NOT os_count EQUAL preset_count)
    string(APPEND failures "\n  the matrix has ${os_count} 'os:' lines and ${preset_count} 'preset:' lines, and a leg has one of each")
else()
    math(EXPR last "${os_count} - 1")
    foreach(i RANGE ${last})
        list(GET oses ${i} os)
        list(GET matrix_presets ${i} preset)
        list(APPEND matrix_legs "${os}:${preset}")
    endforeach()
endif()
if(NOT matrix_legs STREQUAL "")
    foreach(leg IN LISTS legs)
        if(NOT leg IN_LIST matrix_legs)
            string(APPEND failures "\n  the matrix has no leg ${leg}, which LEGS names")
        endif()
    endforeach()
    set(seen "")
    foreach(leg IN LISTS matrix_legs)
        shown(leg_text "${leg}")
        if(leg IN_LIST seen)
            string(APPEND failures "\n  the matrix has the leg ${leg_text} twice, one too many")
        elseif(NOT leg IN_LIST legs)
            string(APPEND failures "\n  the matrix has the leg ${leg_text}, which LEGS does not name: one too many")
        endif()
        list(APPEND seen "${leg}")
    endforeach()
endif()

# Each preset of LEGS and of the matrix is a configure preset and a test preset.
set(presets "")
foreach(leg IN LISTS legs)
    string(REGEX REPLACE "^[^:]*:" "" preset "${leg}")
    list(APPEND presets "${preset}")
endforeach()
list(APPEND presets ${matrix_presets})
list(REMOVE_DUPLICATES presets)
file(READ "${SOURCE_DIR}/CMakePresets.json" presets_json)
foreach(section IN ITEMS configurePresets testPresets)
    string(JSON entries ERROR_VARIABLE problem LENGTH "${presets_json}" ${section})
    if(problem)
        string(APPEND failures "\n  CMakePresets.json has no ${section} (${problem})")
        continue()
    endif()
    set(names "")
    if(entries GREATER 0)
        math(EXPR last "${entries} - 1")
        foreach(i RANGE ${last})
            string(JSON name ERROR_VARIABLE problem GET "${presets_json}" ${section} ${i} name)
            if(NOT problem)
                list(APPEND names "${name}")
            endif()
        endforeach()
    endif()
    foreach(preset IN LISTS presets)
        if(NOT preset IN_LIST names)
            shown(preset_text "${preset}")
            string(APPEND failures "\n  the preset '${preset_text}' is not the name of any of CMakePresets.json's ${section}")
        endif()
    endforeach()
endforeach()

# Every --preset is the matrix's, so that what is configured is what is tested.
set(preset_uses 0)
foreach(line IN LISTS lines)
    string(REGEX MATCHALL "--preset" uses "${line}")
    string(REGEX MATCHALL "--preset[ \t]+\\$\\{\\{ *matrix\\.preset *\\}\\}" matrix_uses "${line}")
    list(LENGTH uses use_count)
    list(LENGTH matrix_uses matrix_use_count)
    math(EXPR preset_uses "${preset_uses} + ${use_count}")
    if(NOT use_count EQUAL matrix_use_count)
        shown(text "${line}")
        string(APPEND failures "\n  a --preset argument is not the matrix's preset, \${{ matrix.preset }}:\n      ${text}")
    endif()
endforeach()
if(preset_uses EQUAL 0)
    string(APPEND failures "\n  the workflow never says --preset")
endif()

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "the clang-tidy workflow ${SOURCE_DIR}/${WORKFLOW} is wrong:${failures}")
endif()
list(LENGTH legs leg_count)
set(leg_word legs)
if(leg_count EQUAL 1)
    set(leg_word leg)
endif()
string(REPLACE ";" ", " legs_text "${legs}")
set(with_text "")
if(NOT configure_with STREQUAL "")
    string(REPLACE ";" " " with_text "${configure_with}")
    set(with_text " and ${with_text}")
endif()
message(STATUS "the clang-tidy workflow runs LLVM ${MAJOR} on ${leg_count} ${leg_word} (${legs_text}), with the gate on${with_text}; its "
               "${ctests} ctest commands select only clang_tidy_ tests, and nothing lets it pass by failing")
