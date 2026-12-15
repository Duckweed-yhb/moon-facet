"""Verify release metadata and the three published-release points.

Checks:
* moon.mod / CHANGELOG.md / README.md / README_EN.md stay in sync;
* the annotated tag v<version> exists on origin and dereferences to HEAD;
* the GitHub Release v<version> exists and has a non-empty body (> 200 chars);
* the Mooncakes registry Latest version equals <version>.

The GitHub Release check reads GITHUB_TOKEN or GH_TOKEN from the environment.
Without a token it prints ``SKIP no-token`` and skips that point while the
other checks still run. Tokens are never written to files or printed.
"""

from __future__ import annotations

import json
import os
from pathlib import Path
import re
import subprocess
import sys
import urllib.error
import urllib.request


ROOT = Path(__file__).resolve().parents[1]
MOONCAKES_REPO = "Duckweed/moon-facet"
GH_REPO = "Duckweed-yhb/moon-facet"
MIN_RELEASE_BODY = 200


def run_command(args: list[str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        args,
        cwd=ROOT,
        text=True,
        encoding="utf-8",
        errors="replace",
        capture_output=True,
        check=False,
    )


def read_version() -> str:
    module = (ROOT / "moon.mod").read_text(encoding="utf-8")
    match = re.search(r'^version\s*=\s*"([^"]+)"', module, re.MULTILINE)
    if not match:
        raise SystemExit("moon.mod has no version")
    return match.group(1)


def check_metadata(version: str) -> None:
    expected = {
        ROOT / "CHANGELOG.md": f"## [{version}]",
        ROOT / "README.md": f"moon add Duckweed/moon-facet@{version}",
        ROOT / "README_EN.md": f"moon add Duckweed/moon-facet@{version}",
    }
    for path, needle in expected.items():
        text = path.read_text(encoding="utf-8")
        if needle not in text:
            raise SystemExit(f"{path.name} is not synchronized with version {version}")


def check_tag(version: str) -> str | None:
    head = run_command(["git", "rev-parse", "HEAD"])
    if head.returncode != 0:
        return f"git rev-parse HEAD failed (exit {head.returncode}): {head.stderr.strip()}"
    head_sha = head.stdout.strip()
    remote = run_command(["git", "ls-remote", "--tags", "origin"])
    if remote.returncode != 0:
        return f"git ls-remote --tags origin failed (exit {remote.returncode}): {remote.stderr.strip()}"
    tag_ref = f"refs/tags/v{version}"
    peeled_ref = f"{tag_ref}^{{}}"
    tag_sha = None
    peeled_sha = None
    for line in remote.stdout.splitlines():
        fields = line.split()
        if len(fields) < 2:
            continue
        sha, ref = fields[0], fields[1]
        if ref == tag_ref:
            tag_sha = sha
        elif ref == peeled_ref:
            peeled_sha = sha
    if tag_sha is None:
        return f"tag v{version} is missing on origin"
    if peeled_sha is None:
        return f"tag v{version} is lightweight on origin; expected an annotated tag with ^{{}}"
    if peeled_sha != head_sha:
        return f"tag v{version} dereferences to {peeled_sha}, but HEAD is {head_sha}"
    print(f"PASS tag v{version} annotated at HEAD {head_sha[:12]}")
    return None


def check_github_release(version: str) -> tuple[str | None, bool]:
    token = os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN")
    if not token:
        print("SKIP no-token: GitHub Release check skipped (set GITHUB_TOKEN or GH_TOKEN)")
        return None, True
    url = f"https://api.github.com/repos/{GH_REPO}/releases/tags/v{version}"
    request = urllib.request.Request(
        url,
        headers={
            "Accept": "application/vnd.github+json",
            "User-Agent": "moon-facet-check-release",
            "Authorization": f"Bearer {token}",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            payload = json.load(response)
    except urllib.error.HTTPError as error:
        if error.code == 401:
            meaning = "token invalid or unauthorized"
        elif error.code == 404:
            meaning = "repository/path or release not found"
        else:
            meaning = "request failed"
        return f"GitHub Release v{version} check failed: GET {url} -> HTTP {error.code} ({meaning})", False
    except urllib.error.URLError as error:
        return f"GitHub Release v{version} check failed: GET {url} -> {error.reason}", False
    if payload.get("tag_name") != f"v{version}":
        return f"GitHub Release returned tag {payload.get('tag_name')!r}, expected v{version}", False
    body = payload.get("body") or ""
    if not isinstance(body, str) or len(body) <= MIN_RELEASE_BODY:
        return f"GitHub Release v{version} body is too short: {len(body)} chars (need > {MIN_RELEASE_BODY})", False
    print(f"PASS GitHub Release v{version} body length {len(body)} (> {MIN_RELEASE_BODY})")
    return None, False


def check_registry(version: str) -> str | None:
    result = run_command(["moon", "view", MOONCAKES_REPO])
    if result.returncode != 0:
        detail = (result.stderr or result.stdout).strip()
        return f"moon view {MOONCAKES_REPO} failed (exit {result.returncode}): {detail}"
    latest = None
    for line in result.stdout.splitlines():
        if line.startswith("Latest:"):
            latest = line.split(":", 1)[1].strip()
    if latest is None:
        return "moon view output has no Latest line"
    if latest != version:
        return f"registry Latest is {latest}, expected {version}"
    print(f"PASS registry Latest {latest}")
    return None


def main() -> int:
    version = read_version()
    check_metadata(version)
    failures: list[str] = []
    skipped_release = False

    tag_error = check_tag(version)
    if tag_error:
        print(f"FAIL {tag_error}")
        failures.append(tag_error)

    release_error, skipped_release = check_github_release(version)
    if release_error:
        print(f"FAIL {release_error}")
        failures.append(release_error)

    registry_error = check_registry(version)
    if registry_error:
        print(f"FAIL {registry_error}")
        failures.append(registry_error)

    print(f"release metadata synchronized at {version}")
    if failures:
        print(f"release check failed at {version}: {len(failures)} check(s) failed")
        return 1
    if skipped_release:
        print(f"release check passed at {version}: tag / registry consistent; GitHub Release skipped (no-token)")
    else:
        print(f"release check passed at {version}: tag / GitHub Release / registry consistent")
    return 0


if __name__ == "__main__":
    sys.exit(main())
