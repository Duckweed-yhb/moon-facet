"""Keep package version, changelog, and install snippets synchronized."""

from pathlib import Path
import re


ROOT = Path(__file__).resolve().parents[1]
module = (ROOT / "moon.mod").read_text(encoding="utf-8")
match = re.search(r'^version\s*=\s*"([^"]+)"', module, re.MULTILINE)
if not match:
    raise SystemExit("moon.mod has no version")
version = match.group(1)

expected = {
    ROOT / "CHANGELOG.md": f"## [{version}]",
    ROOT / "README.md": f"moon add Duckweed/moon-facet@{version}",
    ROOT / "README_EN.md": f"moon add Duckweed/moon-facet@{version}",
}
for path, needle in expected.items():
    text = path.read_text(encoding="utf-8")
    if needle not in text:
        raise SystemExit(f"{path.name} is not synchronized with version {version}")

print(f"release metadata synchronized at {version}")
