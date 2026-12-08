# vendor.cmake — writes a project's copy of build-tools from a tag.
#
# Run as
#
#   cmake -DTAG=<ref> -DDEST=<dir> -P <build-tools>/tools/vendor.cmake
#
# <dir> is where the project keeps the copy, such as <project>/cmake/shared; a relative one is relative to the working directory. The
# payload, which is VERSION, LICENSE, modules/ and checks/, is read with git archive from the commit that <ref> names in the clone that
# this script sits in, so the state of that clone's working tree does not matter. Beside it goes MANIFEST:
#
#   build-tools <tag> <commit>
#   <sha256>  <path>            one line for each file, sorted by path
#
# to which the copy's own checks/check_copy.cmake and checks/check_copy_tag.cmake hold the copy. A <ref> that names a commit but no tag,
# a branch or a hash, is copied with "untagged" in the tag's place, so that a change can be tried in a project; check_copy.cmake refuses
# such a copy. The files are given the time of the copy, not the commit's, so that a build tree configures again after a pin move.
#
# An older copy in <dir> is replaced: the files that its MANIFEST lists are removed first, and nothing else is. It refuses, changing
# nothing:
#   - a <ref> that names no commit;
#   - a tag whose name is not "v" followed by the VERSION that the tag holds;
#   - a <dir> whose last part starts with "build", which a project's .gitignore leaves out of a commit;
#   - a <dir> that holds a file which its MANIFEST does not list (.DS_Store excepted), or a MANIFEST that it cannot read;
#   - a <dir> in a git work tree whose ignore rules match some of the copy's files and not all, so that a commit would hold only part.
#
# test_copy (tests/check_copy_fixtures.cmake) holds it.

cmake_minimum_required(VERSION 4.0)

set(usage "usage: cmake -DTAG=<ref> -DDEST=<dir> -P <build-tools>/tools/vendor.cmake")
foreach(var IN ITEMS TAG DEST)
    if("${${var}}" STREQUAL "")
        message(FATAL_ERROR "${var} is not set\n${usage}")
    endif()
endforeach()

set(payload VERSION LICENSE modules checks)

find_program(git_program NAMES git)
if(NOT git_program)
    message(FATAL_ERROR "git is not on PATH, and the copy is read from a tag with git")
endif()
# A caller's git environment, such as a hook's, must not send these commands to another repository.
foreach(var IN ITEMS GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR)
    unset(ENV{${var}})
endforeach()

get_filename_component(repository "${CMAKE_CURRENT_LIST_DIR}/.." ABSOLUTE)
get_filename_component(dest "${DEST}" ABSOLUTE)
get_filename_component(dest_name "${dest}" NAME)

# git_run(<rc> <output> <error> <arguments>...): git in the clone that this script sits in, with the line endings that were committed.
function(git_run rc_var out_var err_var)
    execute_process(COMMAND "${git_program}" -c core.autocrlf=false -c core.eol=lf -C "${repository}" ${ARGN}
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    set(${rc_var} "${rc}" PARENT_SCOPE)
    set(${out_var} "${out}" PARENT_SCOPE)
    set(${err_var} "${err}" PARENT_SCOPE)
endfunction()

# ── what is asked for ────────────────────────────────────────────────────────
git_run(rc top err rev-parse --show-toplevel)
string(STRIP "${top}" top)
if(rc EQUAL 0)
    file(REAL_PATH "${top}" real_top)
    file(REAL_PATH "${repository}" real_repository)
endif()
if(NOT rc EQUAL 0 OR NOT real_top STREQUAL real_repository)
    message(FATAL_ERROR "${repository} is not the top of a git clone: run vendor.cmake from a clone of build-tools\n${err}")
endif()

set(tag untagged)
git_run(rc commit err rev-parse --verify --quiet "refs/tags/${TAG}^{commit}")
if(rc EQUAL 0)
    set(tag "${TAG}")
else()
    git_run(rc commit err rev-parse --verify --quiet "${TAG}^{commit}")
    if(NOT rc EQUAL 0)
        message(FATAL_ERROR "TAG ${TAG} names no commit in ${repository}; its tags are fetched with: git -C ${repository} fetch --tags")
    endif()
endif()
string(STRIP "${commit}" commit)

if(NOT tag STREQUAL "untagged")
    git_run(rc version err show "${commit}:VERSION")
    if(NOT rc EQUAL 0)
        message(FATAL_ERROR "TAG ${tag} holds no VERSION, so it is no release of build-tools\n${err}")
    endif()
    string(REGEX REPLACE "\n$" "" version "${version}")
    if(NOT "v${version}" STREQUAL "${tag}")
        message(FATAL_ERROR "TAG ${tag} holds VERSION ${version}: a release is tagged v followed by its VERSION, so ${tag} is none")
    endif()
endif()

# ── what is already there ────────────────────────────────────────────────────
if(dest_name MATCHES "^build")
    message(FATAL_ERROR "DEST ${dest}: a project's .gitignore leaves a directory named ${dest_name} out of a commit; name it otherwise, "
                        "such as cmake/shared")
endif()
if(EXISTS "${dest}" AND NOT IS_DIRECTORY "${dest}")
    message(FATAL_ERROR "DEST ${dest} is not a directory")
endif()

set(old_files "")
if(EXISTS "${dest}/MANIFEST")
    file(READ "${dest}/MANIFEST" text)
    string(REPLACE ";" "<semicolon>" text "${text}")
    string(REPLACE "[" "<lbracket>" text "${text}")
    string(REPLACE "]" "<rbracket>" text "${text}")
    string(REGEX REPLACE "\n$" "" text "${text}")
    string(REPLACE "\n" ";" lines "${text}")
    list(POP_FRONT lines header)
    set(readable TRUE)
    if(NOT header MATCHES "^build-tools ")
        set(readable FALSE)
    endif()
    foreach(line IN LISTS lines)
        set(path "")
        if(line MATCHES "^[0-9a-f]+  (.+)$")
            # Taken at once: the next MATCHES overwrites CMAKE_MATCH_1.
            set(path "${CMAKE_MATCH_1}")
        endif()
        if(path STREQUAL "" OR path MATCHES "(^/|(^|/)\\.\\.(/|$))")
            set(readable FALSE)
        else()
            list(APPEND old_files "${path}")
        endif()
    endforeach()
    if(NOT readable)
        message(FATAL_ERROR "DEST ${dest}: its MANIFEST is not one that vendor.cmake wrote; remove the old copy by hand and run this again")
    endif()
endif()

if(IS_DIRECTORY "${dest}")
    file(GLOB_RECURSE present RELATIVE "${dest}" "${dest}/*")
    set(strays "")
    foreach(path IN LISTS present)
        get_filename_component(name "${path}" NAME)
        if(path STREQUAL "MANIFEST" OR name STREQUAL ".DS_Store" OR path IN_LIST old_files)
            continue()
        endif()
        string(APPEND strays "\n  ${path}")
    endforeach()
    if(NOT strays STREQUAL "")
        message(FATAL_ERROR "DEST ${dest} holds files that its MANIFEST does not list, and nothing is changed; move them away:${strays}")
    endif()
endif()

# ── the copy ─────────────────────────────────────────────────────────────────
# The payload is unpacked beside DEST, so that a failure leaves the old copy as it was.
string(RANDOM LENGTH 8 ALPHABET abcdefghijklmnopqrstuvwxyz0123456789 suffix)
set(stage "${dest}.vendor-${suffix}")
file(MAKE_DIRECTORY "${stage}/payload")
git_run(rc out err archive --format=tar "--output=${stage}/payload.tar" "${commit}" -- ${payload})
if(NOT rc EQUAL 0)
    file(REMOVE_RECURSE "${stage}")
    string(REPLACE ";" " " names "${payload}")
    message(FATAL_ERROR "git archive of ${TAG} failed; the payload is ${names}\n${err}")
endif()
file(ARCHIVE_EXTRACT INPUT "${stage}/payload.tar" DESTINATION "${stage}/payload" TOUCH)
file(GLOB_RECURSE new_files RELATIVE "${stage}/payload" "${stage}/payload/*")
list(SORT new_files)

# ── what git would take of it ────────────────────────────────────────────────
# An ignore rule of the repository that DEST is in can match some of the copy's files and not others, as build* matches the modules,
# and git add would then leave those out of the commit without a word. A copy that the repository takes nothing of is a scratch copy,
# and is left to its owner. A file that git tracks already is taken whatever the rules say.
set(inside "${dest}")
while(NOT IS_DIRECTORY "${inside}")
    get_filename_component(inside "${inside}" DIRECTORY)
endwhile()
# git_there(<rc> <output> <error> <arguments>...): git in the repository of the nearest directory of DEST that exists.
function(git_there rc_var out_var err_var)
    execute_process(COMMAND "${git_program}" -C "${inside}" ${ARGN}
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    set(${rc_var} "${rc}" PARENT_SCOPE)
    set(${out_var} "${out}" PARENT_SCOPE)
    set(${err_var} "${err}" PARENT_SCOPE)
endfunction()
git_there(rc in_work_tree err rev-parse --is-inside-work-tree)
string(STRIP "${in_work_tree}" in_work_tree)
if(NOT rc EQUAL 0)
    # git fails where there is no repository, which leaves nothing to ask, and also where there is one that it will not read.
    set(up "${inside}")
    while(TRUE)
        if(EXISTS "${up}/.git")
            file(REMOVE_RECURSE "${stage}")
            message(FATAL_ERROR "git cannot say what ${up} would take of the copy, and nothing is changed:\n${err}")
        endif()
        get_filename_component(parent "${up}" DIRECTORY)
        if(parent STREQUAL up)
            break()
        endif()
        set(up "${parent}")
    endwhile()
elseif(in_work_tree STREQUAL "true")
    file(RELATIVE_PATH to_dest "${inside}" "${dest}")
    set(targets "")
    foreach(path IN LISTS new_files ITEMS MANIFEST)
        if(to_dest STREQUAL "")
            list(APPEND targets "${path}")
        else()
            list(APPEND targets "${to_dest}/${path}")
        endif()
    endforeach()
    git_there(rc ignored err check-ignore -- ${targets})
    if(NOT rc EQUAL 0 AND NOT rc EQUAL 1)
        file(REMOVE_RECURSE "${stage}")
        message(FATAL_ERROR "git check-ignore failed in ${inside}, and nothing is changed\n${err}")
    endif()
    string(REGEX REPLACE "\n$" "" ignored "${ignored}")
    string(REPLACE "\n" ";" ignored "${ignored}")
    list(LENGTH ignored ignored_count)
    list(LENGTH targets target_count)
    if(ignored_count GREATER 0 AND ignored_count LESS target_count)
        file(REMOVE_RECURSE "${stage}")
        git_there(rc prefix err rev-parse --show-prefix)
        string(STRIP "${prefix}" prefix)
        string(REGEX REPLACE "/$" "" copy_path "${prefix}${to_dest}")
        string(REGEX REPLACE "/$" "" prefix "${prefix}")
        set(left_out "")
        foreach(path IN LISTS ignored)
            if(NOT prefix STREQUAL "")
                set(path "${prefix}/${path}")
            endif()
            string(APPEND left_out "\n  ${path}")
        endforeach()
        message(FATAL_ERROR "DEST ${dest}: git would take this copy only in part, and nothing is changed. An ignore rule of its "
            "repository leaves out:${left_out}\n"
            "and git add would leave them out of the commit without a word. git check-ignore -v <file> names the rule. Re-include the "
            "copy on a later line of the repository's .gitignore with\n"
            "  !/${copy_path}/**\n"
            "and run this again.")
    endif()
endif()

foreach(path IN LISTS old_files)
    file(REMOVE "${dest}/${path}")
endforeach()
file(REMOVE "${dest}/MANIFEST")
# A directory that the old copy leaves empty goes too, the deepest first.
if(IS_DIRECTORY "${dest}")
    file(GLOB_RECURSE entries LIST_DIRECTORIES true RELATIVE "${dest}" "${dest}/*")
    list(SORT entries ORDER DESCENDING)
    foreach(entry IN LISTS entries)
        if(IS_DIRECTORY "${dest}/${entry}")
            file(GLOB inside "${dest}/${entry}/*")
            if(inside STREQUAL "")
                file(REMOVE_RECURSE "${dest}/${entry}")
            endif()
        endif()
    endforeach()
endif()

set(manifest "build-tools ${tag} ${commit}\n")
foreach(path IN LISTS new_files)
    get_filename_component(directory "${dest}/${path}" DIRECTORY)
    file(MAKE_DIRECTORY "${directory}")
    file(RENAME "${stage}/payload/${path}" "${dest}/${path}")
    file(SHA256 "${dest}/${path}" hash)
    string(APPEND manifest "${hash}  ${path}\n")
endforeach()
file(WRITE "${dest}/MANIFEST" "${manifest}")
file(REMOVE_RECURSE "${stage}")

list(LENGTH new_files count)
message(STATUS "vendor: ${dest} holds build-tools ${tag} (${commit}), ${count} files")
if(tag STREQUAL "untagged")
    message(STATUS "vendor: ${TAG} is no tag, so check_copy.cmake refuses this copy: try the change, and copy a tag before a commit")
endif()
