# =============================================================================
# build-tools — CMake modules and check scripts that C++ projects share
#
# Copyright (c) 2026 Rob Tomlin
#
# Licensed under the MIT License. See LICENSE file in the project root for
# full license information.
# =============================================================================

"""Tests for tools/check_public_leaks.py.

Every fixture is made up: the lists, names and repositories here stand for no real ones. A bare
issue reference is spelt with HASH, so that the audit of this file finds none."""
from __future__ import annotations

import io
import os
import stat
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))

import check_public_leaks as cpl  # noqa: E402

# Commits in a throwaway repo must not depend on the developer's git config
# (signing, hooks, default branch), so every git call here runs isolated from it.
GIT_ENV = {
    **os.environ,
    "GIT_AUTHOR_NAME": "Test", "GIT_AUTHOR_EMAIL": "test@example.com",
    "GIT_COMMITTER_NAME": "Test", "GIT_COMMITTER_EMAIL": "test@example.com",
    "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1",
}

ZERO = "0" * 40
HASH = "#"

FIXTURE_DENYLIST = "\n".join([
    "# fixture denylist",
    r"\bacmemodule\b",
    r"acme::",
    r"acme/gadget(?!-kit)",
    "",
])


def git_run(repo: Path, *args: str) -> subprocess.CompletedProcess:
    return subprocess.run(["git", "-C", str(repo), *args], env=GIT_ENV,
                          capture_output=True, text=True)


def git(repo: Path, *args: str) -> str:
    result = git_run(repo, *args)
    if result.returncode != 0:
        raise AssertionError(f"git {' '.join(args)} failed: {result.stderr}")
    return result.stdout.strip()


# A denylist with private repositories: a stub gh that lists "widget" and "secret-tool" agrees
# with it.
PRIVATE_FIXTURE = "\n".join([
    "# fixture denylist with private repositories",
    r"acme::",
    "@private-repo acme/secret-tool",
    "@private-repo acme/widget no-bare",
    "",
])


def write_stub_gh(directory: Path, names: str = "", *, code: int = 0, stderr: str = "") -> Path:
    """A program that stands in for gh: it records its arguments in gh-args.txt beside it, prints
    names, then stderr to stderr, and exits with code."""
    directory.mkdir(parents=True, exist_ok=True)
    (directory / "gh-out.txt").write_text(names)
    (directory / "gh-err.txt").write_text(stderr)
    stub = directory / "gh"
    stub.write_text("#!/bin/sh\n"
                    'here=$(dirname "$0")\n'
                    'printf "%s\\n" "$@" > "$here/gh-args.txt"\n'
                    'cat "$here/gh-out.txt"\n'
                    'cat "$here/gh-err.txt" >&2\n'
                    f"exit {code}\n")
    stub.chmod(stub.stat().st_mode | stat.S_IXUSR)
    return stub


# ── helpers ──────────────────────────────────────────────────────────────────

class AuditTestCase(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self._tmp.name)
        self.denylist = self.dir / "denylist.txt"
        self.denylist.write_text(FIXTURE_DENYLIST)
        self.allowlist = self.dir / "allowlist.txt"
        self.allowlist.write_text("# fixture allowlist\n")
        self.tree = self.dir / "tree"
        self.tree.mkdir()

    def tearDown(self):
        self._tmp.cleanup()

    def write(self, rel: str, text: str) -> Path:
        path = self.tree / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
        return path

    def audit(self, *args: str, stdin: str = "") -> tuple:
        """Run main() against the fixture lists; return (exit code, stdout, stderr)."""
        out, err = io.StringIO(), io.StringIO()
        with redirect_stdout(out), redirect_stderr(err):
            code = cpl.main([*args, "--denylist", str(self.denylist),
                             "--allowlist", str(self.allowlist)],
                            stdin=io.StringIO(stdin))
        return code, out.getvalue(), err.getvalue()

    def init_repo(self) -> Path:
        git(self.tree, "init", "-q", "-b", "main")
        return self.tree

    def commit_all(self, repo: Path, message: str) -> str:
        git(repo, "add", "-A")
        git(repo, "commit", "-q", "-m", message)
        return git(repo, "rev-parse", "HEAD")


# ── --tree ───────────────────────────────────────────────────────────────────

class TreeScanTests(AuditTestCase):
    def test_clean_tree_exits_zero(self):
        self.write("include/dag.hpp", "// A reactive graph.\nint x = 1;\n")
        code, out, err = self.audit("--tree", str(self.tree))
        self.assertEqual((code, out), (0, ""))
        self.assertIn("clean", err)

    def test_denylist_match_is_reported_with_path_and_line(self):
        self.write("include/dag.hpp", "// one\n// two\n// uses acme::Widget here\n")
        code, out, err = self.audit("--tree", str(self.tree))
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["include/dag.hpp:3: 'acme::' [acme::]"])
        self.assertIn("1 finding(s)", err)

    def test_matching_ignores_case(self):
        self.write("a.md", "The AcmeModule does it.\n")
        code, out, _ = self.audit("--tree", str(self.tree))
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), [r"a.md:1: 'AcmeModule' [\bacmemodule\b]"])

    def test_word_boundaries_are_respected(self):
        self.write("a.md", "acmemodules and myacmemodule are other words.\n")
        code, out, _ = self.audit("--tree", str(self.tree))
        self.assertEqual((code, out), (0, ""))

    def test_bare_issue_references_are_flagged(self):
        self.write("a.hpp", f"// fixed in (issue {HASH}173)\n// see issue{' '}12\n"
                            f"// and {HASH}7's follow-up\n")
        code, out, _ = self.audit("--tree", str(self.tree))
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), [
            f"a.hpp:1: '{HASH}173' [bare issue reference]",
            f"a.hpp:2: 'issue{' '}12' [bare issue reference]",
            f"a.hpp:3: '{HASH}7' [bare issue reference]",
        ])

    def test_qualified_references_colours_and_directives_are_not_flagged(self):
        self.write("a.hpp", "\n".join([
            "#include <vector>",
            "#pragma once",
            "// tracked as gadget-kit#12",
            "// https://github.com/acme/gadget-kit/issues/12#issuecomment-3",
            'const char* fill = "#2E8B57";',
            "## A markdown heading",
            "[progress](#progress)",
            "",
        ]))
        code, out, _ = self.audit("--tree", str(self.tree))
        self.assertEqual((code, out), (0, ""))

    def test_no_bare_issues_skips_only_the_bare_issue_rule(self):
        self.write("a.hpp", f"// fixed in (issue {HASH}173), see issue{' '}12\n"
                            f"// acme:: stays flagged, {HASH}7\n")
        code, out, _ = self.audit("--tree", str(self.tree), "--no-bare-issues")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["a.hpp:2: 'acme::' [acme::]"])

    def test_private_repo_url_is_flagged_but_the_public_repo_is_not(self):
        self.write("README.md", "Upstream: https://github.com/acme/gadget/issues/5\n"
                                "Home: https://github.com/acme/gadget-kit\n")
        code, out, _ = self.audit("--tree", str(self.tree))
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(),
                         ["README.md:1: 'acme/gadget' [acme/gadget(?!-kit)]"])

    def test_allowlist_suppresses_exactly_its_line(self):
        self.write("a.hpp", "// acme:: reviewed and fine\n// acme:: not reviewed\n")
        self.allowlist.write_text("a.hpp reviewed and fine\n")
        code, out, _ = self.audit("--tree", str(self.tree))
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["a.hpp:2: 'acme::' [acme::]"])

    def test_allowlist_entry_is_path_specific(self):
        self.write("a.hpp", "// acme:: reviewed\n")
        self.write("b.hpp", "// acme:: reviewed\n")
        self.allowlist.write_text("a.hpp reviewed\n")
        code, out, _ = self.audit("--tree", str(self.tree))
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["b.hpp:1: 'acme::' [acme::]"])

    def test_binary_files_are_skipped(self):
        (self.tree / "blob.bin").write_bytes(b"\x00\x01acme::\x00")
        code, out, _ = self.audit("--tree", str(self.tree))
        self.assertEqual((code, out), (0, ""))

    def test_missing_tree_is_an_error(self):
        code, _, err = self.audit("--tree", str(self.dir / "absent"))
        self.assertEqual(code, 2)
        self.assertIn("not a directory", err)


# ── --tree inside a git repo ─────────────────────────────────────────────────

class GitTreeTests(AuditTestCase):
    def test_work_tree_scan_covers_only_tracked_files(self):
        repo = self.init_repo()
        self.write("tracked.hpp", "// clean\n")
        self.commit_all(repo, "clean")
        self.write("scratch.hpp", "// acme:: in an untracked file\n")
        self.assertEqual(self.audit("--tree", str(repo))[:2], (0, ""))
        git(repo, "add", "scratch.hpp")
        code, out, _ = self.audit("--tree", str(repo))
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["scratch.hpp:1: 'acme::' [acme::]"])

    def test_work_tree_scan_of_a_subdirectory_reports_paths_relative_to_it(self):
        repo = self.init_repo()
        self.write("pub/include/a.hpp", "// acme:: headed out\n")
        self.write("private.md", "// acme:: stays home\n")
        self.commit_all(repo, "both")
        code, out, _ = self.audit("--tree", str(repo / "pub"))
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["include/a.hpp:1: 'acme::' [acme::]"])

    def test_rev_scans_the_committed_files_not_the_work_tree(self):
        repo = self.init_repo()
        self.write("a.hpp", "// acme:: committed\n")
        leaky = self.commit_all(repo, "leaky")
        self.write("a.hpp", "// fixed in the work tree only\n")
        code, out, _ = self.audit("--tree", str(repo), "--rev", leaky)
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["a.hpp:1: 'acme::' [acme::]"])

        clean = self.commit_all(repo, "clean")
        self.write("a.hpp", "// acme:: uncommitted\n")
        self.assertEqual(self.audit("--tree", str(repo), "--rev", clean)[:2], (0, ""))

    def test_rev_in_a_subdirectory_scans_only_that_subtree(self):
        repo = self.init_repo()
        self.write("pub/a.hpp", "// clean\n")
        self.write("private.md", "// acme:: stays home\n")
        head = self.commit_all(repo, "both")
        code, out, _ = self.audit("--tree", str(repo / "pub"), "--rev", head)
        self.assertEqual((code, out), (0, ""))


# ── --git-range ──────────────────────────────────────────────────────────────

class CommitMessageTests(AuditTestCase):
    def test_git_range_flags_a_denylisted_message(self):
        repo = self.init_repo()
        self.write("a.hpp", "// clean\n")
        base = self.commit_all(repo, "init")
        self.write("a.hpp", "// still clean\n")
        sha = self.commit_all(repo, "fix: acme::Widget broke the graph")
        code, out, _ = self.audit("--tree", str(repo), "--git-range", f"{base}..HEAD")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), [f"commit {sha[:12]}:1: 'acme::' [acme::]"])

    def test_git_range_allows_a_conventional_issue_subject(self):
        repo = self.init_repo()
        self.write("a.hpp", "// clean\n")
        self.commit_all(repo, f"fix({HASH}12): tidy the graph export\n\nSee issue{' '}12.")
        code, out, _ = self.audit("--repo", str(repo), "--git-range", "HEAD")
        self.assertEqual((code, out), (0, ""))

    def test_bad_range_is_an_error(self):
        repo = self.init_repo()
        self.write("a.hpp", "// clean\n")
        self.commit_all(repo, "init")
        code, _, err = self.audit("--repo", str(repo), "--git-range", "no-such-ref..HEAD")
        self.assertEqual(code, 2)
        self.assertIn("git log", err)


# ── --pre-push ───────────────────────────────────────────────────────────────

class PrePushTests(AuditTestCase):
    def setUp(self):
        super().setUp()
        self.repo = self.init_repo()
        self.write("a.hpp", "// clean\n")
        self.base = self.commit_all(self.repo, "init")

    def pre_push(self, *lines: str, flags: tuple = ()) -> tuple:
        return self.audit("--repo", str(self.repo), "--pre-push", "origin", *flags,
                          stdin="".join(f"{line}\n" for line in lines))

    def test_flags_a_leaking_message_among_the_new_commits(self):
        self.write("a.hpp", "// clean again\n")
        sha = self.commit_all(self.repo, "wire acme::Widget")
        code, out, err = self.pre_push(f"refs/heads/main {sha} refs/heads/main {self.base}")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), [f"commit {sha[:12]}:1: 'acme::' [acme::]"])
        self.assertIn("push blocked", err)

    def test_a_blocked_push_names_the_allowlist_it_was_given(self):
        self.write("a.hpp", "// clean again\n")
        sha = self.commit_all(self.repo, "wire acme::Widget")
        code, _, err = self.pre_push(f"refs/heads/main {sha} refs/heads/main {self.base}")
        self.assertEqual(code, 1)
        self.assertIn(f"false positive in {self.allowlist}", err)

    def test_does_not_recheck_commits_the_remote_already_has(self):
        self.write("a.hpp", "// v2\n")
        published = self.commit_all(self.repo, "acme:: slipped into an old message")
        self.write("a.hpp", "// v3\n")
        tip = self.commit_all(self.repo, "clean tip")
        code, out, _ = self.pre_push(f"refs/heads/main {tip} refs/heads/main {published}")
        self.assertEqual((code, out), (0, ""))

    def test_flags_a_leaking_file_in_the_pushed_tree(self):
        self.write("b.hpp", "// acme:: slipped in\n")
        sha = self.commit_all(self.repo, "add b")
        code, out, _ = self.pre_push(f"refs/heads/main {sha} refs/heads/main {self.base}")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["b.hpp:1: 'acme::' [acme::]"])

    def test_new_remote_branch_checks_every_commit_the_remote_lacks(self):
        self.write("a.hpp", "// v2\n")
        old = self.commit_all(self.repo, "acme:: in an older message")
        self.write("a.hpp", "// v3\n")
        tip = self.commit_all(self.repo, "clean tip")
        code, out, _ = self.pre_push(f"refs/heads/main {tip} refs/heads/main {ZERO}")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), [f"commit {old[:12]}:1: 'acme::' [acme::]"])

    def test_no_bare_issues_applies_to_the_pushed_tree(self):
        self.write("b.hpp", f"// fixed in {HASH}12\n// acme:: slipped in\n")
        sha = self.commit_all(self.repo, "add b")
        line = f"refs/heads/main {sha} refs/heads/main {self.base}"
        code, out, _ = self.pre_push(line)
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), [f"b.hpp:1: '{HASH}12' [bare issue reference]",
                                            "b.hpp:2: 'acme::' [acme::]"])
        code, out, _ = self.pre_push(line, flags=("--no-bare-issues",))
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["b.hpp:2: 'acme::' [acme::]"])

    def test_deleting_a_remote_ref_publishes_nothing(self):
        code, out, _ = self.pre_push(f"(delete) {ZERO} refs/heads/old {self.base}")
        self.assertEqual((code, out), (0, ""))

    def test_flags_a_leaking_message_of_an_annotated_tag(self):
        git(self.repo, "tag", "-a", "v1.0.0", "-m", "v1.0.0 - acme::Widget lands")
        tag = git(self.repo, "rev-parse", "v1.0.0")
        code, out, err = self.pre_push(f"refs/tags/v1.0.0 {tag} refs/tags/v1.0.0 {ZERO}")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["tag refs/tags/v1.0.0:1: 'acme::' [acme::]"])
        self.assertIn("push blocked", err)

    def test_passes_a_clean_annotated_tag_and_a_lightweight_tag(self):
        git(self.repo, "tag", "-a", "v1.0.0", "-m", "v1.0.0 - first release")
        git(self.repo, "tag", "light")
        annotated = git(self.repo, "rev-parse", "v1.0.0")
        code, out, _ = self.pre_push(f"refs/tags/v1.0.0 {annotated} refs/tags/v1.0.0 {ZERO}",
                                     f"refs/tags/light {self.base} refs/tags/light {ZERO}")
        self.assertEqual((code, out), (0, ""))

    def test_scans_the_message_of_a_tag_that_tags_a_tag(self):
        git(self.repo, "tag", "-a", "inner", "-m", "wire acme::Widget")
        git(self.repo, "-c", "advice.nestedTag=false", "tag", "-a", "outer", "-m", "clean", "inner")
        outer = git(self.repo, "rev-parse", "outer")
        code, out, _ = self.pre_push(f"refs/tags/outer {outer} refs/tags/outer {ZERO}")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["tag refs/tags/outer:1: 'acme::' [acme::]"])

    def test_a_malformed_tag_object_is_an_error(self):
        # No "object" header: git hash-object refuses it unless told to store it as is.
        broken = subprocess.run(
            ["git", "-C", str(self.repo), "hash-object", "-t", "tag", "-w", "--literally",
             "--stdin"], env=GIT_ENV, input="tag broken\n\nno object line\n",
            capture_output=True, text=True, check=True).stdout.strip()
        code, _, err = self.pre_push(f"refs/tags/broken {broken} refs/tags/broken {ZERO}")
        self.assertEqual(code, 2)
        self.assertIn("no object", err)

    def test_flags_a_branch_and_a_tag_whose_name_holds_a_denied_word(self):
        for ref in ["refs/heads/wire-acmemodule", "refs/tags/acmemodule-v1"]:
            with self.subTest(ref=ref):
                code, out, err = self.pre_push(f"refs/heads/main {self.base} {ref} {ZERO}")
                self.assertEqual(code, 1)
                self.assertEqual(out.splitlines(),
                                 [rf"ref {ref}:1: 'acmemodule' [\bacmemodule\b]"])
                self.assertIn("push blocked", err)

    def test_reads_the_name_the_remote_gets_not_the_local_one(self):
        line = f"refs/heads/acmemodule {self.base} refs/heads/clean-name {ZERO}"
        self.assertEqual(self.pre_push(line)[:2], (0, ""))

    def test_passes_a_clean_ref_name_and_leaves_out_the_bare_issue_rule(self):
        line = f"refs/heads/main {self.base} refs/heads/fix.{HASH}12 {ZERO}"
        self.assertEqual(self.pre_push(line)[:2], (0, ""))

    def test_deleting_a_ref_whose_name_holds_a_denied_word_publishes_nothing(self):
        code, out, _ = self.pre_push(f"(delete) {ZERO} refs/heads/acmemodule {self.base}")
        self.assertEqual((code, out), (0, ""))

    def test_malformed_input_is_an_error(self):
        for line in ["three fields only", "four fields, bad ids"]:
            with self.subTest(line=line):
                code, _, err = self.pre_push(line)
                self.assertEqual(code, 2)
                self.assertIn("unexpected pre-push input", err)


class PrivateRepoPrePushTests(AuditTestCase):
    """--pre-push with @private-repo lines asks gh (here a stub, by --gh) before it scans."""

    def setUp(self):
        super().setUp()
        self.denylist.write_text(PRIVATE_FIXTURE)
        self.repo = self.init_repo()
        self.write("a.hpp", "// clean\n")
        self.base = self.commit_all(self.repo, "init")
        self.bin = self.dir / "bin"

    def pre_push(self, gh: Path) -> tuple:
        self.write("a.hpp", "// clean again\n")
        sha = self.commit_all(self.repo, "clean change")
        return self.audit("--repo", str(self.repo), "--pre-push", "origin", "--gh", str(gh),
                          stdin=f"refs/heads/main {sha} refs/heads/main {self.base}\n")

    def test_a_push_passes_when_the_lines_are_the_private_repositories(self):
        code, out, err = self.pre_push(write_stub_gh(self.bin, "widget\nsecret-tool\n"))
        self.assertEqual((code, out), (0, ""), err)
        self.assertIn("acme\n", (self.bin / "gh-args.txt").read_text())

    def test_a_private_repository_without_a_line_refuses_the_push(self):
        code, out, err = self.pre_push(write_stub_gh(self.bin, "widget\nsecret-tool\nfresh\n"))
        self.assertEqual((code, out), (2, ""))
        self.assertIn("acme/fresh is private and has no line", err)

    def test_a_line_for_a_repository_that_is_not_private_refuses_the_push(self):
        code, _, err = self.pre_push(write_stub_gh(self.bin, "widget\n"))
        self.assertEqual(code, 2)
        self.assertIn(f"{self.denylist}:3: acme/secret-tool is not among", err)

    def test_a_failing_lookup_refuses_the_push_and_says_to_log_in(self):
        code, _, err = self.pre_push(write_stub_gh(self.bin, code=4, stderr="not logged in\n"))
        self.assertEqual(code, 2)
        self.assertIn("not logged in", err)
        self.assertIn("gh auth login", err)

    def test_a_pushed_file_that_names_a_private_repository_is_a_finding(self):
        gh = write_stub_gh(self.bin, "widget\nsecret-tool\n")
        self.write("b.md", "built in the secret-tool container\n")
        sha = self.commit_all(self.repo, "add b")
        code, out, _ = self.audit("--repo", str(self.repo), "--pre-push", "origin", "--gh", str(gh),
                                  stdin=f"refs/heads/main {sha} refs/heads/main {self.base}\n")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(),
                         ["b.md:1: 'secret-tool' [@private-repo acme/secret-tool]"])

    def test_tree_and_git_range_do_not_ask_gh(self):
        gh = write_stub_gh(self.bin, code=1, stderr="must not run\n")
        self.write("b.md", "clean\n")
        self.commit_all(self.repo, "add b")
        code, _, err = self.audit("--tree", str(self.repo), "--git-range", "HEAD~1..HEAD",
                                  "--gh", str(gh))
        self.assertEqual(code, 0, err)
        self.assertFalse((self.bin / "gh-args.txt").exists())


# ── --upstream ───────────────────────────────────────────────────────────────

class ForkTests(AuditTestCase):
    """The fork mode, in a fork cloned from an upstream whose text the lists deny: upstream's
    file holds a denied word and a bare issue reference, and its commit message a denied word."""

    UPSTREAM_TEXT = f"// acme:: upstream's own\n// see {HASH}12\n// three\n"

    def setUp(self):
        super().setUp()
        self.upstream = self.dir / "upstream"
        self.upstream.mkdir()
        git(self.upstream, "init", "-q", "-b", "main")
        (self.upstream / "up.hpp").write_text(self.UPSTREAM_TEXT)
        git(self.upstream, "add", "-A")
        git(self.upstream, "commit", "-q", "-m", "upstream wires acme::Widget")
        git(self.dir, "clone", "-q", str(self.upstream), str(self.tree))
        self.repo = self.tree
        self.base = git(self.repo, "rev-parse", "HEAD")
        self.fork_remote = self.dir / "fork.git"
        git(self.dir, "init", "-q", "--bare", "-b", "main", str(self.fork_remote))
        git(self.repo, "remote", "add", "fork", str(self.fork_remote))

    def push(self, sha: str, *flags: str, ref: str = "refs/heads/own") -> tuple:
        return self.audit("--repo", str(self.repo), "--pre-push", "fork", *flags,
                          stdin=f"refs/heads/own {sha} {ref} {ZERO}\n")

    def test_upstream_text_and_commits_pass_and_are_read_without_the_mode(self):
        self.write("own.hpp", "// the fork's own, clean\n")
        tip = self.commit_all(self.repo, "the fork's own change")
        self.assertEqual(self.push(tip, "--upstream", "origin/main")[:2], (0, ""))
        code, out, _ = self.push(tip)
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), [
            "up.hpp:1: 'acme::' [acme::]",
            f"up.hpp:2: '{HASH}12' [bare issue reference]",
            f"commit {self.base[:12]}:1: 'acme::' [acme::]",
        ])

    def test_a_denied_word_the_fork_adds_to_an_upstream_file_is_refused_at_its_line(self):
        self.write("up.hpp", self.UPSTREAM_TEXT.replace("// three", "// three\n// acme:: ours"))
        tip = self.commit_all(self.repo, "extend up")
        code, out, _ = self.push(tip, "--upstream", "origin/main")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["up.hpp:4: 'acme::' [acme::]"])

    def test_a_line_the_fork_inserts_above_upstream_text_is_read_alone(self):
        self.write("up.hpp", "// the fork's own line\n" + self.UPSTREAM_TEXT)
        tip = self.commit_all(self.repo, "prepend")
        self.assertEqual(self.push(tip, "--upstream", "origin/main")[:2], (0, ""))

    def test_a_line_the_fork_changes_is_read_whole(self):
        self.write("up.hpp", self.UPSTREAM_TEXT.replace("// three", "// three, acme:: too"))
        tip = self.commit_all(self.repo, "change a line")
        code, out, _ = self.push(tip, "--upstream", "origin/main")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["up.hpp:3: 'acme::' [acme::]"])

    def test_a_new_file_and_a_commit_message_of_the_fork_are_read(self):
        self.write("new.hpp", "// one\n// acme:: in a new file\n")
        tip = self.commit_all(self.repo, "add new.hpp for acme::")
        code, out, _ = self.push(tip, "--upstream", "origin/main")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["new.hpp:2: 'acme::' [acme::]",
                                            f"commit {tip[:12]}:1: 'acme::' [acme::]"])

    def test_the_fork_s_own_bare_issue_reference_is_refused(self):
        self.write("own.hpp", f"// tracked in {HASH}7\n")
        tip = self.commit_all(self.repo, "own")
        code, out, _ = self.push(tip, "--upstream", "origin/main")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), [f"own.hpp:1: '{HASH}7' [bare issue reference]"])

    def test_a_renamed_upstream_file_is_read_whole(self):
        git(self.repo, "mv", "up.hpp", "moved.hpp")
        tip = self.commit_all(self.repo, "move")
        code, out, _ = self.push(tip, "--upstream", "origin/main")
        self.assertEqual(code, 1)
        self.assertIn("moved.hpp:1: 'acme::' [acme::]", out.splitlines())

    def test_a_merge_of_upstream_adds_no_finding(self):
        self.write("own.hpp", "// the fork's own, clean\n")
        own = self.commit_all(self.repo, "own")
        git(self.repo, "push", "-q", "--no-verify", "fork", "HEAD:refs/heads/own")
        (self.upstream / "later.hpp").write_text("// acme:: upstream again\n")
        git(self.upstream, "add", "-A")
        git(self.upstream, "commit", "-q", "-m", "upstream: more acme::")
        git(self.repo, "fetch", "-q", "origin")
        git(self.repo, "merge", "-q", "--no-edit", "origin/main")
        merged = git(self.repo, "rev-parse", "HEAD")
        code, out, err = self.audit("--repo", str(self.repo), "--pre-push", "fork",
                                    "--upstream", "origin/main",
                                    stdin=f"refs/heads/own {merged} refs/heads/own {own}\n")
        self.assertEqual((code, out), (0, ""), err)

    def test_a_commit_with_no_merge_base_is_read_whole(self):
        git(self.repo, "checkout", "-q", "--orphan", "lone")
        self.commit_all(self.repo, "lone")
        tip = git(self.repo, "rev-parse", "HEAD")
        code, out, _ = self.push(tip, "--upstream", "origin/main")
        self.assertEqual(code, 1)
        self.assertIn("up.hpp:1: 'acme::' [acme::]", out.splitlines())

    def test_an_upstream_that_names_no_commit_stops_the_audit_naming_it(self):
        code, out, err = self.push(self.base, "--upstream", "origin/no-such")
        self.assertEqual((code, out), (2, ""))
        self.assertIn("--upstream 'origin/no-such' names no commit", err)

    def test_tree_with_rev_reads_only_what_rev_adds(self):
        self.write("up.hpp", self.UPSTREAM_TEXT + "// acme:: ours\n")
        tip = self.commit_all(self.repo, "extend up")
        code, out, _ = self.audit("--tree", str(self.repo), "--rev", tip, "--upstream", "origin/main")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["up.hpp:4: 'acme::' [acme::]"])

    def test_tree_with_rev_in_a_subdirectory_reports_paths_relative_to_it(self):
        self.write("sub/a.hpp", "// one\n// acme:: in sub\n")
        self.write("outside.hpp", "// acme:: outside sub\n")
        tip = self.commit_all(self.repo, "add sub")
        code, out, _ = self.audit("--tree", str(self.repo / "sub"), "--rev", tip,
                                  "--upstream", "origin/main")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["a.hpp:2: 'acme::' [acme::]"])

    def test_the_allowlist_still_applies_to_the_fork_s_lines(self):
        self.write("own.hpp", "// acme:: reviewed\n")
        tip = self.commit_all(self.repo, "own")
        self.allowlist.write_text("own.hpp reviewed\n")
        self.assertEqual(self.push(tip, "--upstream", "origin/main")[:2], (0, ""))

    def test_installed_hook_names_the_upstream_and_audits_in_the_fork_mode(self):
        code, _, err = self.audit("--install-hook", str(self.repo), "--upstream", "origin/main")
        self.assertEqual(code, 0, err)
        hook = self.repo / ".git" / "hooks" / "pre-push"
        self.assertIn("--upstream origin/main", hook.read_text())

        self.write("own.hpp", "// clean\n")
        clean = self.commit_all(self.repo, "own")
        passed = git_run(self.repo, "push", "-q", "fork", "HEAD:refs/heads/own")
        self.assertEqual(passed.returncode, 0, passed.stderr)
        self.assertEqual(git(self.fork_remote, "rev-parse", "own"), clean)

        self.write("own.hpp", "// acme:: ours\n")
        self.commit_all(self.repo, "leak")
        blocked = git_run(self.repo, "push", "-q", "fork", "HEAD:refs/heads/own")
        self.assertNotEqual(blocked.returncode, 0)
        self.assertIn("own.hpp:1: 'acme::' [acme::]", blocked.stdout + blocked.stderr)
        self.assertEqual(git(self.fork_remote, "rev-parse", "own"), clean)

    def test_install_refuses_an_upstream_that_names_no_commit(self):
        code, _, err = self.audit("--install-hook", str(self.repo), "--upstream", "origin/no-such")
        self.assertEqual(code, 2)
        self.assertIn("'origin/no-such' names no commit", err)
        self.assertFalse((self.repo / ".git" / "hooks" / "pre-push").exists())


# ── --install-hook ───────────────────────────────────────────────────────────

class HookTests(AuditTestCase):
    def setUp(self):
        super().setUp()
        self.repo = self.init_repo()
        self.write("a.hpp", "// clean\n")
        self.base = self.commit_all(self.repo, "init")
        self.hook = self.repo / ".git" / "hooks" / "pre-push"

    def test_install_writes_an_executable_marked_hook(self):
        code, out, _ = self.audit("--install-hook", str(self.repo))
        self.assertEqual(code, 0)
        self.assertIn(f"installed {self.hook}", out)
        self.assertTrue(self.hook.stat().st_mode & stat.S_IXUSR)
        text = self.hook.read_text()
        self.assertIn(cpl.HOOK_MARKER, text)
        self.assertIn(str(cpl.SCRIPT), text)
        self.assertIn(str(self.denylist.resolve()), text)

    def add_remote(self) -> Path:
        remote = self.dir / "remote.git"
        git(self.dir, "init", "-q", "--bare", "-b", "main", str(remote))
        git(self.repo, "remote", "add", "origin", str(remote))
        return remote

    def test_install_leaves_the_bare_issue_rule_on_unless_told(self):
        self.assertEqual(self.audit("--install-hook", str(self.repo))[0], 0)
        self.assertNotIn("--no-bare-issues", self.hook.read_text())
        self.assertEqual(self.audit("--install-hook", str(self.repo), "--no-bare-issues")[0], 0)
        self.assertIn("--no-bare-issues", self.hook.read_text())

    def test_installed_hook_blocks_a_leaking_push_and_passes_a_clean_one(self):
        remote = self.add_remote()
        self.assertEqual(self.audit("--install-hook", str(self.repo))[0], 0)

        clean = git_run(self.repo, "push", "-q", "origin", "main")
        self.assertEqual(clean.returncode, 0, clean.stderr)
        self.assertEqual(git(remote, "rev-parse", "main"), self.base)

        self.write("b.hpp", "// acme:: slipped in\n")
        self.commit_all(self.repo, "add b")
        blocked = git_run(self.repo, "push", "-q", "origin", "main")
        self.assertNotEqual(blocked.returncode, 0)
        self.assertIn("b.hpp:1: 'acme::' [acme::]", blocked.stdout + blocked.stderr)
        self.assertEqual(git(remote, "rev-parse", "main"), self.base)

    def test_hook_installed_without_bare_issues_passes_a_numbered_reference_and_blocks_a_name(self):
        remote = self.add_remote()
        self.assertEqual(self.audit("--install-hook", str(self.repo), "--no-bare-issues")[0], 0)

        self.write("b.hpp", f"// tracked in {HASH}12\n")
        numbered = self.commit_all(self.repo, f"fix({HASH}12): add b")
        passed = git_run(self.repo, "push", "-q", "origin", "main")
        self.assertEqual(passed.returncode, 0, passed.stderr)
        self.assertEqual(git(remote, "rev-parse", "main"), numbered)

        self.write("c.hpp", f"// tracked in {HASH}13, with acme:: in it\n")
        self.commit_all(self.repo, "add c")
        blocked = git_run(self.repo, "push", "-q", "origin", "main")
        self.assertNotEqual(blocked.returncode, 0)
        self.assertIn("c.hpp:1: 'acme::' [acme::]", blocked.stdout + blocked.stderr)
        self.assertNotIn("bare issue reference", blocked.stdout + blocked.stderr)
        self.assertEqual(git(remote, "rev-parse", "main"), numbered)

    def test_installed_hook_blocks_a_branch_whose_name_holds_a_denied_word(self):
        remote = self.add_remote()
        self.assertEqual(self.audit("--install-hook", str(self.repo))[0], 0)
        blocked = git_run(self.repo, "push", "-q", "origin", "main:wire-acmemodule")
        self.assertNotEqual(blocked.returncode, 0)
        self.assertIn("ref refs/heads/wire-acmemodule:1: 'acmemodule'",
                      blocked.stdout + blocked.stderr)
        self.assertEqual(git_run(remote, "rev-parse", "--verify", "-q", "wire-acmemodule")
                         .returncode, 1)

    def test_installed_hook_blocks_a_leaking_tag_message(self):
        remote = self.add_remote()
        self.assertEqual(self.audit("--install-hook", str(self.repo))[0], 0)
        git(self.repo, "tag", "-a", "v1.0.0", "-m", "v1.0.0 - acme::Widget lands")
        blocked = git_run(self.repo, "push", "-q", "origin", "v1.0.0")
        self.assertNotEqual(blocked.returncode, 0)
        self.assertIn("tag refs/tags/v1.0.0:1: 'acme::' [acme::]", blocked.stdout + blocked.stderr)
        self.assertEqual(git_run(remote, "rev-parse", "--verify", "-q", "refs/tags/v1.0.0")
                         .returncode, 1)

        git(self.repo, "tag", "-f", "-a", "v1.0.0", "-m", "v1.0.0 - first release")
        passed = git_run(self.repo, "push", "-q", "origin", "v1.0.0")
        self.assertEqual(passed.returncode, 0, passed.stderr)

    def test_install_refuses_to_replace_a_foreign_hook(self):
        self.hook.parent.mkdir(parents=True, exist_ok=True)
        self.hook.write_text("#!/bin/sh\nexit 0\n")
        code, _, err = self.audit("--install-hook", str(self.repo))
        self.assertEqual(code, 2)
        self.assertIn("no check_public_leaks.py wrote it", err)
        self.assertEqual(self.hook.read_text(), "#!/bin/sh\nexit 0\n")

    def test_install_replaces_a_hook_that_an_earlier_copy_of_the_checker_wrote(self):
        self.hook.parent.mkdir(parents=True, exist_ok=True)
        self.hook.write_text("#!/bin/sh\n# Installed by elsewhere's scripts/"
                             "check_public_leaks.py --install-hook.\nexit 0\n")
        self.assertEqual(self.audit("--install-hook", str(self.repo))[0], 0)
        self.assertIn(cpl.HOOK_MARKER, self.hook.read_text())
        self.assertNotIn("elsewhere", self.hook.read_text())

    def test_install_is_idempotent(self):
        self.assertEqual(self.audit("--install-hook", str(self.repo))[0], 0)
        first = self.hook.read_text()
        self.assertEqual(self.audit("--install-hook", str(self.repo))[0], 0)
        self.assertEqual(self.hook.read_text(), first)

    def test_install_names_gh_by_path_only_where_the_list_has_private_repositories(self):
        gh = write_stub_gh(self.dir / "bin")
        self.assertEqual(self.audit("--install-hook", str(self.repo), "--gh", str(gh))[0], 0)
        self.assertNotIn("--gh", self.hook.read_text())
        self.denylist.write_text(PRIVATE_FIXTURE)
        self.assertEqual(self.audit("--install-hook", str(self.repo), "--gh", str(gh))[0], 0)
        self.assertIn(f"--gh {gh}", self.hook.read_text())

    def test_install_keeps_the_symlink_that_names_gh(self):
        gh = write_stub_gh(self.dir / "cellar" / "1.0")
        link = self.dir / "bin" / "gh"
        link.parent.mkdir()
        link.symlink_to(gh)
        self.denylist.write_text(PRIVATE_FIXTURE)
        self.assertEqual(self.audit("--install-hook", str(self.repo), "--gh", str(link))[0], 0)
        self.assertIn(f"--gh {link}", self.hook.read_text())
        self.assertNotIn("cellar", self.hook.read_text())

    def test_install_refuses_a_list_with_private_repositories_when_gh_is_missing(self):
        self.denylist.write_text(PRIVATE_FIXTURE)
        code, _, err = self.audit("--install-hook", str(self.repo),
                                  "--gh", str(self.dir / "no-such-gh"))
        self.assertEqual(code, 2)
        self.assertIn("cannot find", err)
        self.assertFalse(self.hook.exists())

    def test_installed_hook_refuses_a_push_while_a_private_repository_has_no_line(self):
        remote = self.add_remote()
        self.denylist.write_text(PRIVATE_FIXTURE)
        gh = write_stub_gh(self.dir / "bin", "widget\nsecret-tool\nfresh\n")
        self.assertEqual(self.audit("--install-hook", str(self.repo), "--gh", str(gh))[0], 0)
        blocked = git_run(self.repo, "push", "-q", "origin", "main")
        self.assertNotEqual(blocked.returncode, 0)
        self.assertIn("acme/fresh is private and has no line", blocked.stdout + blocked.stderr)
        self.assertEqual(git_run(remote, "rev-parse", "--verify", "-q", "main").returncode, 1)

        write_stub_gh(self.dir / "bin", "widget\nsecret-tool\n")
        passed = git_run(self.repo, "push", "-q", "origin", "main")
        self.assertEqual(passed.returncode, 0, passed.stderr)
        self.assertEqual(git(remote, "rev-parse", "main"), self.base)


# ── the lists ────────────────────────────────────────────────────────────────

class ListTests(AuditTestCase):
    def test_invalid_denylist_regex_fails_with_its_line_number(self):
        self.denylist.write_text("# ok\nfine\n(unclosed\n")
        code, _, err = self.audit("--tree", str(self.tree))
        self.assertEqual(code, 2)
        self.assertIn(f"{self.denylist}:3: invalid regex", err)

    def test_empty_denylist_is_an_error(self):
        self.denylist.write_text("# nothing but comments\n\n")
        code, _, err = self.audit("--tree", str(self.tree))
        self.assertEqual(code, 2)
        self.assertIn("no rules", err)

    def test_rule_matching_the_empty_string_is_an_error(self):
        self.denylist.write_text("x*\n")
        code, _, err = self.audit("--tree", str(self.tree))
        self.assertEqual(code, 2)
        self.assertIn("matches the empty string", err)

    def test_malformed_allowlist_entry_is_an_error(self):
        self.allowlist.write_text("path-without-a-regex\n")
        code, _, err = self.audit("--tree", str(self.tree))
        self.assertEqual(code, 2)
        self.assertIn("expected '<path> <regex>'", err)


class IncludeTests(AuditTestCase):
    """@include <list> and @exclude <rule> lines of a denylist."""

    def list_file(self, rel: str, text: str) -> Path:
        path = self.dir / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
        return path

    def scan(self, text: str) -> tuple:
        self.write("a.md", text)
        return self.audit("--tree", str(self.tree))

    def test_include_adds_the_rules_of_another_list_before_its_own(self):
        self.list_file("base.txt", r"\bwidgetry\b" "\n")
        self.denylist.write_text("@include base.txt\n" r"\bzenith\b" "\n")
        code, out, _ = self.scan("Zenith, then widgetry.\n")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), [r"a.md:1: 'widgetry' [\bwidgetry\b]",
                                            r"a.md:1: 'Zenith' [\bzenith\b]"])

    def test_include_path_is_relative_to_the_including_list_at_every_level(self):
        self.list_file("lists/deep/base.txt", r"\bwidgetry\b" "\n")
        self.list_file("lists/mid.txt", "@include deep/base.txt\n")
        self.denylist.write_text("@include lists/mid.txt\n")
        code, out, _ = self.scan("widgetry\n")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), [r"a.md:1: 'widgetry' [\bwidgetry\b]"])

    def test_exclude_drops_exactly_the_named_rule(self):
        self.list_file("base.txt", r"\bwidgetry\b" "\n" r"\bgadgetry\b" "\n")
        self.denylist.write_text("@include base.txt\n" r"@exclude \bwidgetry\b" "\n")
        code, out, _ = self.scan("Widgetry is fine. Gadgetry is not.\n")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), [r"a.md:1: 'Gadgetry' [\bgadgetry\b]"])

    def test_exclude_reaches_a_rule_of_a_nested_include_and_keeps_inner_spaces(self):
        self.list_file("base.txt", r"swap[-_ ]?gear" "\n" r"\bgadgetry\b" "\n")
        self.list_file("mid.txt", "@include base.txt\n")
        self.denylist.write_text("@include mid.txt\n" "@exclude   swap[-_ ]?gear\n")
        code, out, _ = self.scan("swap gear and gadgetry\n")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), [r"a.md:1: 'gadgetry' [\bgadgetry\b]"])

    def test_exclude_of_a_rule_nobody_included_is_an_error_naming_its_line(self):
        self.list_file("base.txt", r"\bwidgetry\b" "\n")
        self.denylist.write_text("@include base.txt\n# a comment\n" r"@exclude \bgone\b" "\n")
        code, _, err = self.scan("x\n")
        self.assertEqual(code, 2)
        self.assertIn(f"{self.denylist}:3: @exclude", err)
        self.assertIn(repr(r"\bgone\b"), err)

    def test_exclude_in_a_list_that_includes_nothing_is_an_error(self):
        self.denylist.write_text(r"\bzenith\b" "\n" r"@exclude \bzenith\b" "\n")
        code, _, err = self.scan("x\n")
        self.assertEqual(code, 2)
        self.assertIn(f"{self.denylist}:2: @exclude", err)

    def test_include_cycle_is_an_error(self):
        self.list_file("b.txt", f"@include {self.denylist.name}\n")
        self.denylist.write_text("@include b.txt\n" r"\bzenith\b" "\n")
        code, _, err = self.scan("x\n")
        self.assertEqual(code, 2)
        self.assertIn("@include cycle", err)

    def test_missing_include_is_an_error_naming_its_line(self):
        self.denylist.write_text(r"\bzenith\b" "\n" "@include absent.txt\n")
        code, _, err = self.scan("x\n")
        self.assertEqual(code, 2)
        self.assertIn(f"{self.denylist}:2: cannot @include 'absent.txt'", err)

    def test_directive_without_an_argument_is_an_error(self):
        for directive in ("@include", "@exclude", "@private-repo"):
            with self.subTest(directive=directive):
                self.denylist.write_text(f"{directive}\n")
                code, _, err = self.scan("x\n")
                self.assertEqual(code, 2)
                self.assertIn(f"{self.denylist}:1: expected '{directive} <argument>'", err)

    def test_nothing_left_after_the_excludes_is_an_error(self):
        self.list_file("base.txt", r"\bwidgetry\b" "\n")
        self.denylist.write_text("@include base.txt\n" r"@exclude \bwidgetry\b" "\n")
        code, _, err = self.scan("x\n")
        self.assertEqual(code, 2)
        self.assertIn("no rules", err)

    def test_invalid_regex_in_an_included_list_names_that_list(self):
        base = self.list_file("base.txt", "fine\n(unclosed\n")
        self.denylist.write_text("@include base.txt\n")
        code, _, err = self.scan("x\n")
        self.assertEqual(code, 2)
        self.assertIn(f"{base}:2: invalid regex", err)

    def test_an_entry_that_only_starts_with_at_is_a_rule(self):
        self.denylist.write_text("@acmehandle\n")
        code, out, _ = self.scan("the @acmehandle tag\n")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["a.md:1: '@acmehandle' [@acmehandle]"])


class PrivateRepoRuleTests(AuditTestCase):
    """@private-repo <owner>/<name> [no-bare] lines of a denylist."""

    def setUp(self):
        super().setUp()
        self.denylist.write_text(PRIVATE_FIXTURE)

    def scan(self, text: str) -> tuple:
        self.write("a.md", text)
        return self.audit("--tree", str(self.tree))

    def test_a_line_denies_the_name_in_every_form_it_stands_alone_in(self):
        for text in ["acme/secret-tool", "https://github.com/acme/secret-tool.git",
                     "github.com/acme/secret-tool/issues/3", "fixed in secret-tool#12",
                     "secret_tool", "SECRET-TOOL", "the secret-tool image.", "(secret-tool)"]:
            with self.subTest(text=text):
                code, out, _ = self.scan(f"{text}\n")
                self.assertEqual(code, 1)
                self.assertIn("[@private-repo acme/secret-tool]", out)

    def test_a_line_passes_a_longer_name(self):
        for text in ["secret-tool-dag", "xsecret-tool", "acme/secret-tool-dag", "my_secret_tool",
                     "secret-tools", "secret tool"]:
            with self.subTest(text=text):
                self.assertEqual(self.scan(f"{text}\n")[:2], (0, ""))

    def test_no_bare_denies_only_the_github_forms(self):
        for text in ["acme/widget", "https://github.com/acme/widget/issues/3", "see widget#12",
                     "ACME/Widget.git"]:
            with self.subTest(text=text):
                code, out, _ = self.scan(f"{text}\n")
                self.assertEqual(code, 1)
                self.assertIn("[@private-repo acme/widget no-bare]", out)
        for text in ["a widget", "widget-dag#4", "acme/widget-dag", "the widget's tests",
                     "a_widget#5"]:
            with self.subTest(text=text):
                self.assertEqual(self.scan(f"{text}\n")[:2], (0, ""))

    def test_a_finding_names_the_line_and_the_match(self):
        code, out, _ = self.scan("built in the Secret_Tool container\n")
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines(), ["a.md:1: 'Secret_Tool' [@private-repo acme/secret-tool]"])

    def test_exclude_of_the_line_drops_its_rules_and_keeps_the_repository(self):
        base = self.dir / "base.txt"
        base.write_text(PRIVATE_FIXTURE)
        self.denylist.write_text("@include base.txt\n@exclude @private-repo acme/widget no-bare\n")
        self.assertEqual(self.scan("see widget#12\n")[:2], (0, ""))
        self.assertEqual(self.scan("secret-tool\n")[0], 1)
        self.assertEqual([r.slug for r in cpl.load_private_repos(self.denylist)],
                         ["acme/secret-tool", "acme/widget"])

    def test_a_malformed_line_is_an_error_naming_it(self):
        for argument in ["secret-tool", "acme/secret-tool bare", "acme/widget no-bare extra",
                         "acme/", "-acme/secret-tool", "acme/secret tool"]:
            with self.subTest(argument=argument):
                self.denylist.write_text(f"acme::\n@private-repo {argument}\n")
                code, _, err = self.scan("x\n")
                self.assertEqual(code, 2)
                self.assertIn(f"{self.denylist}:2: expected '@private-repo <owner>/<name> "
                              "[no-bare]'", err)

    def test_a_repository_named_twice_is_an_error_naming_both_lines(self):
        base = self.dir / "base.txt"
        base.write_text("@private-repo acme/secret-tool\n")
        self.denylist.write_text("@include base.txt\n# again\n@private-repo ACME/Secret-Tool no-bare\n")
        code, _, err = self.scan("x\n")
        self.assertEqual(code, 2)
        self.assertIn(f"{self.denylist}:3: @private-repo ACME/Secret-Tool again: {base}:1", err)

    def test_load_private_repos_reads_an_included_list_where_it_is_included(self):
        base = self.dir / "base.txt"
        base.write_text("@private-repo acme/secret-tool\n")
        self.denylist.write_text("@private-repo other/thing no-bare\n@include base.txt\n"
                                 "@private-repo other/last\n")
        repos = cpl.load_private_repos(self.denylist)
        self.assertEqual([(r.slug, r.bare, r.where) for r in repos],
                         [("other/thing", False, f"{self.denylist}:1"),
                          ("acme/secret-tool", True, f"{base}:1"),
                          ("other/last", True, f"{self.denylist}:3")])


class PrivateRepoCheckTests(unittest.TestCase):
    """check_private_repos(): the lines must be exactly the private repositories gh lists."""

    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.denylist = Path(self._tmp.name) / "denylist.txt"
        self.asked = []

    def tearDown(self):
        self._tmp.cleanup()

    def repos(self, text: str) -> list:
        self.denylist.write_text(text)
        return cpl.load_private_repos(self.denylist)

    def lookup(self, listing: dict):
        def ask(owner: str) -> list:
            self.asked.append(owner)
            return listing[owner]
        return ask

    def test_lines_that_match_the_listing_pass_and_each_owner_is_asked_once(self):
        repos = self.repos("@private-repo acme/secret-tool\n@private-repo acme/Widget no-bare\n"
                           "@private-repo other/thing\n")
        cpl.check_private_repos(repos, self.lookup({"acme": ["widget", "Secret-Tool"],
                                                    "other": ["thing"]}))
        self.assertEqual(self.asked, ["acme", "other"])

    def test_a_private_repository_without_a_line_is_refused_with_the_line_to_add(self):
        repos = self.repos("@private-repo acme/secret-tool\n")
        with self.assertRaises(cpl.AuditError) as ctx:
            cpl.check_private_repos(repos, self.lookup({"acme": ["secret-tool", "new-thing"]}))
        message = str(ctx.exception)
        self.assertIn("acme/new-thing is private and has no line", message)
        self.assertIn(f"add '@private-repo acme/new-thing' to {self.denylist}", message)

    def test_a_line_for_a_repository_that_is_not_private_is_refused_naming_the_line(self):
        repos = self.repos("@private-repo acme/secret-tool\n@private-repo acme/gone\n")
        with self.assertRaises(cpl.AuditError) as ctx:
            cpl.check_private_repos(repos, self.lookup({"acme": ["secret-tool"]}))
        message = str(ctx.exception)
        self.assertIn(f"{self.denylist}:2: acme/gone is not among acme's private repositories",
                      message)
        self.assertIn("gh auth status", message)
        self.assertNotIn("secret-tool", message)

    def test_every_disagreement_is_reported_at_once(self):
        repos = self.repos("@private-repo acme/gone\n")
        with self.assertRaises(cpl.AuditError) as ctx:
            cpl.check_private_repos(repos, self.lookup({"acme": ["b-new", "a-new"]}))
        lines = str(ctx.exception).splitlines()
        self.assertEqual(len(lines), 4)
        self.assertIn("acme/a-new is private", lines[1])
        self.assertIn("acme/b-new is private", lines[2])
        self.assertIn("acme/gone is not among", lines[3])

    def test_a_list_without_lines_asks_nothing(self):
        cpl.check_private_repos(self.repos("acme::\n"), self.lookup({}))
        self.assertEqual(self.asked, [])

    def test_a_failing_lookup_stops_the_check(self):
        def failing(owner: str) -> list:
            raise cpl.AuditError("gh failed: run `gh auth login`")
        with self.assertRaisesRegex(cpl.AuditError, "gh auth login"):
            cpl.check_private_repos(self.repos("@private-repo acme/x\n"), failing)


class GhLookupTests(unittest.TestCase):
    """list_private_repos(), run against a stub gh."""

    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self._tmp.name) / "bin"

    def tearDown(self):
        self._tmp.cleanup()

    def test_reads_the_names_gh_prints_and_asks_for_the_owner_s_private_repositories(self):
        stub = write_stub_gh(self.dir, "secret-tool\nWidget\n")
        self.assertEqual(cpl.list_private_repos("acme", str(stub)), ["secret-tool", "Widget"])
        self.assertEqual((self.dir / "gh-args.txt").read_text().split("\n")[:-1],
                         ["repo", "list", "acme", "--visibility", "private", "--limit",
                          str(cpl.GH_REPO_LIMIT), "--json", "name", "--jq", ".[].name"])

    def test_a_failing_gh_is_reported_with_its_stderr_and_the_way_out(self):
        stub = write_stub_gh(self.dir, code=1, stderr="HTTP 401: Bad credentials\n")
        with self.assertRaises(cpl.AuditError) as ctx:
            cpl.list_private_repos("acme", str(stub))
        self.assertIn("HTTP 401: Bad credentials", str(ctx.exception))
        self.assertIn("gh auth login", str(ctx.exception))

    def test_a_gh_that_cannot_run_is_reported(self):
        with self.assertRaisesRegex(cpl.AuditError, "cannot run .* install gh, or give --gh"):
            cpl.list_private_repos("acme", str(self.dir / "absent-gh"))

    def test_a_listing_that_fills_the_limit_is_an_error(self):
        stub = write_stub_gh(self.dir, "".join(f"r{i}\n" for i in range(cpl.GH_REPO_LIMIT)))
        with self.assertRaisesRegex(cpl.AuditError, "some may be missing"):
            cpl.list_private_repos("acme", str(stub))


# ── usage ────────────────────────────────────────────────────────────────────

class UsageTests(unittest.TestCase):
    LISTS = ("--denylist", "deny.txt", "--allowlist", "allow.txt")

    def usage_error(self, *args: str) -> str:
        """Run main() with args; it must stop with a usage error, whose message this returns."""
        err = io.StringIO()
        with redirect_stderr(err), self.assertRaises(SystemExit) as ctx:
            cpl.main(list(args))
        self.assertEqual(ctx.exception.code, 2)
        return err.getvalue()

    def test_nothing_to_do_is_a_usage_error(self):
        self.assertIn("nothing to do", self.usage_error(*self.LISTS))

    def test_rev_without_tree_is_a_usage_error(self):
        self.assertIn("--rev needs --tree",
                      self.usage_error("--rev", "HEAD", "--git-range", "HEAD", *self.LISTS))

    def test_install_hook_with_another_check_is_a_usage_error(self):
        self.assertIn("--install-hook takes no other check",
                      self.usage_error("--install-hook", ".", "--tree", ".", *self.LISTS))

    def test_upstream_with_git_range_is_a_usage_error(self):
        self.assertIn("--upstream does not apply to --git-range",
                      self.usage_error("--git-range", "HEAD", "--upstream", "x", *self.LISTS))

    def test_upstream_with_tree_needs_rev(self):
        self.assertIn("--upstream with --tree needs --rev",
                      self.usage_error("--tree", ".", "--upstream", "x", *self.LISTS))

    def test_each_list_is_required_and_named(self):
        for given, missing in [(("--allowlist", "allow.txt"), "--denylist"),
                               (("--denylist", "deny.txt"), "--allowlist")]:
            with self.subTest(missing=missing):
                err = self.usage_error("--tree", ".", *given)
                self.assertIn("required", err)
                self.assertIn(missing, err)


if __name__ == "__main__":
    unittest.main()
