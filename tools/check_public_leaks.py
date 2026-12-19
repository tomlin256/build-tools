# =============================================================================
# build-tools — CMake modules and check scripts that C++ projects share
#
# Copyright (c) 2026 Rob Tomlin
#
# Licensed under the MIT License. See LICENSE file in the project root for
# full license information.
# =============================================================================

"""
check_public_leaks.py — Audit what a push publishes to a public repository for private references.

A public repository written beside private code can pick up its names: a module, a type, a
repository, an issue number. This script checks whatever is headed for a public repository
against a denylist of regular expressions. The lists name what they deny, so they stay
private and are never part of build-tools: every check takes them by path.

Checks:
  --tree DIR [--rev REV]  Every text file under DIR against the denylist, plus bare issue
                          references ('#' or "issue " and a number): a public repository
                          that cites its own issues as NAME#N or by full URL leaves a bare
                          number that may be a private repository's. In a git work tree
                          only tracked files count; --rev scans the files committed at REV
                          instead of the work tree.
  --git-range RANGE       The messages of the commits in RANGE (e.g. v0.1.0..HEAD) against
                          the denylist only: a conventional "fix(#N):" subject, with N
                          a number, is the repository citing its own issue.
  --pre-push REMOTE       Git pre-push mode: read the pushed refs from stdin and check the
                          name the remote gets, the tree, the new commit messages and the
                          message of an annotated tag (git hands a pushed tag over as the
                          tag object) of each; the name and the messages against the
                          denylist only, as --git-range reads messages. First, the
                          denylist's @private-repo lines must be exactly the private
                          repositories of each owner they name, as gh lists them, so a
                          repository made private later is refused before anything names it.
  --install-hook REPO     Write REPO's pre-push hook to run --pre-push through this script,
                          by absolute path, with the --denylist, --allowlist and
                          --no-bare-issues it was given. Where the denylist has @private-repo
                          lines, the hook also names the gh of --gh or of PATH by absolute
                          path, since a hook may run with a shorter PATH. The hook is never
                          committed, so the lists never enter the audited repository.
                          Refuses to replace a hook that no check_public_leaks.py wrote.

  --upstream REF          Fork mode, for --pre-push, --install-hook and --tree with --rev: a
                          fork holds its upstream's text, which is not the fork's to audit.
                          Of each audited commit only the lines it adds over its merge base
                          with REF are read, and no commit that REF holds is read, so every
                          rule still holds for the fork's own text. A commit with no merge
                          base is read whole. The hook names REF, not the commit it names
                          now, so it follows the upstream as it is fetched.

Options:
  --denylist, --allowlist  The lists, both required (a repository has its own allowlist,
                          because an allowlist entry names a path in its tree).
  --no-bare-issues        Leave out the bare-issue-reference rule of --tree and --pre-push,
                          for a repository whose own issues are cited as '#' and a number.
  --gh PROGRAM            The gh that --pre-push asks for an owner's private repositories
                          (default: gh on PATH). It runs only where a list has @private-repo.

A denylist file has one regex per line (lines starting with '#' are comments), and
directives:
  @include PATH           The rules of the list at PATH (relative to this list's directory),
                          which may include others. Their rules come first, then this list's.
  @exclude RULE           Drop the included rule whose text is exactly RULE. A RULE that no
                          included list has is an error, so a rule removed from the base list
                          does not leave a stale exclusion behind.
  @private-repo OWNER/NAME [no-bare]
                          A private repository. Its name is denied wherever it stands alone,
                          with '-' and '_' standing for each other, which covers OWNER/NAME,
                          its URL and NAME#123. With no-bare, for a name that public text
                          uses as an ordinary word, only OWNER/NAME and NAME#123 are. Its
                          rules are labelled with the line, spaced as one, and an @exclude of
                          that text drops them; the repository stays one of the list's.
An allowlist file has one '<path> <regex>' per line: a line of the file at <path> (relative to
the audited tree) that <regex> matches is a reviewed false positive, and no rule reads it.

Usage (from build-tools' root, with the lists at LISTS):
    pipenv run python3 tools/check_public_leaks.py --tree ~/src/project \\
        --denylist LISTS/denylist.txt --allowlist LISTS/allowlist.txt
    pipenv run python3 tools/check_public_leaks.py --install-hook ~/src/project \\
        --denylist LISTS/denylist.txt --allowlist LISTS/allowlist.txt [--no-bare-issues]

Exit 0: nothing found.
Exit 1: at least one finding; each prints as `where: 'match' [rule]`.
Exit 2: bad arguments, an invalid list, or a failed git command.
"""
from __future__ import annotations

import argparse
import os
import re
import shlex
import shutil
import stat
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import (AbstractSet, Callable, Dict, Iterable, List, Optional, Sequence, Set,
                    TextIO, Tuple)

SCRIPT = Path(__file__).resolve()

# Every hook a check_public_leaks.py writes holds HOOK_SIGNATURE, so --install-hook replaces
# one that an earlier copy of this script wrote, and no other.
HOOK_SIGNATURE = "check_public_leaks.py --install-hook"
HOOK_MARKER = f"Installed by build-tools' tools/{HOOK_SIGNATURE}"

# The directives of a denylist file: see the module docstring.
INCLUDE = "@include"
EXCLUDE = "@exclude"
PRIVATE_REPO = "@private-repo"
DIRECTIVES = (INCLUDE, EXCLUDE, PRIVATE_REPO)
NO_BARE = "no-bare"
PRIVATE_REPO_ARGUMENT = re.compile(
    rf"([A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?)/([A-Za-z0-9._-]+)(?:\s+({NO_BARE}))?")

# The most repositories one gh lookup asks for. A lookup that fills it may have missed some,
# so it is an error rather than a list taken as whole.
GH_REPO_LIMIT = 1000

# A full object id: SHA-1 or SHA-256.
OBJECT_ID = re.compile(r"[0-9a-f]{40}|[0-9a-f]{64}")

# A bare issue reference: '#' and a number. One glued to a name or a path is qualified
# (build-tools#12, .../issues/12#issuecomment-3), and a "#" that starts a longer
# token is no reference at all, which keeps DOT colours such as "#2E8B57" and
# directives such as "#include" out.
BARE_ISSUE_RULES = (
    re.compile(r"(?<![\w/#-])#\d+(?!\w)"),
    re.compile(r"\bissues?\s+\d+(?!\w)", re.IGNORECASE),
)
BARE_ISSUE_LABEL = "bare issue reference"


class AuditError(Exception):
    """A usage, list or git problem. It exits 2: an audit that cannot run never passes."""


@dataclass(frozen=True)
class Rule:
    label: str
    pattern: "re.Pattern[str]"


@dataclass(frozen=True)
class AllowEntry:
    path: str
    pattern: "re.Pattern[str]"


@dataclass(frozen=True)
class PrivateRepo:
    """A @private-repo line: the repository, whether its bare name is denied, and where."""
    owner: str
    name: str
    bare: bool
    path: Path
    line: int

    @property
    def slug(self) -> str:
        return f"{self.owner}/{self.name}"

    @property
    def key(self) -> Tuple[str, str]:
        """GitHub's owner and repository names ignore case, and so does this."""
        return self.owner.lower(), self.name.lower()

    @property
    def where(self) -> str:
        return f"{self.path}:{self.line}"

    @property
    def directive(self) -> str:
        """The line, spaced as one: the label of its rules, and the text an @exclude names."""
        return f"{PRIVATE_REPO} {self.slug}" + ("" if self.bare else f" {NO_BARE}")


@dataclass(frozen=True)
class Finding:
    where: str
    match: str
    rule: str

    def __str__(self) -> str:
        return f"{self.where}: {self.match!r} [{self.rule}]"


# ── lists ────────────────────────────────────────────────────────────────────

def _list_entries(path: Path) -> Iterable[Tuple[int, str]]:
    """Yield (line number, entry) for every non-blank, non-comment line of a list."""
    try:
        text = path.read_text(encoding="utf-8")
    except OSError as e:
        raise AuditError(f"cannot read {path}: {e}") from e
    for number, line in enumerate(text.splitlines(), 1):
        entry = line.strip()
        if entry and not entry.startswith("#"):
            yield number, entry


def _compile_rule(path: Path, number: int, entry: str) -> Rule:
    try:
        pattern = re.compile(entry, re.IGNORECASE)
    except re.error as e:
        raise AuditError(f"{path}:{number}: invalid regex {entry!r}: {e}") from e
    if pattern.fullmatch(""):
        raise AuditError(f"{path}:{number}: {entry!r} matches the empty string")
    return Rule(entry, pattern)


def _private_repo(path: Path, number: int, argument: str,
                  repos: Sequence[PrivateRepo]) -> PrivateRepo:
    """The repository of a @private-repo line, which no earlier line may have named."""
    found = PRIVATE_REPO_ARGUMENT.fullmatch(argument)
    if found is None:
        raise AuditError(f"{path}:{number}: expected '{PRIVATE_REPO} <owner>/<name> [{NO_BARE}]', "
                         f"got {argument!r}")
    repo = PrivateRepo(found.group(1), found.group(2), found.group(3) is None, path, number)
    for seen in repos:
        if seen.key == repo.key:
            raise AuditError(f"{repo.where}: {PRIVATE_REPO} {repo.slug} again: {seen.where} "
                             "names it already")
    return repo


def _private_repo_rules(repo: PrivateRepo) -> List[Rule]:
    """The rules of a @private-repo line, labelled with the line. The name may be written with
    '-' or '_' for either, and is matched only where it stands alone, never inside a longer name
    such as NAME-dag."""
    name = "".join("[-_]" if char in "-_" else re.escape(char) for char in repo.name)
    if repo.bare:
        texts = [rf"(?<![\w-]){name}(?![\w-])"]
    else:
        texts = [rf"(?<![\w-]){re.escape(repo.owner)}/{name}(?![\w-])", rf"(?<![\w-]){name}#\d+"]
    return [Rule(repo.directive, re.compile(text, re.IGNORECASE)) for text in texts]


def _read_rules(path: Path, chain: Tuple[Path, ...], repos: List[PrivateRepo]) -> List[Rule]:
    """The rules of a denylist: those of the lists it @includes less its @excludes, then its own.

    `chain` is the lists being read above this one, so an @include cycle is an error. Each
    @private-repo line read, in this list or one it includes, is appended to `repos`."""
    here = path.resolve()
    if here in chain:
        raise AuditError(f"{path}: @include cycle: {' -> '.join(str(p) for p in (*chain, here))}")
    own: List[Rule] = []
    inherited: List[Rule] = []
    excludes: List[Tuple[int, str]] = []
    for number, entry in _list_entries(path):
        words = entry.split(None, 1)
        if words[0] not in DIRECTIVES:
            own.append(_compile_rule(path, number, entry))
            continue
        if len(words) != 2:
            raise AuditError(f"{path}:{number}: expected '{words[0]} <argument>', got {entry!r}")
        if words[0] == EXCLUDE:
            excludes.append((number, words[1]))
            continue
        if words[0] == PRIVATE_REPO:
            repo = _private_repo(path, number, words[1], repos)
            repos.append(repo)
            own += _private_repo_rules(repo)
            continue
        target = path.parent / words[1]
        if not target.is_file():
            raise AuditError(f"{path}:{number}: cannot @include {words[1]!r}: no file {target}")
        inherited += _read_rules(target, (*chain, here), repos)
    for number, text in excludes:
        if not any(rule.label == text for rule in inherited):
            raise AuditError(f"{path}:{number}: @exclude {text!r} names no rule of the lists "
                             "this list includes")
    dropped = {text for _, text in excludes}
    return [rule for rule in inherited if rule.label not in dropped] + own


def load_denylist(path: Path) -> List[Rule]:
    rules = _read_rules(path, (), [])
    if not rules:
        raise AuditError(f"{path}: no rules — an empty denylist would pass anything")
    return rules


def load_private_repos(path: Path) -> List[PrivateRepo]:
    """The @private-repo lines of a denylist and of the lists it includes, in the order read."""
    repos: List[PrivateRepo] = []
    _read_rules(path, (), repos)
    return repos


def load_allowlist(path: Path) -> List[AllowEntry]:
    entries = []
    for number, entry in _list_entries(path):
        parts = entry.split(None, 1)
        if len(parts) != 2:
            raise AuditError(f"{path}:{number}: expected '<path> <regex>', got {entry!r}")
        try:
            entries.append(AllowEntry(parts[0], re.compile(parts[1])))
        except re.error as e:
            raise AuditError(f"{path}:{number}: invalid regex {parts[1]!r}: {e}") from e
    return entries


# ── scanning ─────────────────────────────────────────────────────────────────

def scan_text(text: str, where: str, rules: Sequence[Rule], *, bare_issues: bool,
              allow: Sequence[AllowEntry] = (),
              lines: Optional[AbstractSet[int]] = None) -> List[Finding]:
    """Every rule match in text, located as where:line. Allowlisted lines are skipped, and so
    is every line whose number is not in `lines`, where it is given."""
    allowed = [a.pattern for a in allow if a.path == where]
    findings = []
    for number, line in enumerate(text.splitlines(), 1):
        if lines is not None and number not in lines:
            continue
        if any(p.search(line) for p in allowed):
            continue
        for rule in rules:
            findings += [Finding(f"{where}:{number}", m.group(0), rule.label)
                         for m in rule.pattern.finditer(line)]
        if bare_issues:
            for pattern in BARE_ISSUE_RULES:
                findings += [Finding(f"{where}:{number}", m.group(0), BARE_ISSUE_LABEL)
                             for m in pattern.finditer(line)]
    return findings


def _git(repo: Path, *args: str) -> bytes:
    try:
        return subprocess.run(["git", "-C", str(repo), *args],
                              check=True, capture_output=True).stdout
    except FileNotFoundError as e:
        raise AuditError("git is not installed") from e
    except subprocess.CalledProcessError as e:
        detail = e.stderr.decode("utf-8", errors="replace").strip()
        raise AuditError(f"git {' '.join(args)} failed in {repo}: {detail}") from e


def _in_work_tree(root: Path) -> bool:
    result = subprocess.run(["git", "-C", str(root), "rev-parse", "--is-inside-work-tree"],
                            capture_output=True)
    return result.returncode == 0 and result.stdout.strip() == b"true"


def _split_nul(data: bytes) -> List[str]:
    return [item.decode("utf-8") for item in data.split(b"\0") if item]


def tree_files(root: Path, rev: Optional[str],
               only: Optional[AbstractSet[str]] = None) -> Iterable[Tuple[str, bytes]]:
    """Yield (path relative to root, content) for every file the tree would publish, or, with
    `only`, for those of its files that `only` names."""
    if not root.is_dir():
        raise AuditError(f"{root}: not a directory")
    if rev is not None:
        # "<mode> <type> <object>\t<path>" per entry; only blobs are files.
        for entry in _split_nul(_git(root, "ls-tree", "-r", "-z", rev)):
            meta, _, name = entry.partition("\t")
            _mode, kind, obj = meta.split()
            if kind == "blob" and (only is None or name in only):
                yield name, _git(root, "cat-file", "blob", obj)
        return
    if only is not None:
        raise AuditError("only the files of a commit can be filtered: give a revision")
    if _in_work_tree(root):
        for name in _split_nul(_git(root, "ls-files", "-z")):
            path = root / name
            if path.is_file():  # a tracked file deleted from the work tree publishes nothing
                yield name, path.read_bytes()
        return
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = sorted(d for d in dirnames if d != ".git")
        for filename in sorted(filenames):
            path = Path(dirpath) / filename
            yield path.relative_to(root).as_posix(), path.read_bytes()


def audit_tree(root: Path, rev: Optional[str], rules: Sequence[Rule],
               allow: Sequence[AllowEntry], *, bare_issues: bool = True,
               upstream: Optional[str] = None) -> List[Finding]:
    """Audit the files under root, at rev where it is given. With `upstream`, a commit that rev
    needs, only the lines rev adds over its merge base with upstream are read."""
    added: Optional[Dict[str, Set[int]]] = None
    if upstream is not None:
        if rev is None:
            raise AuditError("the fork mode reads a commit: give a revision")
        base = merge_base(root, rev, upstream)
        if base is not None:
            added = added_lines(root, base, rev)
    findings = []
    for name, data in tree_files(root, rev, None if added is None else added.keys()):
        if b"\0" in data[:8192]:  # binary
            continue
        findings += scan_text(data.decode("utf-8", errors="replace"), name, rules,
                              bare_issues=bare_issues, allow=allow,
                              lines=None if added is None else added[name])
    return findings


def resolve_commit(repo: Path, ref: str) -> str:
    """The commit that ref names in repo. A ref that names none is an error naming it, since a
    fork mode with no upstream would read nothing of what upstream holds as upstream's."""
    result = subprocess.run(["git", "-C", str(repo), "rev-parse", "--verify", "--quiet",
                             f"{ref}^{{commit}}"], capture_output=True, text=True)
    if result.returncode != 0:
        raise AuditError(f"--upstream {ref!r} names no commit in {repo}: fetch the upstream, "
                         "or name its branch as this repository has it (e.g. upstream/main)")
    return result.stdout.strip()


def merge_base(repo: Path, rev: str, upstream: str) -> Optional[str]:
    """The best common ancestor of rev and upstream, or None where they have none."""
    result = subprocess.run(["git", "-C", str(repo), "merge-base", rev, upstream],
                            capture_output=True, text=True)
    if result.returncode == 1 and not result.stdout.strip():
        return None
    if result.returncode != 0:
        raise AuditError(f"git merge-base {rev} {upstream} failed in {repo}: "
                         f"{result.stderr.strip()}")
    return result.stdout.split()[0]


# A hunk header of a diff with no context: '@@ -<old>[,<n>] +<start>[,<count>] @@'.
HUNK = re.compile(rb"^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@", re.MULTILINE)


def added_lines(root: Path, base: str, rev: str) -> Dict[str, Set[int]]:
    """For each file under root that rev adds or changes over base, by path relative to root,
    the numbers of the lines of its text at rev that base does not have. A file rev renames is
    read as added whole, and a file it deletes publishes nothing."""
    diff = ("diff", "--no-ext-diff", "--no-textconv", "--no-renames", "--no-color", "--relative")
    names = _split_nul(_git(root, *diff, "--name-only", "-z", "--diff-filter=d", base, rev))
    added: Dict[str, Set[int]] = {}
    for name in names:
        patch = _git(root, *diff, "--unified=0", base, rev, "--", f":(literal){name}")
        lines: Set[int] = set()
        for hunk in HUNK.finditer(patch):
            start, count = int(hunk.group(1)), int(hunk.group(2) or b"1")
            lines.update(range(start, start + count))
        added[name] = lines
    return added


def commit_messages(repo: Path, rev_args: Sequence[str]) -> List[Tuple[str, str]]:
    """(sha, message) for every commit `git log <rev_args>` lists."""
    out = _git(repo, "log", "--format=%H%x00%B%x1e", *rev_args)
    commits = []
    for record in out.decode("utf-8", errors="replace").split("\x1e"):
        record = record.lstrip("\n")
        if record:
            sha, _, message = record.partition("\0")
            commits.append((sha, message))
    return commits


def audit_commits(repo: Path, rev_args: Sequence[str],
                  rules: Sequence[Rule]) -> List[Finding]:
    findings = []
    for sha, message in commit_messages(repo, rev_args):
        findings += scan_text(message, f"commit {sha[:12]}", rules, bare_issues=False)
    return findings


def tag_messages(repo: Path, sha: str) -> List[str]:
    """The message of the annotated tag `sha` names, then that of any tag it tags in turn.

    Empty for a commit: a lightweight tag is a name for a commit and carries no text of its own."""
    messages = []
    while _git(repo, "cat-file", "-t", sha).strip() == b"tag":
        headers, _, message = (_git(repo, "cat-file", "tag", sha)
                               .decode("utf-8", errors="replace").partition("\n\n"))
        messages.append(message)
        target = [line.split()[1] for line in headers.splitlines()
                  if line.startswith("object ") and len(line.split()) == 2]
        if not target:
            raise AuditError(f"annotated tag {sha[:12]} has no object header")
        sha = target[0]
    return messages


def _is_zero(sha: str) -> bool:
    return set(sha) == {"0"}


def pre_push(repo: Path, remote: str, stdin: TextIO, rules: Sequence[Rule],
             allow: Sequence[AllowEntry], *, bare_issues: bool = True,
             upstream: Optional[str] = None) -> List[Finding]:
    """Audit what a push publishes: git feeds one '<lref> <lsha> <rref> <rsha>' per ref.

    <rref> is the name the remote gets, so it is published too. For a pushed annotated tag,
    <lsha> is the tag object, so its message is part of the push. With `upstream`, a commit,
    the fork mode reads only what the push adds over it."""
    findings = []
    for line in stdin:
        if not line.strip():
            continue
        parts = line.split()
        if len(parts) != 4 or not all(OBJECT_ID.fullmatch(p) for p in parts[1::2]):
            raise AuditError(f"unexpected pre-push input line: {line.rstrip()!r}")
        local_ref, local_sha, remote_ref, remote_sha = parts
        if _is_zero(local_sha):  # deleting a remote ref publishes nothing
            continue
        findings += scan_text(remote_ref, f"ref {remote_ref}", rules, bare_issues=False)
        for message in tag_messages(repo, local_sha):
            findings += scan_text(message, f"tag {local_ref}", rules, bare_issues=False)
        findings += audit_tree(repo, local_sha, rules, allow, bare_issues=bare_issues,
                               upstream=upstream)
        # The commits the push adds: those of local_sha that the remote ref lacks, or, for a new
        # remote ref, that every ref of the remote lacks; in the fork mode, less upstream's.
        rev_args = [local_sha, "--not",
                    f"--remotes={remote}" if _is_zero(remote_sha) else remote_sha]
        if upstream is not None:
            rev_args.append(upstream)
        findings += audit_commits(repo, rev_args, rules)
    return findings


# ── private repositories ─────────────────────────────────────────────────────

def list_private_repos(owner: str, gh: str) -> List[str]:
    """The names of owner's private repositories, as gh lists them."""
    command = [gh, "repo", "list", owner, "--visibility", "private",
               "--limit", str(GH_REPO_LIMIT), "--json", "name", "--jq", ".[].name"]
    try:
        result = subprocess.run(command, capture_output=True, text=True)
    except OSError as e:
        raise AuditError(f"cannot run {gh} to list {owner}'s private repositories ({e}): "
                         "install gh, or give --gh, and run `gh auth login`") from e
    if result.returncode != 0:
        raise AuditError(f"{shlex.join(command)} failed ({result.stderr.strip()}): "
                         "run `gh auth login`, then push again")
    names = result.stdout.split()
    if len(names) >= GH_REPO_LIMIT:
        raise AuditError(f"{owner} has {GH_REPO_LIMIT} or more private repositories, the most "
                         "one lookup asks for, so some may be missing: raise GH_REPO_LIMIT")
    return names


def check_private_repos(repos: Sequence[PrivateRepo],
                        lookup: Callable[[str], Sequence[str]]) -> None:
    """Refuse @private-repo lines that are not exactly the private repositories of each owner they
    name: a repository made private later needs its line before a push can name it, and a line
    for one that is no longer private would deny a public name. A list without such lines asks
    nothing."""
    owners = {}
    for repo in repos:
        owners.setdefault(repo.key[0], []).append(repo)
    problems = []
    for lines in owners.values():
        owner = lines[0].owner
        declared = {repo.key[1]: repo for repo in lines}
        private = {name.lower(): name for name in lookup(owner)}
        for key in sorted(private.keys() - declared.keys()):
            problems.append(f"{owner}/{private[key]} is private and has no line: add "
                            f"'{PRIVATE_REPO} {owner}/{private[key]}' to {lines[0].path}, "
                            f"with ' {NO_BARE}' if public text uses its name as an ordinary word")
        for key in sorted(declared.keys() - private.keys()):
            repo = declared[key]
            problems.append(f"{repo.where}: {repo.slug} is not among {owner}'s private "
                            "repositories that gh lists: remove the line if the repository is "
                            "public or gone, correct the name if it is wrong, or run `gh auth "
                            "status` if gh cannot see private repositories")
    if problems:
        raise AuditError(f"the {PRIVATE_REPO} lines and GitHub disagree:\n  "
                         + "\n  ".join(problems))


# ── hook ─────────────────────────────────────────────────────────────────────

def install_hook(repo: Path, python: str, denylist: Path, allowlist: Path, *,
                 bare_issues: bool = True, gh: Optional[str] = None,
                 upstream: Optional[str] = None) -> Path:
    hooks = Path(_git(repo, "rev-parse", "--git-path", "hooks").decode("utf-8").strip())
    hook = (hooks if hooks.is_absolute() else repo / hooks) / "pre-push"
    if hook.exists() and HOOK_SIGNATURE not in hook.read_text(encoding="utf-8", errors="replace"):
        raise AuditError(f"{hook} exists and no check_public_leaks.py wrote it; not replacing it")
    lists = (f" --denylist {shlex.quote(str(denylist.resolve()))}"
             f" --allowlist {shlex.quote(str(allowlist.resolve()))}")
    if not bare_issues:
        lists += " --no-bare-issues"
    if gh is not None:
        lists += f" --gh {shlex.quote(gh)}"
    if upstream is not None:
        resolve_commit(repo, upstream)
        lists += f" --upstream {shlex.quote(upstream)}"
    hook.parent.mkdir(parents=True, exist_ok=True)
    hook.write_text(
        "#!/bin/sh\n"
        f"# {HOOK_MARKER}.\n"
        "# Audits everything this push publishes against a private denylist.\n"
        "# Never commit this file: the lists it names must stay private.\n"
        f"exec {shlex.quote(python)} {shlex.quote(str(SCRIPT))} --pre-push \"$1\""
        f" --repo \"$(git rev-parse --show-toplevel)\"{lists}\n",
        encoding="utf-8")
    hook.chmod(hook.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)
    return hook


# ── CLI ──────────────────────────────────────────────────────────────────────

def _hook_gh(denylist: Path, gh: Optional[str]) -> Optional[str]:
    """The gh a hook names, by absolute path, where its denylist has @private-repo lines: a hook
    may run with a shorter PATH than the shell that installs it. The path keeps its symlinks, so
    a package manager's upgrade of gh does not break the hook."""
    if not load_private_repos(denylist):
        return None
    program = gh or "gh"
    found = shutil.which(program)
    if found is None:
        raise AuditError(f"cannot find {program}, which the hook runs to list private "
                         "repositories: install gh, or give --gh PROGRAM")
    return os.path.abspath(found)


def main(argv: Optional[Sequence[str]] = None, stdin: Optional[TextIO] = None) -> int:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    parser.add_argument("--tree", type=Path, metavar="DIR",
                        help="scan the text files under DIR")
    parser.add_argument("--rev", metavar="REV",
                        help="with --tree: scan the files committed at REV")
    parser.add_argument("--git-range", metavar="RANGE",
                        help="scan the messages of the commits in RANGE")
    parser.add_argument("--repo", type=Path, metavar="DIR",
                        help="repo for --git-range / --pre-push (default: --tree, else cwd)")
    parser.add_argument("--pre-push", metavar="REMOTE",
                        help="git pre-push mode: pushed refs on stdin")
    parser.add_argument("--install-hook", type=Path, metavar="REPO",
                        help="write REPO's pre-push hook")
    parser.add_argument("--denylist", type=Path, required=True,
                        help="the denylist, which stays private (required)")
    parser.add_argument("--allowlist", type=Path, required=True,
                        help="the audited repository's allowlist (required)")
    parser.add_argument("--no-bare-issues", action="store_true",
                        help="leave out the bare issue reference rule of --tree and --pre-push "
                             "(--install-hook bakes it into the hook)")
    parser.add_argument("--gh", metavar="PROGRAM",
                        help="the gh that --pre-push asks for private repositories (default: gh "
                             "on PATH; --install-hook bakes it, or the one PATH has, by path)")
    parser.add_argument("--upstream", metavar="REF",
                        help="fork mode: read only what a commit adds over REF (--pre-push, "
                             "--install-hook, and --tree with --rev)")
    args = parser.parse_args(argv)
    bare_issues = not args.no_bare_issues

    checks = (args.tree, args.git_range, args.pre_push)
    if args.install_hook is not None and any(c is not None for c in checks):
        parser.error("--install-hook takes no other check")
    if args.install_hook is None and all(c is None for c in checks):
        parser.error("nothing to do: give --tree, --git-range, --pre-push or --install-hook")
    if args.rev is not None and args.tree is None:
        parser.error("--rev needs --tree")
    if args.upstream is not None:
        if args.git_range is not None:
            parser.error("--upstream does not apply to --git-range: give the range less REF")
        if args.tree is not None and args.rev is None:
            parser.error("--upstream with --tree needs --rev: the fork mode reads a commit")

    denylist_path = args.denylist
    allowlist_path = args.allowlist
    try:
        # Load both lists first, so a broken list fails now rather than on some later push.
        rules = load_denylist(denylist_path)
        allow = load_allowlist(allowlist_path)
        if args.install_hook is not None:
            hook = install_hook(args.install_hook, sys.executable, args.denylist, args.allowlist,
                                bare_issues=bare_issues, gh=_hook_gh(denylist_path, args.gh),
                                upstream=args.upstream)
            print(f"check_public_leaks: installed {hook}")
            return 0
        repo = args.repo or args.tree or Path.cwd()
        findings: List[Finding] = []
        if args.tree is not None:
            upstream = None if args.upstream is None else resolve_commit(args.tree, args.upstream)
            findings += audit_tree(args.tree, args.rev, rules, allow, bare_issues=bare_issues,
                                   upstream=upstream)
        if args.git_range is not None:
            findings += audit_commits(repo, args.git_range.split(), rules)
        if args.pre_push is not None:
            check_private_repos(load_private_repos(denylist_path),
                                lambda owner: list_private_repos(owner, args.gh or "gh"))
            upstream = None if args.upstream is None else resolve_commit(repo, args.upstream)
            findings += pre_push(repo, args.pre_push, stdin or sys.stdin, rules, allow,
                                 bare_issues=bare_issues, upstream=upstream)
    except AuditError as e:
        print(f"check_public_leaks: {e}", file=sys.stderr)
        return 2

    for finding in findings:
        print(finding)
    if not findings:
        print("check_public_leaks: clean", file=sys.stderr)
        return 0
    print(f"check_public_leaks: {len(findings)} finding(s)", file=sys.stderr)
    if args.pre_push is not None:
        print("check_public_leaks: push blocked. Fix each finding, or allowlist a reviewed "
              f"false positive in {allowlist_path}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
