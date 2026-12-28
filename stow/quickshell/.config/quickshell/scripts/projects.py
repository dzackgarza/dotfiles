"""Fetch recent repositories and their issue counts in one request."""
import json
import subprocess
from datetime import datetime, timedelta, timezone
from pathlib import Path

from vault_progress import empty_result, resolve_vault_path, summarize

ROOT = Path(__file__).resolve().parents[1]


def checkout(name, entry):
    path = entry.get("checkout") if isinstance(entry, dict) else entry
    home = Path.home()
    short = name.split("/")[-1]
    candidates = [home / short, home / "gitclones" / short]
    if path and path != "None":
        candidates.insert(0, Path(path).expanduser())
    return next((str(p) for p in candidates if p.is_absolute() and p.is_dir()), "")


def projects():
    mapping = json.loads((ROOT / "repo-map.json").read_text())
    result = subprocess.run(
        ["gh", "repo", "list", "dzackgarza", "--limit", "200",
         "--json", "nameWithOwner,pushedAt,issues"],
        text=True, check=True, stdout=subprocess.PIPE, timeout=30)
    cutoff = datetime.now(timezone.utc) - timedelta(days=14)
    for repo in sorted(json.loads(result.stdout), key=lambda r: r["pushedAt"] or "", reverse=True):
        if not repo["pushedAt"] or datetime.fromisoformat(repo["pushedAt"]) < cutoff:
            continue
        name = repo["nameWithOwner"]
        vault = resolve_vault_path(name)
        plan = summarize(vault) if vault else empty_result()
        yield dict(name=name, checkout=checkout(name, mapping.get(name)),
                   issues=repo["issues"]["totalCount"], **plan)


if __name__ == "__main__":
    print(json.dumps(list(projects())))
