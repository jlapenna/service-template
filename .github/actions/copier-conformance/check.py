# /// script
# requires-python = ">=3.11"
# dependencies = ["copier==9.19.1", "PyYAML"]
# ///

import os
import re
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import yaml
from copier import run_copy
from copier.errors import UserMessageError


ANSWERS = ".copier-answers.yml"
SOURCE = "https://github.com/jlapenna/service-template"
# repo-adopt (jlapenna/repo-tools) owns these in every repository; earlier
# template releases rendered the caller, so a pin to one of them must not
# claim it.
REPO_ADOPT_OWNED = {".github/workflows/agent-automerge.yml"}
BEGIN = b"<!-- service-template:begin -->\n"
END = b"<!-- service-template:end -->\n"


def git(*args):
    return subprocess.check_output(["git", *args])


def guide_section(contents):
    lines = contents.splitlines(keepends=True)
    if lines.count(BEGIN) != 1 or lines.count(END) != 1:
        return None
    start, end = lines.index(BEGIN), lines.index(END)
    return lines[start : end + 1] if start < end else None


def compare(render, tracked, answers):
    drift = []
    for rendered in sorted(render.dst_path.rglob("*")):
        path = rendered.relative_to(render.dst_path)
        if render.match_skip(path) or (not rendered.is_symlink() and rendered.is_dir()):
            continue
        name = path.as_posix()
        if name in REPO_ADOPT_OWNED:
            continue
        entry = tracked.get(name)
        if not entry:
            drift.append(f"{name} (missing)")
            continue

        if rendered.is_symlink():
            expected_mode = "120000"
            expected_contents = os.fsencode(rendered.readlink())
        else:
            expected_mode = "100755" if rendered.stat().st_mode & 0o111 else "100644"
            expected_contents = rendered.read_bytes()
        mode, oid = entry
        if mode != expected_mode:
            drift.append(f"{name} (file type or executable bit differs)")
            continue

        contents = git("cat-file", "blob", oid)
        if name == "AGENTS.md":
            expected_section = guide_section(expected_contents)
            if expected_section is None or guide_section(contents) != expected_section:
                drift.append(f"{name} (service-template section differs)")
        elif name == ANSWERS:
            # The answers are semantic input. Copier can change YAML formatting.
            rendered_answers = yaml.safe_load(expected_contents)
            rendered_answers.pop("_src_path")
            rendered_answers.pop("_commit")
            if answers != rendered_answers:
                drift.append(f"{name} (answers differ from the render)")
        elif contents != expected_contents:
            drift.append(name)
    return drift


def check():
    answers = yaml.safe_load(git("show", f"HEAD:{ANSWERS}"))
    if not isinstance(answers, dict):
        raise ValueError(f"{ANSWERS} must contain a mapping of Copier answers")
    source = answers.pop("_src_path", None)
    pin = answers.pop("_commit", None)
    if source not in (SOURCE, f"{SOURCE}.git"):
        raise ValueError(f"{ANSWERS} must use {SOURCE} as its _src_path")
    if not isinstance(pin, str) or not re.fullmatch(r"v\d+\.\d+\.\d+|[a-f0-9]{40}", pin):
        raise ValueError(f"{ANSWERS} must pin _commit to a release tag or full commit SHA")

    tracked = {}
    for entry in git("ls-tree", "-rz", "HEAD").split(b"\0"):
        if entry:
            metadata, path = entry.split(b"\t", 1)
            mode, _, oid = metadata.decode().split()
            tracked[os.fsdecode(path)] = (mode, oid)

    with TemporaryDirectory(prefix="service-template-") as directory:
        render = run_copy(
            source,
            Path(directory),
            data=answers,
            vcs_ref=pin,
            defaults=True,
            skip_tasks=True,
            quiet=True,
        )
        drift = compare(render, tracked, answers)

    if drift:
        print(f"Service template drift against {pin}:", file=sys.stderr)
        for name in drift:
            print(f"  {name}", file=sys.stderr)
        print("Restore the generated content or update the service template.", file=sys.stderr)
        return 1
    print(f"Template-owned content matches service-template {pin}.")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(check())
    except (ValueError, UserMessageError, yaml.YAMLError, subprocess.CalledProcessError) as error:
        sys.exit(f"Service template validation failed: {error}")
