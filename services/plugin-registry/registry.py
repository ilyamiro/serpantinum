import json
import os
import re
import subprocess
import sys
import tempfile
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import quote

ROOT = Path(__file__).resolve().parent
REGISTRY = ROOT / "registry.json"
CORE = os.environ.get("SERPANTINUM_CORE", str(ROOT / ".core" / "core"))
REPO = r"[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})/[A-Za-z0-9._-]{1,100}"
COMMIT = r"[0-9a-f]{40}"
PLUGIN_ID = r"[a-z0-9-]+(?:\.[a-z0-9-]+)+"
MARKER = "<!-- serpantinum-plugin-check -->"
TEXT_LIMIT = 1024 * 1024
MAX_PER_RULE = 12

CODE = {".qml", ".js", ".mjs", ".py", ".sh", ".bash", ".lua", ".pl", ".rb", ".fish", ".zsh", ".frag", ".vert"}
MEDIA = {".png", ".jpg", ".jpeg", ".webp", ".svg", ".gif", ".ttf", ".otf", ".woff", ".woff2", ".wav", ".ogg", ".mp3", ".opus", ".qsb", ".mp4", ".webm"}

RULES = [
    ("Runs programs", "exec", r"\bplugin\.exec\s*\(|\bexecDetached\b|(?<![A-Za-z.])Process\s*\{|\bsubprocess\b|\bos\.system\b"),
    ("Uses the internet", "network", r"\bplugin\.fetch\s*\(|\bXMLHttpRequest\b|\bWebSocket\b|(?<![A-Za-z.])Socket\s*\{|\bcurl\b|\bwget\b|\burllib\b|\brequests\."),
    ("Calls the shell's commands", "ipc", r"\bplugin\.ipcCall\s*\("),
    ("Reads or writes files", None, r"(?<![A-Za-z.])FileView\s*\{|\bsetText\s*\(|\bopen\s*\("),
    ("Goes around the plugin API", None, r"^\s*import\s+(?:qs(?!\.sdk\b)[\w.]*|Quickshell[\w.]*|\"\.\./\.\.)"),
    ("Builds code while running", None, r"\beval\s*\(|\bnew\s+Function\b|\bFunction\s*\(|\bcreateQmlObject\b|\batob\s*\(|\bbase64\b|\\x[0-9a-fA-F]{2}\\x[0-9a-fA-F]{2}|\bfromCharCode\b"),
    ("Loads code from elsewhere", None, r"(?:source|createComponent|setSource)\b.{0,40}[\"']https?:|\bimport\s+[\"']https?:"),
    ("Touches private data", None, r"\.ssh\b|\.gnupg\b|\.mozilla\b|\bcookies?\b|keyring|keepass|\bpasswd\b|password|\btoken\b|\.netrc|\.aws\b|wallet|id_rsa|id_ed25519|/etc/shadow"),
    ("Changes the system", None, r"\bsudo\b|\bpkexec\b|\bdoas\b|\bsystemctl\b|\bcrontab\b|autostart|\.bashrc|\.zshrc|\.profile\b|\brm\s+-[a-z]*[rf]|\bchmod\b"),
]


class Refused(Exception):
    pass


def gh(*args, data=None):
    result = subprocess.run(["gh", *args], input=data, capture_output=True, text=True)
    if result.returncode != 0:
        raise Refused("GitHub request failed: " + result.stderr.strip())
    return result.stdout


def code(text):
    clean = "".join(c if c.isprintable() else "\N{REPLACEMENT CHARACTER}" for c in str(text))
    return "`" + clean.replace("`", "'")[:160] + "`"


def load():
    return json.loads(REGISTRY.read_text())


def save(registry):
    registry["plugins"].sort(key=lambda p: p["id"])
    REGISTRY.write_text(json.dumps(registry, indent=2, ensure_ascii=False) + "\n")


def inspect(repo, commit, work):
    target = repo + ("@" + commit if commit else "")
    staging = Path(work) / "staging"
    empty = Path(work) / "empty.json"
    empty.write_text('{"schema": 1, "plugins": [], "revoked": []}')
    dirs = []
    for name in ("plugins-dir", "staging-dir", "data-dir", "cache-dir", "registry-cache"):
        dirs += [f"--{name}", str(staging if name == "staging-dir" else Path(work) / name)]
    result = subprocess.run(
        [CORE, "plugins", "inspect", target, "--registry", str(empty), "--lock", str(Path(work) / "lock.json"), *dirs],
        capture_output=True, text=True, timeout=300, env={"PATH": os.environ["PATH"], "HOME": str(work)},
    )
    if result.returncode != 0:
        raise Refused(f"{code(target)} could not be read: {code(result.stderr.strip())}")
    report = json.loads(result.stdout)
    trees = [p.parent for p in staging.glob("**/serpantinum-plugin.json") if len(p.relative_to(staging).parts) <= 3]
    if not trees:
        raise Refused("There is no `serpantinum-plugin.json` at the root of the repository.")
    return report, min(trees, key=lambda p: len(p.parts))


def scan(tree):
    found, unreadable, urls = {}, [], set()
    for path in sorted(p for p in tree.rglob("*") if p.is_file() or p.is_symlink()):
        name = str(path.relative_to(tree))
        if path.is_symlink():
            unreadable.append((name, "link"))
            continue
        suffix = path.suffix.lower()
        raw = path.read_bytes()
        if raw[:4] == b"\x7fELF" or raw[:2] == b"MZ":
            unreadable.append((name, "compiled program"))
            continue
        try:
            text = raw[:TEXT_LIMIT].decode("utf-8")
        except UnicodeDecodeError:
            if suffix not in MEDIA:
                unreadable.append((name, "not text"))
            continue
        if suffix in MEDIA and suffix != ".svg":
            unreadable.append((name, "text inside a media file"))
        if len(raw) > TEXT_LIMIT:
            unreadable.append((name, "over 1 MB, only the start was scanned"))
        if suffix not in CODE and not raw.startswith(b"#!"):
            continue
        for number, line in enumerate(text.splitlines(), 1):
            urls.update(re.findall(r"https?://[^\s\"'`<>)\\]+", line))
            if len(line) > 1000:
                found.setdefault("Hard to read", []).append((name, number, "very long line"))
            if re.search("[\u200b-\u200f\u202a-\u202e\u2060-\u2069]", line):
                found.setdefault("Hard to read", []).append((name, number, "invisible characters"))
            for title, _, pattern in RULES:
                if re.search(pattern, line, re.IGNORECASE if title in ("Touches private data", "Changes the system") else 0):
                    found.setdefault(title, []).append((name, number, line.strip()))
    return found, unreadable, sorted(urls)


def entry_for(report, tree, repo, previous):
    manifest = report["manifest"]
    commit = report["commit"]
    catalogue = {}
    if isinstance(manifest.get("i18n"), str):
        catalogue = json.loads((tree / manifest["i18n"] / "en.json").read_text())

    def text(value):
        if isinstance(value, str) and value.startswith("@"):
            node = catalogue.get(value[1:])
            for part in [] if isinstance(node, str) else value[1:].split("."):
                node = (catalogue if node is None else node).get(part, {})
            return node if isinstance(node, str) else value[1:]
        return value

    now = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    entry = {"id": manifest["id"], "repo": repo, "commit": commit, "version": manifest["version"], "name": text(manifest["name"])}
    for key in ("description", "authors", "icon", "tags", "permissions", "api", "serpantinum", "homepage", "license"):
        if manifest.get(key):
            entry[key] = text(manifest[key])
    entry["contributes"] = sorted(manifest.get("contributes") or {})
    for name in ("screenshot.png", "screenshot.jpg", "screenshot.webp"):
        if (tree / name).is_file():
            entry["screenshot"] = f"https://raw.githubusercontent.com/{repo}/{commit}/{name}"
            break
    entry["addedAt"] = previous["addedAt"] if previous else now
    entry["approvedAt"] = now
    return entry


def problems(report, registry, repo):
    out = [f"{code(e.get('field', 'manifest'))}: {code(e.get('message', e))}" for e in report["validation"].get("errors", [])]
    if out:
        return out
    plugin = report["manifest"]["id"]
    for entry in registry["plugins"]:
        if entry["id"] == plugin and entry["repo"].lower() != repo.lower():
            out.append(f"The id {code(plugin)} already belongs to {code(entry['repo'])}.")
    for item in registry["revoked"]:
        if item["id"] == plugin and item.get("commit") in (None, report["commit"]):
            out.append(f"{code(plugin)} was revoked: {code(item.get('reason', ''))}")
    return out


def render(report, tree, registry, repo, author):
    commit = report["commit"]
    base = f"https://github.com/{repo}/blob/{commit}/"
    lines = [MARKER]
    bad = problems(report, registry, repo)
    if bad:
        return "\n".join(lines + ["**This needs a fix before it can be reviewed.** Push the fix, then edit this issue to check it again.", ""] + [f"- {p}" for p in bad])

    manifest = report["manifest"]
    previous = next((p for p in registry["plugins"] if p["id"] == manifest["id"]), None)
    found, unreadable, urls = scan(tree)
    declared = [p for p in manifest.get("permissions") or [] if isinstance(p, str)]
    lines += [
        f"**The manifest is valid.** Waiting for the review of {code(manifest['id'])} {code(manifest['version'])} at [{commit[:12]}](https://github.com/{repo}/tree/{commit}).",
        "",
        f"- Permissions: {', '.join(code(p) for p in declared) or 'none'}",
        f"- Adds: {', '.join(code(c) for c in sorted(manifest.get('contributes') or {})) or 'nothing'}",
    ]
    if previous:
        lines.append(f"- Listed now: {code(previous['version'])}. [What changed](https://github.com/{repo}/compare/{previous['commit']}...{commit})")
        if previous["version"] == manifest["version"]:
            lines.append("- The version was not raised.")
        gained = [p for p in declared if p not in previous.get("permissions", [])]
        if gained:
            lines.append(f"- **New permissions:** {', '.join(code(p) for p in gained)}")
    if author.lower() != repo.split("/")[0].lower():
        lines.append("- The person who opened this issue is not the owner of the repository.")
    if not any((tree / f"screenshot.{ext}").is_file() for ext in ("png", "jpg", "webp")):
        lines.append("- There is no `screenshot.png` at the root.")
    for title, permission, _ in RULES:
        if permission and title in found and permission not in declared:
            lines.append(f"- **{title}, but does not ask for** {code(permission)}.")

    lines += ["", "<details><summary>What to look at</summary>", ""]
    for name, reason in unreadable:
        lines.append(f"- {code(name)}: {reason}")
    if urls:
        lines += ["- Addresses in the code: " + ", ".join(code(u) for u in urls[:40])]
    for title in [r[0] for r in RULES] + ["Hard to read"]:
        hits = found.get(title, [])
        if not hits:
            continue
        lines += ["", f"**{title}** ({len(hits)})", ""]
        for name, number, line in hits[:MAX_PER_RULE]:
            where = base + "/".join(quote(part, safe='') for part in name.split("/"))
            lines.append(f"- [line {number}]({where}#L{number}) of {code(name)}: {code(line)}")
        if len(hits) > MAX_PER_RULE:
            lines.append(f"- and {len(hits) - MAX_PER_RULE} more")
    lines += [
        "", "This scan only points at places to read. It cannot tell whether a plugin is safe.", "", "</details>", "",
        "To list exactly this commit, the maintainer replies:", "", "```", f"/approve {repo}@{commit}", "```",
    ]
    text = "\n".join(lines)
    return text if len(text) < 60000 else text[:text.rfind("\n", 0, 58000)] + f"\n\n</details>\n\n```\n/approve {repo}@{commit}\n```"


def field(body, title):
    match = re.search(rf"^### {re.escape(title)}[ \t]*\r?\n\s*(.*?)\s*(?=^### |\Z)", body, re.MULTILINE | re.DOTALL)
    value = match.group(1).strip() if match else ""
    return "" if value == "_No response_" else value


def submission(body):
    repo = field(body, "Repository")
    repo = re.sub(r"^https://github\.com/", "", repo).removesuffix("/").removesuffix(".git")
    if not re.fullmatch(REPO, repo):
        raise Refused("The repository must be a public GitHub repository, written as `owner/repo`.")
    commit = field(body, "Commit")
    if commit and not re.fullmatch(COMMIT, commit):
        raise Refused("The commit must be the full 40-character hash, or empty.")
    return repo, commit


def post(slug, number, body):
    comments = json.loads(gh("api", f"repos/{slug}/issues/{number}/comments?per_page=100"))
    mine = next((c for c in comments if c["user"]["login"] == "github-actions[bot]" and c["body"].startswith(MARKER)), None)
    data = json.dumps({"body": body})
    if mine:
        gh("api", "-X", "DELETE", f"repos/{slug}/issues/comments/{mine['id']}")
    gh("api", "-X", "POST", f"repos/{slug}/issues/{number}/comments", "--input", "-", data=data)


def check(event):
    issue = event["issue"]
    slug = event["repository"]["full_name"]
    try:
        repo, commit = submission(issue["body"] or "")
        with tempfile.TemporaryDirectory() as work:
            report, tree = inspect(repo, commit, work)
            body = render(report, tree, load(), repo, issue["user"]["login"])
    except Refused as e:
        body = f"{MARKER}\n**This could not be checked.** {e}\n\nEdit the issue to try again."
    post(slug, issue["number"], body)


def approve(registry, argument):
    match = re.fullmatch(rf"({REPO})@({COMMIT})", argument)
    if not match:
        raise Refused("Use `/approve owner/repo@<full commit>`.")
    repo, commit = match.groups()
    with tempfile.TemporaryDirectory() as work:
        report, tree = inspect(repo, commit, work)
        if report["commit"] != commit:
            raise Refused("The repository returned another commit.")
        bad = problems(report, registry, repo)
        if bad:
            raise Refused("It cannot be listed:\n\n" + "\n".join(f"- {p}" for p in bad))
        previous = next((p for p in registry["plugins"] if p["id"] == report["manifest"]["id"]), None)
        entry = entry_for(report, tree, repo, previous)
    registry["plugins"] = [p for p in registry["plugins"] if p["id"] != entry["id"]] + [entry]
    verb = "update" if previous else "add"
    return f"{verb} {entry['id']} {entry['version']}", f"{code(entry['id'])} {code(entry['version'])} is in the marketplace, at `{commit}`."


def revoke(registry, argument):
    match = re.fullmatch(rf"({PLUGIN_ID})(?:@({COMMIT}))?\s+(\S.*)", argument)
    if not match:
        raise Refused("Use `/revoke <id> <reason>` or `/revoke <id>@<full commit> <reason>`.")
    plugin, commit, reason = match.groups()
    registry["plugins"] = [p for p in registry["plugins"] if p["id"] != plugin or (commit and p["commit"] != commit)]
    now = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    registry["revoked"].append({"id": plugin, "commit": commit, "reason": reason, "at": now})
    return f"revoke {plugin}", f"{code(plugin)} is revoked. It stops loading for everyone who has it once their shell refreshes the marketplace."


def push(message):
    def git(*args):
        subprocess.run(["git", *args], check=True, cwd=ROOT)
    git("config", "user.name", "github-actions[bot]")
    git("config", "user.email", "41898282+github-actions[bot]@users.noreply.github.com")
    git("add", "registry.json")
    git("commit", "-m", message)
    git("push")


def command(event):
    slug = event["repository"]["full_name"]
    number = event["issue"]["number"]
    if event["comment"]["user"]["login"] != event["repository"]["owner"]["login"]:
        return
    name, _, argument = event["comment"]["body"].strip().splitlines()[0].partition(" ")
    actions = {"/approve": approve, "/revoke": revoke}
    if name not in actions:
        return
    try:
        registry = load()
        message, reply = actions[name](registry, argument.strip())
        save(registry)
        push(message)
    except Refused as e:
        gh("api", "-X", "POST", f"repos/{slug}/issues/{number}/comments", "--input", "-", data=json.dumps({"body": str(e)}))
        return
    gh("api", "-X", "POST", f"repos/{slug}/issues/{number}/comments", "--input", "-", data=json.dumps({"body": reply}))
    gh("api", "-X", "PATCH", f"repos/{slug}/issues/{number}", "-f", "state=closed")


def main():
    if len(sys.argv) == 3 and sys.argv[1] == "preview":
        repo, _, commit = sys.argv[2].partition("@")
        with tempfile.TemporaryDirectory() as work:
            report, tree = inspect(repo, commit, work)
            print(render(report, tree, load(), repo, repo.split("/")[0]))
        return
    if len(sys.argv) != 2 or sys.argv[1] not in ("check", "command"):
        sys.exit("usage: registry.py check | command | preview owner/repo[@commit]")
    event = json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_text())
    (check if sys.argv[1] == "check" else command)(event)


if __name__ == "__main__":
    main()
