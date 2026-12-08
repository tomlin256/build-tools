# check_copy_fixtures.cmake — test_copy: tools/vendor.cmake writes a copy of a tag, and the copy's two checks hold it to the tag.
#
# Run by ctest as
#
#   cmake -DSOURCE_DIR=<repo> -DSCRATCH_DIR=<dir> -P check_copy_fixtures.cmake
#
# It makes a git repository under SCRATCH_DIR with a payload of its own, which holds SOURCE_DIR's tools/vendor.cmake and checks, tags it,
# and runs that repository's vendor.cmake and the copy's own checks, as a project does. It needs git and no network:
# check_copy_tag.cmake fetches from the repository by a file URL. Git reads no configuration of the user's or the system's.
#
# Accepted: a tag is copied while the repository's working tree holds a change and a file that no commit has, and the copy has the tag's
# content, file times of the copy and a MANIFEST that lists each file, and both checks pass; a copy of a later tag replaces it and
# removes what that tag dropped; a branch and a hash are copied as untagged; a .DS_Store in the copy is no difference; a project's
# repository that takes all of the copy, one that takes none of it, and one whose ignore rules match files that it tracks already.
#
# Refused, each for its own reason: a TAG that names no commit, a tag that disagrees with its VERSION, a DEST named build-x, a DEST with
# a file that its MANIFEST does not list, a DEST that is no copy, a MANIFEST that names a file outside the copy, a vendor.cmake that sits
# in no clone, a project's repository whose ignore rules would take the copy only in part or that git cannot read; check_copy given an
# edited, a missing, an extra, a hidden and a symlinked file, and a malformed, an empty, an absent and an untagged MANIFEST;
# check_copy_tag given a file edited, added or removed together with its MANIFEST line (each of which check_copy passes), a commit
# that is not the tag's, a tag that is not there and an untagged copy.
#
# SOURCE_DIR is a parameter so that a hand-made change can be made to a scratch copy of the scripts and must fail here.

cmake_minimum_required(VERSION 4.0)

foreach(var IN ITEMS SOURCE_DIR SCRATCH_DIR)
    if(NOT ${var})
        message(FATAL_ERROR "usage: cmake -DSOURCE_DIR=<dir> -DSCRATCH_DIR=<dir> -P check_copy_fixtures.cmake")
    endif()
endforeach()

find_program(git_program NAMES git)
if(NOT git_program)
    message(FATAL_ERROR "test_copy needs git on PATH")
endif()
set(ENV{GIT_CONFIG_GLOBAL} /dev/null)
set(ENV{GIT_CONFIG_NOSYSTEM} 1)
foreach(var IN ITEMS GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR)
    unset(ENV{${var}})
endforeach()

file(REMOVE_RECURSE "${SCRATCH_DIR}")
# A new name each run: on a container's bind mount of a host's files, a process that enters a directory removed and made again under
# the same name can fail to read its working directory.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(root "${SCRATCH_DIR}/run-${suffix}")
set(repo "${root}/repository")
set(failures "")
set(cases 0)

# ── helpers ──────────────────────────────────────────────────────────────────
# git(<output> <arguments>...): git in the scratch repository. A failure is a fault of this test, and ends it.
function(git out_var)
    execute_process(
        COMMAND "${git_program}" -C "${repo}" -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false
                -c tag.gpgsign=false ${ARGN}
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    if(NOT rc EQUAL 0)
        message(FATAL_ERROR "test_copy: git ${ARGN} failed (${rc}): ${err}")
    endif()
    string(STRIP "${out}" out)
    set(${out_var} "${out}" PARENT_SCOPE)
endfunction()

# run(<command>...): sets r_rc and r_text, the output and the error output with each run of whitespace as one space, since CMake wraps
# a message.
function(run)
    execute_process(COMMAND ${ARGN} RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    string(REGEX REPLACE "[ \t\r\n]+" " " text "${out} ${err}")
    set(r_rc "${rc}" PARENT_SCOPE)
    set(r_text "${text}" PARENT_SCOPE)
endfunction()

function(vendor tag dest)
    run("${CMAKE_COMMAND}" "-DTAG=${tag}" "-DDEST=${dest}" -P "${repo}/tools/vendor.cmake")
    set(r_rc "${r_rc}" PARENT_SCOPE)
    set(r_text "${r_text}" PARENT_SCOPE)
endfunction()

function(check_copy dir)
    run("${CMAKE_COMMAND}" "-DCOPY_DIR=${dir}" -P "${dir}/checks/check_copy.cmake")
    set(r_rc "${r_rc}" PARENT_SCOPE)
    set(r_text "${r_text}" PARENT_SCOPE)
endfunction()

function(check_tag dir)
    run("${CMAKE_COMMAND}" "-DCOPY_DIR=${dir}" "-DSCRATCH_DIR=${root}/tag_work" "-DREPOSITORY=file://${repo}"
        -P "${dir}/checks/check_copy_tag.cmake")
    set(r_rc "${r_rc}" PARENT_SCOPE)
    set(r_text "${r_text}" PARENT_SCOPE)
endfunction()

# passes(<label>) and fails(<label> <needle>) judge the last run; they are macros so that they count in the caller's scope.
macro(passes label)
    math(EXPR cases "${cases} + 1")
    if(NOT r_rc EQUAL 0)
        string(APPEND failures "\n  ${label}: failed (${r_rc}), want a pass: ${r_text}")
    endif()
endmacro()

macro(fails label needle)
    math(EXPR cases "${cases} + 1")
    string(FIND "${r_text}" "${needle}" at)
    if(r_rc EQUAL 0)
        string(APPEND failures "\n  ${label}: passed, want a failure that says '${needle}': ${r_text}")
    elseif(at EQUAL -1)
        string(APPEND failures "\n  ${label}: the failure does not say '${needle}': ${r_text}")
    endif()
endmacro()

macro(expect label)
    math(EXPR cases "${cases} + 1")
    if(NOT (${ARGN}))
        string(APPEND failures "\n  ${label}")
    endif()
endmacro()

function(holds_text label file want)
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    if(NOT EXISTS "${file}")
        string(APPEND failures "\n  ${label}: ${file} does not exist")
    else()
        file(READ "${file}" got)
        if(NOT got STREQUAL want)
            string(APPEND failures "\n  ${label}: ${file} holds '${got}', want '${want}'")
        endif()
    endif()
    set(failures "${failures}" PARENT_SCOPE)
endfunction()

function(holds_files label dir want)
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    file(GLOB_RECURSE got RELATIVE "${dir}" "${dir}/*")
    list(SORT got)
    if(NOT got STREQUAL want)
        string(APPEND failures "\n  ${label}: ${dir} holds '${got}', want '${want}'")
        set(failures "${failures}" PARENT_SCOPE)
    endif()
endfunction()

function(first_line file out)
    set(line "")
    if(EXISTS "${file}")
        file(STRINGS "${file}" line LIMIT_COUNT 1)
    endif()
    set(${out} "${line}" PARENT_SCOPE)
endfunction()

# ── the repository: version 1.0.0 ────────────────────────────────────────────
file(MAKE_DIRECTORY "${repo}")
git(ignored init --quiet --initial-branch=main)
file(WRITE "${repo}/VERSION" "1.0.0\n")
file(WRITE "${repo}/LICENSE" "The licence.\n")
file(WRITE "${repo}/modules/m.cmake" "# one\n")
file(WRITE "${repo}/modules/sub/old.cmake" "# gone in 1.1.0, and its directory with it\n")
file(WRITE "${repo}/checks/extra.cmake" "# gone in 1.1.0\n")
file(COPY "${SOURCE_DIR}/checks/check_copy.cmake" "${SOURCE_DIR}/checks/check_copy_tag.cmake" DESTINATION "${repo}/checks")
file(COPY "${SOURCE_DIR}/tools/vendor.cmake" DESTINATION "${repo}/tools")
file(WRITE "${repo}/README.md" "no part of the payload\n")
file(WRITE "${repo}/tests/t.cmake" "# no part of the payload\n")
git(ignored add --all)
set(ENV{GIT_AUTHOR_DATE} "2000-01-01T00:00:00Z")
set(ENV{GIT_COMMITTER_DATE} "2000-01-01T00:00:00Z")
git(ignored commit --quiet -m one)
unset(ENV{GIT_AUTHOR_DATE})
unset(ENV{GIT_COMMITTER_DATE})
git(ignored tag -a v1.0.0 -m v1.0.0)
git(commit_one rev-parse HEAD)

# The working tree moves on, and no copy of a tag may see it.
file(WRITE "${repo}/modules/m.cmake" "# not committed\n")
file(WRITE "${repo}/checks/untracked.cmake" "# in no commit\n")

# ── a tag is copied ──────────────────────────────────────────────────────────
set(copy "${root}/project/cmake/shared")
vendor(v1.0.0 "${copy}")
passes("a tag is copied")
holds_files("the copy of v1.0.0" "${copy}"
    "LICENSE;MANIFEST;VERSION;checks/check_copy.cmake;checks/check_copy_tag.cmake;checks/extra.cmake;modules/m.cmake;modules/sub/old.cmake")
holds_text("the tag's content and not the working tree's" "${copy}/modules/m.cmake" "# one\n")
holds_text("VERSION is the tag's" "${copy}/VERSION" "1.0.0\n")
set(want "build-tools v1.0.0 ${commit_one}\n")
foreach(path IN ITEMS LICENSE VERSION checks/check_copy.cmake checks/check_copy_tag.cmake checks/extra.cmake modules/m.cmake
        modules/sub/old.cmake)
    set(hash "missing")
    if(EXISTS "${copy}/${path}")
        file(SHA256 "${copy}/${path}" hash)
    endif()
    string(APPEND want "${hash}  ${path}\n")
endforeach()
holds_text("the MANIFEST names the tag, the commit and each file" "${copy}/MANIFEST" "${want}")
set(year "")
if(EXISTS "${copy}/modules/m.cmake")
    file(TIMESTAMP "${copy}/modules/m.cmake" year "%Y" UTC)
endif()
expect("a copied file has the time of the copy, not the commit's (year ${year})" year AND NOT year STREQUAL "2000")
file(GLOB beside "${root}/project/cmake/shared.vendor-*")
expect("vendor.cmake leaves nothing beside the copy: ${beside}" NOT beside)

check_copy("${copy}")
passes("check_copy on the copy of v1.0.0")
check_tag("${copy}")
passes("check_copy_tag on the copy of v1.0.0")
file(GLOB left "${root}/tag_work/check_copy_tag-*")
expect("check_copy_tag removes its scratch clone when it passes: ${left}" NOT left)

# ── version 1.1.0 replaces it ────────────────────────────────────────────────
git(ignored checkout --quiet -- .)
file(REMOVE "${repo}/checks/untracked.cmake")
file(WRITE "${repo}/VERSION" "1.1.0\n")
file(WRITE "${repo}/modules/m.cmake" "# two\n")
file(WRITE "${repo}/modules/n.cmake" "# new in 1.1.0\n")
git(ignored rm --quiet checks/extra.cmake modules/sub/old.cmake)
git(ignored add --all)
git(ignored commit --quiet -m two)
git(ignored tag -a v1.1.0 -m v1.1.0)
git(commit_two rev-parse HEAD)

file(WRITE "${copy}/checks/.DS_Store" "a file that a Mac's Finder writes\n")
vendor(v1.1.0 "${copy}")
passes("a copy of a later tag replaces the older one")
holds_files("the copy of v1.1.0" "${copy}"
    "LICENSE;MANIFEST;VERSION;checks/.DS_Store;checks/check_copy.cmake;checks/check_copy_tag.cmake;modules/m.cmake;modules/n.cmake")
expect("a directory that the new tag left empty is removed" NOT EXISTS "${copy}/modules/sub")
holds_text("the later content" "${copy}/modules/m.cmake" "# two\n")
first_line("${copy}/MANIFEST" header)
expect("the MANIFEST names the later tag: ${header}" header STREQUAL "build-tools v1.1.0 ${commit_two}")
check_copy("${copy}")
passes("check_copy on the copy of v1.1.0, with a .DS_Store in it")
check_tag("${copy}")
passes("check_copy_tag on the copy of v1.1.0")
file(REMOVE "${copy}/checks/.DS_Store")

# ── a branch and a hash are tried, not committed ─────────────────────────────
git(ignored branch trying v1.0.0)
set(tried "${root}/project_try/cmake/shared")
vendor(trying "${tried}")
passes("a branch is copied")
string(FIND "${r_text}" "check_copy.cmake refuses this copy" at)
expect("copying a branch says that check_copy refuses it: ${r_text}" NOT at EQUAL -1)
first_line("${tried}/MANIFEST" header)
expect("a branch is copied as untagged: ${header}" header STREQUAL "build-tools untagged ${commit_one}")
check_copy("${tried}")
fails("check_copy on an untagged copy" "MANIFEST: untagged")
check_tag("${tried}")
fails("check_copy_tag on an untagged copy" "is untagged")
vendor(${commit_two} "${root}/project_hash/cmake/shared")
passes("a hash is copied")
first_line("${root}/project_hash/cmake/shared/MANIFEST" header)
expect("a hash is copied as untagged: ${header}" header STREQUAL "build-tools untagged ${commit_two}")

# ── what vendor.cmake refuses ────────────────────────────────────────────────
vendor(v7.7.7 "${root}/refused/no_commit")
fails("a TAG that names no commit" "names no commit")
expect("a refused copy writes nothing" NOT EXISTS "${root}/refused/no_commit")

git(ignored tag -a v9.9.9 -m v9.9.9 "${commit_two}")
vendor(v9.9.9 "${root}/refused/wrong_version")
fails("a tag that disagrees with its VERSION" "holds VERSION 1.1.0")

vendor(v1.1.0 "${root}/project/build-x")
fails("a DEST named build-x" "named build-x out of a commit")
expect("a DEST named build-x is not made" NOT EXISTS "${root}/project/build-x")

file(READ "${copy}/MANIFEST" before)
file(WRITE "${copy}/modules/stray.cmake" "# the project's own\n")
vendor(v1.0.0 "${copy}")
fails("a DEST with a stray file" "modules/stray.cmake")
holds_text("a refused DEST keeps its MANIFEST" "${copy}/MANIFEST" "${before}")
holds_text("a refused DEST keeps its files" "${copy}/modules/m.cmake" "# two\n")
file(REMOVE "${copy}/modules/stray.cmake")

file(WRITE "${root}/not_a_copy/own.cmake" "# the project's own\n")
vendor(v1.0.0 "${root}/not_a_copy")
fails("a DEST that holds files and no MANIFEST" "own.cmake")
holds_files("a refused DEST gets nothing" "${root}/not_a_copy" "own.cmake")

string(REPEAT "0" 64 zeros)
file(WRITE "${root}/outside.txt" "keep\n")
file(WRITE "${root}/escaping/MANIFEST" "build-tools v1.0.0 ${commit_one}\n${zeros}  ../outside.txt\n")
vendor(v1.0.0 "${root}/escaping")
fails("a MANIFEST that names a file outside the copy" "is not one that vendor.cmake wrote")
holds_text("the file outside the copy is untouched" "${root}/outside.txt" "keep\n")

file(COPY "${SOURCE_DIR}/tools/vendor.cmake" DESTINATION "${root}/no_clone/tools")
run("${CMAKE_COMMAND}" -DTAG=v1.0.0 "-DDEST=${root}/refused/no_clone" -P "${root}/no_clone/tools/vendor.cmake")
fails("a vendor.cmake that sits in no clone" "is not the top of a git clone")

run("${CMAKE_COMMAND}" "-DDEST=${root}/refused/no_tag" -P "${repo}/tools/vendor.cmake")
fails("no TAG" "TAG is not set")
run("${CMAKE_COMMAND}" -DTAG=v1.0.0 -P "${repo}/tools/vendor.cmake")
fails("no DEST" "DEST is not set")

# ── what a project's repository would take of a copy ─────────────────────────
# v1.2.0 has a module whose name a build* ignore rule matches, as the modules of build-tools are named.
file(WRITE "${repo}/VERSION" "1.2.0\n")
file(WRITE "${repo}/modules/build_tools_m.cmake" "# a name that build* matches\n")
git(ignored add --all)
git(ignored commit --quiet -m three)
git(ignored tag -a v1.2.0 -m v1.2.0)

# project_git(<project> <output> <arguments>...): git in a project's repository. A failure ends the test.
function(project_git project out_var)
    execute_process(
        COMMAND "${git_program}" -C "${project}" -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false ${ARGN}
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    if(NOT rc EQUAL 0)
        message(FATAL_ERROR "test_copy: git ${ARGN} in ${project} failed (${rc}): ${err}")
    endif()
    string(STRIP "${out}" out)
    set(${out_var} "${out}" PARENT_SCOPE)
endfunction()
# project(<out> <name> <ignore rules>): a new repository with those rules.
function(new_project out name rules)
    set(dir "${root}/projects/${name}")
    file(WRITE "${dir}/.gitignore" "${rules}")
    project_git("${dir}" ignored init --quiet --initial-branch=main)
    set(${out} "${dir}" PARENT_SCOPE)
endfunction()
# takes_all(<label> <project> <directory>): git add takes every file of the copy in <directory> of <project>.
function(takes_all label project directory)
    math(EXPR n "${cases} + 1")
    set(cases ${n} PARENT_SCOPE)
    project_git("${project}" ignored add --all)
    project_git("${project}" taken ls-files -- "${directory}")
    string(REPLACE "\n" ";" taken "${taken}")
    file(GLOB_RECURSE there RELATIVE "${project}" "${project}/${directory}/*")
    list(SORT taken)
    list(SORT there)
    if(NOT taken STREQUAL there)
        string(APPEND failures "\n  ${label}: git takes '${taken}' of '${there}'")
        set(failures "${failures}" PARENT_SCOPE)
    endif()
endfunction()

new_project(partial partial "build*\n")
vendor(v1.2.0 "${partial}/cmake/shared")
fails("a repository that would take the copy only in part" "git would take this copy only in part")
fails("the refusal names what would be left out" "cmake/shared/modules/build_tools_m.cmake")
fails("the refusal gives the line to add" "!/cmake/shared/**")
file(GLOB beside "${partial}/cmake/*")
expect("a copy refused for the ignore rules writes nothing: ${beside}" NOT beside)

file(APPEND "${partial}/.gitignore" "!/cmake/shared/**\n")
vendor(v1.2.0 "${partial}/cmake/shared")
passes("the line that the refusal gives is enough")
takes_all("with the copy re-included" "${partial}" cmake/shared)

new_project(later later "")
vendor(v1.1.0 "${later}/cmake/shared")
passes("a repository without such a rule takes a copy")
file(READ "${later}/cmake/shared/MANIFEST" before)
file(WRITE "${later}/.gitignore" "build*\n")
vendor(v1.2.0 "${later}/cmake/shared")
fails("a later release whose new file the repository would leave out" "cmake/shared/modules/build_tools_m.cmake")
holds_text("a copy refused for the ignore rules stays as it was" "${later}/cmake/shared/MANIFEST" "${before}")
expect("and gains no file" NOT EXISTS "${later}/cmake/shared/modules/build_tools_m.cmake")

new_project(tracked tracked "")
vendor(v1.2.0 "${tracked}/cmake/shared")
passes("a copy that is then committed")
project_git("${tracked}" ignored add --all)
project_git("${tracked}" ignored commit --quiet -m copy)
file(WRITE "${tracked}/.gitignore" "build*\n")
vendor(v1.2.0 "${tracked}/cmake/shared")
passes("a file that git tracks is taken whatever the rules say")

new_project(top top "VERSION\n")
vendor(v1.0.0 "${top}/shared")
fails("a copy at the top of a repository" "!/shared/**")

new_project(manifest manifest "MANIFEST\n")
vendor(v1.0.0 "${manifest}/shared")
fails("a rule that matches the MANIFEST alone" "shared/MANIFEST")

new_project(scratch scratch "scratch/\n")
vendor(v1.2.0 "${scratch}/scratch/shared")
passes("a copy that the repository takes nothing of")

file(WRITE "${root}/projects/unreadable/.git" "gitdir: ${root}/projects/nowhere\n")
vendor(v1.2.0 "${root}/projects/unreadable/cmake/shared")
fails("a repository that git cannot read" "git cannot say what")
expect("nothing is written there" NOT EXISTS "${root}/projects/unreadable/cmake/shared")

# ── what check_copy.cmake refuses ────────────────────────────────────────────
# damaged(<out> <name>): a duplicate of the good copy of v1.1.0, to be damaged.
function(damaged out name)
    set(dir "${root}/damaged/${name}")
    file(COPY "${copy}/" DESTINATION "${dir}")
    set(${out} "${dir}" PARENT_SCOPE)
endfunction()

damaged(dir edited)
file(APPEND "${dir}/modules/m.cmake" "# edited in place\n")
check_copy("${dir}")
fails("an edited file" "modules/m.cmake: differs from its SHA-256")

damaged(dir missing)
file(REMOVE "${dir}/modules/m.cmake")
check_copy("${dir}")
fails("a missing file" "modules/m.cmake: missing")

damaged(dir extra)
file(WRITE "${dir}/modules/stray.cmake" "# not of the release\n")
check_copy("${dir}")
fails("an extra file" "modules/stray.cmake: not in the MANIFEST")

damaged(dir hidden)
file(WRITE "${dir}/.hidden" "not of the release\n")
check_copy("${dir}")
fails("a hidden extra file" ".hidden: not in the MANIFEST")

damaged(dir symlink)
file(COPY_FILE "${dir}/modules/m.cmake" "${root}/same_content.cmake")
file(REMOVE "${dir}/modules/m.cmake")
file(CREATE_LINK "${root}/same_content.cmake" "${dir}/modules/m.cmake" SYMBOLIC)
check_copy("${dir}")
fails("a symbolic link in place of a file, with the same content" "modules/m.cmake: is a symbolic link")

string(REPEAT "a" 40 some_commit)
function(manifest_case label name text needle)
    damaged(dir ${name})
    file(WRITE "${dir}/MANIFEST" "${text}")
    check_copy("${dir}")
    fails("${label}" "${needle}")
    set(cases ${cases} PARENT_SCOPE)
    set(failures "${failures}" PARENT_SCOPE)
endfunction()
file(READ "${copy}/MANIFEST" good)
manifest_case("a MANIFEST with a first line of another shape" header "build-tools 1.1.0 ${some_commit}\n" "its first line")
manifest_case("a MANIFEST whose commit is short" short_commit "build-tools v1.1.0 abc123\n" "is not a commit")
manifest_case("a MANIFEST with a line of another shape" line "${good}not a line\n" "is malformed: line")
manifest_case("a MANIFEST that lists a file twice" twice "${good}${zeros}  VERSION\n" "is malformed: line")
manifest_case("a MANIFEST that names a file outside the copy" escape "${good}${zeros}  ../outside.txt\n" "is malformed: line")
manifest_case("a MANIFEST that lists no file" no_file "build-tools v1.1.0 ${some_commit}\n" "lists no file")

damaged(dir no_manifest)
file(REMOVE "${dir}/MANIFEST")
check_copy("${dir}")
fails("no MANIFEST" "has no MANIFEST")
check_tag("${dir}")
fails("check_copy_tag with no MANIFEST" "has no MANIFEST")

run("${CMAKE_COMMAND}" -P "${copy}/checks/check_copy.cmake")
fails("no COPY_DIR" "COPY_DIR is not set")
run("${CMAKE_COMMAND}" "-DCOPY_DIR=${copy}" -P "${copy}/checks/check_copy_tag.cmake")
fails("no SCRATCH_DIR" "SCRATCH_DIR is not set")

# ── what check_copy_tag.cmake refuses ────────────────────────────────────────
# relist(<dir> <path>): <path>'s line of the MANIFEST says the file's present SHA-256, and is added where it was not; a path with no
# file loses its line. This is the edit that check_copy cannot see.
function(relist dir path)
    file(STRINGS "${dir}/MANIFEST" lines)
    string(REPLACE "." "\\." pattern "${path}")
    list(FILTER lines EXCLUDE REGEX "  ${pattern}$")
    if(EXISTS "${dir}/${path}")
        file(SHA256 "${dir}/${path}" hash)
        list(APPEND lines "${hash}  ${path}")
    endif()
    string(JOIN "\n" text ${lines})
    file(WRITE "${dir}/MANIFEST" "${text}\n")
endfunction()

damaged(dir edited_and_relisted)
file(APPEND "${dir}/modules/m.cmake" "# edited in place\n")
relist("${dir}" modules/m.cmake)
check_copy("${dir}")
passes("check_copy cannot see a file edited with its line")
check_tag("${dir}")
fails("a file edited with its MANIFEST line" "modules/m.cmake: differs from the tag")

damaged(dir added_and_listed)
file(WRITE "${dir}/modules/added.cmake" "# not of the release\n")
relist("${dir}" modules/added.cmake)
check_copy("${dir}")
passes("check_copy cannot see a file added with its line")
check_tag("${dir}")
fails("a file added with its MANIFEST line" "modules/added.cmake: not in the tag")

damaged(dir removed_and_unlisted)
file(REMOVE "${dir}/modules/n.cmake")
relist("${dir}" modules/n.cmake)
check_copy("${dir}")
passes("check_copy cannot see a file removed with its line")
check_tag("${dir}")
fails("a file removed with its MANIFEST line" "modules/n.cmake: missing, and the tag has it")

damaged(dir other_commit)
file(READ "${dir}/MANIFEST" text)
string(REPLACE "${commit_two}" "${commit_one}" text "${text}")
file(WRITE "${dir}/MANIFEST" "${text}")
check_tag("${dir}")
fails("a commit that is not the tag's" "says the commit ${commit_one}")

damaged(dir absent_tag)
file(READ "${dir}/MANIFEST" text)
string(REPLACE "build-tools v1.1.0" "build-tools v3.0.0" text "${text}")
file(WRITE "${dir}/MANIFEST" "${text}")
check_tag("${dir}")
fails("a tag that is not in the repository" "cannot fetch the tag v3.0.0")

if(NOT failures STREQUAL "")
    message(FATAL_ERROR "test_copy failed:${failures}")
endif()
file(REMOVE_RECURSE "${SCRATCH_DIR}")
message(STATUS "test_copy: ok (${cases} cases)")
