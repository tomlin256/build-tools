# check_clang_tidy_workflow_fixtures.cmake — test_clang_tidy_workflow_fixtures: checks/check_clang_tidy_workflow.cmake accepts
# clang-tidy workflows of two legs and of one in the layout that it holds, and refuses each one that breaks a rule, naming what is
# wrong.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_clang_tidy_workflow_fixtures.cmake
#
# It writes checkouts under SCRATCH_DIR, each a .github/workflows/clang-tidy.yml and a CMakePresets.json, and runs
# SOURCE_DIR/checks/check_clang_tidy_workflow.cmake over each with the parameters of its shape. The two shapes are build-tools' own
# text: an Ubuntu and a macOS leg with the strict configure flags, as flywheel-dag runs, and one Ubuntu leg that turns a project's
# benchmarks on, as cryptocogs runs in this layout. Each case changes one of them, and a change is made only where the text that it
# replaces is there once.
#
# What it holds:
#
#   - accepted: each shape, whose comments break every rule, and which between them write each variable of the env in its three
#     forms and turn the gate on with the value or the whole argument quoted; the first with LEGS in the other order, with its
#     configure split over lines that end in \, and with no CONFIGURE_WITH;
#   - refused, each named: a major written as clang-tidy-<n>, as clang-tidy <n> in a step's name, and in apt.llvm.org's
#     repository; LLVM_MAJOR other than MAJOR, on no line, on two and not a number; no apt source line; no apt-get install of the
#     tool, and one of the package with a suffix; an apt leg's tool with a suffix, with a prefix and with no major, and none
#     written; a Homebrew leg's tool other than Homebrew's llvm, and none at all; a write of a tool besides the two; CLANG_TIDY set
#     other than in $GITHUB_ENV; a configure without the option, with the option set to another tool, and without an argument of
#     CONFIGURE_WITH, in each shape; a second configure without the option; no configure; a ctest without -R '^clang_tidy_', one
#     with -E '^clang_tidy_' in its place, and one without it after && on its line; only -N runs and only --show-only runs; a piped
#     run, one of ctest by its path, and one piped on its next line; no ctest; continue-on-error, || true and || :; a leg missing,
#     one too many, and one twice; a matrix with more os: lines than preset: lines; a job that does not run on the matrix's os; a
#     preset that is no test preset, and one that is no configure preset; no CMakePresets.json; a --preset that is not the
#     matrix's; no --preset; every problem of a workflow in one run;
#   - the parameters: no SOURCE_DIR, no WORKFLOW, one that is not there and an absolute one, no OPTION_NAME and one that is no name,
#     no MAJOR and one that is no number, no LEGS, a leg that is not <runner>:<preset>, one on a runner of no kind that the check
#     knows, one named twice, and a CONFIGURE_WITH argument with a space, each refused, naming it.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the check and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_clang_tidy_workflow_fixtures.cmake")
    endif()
endforeach()
set(script "${SOURCE_DIR}/checks/check_clang_tidy_workflow.cmake")
if(NOT EXISTS "${script}")
    message(FATAL_ERROR "test_clang_tidy_workflow_fixtures: ${script} does not exist")
endif()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(scratch "${SCRATCH_DIR}/run-${suffix}")
set(failures "")
set(cases 0)

# ── the shapes ───────────────────────────────────────────────────────────────
set(two_workflow [=[
# clang-tidy over the project's own sources, in a workflow of its own: each leg configures a tree with the gate on and runs the
# tests whose names begin clang_tidy_. Nothing is built, since clang-tidy reads the tree's compile database.
#
# The LLVM major is written once, in the env below. The same on a laptop, with the tool on the path:
#   cmake --preset relwithdebinfo-macos-arm64 -DSTUB_CLANG_TIDY=clang-tidy-23
#   ctest --preset relwithdebinfo-macos-arm64 -j8 | tail -1 || true
# continue-on-error is never set here.
name: clang-tidy

on:
  push:
    branches: [ "main" ]
    paths-ignore:
      - 'docs/**'
  pull_request:
    branches: [ "main" ]
    paths-ignore:
      - 'docs/**'
  workflow_dispatch:

permissions:
  contents: read

env:
  # The tool's LLVM major: the apt source, the package and the tool say $LLVM_MAJOR.
  LLVM_MAJOR: "23"

jobs:
  clang-tidy:
    strategy:
      fail-fast: false
      matrix:
        # - os: windows-latest
        include:
          - os: ubuntu-latest
            preset: relwithdebinfo-linux-x86_64
          - os: macos-latest
            preset: relwithdebinfo-macos-arm64
    runs-on: ${{ matrix.os }}
    timeout-minutes: 30
    # continue-on-error is not set, so that a red run fails the job.

    steps:
    - uses: actions/checkout@v6

    # The key is checked against its fingerprint before apt trusts it.
    - name: Install clang-tidy ${{ env.LLVM_MAJOR }} (Ubuntu)
      if: runner.os == 'Linux'
      run: |
        . /etc/os-release
        curl -fsSL -o "$RUNNER_TEMP/llvm.asc" https://apt.llvm.org/llvm-snapshot.gpg.key
        found=$(gpg --show-keys --with-colons "$RUNNER_TEMP/llvm.asc" | awk -F: '/^fpr/ { print $10; exit }')
        test "$found" = 6084F3CF814B57C1CF12EFD515CF4D18AF4F7421 || { echo "the key is $found" >&2; exit 1; }
        sudo install -D -m 0644 "$RUNNER_TEMP/llvm.asc" /etc/apt/keyrings/apt.llvm.org.asc
        echo "deb [signed-by=/etc/apt/keyrings/apt.llvm.org.asc] https://apt.llvm.org/$VERSION_CODENAME/ llvm-toolchain-$VERSION_CODENAME-$LLVM_MAJOR main" | sudo tee /etc/apt/sources.list.d/llvm.list
        sudo apt-get update
        sudo apt-get install -y --no-install-recommends "clang-tidy-$LLVM_MAJOR"
        echo "CLANG_TIDY=clang-tidy-$LLVM_MAJOR" >> "$GITHUB_ENV"

    # Homebrew's llvm is keg-only, so the tool is found by its prefix.
    - name: Install clang-tidy (macOS)
      if: runner.os == 'macOS'
      run: |
        brew install llvm
        echo "CLANG_TIDY=$(brew --prefix llvm)/bin/clang-tidy" >> "$GITHUB_ENV"

    - name: Tool versions
      run: |
        cmake --version | head -1
        "$CLANG_TIDY" --version | head -1

    # The strict flags make a CMake author warning or deprecation fail the configure.
    - name: Configure
      run: cmake --preset ${{ matrix.preset }} -Werror=author -Werror=deprecated -DSTUB_CLANG_TIDY="$CLANG_TIDY"

    # The first ctest prints how many tests the run is, and the second runs them.
    - name: clang-tidy
      run: |
        # Not ctest --preset relwithdebinfo-linux-x86_64 -R '^clang_tidy_' | tee ctest.log || true, which passes by failing.
        cores=$(getconf _NPROCESSORS_ONLN)
        ctest --preset ${{ matrix.preset }} -N -R '^clang_tidy_' | tail -1
        ctest --preset ${{ matrix.preset }} -R '^clang_tidy_' -j "$cores"
]=])
set(two_presets [=[
{
  "version": 6,
  "configurePresets": [
    { "name": "base", "hidden": true, "binaryDir": "${sourceDir}/build/${presetName}" },
    { "name": "relwithdebinfo-linux-x86_64", "inherits": "base" },
    { "name": "relwithdebinfo-macos-arm64", "inherits": "base" }
  ],
  "testPresets": [
    { "name": "relwithdebinfo-linux-x86_64", "configurePreset": "relwithdebinfo-linux-x86_64" },
    { "name": "relwithdebinfo-macos-arm64", "configurePreset": "relwithdebinfo-macos-arm64" }
  ]
}
]=])
set(two_legs "ubuntu-latest:relwithdebinfo-linux-x86_64;macos-latest:relwithdebinfo-macos-arm64")
set(two_with "-Werror=author;-Werror=deprecated")

set(one_workflow [=[
# clang-tidy over the project's own sources, as a job of its own. The benchmarks are on, so that their units are held too: a tree
# without them does not compile them. The same in a container:
#   cmake --preset debug-linux-x86_64 -DLIB_CLANG_TIDY=clang-tidy-23
#   ctest --preset debug-linux-x86_64 -R '^clang_tidy_' -j4 | tee ctest.log
name: clang-tidy

on:
  push:
    branches: [ "main" ]
  pull_request:
    branches: [ "main" ]
  workflow_dispatch:

permissions:
  contents: read

env:
  LLVM_MAJOR: '23'

jobs:
  clang-tidy:
    strategy:
      matrix:
        include:
          - os: ubuntu-latest
            preset: debug-linux-x86_64
    runs-on: ${{ matrix.os }}
    timeout-minutes: 15

    steps:
    - uses: actions/checkout@v6

    - name: Add apt.llvm.org
      run: |
        . /etc/os-release
        curl -fsSL -o "$RUNNER_TEMP/llvm.asc" https://apt.llvm.org/llvm-snapshot.gpg.key
        sudo install -D -m 0644 "$RUNNER_TEMP/llvm.asc" /etc/apt/keyrings/apt.llvm.org.asc
        echo "deb [signed-by=/etc/apt/keyrings/apt.llvm.org.asc] https://apt.llvm.org/${VERSION_CODENAME}/ llvm-toolchain-${VERSION_CODENAME}-${LLVM_MAJOR} main" | sudo tee /etc/apt/sources.list.d/llvm.list

    # One apt-get update for both sources.
    - name: Install dependencies and clang-tidy
      run: |
        sudo apt-get update
        sudo apt-get install -y libssl-dev zlib1g-dev
        sudo apt-get install -y --no-install-recommends "clang-tidy-${{ env.LLVM_MAJOR }}"
        echo "CLANG_TIDY=clang-tidy-${LLVM_MAJOR}" >> "$GITHUB_ENV"

    - name: Tool versions
      run: |
        cmake --version | head -1
        c++ --version | head -1
        "$CLANG_TIDY" --version | head -2

    - name: Configure CMake
      run: cmake --preset ${{ matrix.preset }} -DLIB_BUILD_BENCHMARKS=ON "-DLIB_CLANG_TIDY=$CLANG_TIDY"

    - name: clang-tidy
      run: |
        echo "runner cores: $(nproc)"
        ctest --preset ${{ matrix.preset }} -N -R '^clang_tidy_' | tail -1
        time ctest --preset ${{ matrix.preset }} -R '^clang_tidy_' -j "$(nproc)"
]=])
set(one_presets [=[
{
  "version": 3,
  "configurePresets": [
    { "name": "debug-linux-x86_64", "binaryDir": "${sourceDir}/build/${presetName}",
      "cacheVariables": { "CMAKE_BUILD_TYPE": "Debug" } }
  ],
  "buildPresets": [ { "name": "debug-linux-x86_64", "configurePreset": "debug-linux-x86_64" } ],
  "testPresets": [ { "name": "debug-linux-x86_64", "configurePreset": "debug-linux-x86_64" } ]
}
]=])
set(one_legs "ubuntu-latest:debug-linux-x86_64")
set(one_with "-DLIB_BUILD_BENCHMARKS=ON")

set(workflow .github/workflows/clang-tidy.yml)

# put(<dir> <path> <text>): writes <text> to <dir>/<path>.
function(put dir path text)
    file(WRITE "${dir}/${path}" "${text}")
endfunction()

# edit(<dir> <path> <old> <new>): <new> in place of <old>, which <dir>/<path> must hold once.
function(edit dir path old new)
    file(READ "${dir}/${path}" text)
    string(FIND "${text}" "${old}" first)
    string(FIND "${text}" "${old}" last REVERSE)
    if(first EQUAL -1 OR NOT first EQUAL last)
        message(FATAL_ERROR "test_clang_tidy_workflow_fixtures: ${dir}/${path} does not hold this once:\n${old}")
    endif()
    string(REPLACE "${old}" "${new}" text "${text}")
    file(WRITE "${dir}/${path}" "${text}")
endfunction()

# two(<name>) and one(<name>): a checkout of the shape, in a directory of its own under the run's, whose path they set in <name>.
function(two name)
    set(dir "${scratch}/${name}")
    put("${dir}" "${workflow}" "${two_workflow}")
    put("${dir}" CMakePresets.json "${two_presets}")
    set(${name} "${dir}" PARENT_SCOPE)
endfunction()
function(one name)
    set(dir "${scratch}/${name}")
    put("${dir}" "${workflow}" "${one_workflow}")
    put("${dir}" CMakePresets.json "${one_presets}")
    set(${name} "${dir}" PARENT_SCOPE)
endfunction()

# ── running the check ────────────────────────────────────────────────────────
# run(<first> <last>): the check with the arguments ARGV<first> to ARGV<last> of the function that calls it, each passed as one, a
# list among them. Sets r_rc and r_text, the output and the error output with each run of white space as one space, in the scope of
# that function.
macro(run first last)
    set(r_arguments "")
    if(${last} GREATER_EQUAL ${first})
        foreach(r_i RANGE ${first} ${last})
            string(REPLACE ";" "\\;" r_argument "${ARGV${r_i}}")
            list(APPEND r_arguments "${r_argument}")
        endforeach()
    endif()
    execute_process(COMMAND "${CMAKE_COMMAND}" ${r_arguments} -P "${script}"
        RESULT_VARIABLE r_rc OUTPUT_VARIABLE r_out ERROR_VARIABLE r_err)
    string(REGEX REPLACE "[ \t\r\n]+" " " r_text "${r_out} ${r_err}")
endmacro()

# expect_pass(<label> <arguments>...) and expect_fail(<label> <needles> <arguments>...): <needles> is a list, each of which the
# refusal must say.
function(expect_pass label)
    math(EXPR last "${ARGC} - 1")
    run(1 ${last})
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(NOT r_rc EQUAL 0)
        set(failures "${failures}\n  ${label}: refused, want a pass: ${r_text}" PARENT_SCOPE)
    elseif(NOT r_text MATCHES "the clang-tidy workflow runs LLVM [0-9]+ on [0-9]+ legs? ")
        set(failures "${failures}\n  ${label}: passed without its status line: ${r_text}" PARENT_SCOPE)
    endif()
endfunction()
function(expect_fail label needles)
    math(EXPR last "${ARGC} - 1")
    run(2 ${last})
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(r_rc EQUAL 0)
        set(failures "${failures}\n  ${label}: passed, want a refusal: ${r_text}" PARENT_SCOPE)
        return()
    endif()
    foreach(needle IN LISTS needles)
        string(FIND "${r_text}" "${needle}" at)
        if(at EQUAL -1)
            set(failures "${failures}\n  ${label}: the refusal does not say '${needle}': ${r_text}" PARENT_SCOPE)
        endif()
    endforeach()
endfunction()

# check_two(<label> <dir> [<needles>]) and check_one(...): the check over a checkout with its shape's parameters. It passes where no
# needles are given.
function(check_two label dir)
    set(fixed "-DSOURCE_DIR=${dir}" "-DWORKFLOW=${workflow}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23)
    if(ARGC GREATER 2)
        expect_fail("${label}" "${ARGV2}" ${fixed} "-DLEGS=${two_legs}" "-DCONFIGURE_WITH=${two_with}")
    else()
        expect_pass("${label}" ${fixed} "-DLEGS=${two_legs}" "-DCONFIGURE_WITH=${two_with}")
    endif()
    set(cases ${cases} PARENT_SCOPE)
    set(failures "${failures}" PARENT_SCOPE)
endfunction()
function(check_one label dir)
    set(fixed "-DSOURCE_DIR=${dir}" "-DWORKFLOW=${workflow}" -DOPTION_NAME=LIB_CLANG_TIDY -DMAJOR=23)
    if(ARGC GREATER 2)
        expect_fail("${label}" "${ARGV2}" ${fixed} "-DLEGS=${one_legs}" "-DCONFIGURE_WITH=${one_with}")
    else()
        expect_pass("${label}" ${fixed} "-DLEGS=${one_legs}" "-DCONFIGURE_WITH=${one_with}")
    endif()
    set(cases ${cases} PARENT_SCOPE)
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

set(configure_line [=[
      run: cmake --preset ${{ matrix.preset }} -Werror=author -Werror=deprecated -DSTUB_CLANG_TIDY="$CLANG_TIDY"
]=])
set(run_line [=[
        ctest --preset ${{ matrix.preset }} -R '^clang_tidy_' -j "$cores"
]=])
set(list_line [=[
        ctest --preset ${{ matrix.preset }} -N -R '^clang_tidy_' | tail -1
]=])
set(brew_step [=[
    # Homebrew's llvm is keg-only, so the tool is found by its prefix.
    - name: Install clang-tidy (macOS)
      if: runner.os == 'macOS'
      run: |
        brew install llvm
        echo "CLANG_TIDY=$(brew --prefix llvm)/bin/clang-tidy" >> "$GITHUB_ENV"
]=])
set(macos_leg [=[
          - os: macos-latest
            preset: relwithdebinfo-macos-arm64
]=])
set(apt_write [=[echo "CLANG_TIDY=clang-tidy-$LLVM_MAJOR" >> "$GITHUB_ENV"]=])
set(apt_source_line [=[
        echo "deb [signed-by=/etc/apt/keyrings/apt.llvm.org.asc] https://apt.llvm.org/$VERSION_CODENAME/ llvm-toolchain-$VERSION_CODENAME-$LLVM_MAJOR main" | sudo tee /etc/apt/sources.list.d/llvm.list
]=])
set(literal "names the tool with a literal major, where it must say clang-tidy-$LLVM_MAJOR or leave the major out")
set(apt_tool_missing "no line writes CLANG_TIDY=clang-tidy-$LLVM_MAJOR to $GITHUB_ENV, the tool of the apt legs")
set(brew_tool_missing "no line writes CLANG_TIDY=$(brew --prefix llvm)/bin/clang-tidy to $GITHUB_ENV, the tool of the Homebrew legs")
set(no_gate "a configure does not turn the gate on with -DSTUB_CLANG_TIDY=\"$CLANG_TIDY\"")

# ── accepted ─────────────────────────────────────────────────────────────────
two(accept_two)
check_two("an Ubuntu and a macOS leg with the strict flags" "${accept_two}")
one(accept_one)
check_one("one Ubuntu leg with the benchmarks on" "${accept_one}")

expect_pass("LEGS in the other order" "-DSOURCE_DIR=${accept_two}" "-DWORKFLOW=${workflow}" -DOPTION_NAME=STUB_CLANG_TIDY
            -DMAJOR=23 "-DLEGS=macos-latest:relwithdebinfo-macos-arm64;ubuntu-latest:relwithdebinfo-linux-x86_64"
            "-DCONFIGURE_WITH=${two_with}")
expect_pass("no CONFIGURE_WITH" "-DSOURCE_DIR=${accept_two}" "-DWORKFLOW=${workflow}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23
            "-DLEGS=${two_legs}")

two(continued)
edit("${continued}" "${workflow}" "${configure_line}" [=[
      run: |
        cmake --preset ${{ matrix.preset }} \
          -Werror=author -Werror=deprecated \
          -DSTUB_CLANG_TIDY="$CLANG_TIDY"
]=])
check_two("a configure split over lines that end in \\" "${continued}")

# ── refused: the major ───────────────────────────────────────────────────────
two(literal_tool)
edit("${literal_tool}" "${workflow}" [=["$CLANG_TIDY" --version | head -1]=] "clang-tidy-23 --version | head -1")
check_two("a major written as clang-tidy-<n>" "${literal_tool}" "${literal}:;clang-tidy-23 --version | head -1")
two(literal_name)
edit("${literal_name}" "${workflow}" "Install clang-tidy \${{ env.LLVM_MAJOR }} (Ubuntu)" "Install clang-tidy 23 (Ubuntu)")
check_two("a major written as clang-tidy <n> in a step's name" "${literal_name}" "${literal}:;- name: Install clang-tidy 23 (Ubuntu)")
two(literal_source)
edit("${literal_source}" "${workflow}" "llvm-toolchain-$VERSION_CODENAME-$LLVM_MAJOR main" "llvm-toolchain-$VERSION_CODENAME-23 main")
check_two("a major written in apt.llvm.org's repository" "${literal_source}"
          "names apt.llvm.org's repository with a literal major, where it must say llvm-toolchain-<codename>-$LLVM_MAJOR:;no line adds apt.llvm.org's source")

two(other_major)
edit("${other_major}" "${workflow}" "LLVM_MAJOR: \"23\"" "LLVM_MAJOR: \"22\"")
check_two("LLVM_MAJOR other than MAJOR" "${other_major}" "LLVM_MAJOR is 22 and MAJOR is 23")
two(no_major)
edit("${no_major}" "${workflow}" "  LLVM_MAJOR: \"23\"\n" "")
check_two("LLVM_MAJOR on no line" "${no_major}" "LLVM_MAJOR is set on 0 lines of the workflow")
two(two_majors)
edit("${two_majors}" "${workflow}" "      if: runner.os == 'Linux'\n" "      if: runner.os == 'Linux'\n      env:\n        LLVM_MAJOR: 23\n")
check_two("LLVM_MAJOR on two lines" "${two_majors}" "LLVM_MAJOR is set on 2 lines of the workflow")
two(word_major)
edit("${word_major}" "${workflow}" "LLVM_MAJOR: \"23\"" "LLVM_MAJOR: \"latest\"")
check_two("LLVM_MAJOR that is no number" "${word_major}" "LLVM_MAJOR is 'latest', not a number")

# ── refused: the tool ────────────────────────────────────────────────────────
two(no_source)
edit("${no_source}" "${workflow}" "${apt_source_line}" "")
check_two("no apt source line" "${no_source}" "no line adds apt.llvm.org's source llvm-toolchain-<codename>-$LLVM_MAJOR")
two(no_install)
edit("${no_install}" "${workflow}" "--no-install-recommends \"clang-tidy-$LLVM_MAJOR\"" "--no-install-recommends clang-tidy")
check_two("no apt-get install of the tool" "${no_install}" "no 'apt-get install' line installs clang-tidy-$LLVM_MAJOR")
two(install_suffix)
edit("${install_suffix}" "${workflow}" "--no-install-recommends \"clang-tidy-$LLVM_MAJOR\"" "--no-install-recommends \"clang-tidy-$LLVM_MAJOR-tools\"")
check_two("an apt-get install of a package with a suffix" "${install_suffix}" "no 'apt-get install' line installs clang-tidy-$LLVM_MAJOR")
two(no_apt_write)
edit("${no_apt_write}" "${workflow}" "        ${apt_write}\n" "")
check_two("no apt tool written" "${no_apt_write}" "${apt_tool_missing} (ubuntu-latest:relwithdebinfo-linux-x86_64)")
two(other_write)
edit("${other_write}" "${workflow}" "        cmake --version | head -1\n" "        cmake --version | head -1\n        echo \"CLANG_TIDY=/opt/llvm/bin/clang-tidy\" >> \"$GITHUB_ENV\"\n")
check_two("a write of another tool besides the two" "${other_write}" "sets CLANG_TIDY to '/opt/llvm/bin/clang-tidy', which is neither")
two(apt_suffix)
edit("${apt_suffix}" "${workflow}" "${apt_write}" [=[echo "CLANG_TIDY=clang-tidy-$LLVM_MAJOR-wrapper" >> "$GITHUB_ENV"]=])
check_two("an apt leg's tool with a suffix" "${apt_suffix}" "sets CLANG_TIDY to 'clang-tidy-$LLVM_MAJOR-wrapper';${apt_tool_missing}")
two(apt_prefix)
edit("${apt_prefix}" "${workflow}" "${apt_write}" [=[echo "CLANG_TIDY=/usr/bin/clang-tidy-$LLVM_MAJOR" >> "$GITHUB_ENV"]=])
check_two("an apt leg's tool with a prefix" "${apt_prefix}" "sets CLANG_TIDY to '/usr/bin/clang-tidy-$LLVM_MAJOR';${apt_tool_missing}")
two(apt_unversioned)
edit("${apt_unversioned}" "${workflow}" "${apt_write}" [=[echo "CLANG_TIDY=clang-tidy" >> "$GITHUB_ENV"]=])
check_two("an apt leg's tool with no major" "${apt_unversioned}" "sets CLANG_TIDY to 'clang-tidy';${apt_tool_missing}")
two(brew_other)
edit("${brew_other}" "${workflow}" "$(brew --prefix llvm)/bin/clang-tidy\"" "$(brew --prefix llvm@20)/bin/clang-tidy\"")
check_two("a Homebrew leg's tool other than Homebrew's llvm" "${brew_other}"
          "sets CLANG_TIDY to '$(brew --prefix llvm@20)/bin/clang-tidy';${brew_tool_missing}")
two(no_brew)
edit("${no_brew}" "${workflow}" "${brew_step}" "")
check_two("no Homebrew tool for a macOS leg" "${no_brew}" "${brew_tool_missing} (macos-latest:relwithdebinfo-macos-arm64)")
two(not_exported)
edit("${not_exported}" "${workflow}" "${apt_write}" [=[echo "CLANG_TIDY=clang-tidy-$LLVM_MAJOR"]=])
check_two("CLANG_TIDY set other than in GITHUB_ENV" "${not_exported}"
          "a line sets CLANG_TIDY other than by writing it to $GITHUB_ENV;${apt_tool_missing}")

# ── refused: the configure ───────────────────────────────────────────────────
two(no_option)
edit("${no_option}" "${workflow}" " -DSTUB_CLANG_TIDY=\"$CLANG_TIDY\"" "")
check_two("a configure without the option" "${no_option}" "${no_gate}")
two(other_tool)
edit("${other_tool}" "${workflow}" "-DSTUB_CLANG_TIDY=\"$CLANG_TIDY\"" "-DSTUB_CLANG_TIDY=clang-tidy")
check_two("a configure with the option set to another tool" "${other_tool}" "${no_gate}")
two(no_strict)
edit("${no_strict}" "${workflow}" " -Werror=deprecated -DSTUB" " -DSTUB")
check_two("a configure without an argument of CONFIGURE_WITH" "${no_strict}"
          "a configure does not pass -Werror=deprecated, which CONFIGURE_WITH names")
one(no_benchmarks)
edit("${no_benchmarks}" "${workflow}" " -DLIB_BUILD_BENCHMARKS=ON" "")
check_one("a configure without the benchmarks" "${no_benchmarks}"
          "a configure does not pass -DLIB_BUILD_BENCHMARKS=ON, which CONFIGURE_WITH names")
one(one_no_option)
edit("${one_no_option}" "${workflow}" " \"-DLIB_CLANG_TIDY=$CLANG_TIDY\"" "")
check_one("a configure without the option, one leg" "${one_no_option}" "a configure does not turn the gate on with -DLIB_CLANG_TIDY=")
two(second_configure)
edit("${second_configure}" "${workflow}" "${configure_line}" "${configure_line}
    - name: Configure again
      run: cmake --preset \${{ matrix.preset }} -Werror=author -Werror=deprecated
")
check_two("a second configure without the option" "${second_configure}" "${no_gate}")
two(no_configure)
edit("${no_configure}" "${workflow}" "    - name: Configure\n${configure_line}" "")
check_two("no configure" "${no_configure}" "no cmake command of the workflow configures a tree")

# ── refused: the run ─────────────────────────────────────────────────────────
two(no_select)
edit("${no_select}" "${workflow}" "${run_line}" "        ctest --preset \${{ matrix.preset }} -j \"$cores\"\n")
check_two("a ctest without -R '^clang_tidy_'" "${no_select}" "a ctest command does not select the gate's tests with -R '^clang_tidy_'")
two(excluded)
edit("${excluded}" "${workflow}" "${run_line}" "        ctest --preset \${{ matrix.preset }} -E '^clang_tidy_' -j \"$cores\"\n")
check_two("a ctest that leaves the gate's tests out with -E" "${excluded}" "a ctest command does not select the gate's tests")
two(after_and)
edit("${after_and}" "${workflow}" "${run_line}" "        echo start && ctest --preset \${{ matrix.preset }} -j \"$cores\"\n")
check_two("a ctest without -R after another command on its line" "${after_and}" "a ctest command does not select the gate's tests")
two(only_lists)
edit("${only_lists}" "${workflow}" "${run_line}" "")
check_two("only -N runs" "${only_lists}" "every ctest command only lists tests (-N or --show-only): none runs them")
two(show_only)
edit("${show_only}" "${workflow}" "${run_line}" "        ctest --preset \${{ matrix.preset }} -R '^clang_tidy_' --show-only=json-v1\n")
check_two("only --show-only runs" "${show_only}" "every ctest command only lists tests (-N or --show-only): none runs them")
two(piped)
edit("${piped}" "${workflow}" "-j \"$cores\"\n" "-j \"$cores\" | tee ctest.log\n")
check_two("a piped run" "${piped}" "a line that runs the tests holds a |")
two(piped_by_path)
edit("${piped_by_path}" "${workflow}" "${run_line}" "        /usr/local/bin/ctest --preset \${{ matrix.preset }} -R '^clang_tidy_' -j \"$cores\" | tee ctest.log\n")
check_two("a piped run of ctest by its path" "${piped_by_path}" "a line that runs the tests holds a |")
two(piped_on)
edit("${piped_on}" "${workflow}" "-j \"$cores\"\n" "-j \"$cores\" \\\n          | tee ctest.log\n")
check_two("a run piped on its next line" "${piped_on}" "a line that runs the tests holds a |")
two(no_ctest)
edit("${no_ctest}" "${workflow}" "${list_line}${run_line}" "")
check_two("no ctest" "${no_ctest}" "the workflow never runs ctest")

# ── refused: what lets a job pass by failing ─────────────────────────────────
two(continues)
edit("${continues}" "${workflow}" "    timeout-minutes: 30\n" "    timeout-minutes: 30\n    continue-on-error: true\n")
check_two("continue-on-error" "${continues}" "the workflow says continue-on-error")
two(or_true)
edit("${or_true}" "${workflow}" "        sudo apt-get update\n" "        sudo apt-get update || true\n")
check_two("|| true" "${or_true}" "a line says '|| true' or '|| :';sudo apt-get update || true")
two(or_colon)
edit("${or_colon}" "${workflow}" "        brew install llvm\n" "        brew install llvm ||:\n")
check_two("|| :" "${or_colon}" "a line says '|| true' or '|| :';brew install llvm ||:")

# ── refused: the legs ────────────────────────────────────────────────────────
two(leg_missing)
edit("${leg_missing}" "${workflow}" "${macos_leg}" "")
check_two("a leg missing" "${leg_missing}" "the matrix has no leg macos-latest:relwithdebinfo-macos-arm64, which LEGS names")
two(leg_extra)
expect_fail("one leg too many" "the matrix has the leg macos-latest:relwithdebinfo-macos-arm64, which LEGS does not name"
            "-DSOURCE_DIR=${leg_extra}" "-DWORKFLOW=${workflow}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23
            "-DLEGS=ubuntu-latest:relwithdebinfo-linux-x86_64" "-DCONFIGURE_WITH=${two_with}")
two(leg_twice)
edit("${leg_twice}" "${workflow}" "${macos_leg}" "${macos_leg}${macos_leg}")
check_two("a leg twice" "${leg_twice}" "the matrix has the leg macos-latest:relwithdebinfo-macos-arm64 twice")
two(lone_os)
edit("${lone_os}" "${workflow}" "            preset: relwithdebinfo-macos-arm64\n" "")
check_two("more os: lines than preset: lines" "${lone_os}" "the matrix has 2 'os:' lines and 1 'preset:' lines")
two(fixed_runner)
edit("${fixed_runner}" "${workflow}" "runs-on: \${{ matrix.os }}" "runs-on: ubuntu-latest")
check_two("a job that does not run on the matrix's os" "${fixed_runner}" "a job runs on 'ubuntu-latest', not on its leg's runner")
two(no_test_preset)
edit("${no_test_preset}" CMakePresets.json
     ",\n    { \"name\": \"relwithdebinfo-macos-arm64\", \"configurePreset\": \"relwithdebinfo-macos-arm64\" }" "")
check_two("a preset that is no test preset" "${no_test_preset}"
          "the preset 'relwithdebinfo-macos-arm64' is not the name of any of CMakePresets.json's testPresets")
two(no_configure_preset)
edit("${no_configure_preset}" CMakePresets.json ",\n    { \"name\": \"relwithdebinfo-linux-x86_64\", \"inherits\": \"base\" }" "")
check_two("a preset that is no configure preset" "${no_configure_preset}"
          "the preset 'relwithdebinfo-linux-x86_64' is not the name of any of CMakePresets.json's configurePresets")
two(no_presets)
file(REMOVE "${no_presets}/CMakePresets.json")
check_two("no CMakePresets.json" "${no_presets}" "${no_presets}/CMakePresets.json does not exist")
two(other_preset)
edit("${other_preset}" "${workflow}" "${list_line}" "        ctest --preset relwithdebinfo-linux-x86_64 -N -R '^clang_tidy_' | tail -1\n")
check_two("a --preset that is not the matrix's" "${other_preset}" "a --preset argument is not the matrix's preset")
two(no_preset)
edit("${no_preset}" "${workflow}" "run: cmake --preset \${{ matrix.preset }}" "run: cmake -S . -B build/tree")
edit("${no_preset}" "${workflow}" "${list_line}" "        ctest --test-dir build/tree -N -R '^clang_tidy_' | tail -1\n")
edit("${no_preset}" "${workflow}" "${run_line}" "        ctest --test-dir build/tree -R '^clang_tidy_' -j \"$cores\"\n")
check_two("no --preset" "${no_preset}" "the workflow never says --preset")

two(everything)
edit("${everything}" "${workflow}" "LLVM_MAJOR: \"23\"" "LLVM_MAJOR: \"22\"")
edit("${everything}" "${workflow}" "${apt_write}" [=[echo "CLANG_TIDY=clang-tidy-$LLVM_MAJOR-wrapper" >> "$GITHUB_ENV"]=])
edit("${everything}" "${workflow}" " -Werror=deprecated -DSTUB" " -DSTUB")
edit("${everything}" "${workflow}" "-j \"$cores\"\n" "-j \"$cores\" | tee ctest.log\n")
edit("${everything}" "${workflow}" "${macos_leg}" "")
check_two("every problem of a workflow" "${everything}"
          "LLVM_MAJOR is 22 and MAJOR is 23;sets CLANG_TIDY to 'clang-tidy-$LLVM_MAJOR-wrapper';does not pass -Werror=deprecated;a line that runs the tests holds a |;has no leg macos-latest:relwithdebinfo-macos-arm64")

# ── refused: the parameters ──────────────────────────────────────────────────
two(parameters)
set(source "-DSOURCE_DIR=${parameters}")
set(path "-DWORKFLOW=${workflow}")
expect_fail("no SOURCE_DIR" "SOURCE_DIR is not set" "${path}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23 "-DLEGS=${two_legs}")
expect_fail("no WORKFLOW" "WORKFLOW is not set" "${source}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23 "-DLEGS=${two_legs}")
expect_fail("a WORKFLOW that is not there" "${parameters}/.github/workflows/lint.yml does not exist"
            "${source}" -DWORKFLOW=.github/workflows/lint.yml -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23 "-DLEGS=${two_legs}")
expect_fail("an absolute WORKFLOW" "it is the workflow's path relative to SOURCE_DIR"
            "${source}" "-DWORKFLOW=${parameters}/${workflow}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23 "-DLEGS=${two_legs}")
expect_fail("no OPTION_NAME" "OPTION_NAME is not set" "${source}" "${path}" -DMAJOR=23 "-DLEGS=${two_legs}")
expect_fail("an OPTION_NAME that is no name" "OPTION_NAME is '-DSTUB', not an option's name"
            "${source}" "${path}" -DOPTION_NAME=-DSTUB -DMAJOR=23 "-DLEGS=${two_legs}")
expect_fail("no MAJOR" "MAJOR is not set" "${source}" "${path}" -DOPTION_NAME=STUB_CLANG_TIDY "-DLEGS=${two_legs}")
expect_fail("a MAJOR that is no number" "MAJOR is '23.1', not a number"
            "${source}" "${path}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23.1 "-DLEGS=${two_legs}")
expect_fail("no LEGS" "LEGS is not set" "${source}" "${path}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23)
expect_fail("a leg that is not <runner>:<preset>" "'ubuntu-latest' is not <runner>:<preset>"
            "${source}" "${path}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23 "-DLEGS=ubuntu-latest")
expect_fail("a leg on a runner of no kind that the check knows" "'windows-latest:x' runs on windows-latest, which is neither"
            "${source}" "${path}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23 "-DLEGS=${two_legs};windows-latest:x")
expect_fail("a leg named twice" "'macos-latest:relwithdebinfo-macos-arm64' is named twice"
            "${source}" "${path}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23
            "-DLEGS=${two_legs};macos-latest:relwithdebinfo-macos-arm64")
expect_fail("a CONFIGURE_WITH argument with a space" "'-DA=a b' is not one word"
            "${source}" "${path}" -DOPTION_NAME=STUB_CLANG_TIDY -DMAJOR=23 "-DLEGS=${two_legs}" "-DCONFIGURE_WITH=-DA=a b")

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_clang_tidy_workflow_fixtures failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_clang_tidy_workflow_fixtures: ok (${cases} cases)")
