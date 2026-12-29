"""Serve the Repos tab from independent GitHub and local plan snapshots."""
import argparse
import json
import os
import subprocess
import time
from datetime import datetime, timedelta, timezone
from pathlib import Path
from tempfile import NamedTemporaryFile

ROOT = Path(__file__).resolve().parents[1]
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "quickshell/repos"
GITHUB_TTL = 15 * 60
PLANS_TTL = 2 * 60
RETRY = 60


def read_cache(path):
    try:
        data = json.loads(path.read_text())
        if (isinstance(data, dict) and isinstance(data.get("items"), dict)
                and isinstance(data.get("updated"), (float, int))
                and 0 < data["updated"] <= time.time()):
            return data
    except (OSError, ValueError):
        pass
    return {"items": {}, "updated": 0}


def save_cache(path, data):
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    tmp = NamedTemporaryFile("w", dir=path.parent, delete=False)
    try:
        with tmp:
            json.dump(data, tmp)
        os.replace(tmp.name, path)
    except OSError:
        Path(tmp.name).unlink(missing_ok=True)
        raise


def checkout(name, entry):
    path = entry.get("checkout") if isinstance(entry, dict) else entry
    home = Path.home()
    short = name.split("/")[-1]
    candidates = [home / short, home / "gitclones" / short]
    if path and path != "None":
        candidates.insert(0, Path(path).expanduser())
    return next((str(p) for p in candidates if p.is_absolute() and p.is_dir()), "")


def github():
    result = subprocess.run(
        ["gh", "repo", "list", "dzackgarza", "--limit", "200",
         "--json", "nameWithOwner,pushedAt,issues"],
        text=True, check=True, stdout=subprocess.PIPE, timeout=30)
    recent = {}
    cutoff = datetime.now(timezone.utc) - timedelta(days=14)
    repositories = json.loads(result.stdout)
    if not isinstance(repositories, list):
        raise ValueError("Invalid GitHub repository list")
    for repo in sorted(repositories, key=lambda r: r["pushedAt"] or "", reverse=True):
        if not repo["pushedAt"] or datetime.fromisoformat(repo["pushedAt"]) < cutoff:
            continue
        recent[repo["nameWithOwner"]] = repo["issues"]["totalCount"]
    return recent


def local_plans(names):
    from vault_progress import empty_result, resolve_vault_path, summarize, vault_base

    if not Path(vault_base).is_dir():
        raise OSError("Plan vault unavailable")
    mapping = json.loads((ROOT / "repo-map.json").read_text())
    rows = {}
    for name in names:
        vault = resolve_vault_path(name)
        plan = summarize(vault) if vault else empty_result()
        rows[name] = dict(checkout=checkout(name, mapping.get(name)), **plan)
    return rows


def snapshots(force=False):
    remote_path, local_path = CACHE / "github.json", CACHE / "plans.json"
    remote, local = read_cache(remote_path), read_cache(local_path)
    previous = remote
    errors = []

    def snapshot():
        rows = [dict(name=name, issues=count, **local["items"][name])
                for name, count in remote["items"].items() if name in local["items"]]
        due = min(remote["updated"] + GITHUB_TTL, local["updated"] + PLANS_TTL)
        return dict(rows=rows, updated=remote["updated"], error=" ".join(errors),
                    nextCheck=time.time() + RETRY if errors else due)

    if remote["updated"] and local["updated"]:
        saved = snapshot()
        yield saved
        if not force and saved["nextCheck"] > time.time() and len(saved["rows"]) == len(remote["items"]):
            return

    if force or time.time() >= remote["updated"] + GITHUB_TTL:
        try:
            remote = dict(items=github(), updated=time.time())
        except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError):
            errors.append("GitHub refresh failed.")
            if not remote["updated"]:
                yield snapshot()
                return

    if (force or time.time() >= local["updated"] + PLANS_TTL
            or remote["items"].keys() != local["items"].keys()):
        try:
            plans = local_plans(remote["items"])
        except (OSError, ValueError, TypeError, KeyError):
            errors.append("Local plan refresh failed.")
            if remote["items"].keys() != local["items"].keys():
                remote = previous
        else:
            local = dict(items=plans, updated=time.time())
            try:
                save_cache(local_path, local)
            except OSError:
                errors.append("Could not save local plans.")
    if remote is not previous:
        try:
            save_cache(remote_path, remote)
        except OSError:
            errors.append("Could not save GitHub data.")
    yield snapshot()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--refresh", action="store_true")
    parser.add_argument("--stream", action="store_true")
    args = parser.parse_args()
    for result in snapshots(args.refresh):
        if args.stream:
            print(json.dumps(result), flush=True)
    if not args.stream:
        if result["error"] and not result["updated"]:
            parser.error(result["error"])
        print(json.dumps(result["rows"]))
