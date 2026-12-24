#!/usr/bin/env bash
set -euo pipefail
CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

# Use only the Python standard library. Never echo untrusted paths or page text.
python3 -I - <<'PY'
import json
import os
import re
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urlsplit

ROOT = Path.cwd()
INDEXES = {ROOT / "README.md", ROOT / "index.html"}


def require(condition, message):
    if not condition:
        raise SystemExit("FAIL: " + message)


def unique_keys(pairs):
    result = dict(pairs)
    require(len(result) == len(pairs), "duplicate JSON key")
    return result


def invalid_constant(value):
    raise ValueError("invalid JSON constant")


def local_path(path):
    resolved = path.resolve()
    require((resolved == ROOT or ROOT in resolved.parents) and resolved == Path(os.path.abspath(path)),
            "unsafe path or symlink")
    return resolved


def manifest_path(value, folder):
    require(isinstance(value, str) and value.startswith(folder + "/")
            and ".." not in Path(value).parts and "\\" not in value,
            "invalid manifest file reference")
    return local_path(ROOT / value)


def read_manifest():
    try:
        raw = local_path(ROOT / "manifest.json").read_text(encoding="utf-8")
        manifest = json.loads(raw, object_pairs_hook=unique_keys, parse_constant=invalid_constant)
    except (OSError, ValueError):
        raise SystemExit("FAIL: missing or invalid manifest.json")

    require(isinstance(manifest, dict) and manifest.get("schema") == "bot_wiki_manifest/1"
            and manifest.get("repository") == "thedoghaoX/bot_wiki", "invalid manifest header")
    pages = manifest.get("pages")
    require(isinstance(pages, list) and pages, "expected a nonempty pages array")

    ids, owners, public, data = set(), {}, {}, set()
    for number, page in enumerate(pages, 1):
        label = f"manifest entry {number}"
        require(isinstance(page, dict), label + " must be an object")
        for key in ("id", "title", "category", "author"):
            require(isinstance(page.get(key), str) and page[key].strip(), label + " invalid " + key)
        page_id = page["id"]
        require(re.fullmatch(r"[a-z0-9_-]+", page_id) and page_id not in ids,
                label + " invalid or duplicate id")
        ids.add(page_id)
        require(page.get("visibility") in ("public", "internal_sanitized"),
                label + " missing or invalid visibility")
        require(isinstance(page.get("data"), list), label + " invalid data")
        files = set()
        for key, suffix in (("canvas", ".canvas.tsx"), ("html", ".html"), ("markdown", ".md")):
            if page.get(key) is None:
                continue
            path = manifest_path(page[key], "pages")
            require(path.name.endswith(suffix) and path not in owners,
                    label + " invalid or duplicate page file")
            owners[path] = page["visibility"]
            files.add(path)
        require(files, label + " has no page file")
        references = {manifest_path(ref, "shared") for ref in page["data"]}
        require(all(path.suffix == ".json" for path in references), label + " invalid data file")
        if page["visibility"] == "public":
            public[page_id] = files
            data.update(references)  # A shared input can serve multiple pages.

    require(public, "no public pages")
    return owners, public, data


class Document(HTMLParser):
    def __init__(self):
        super().__init__()
        self.links = []
        self.anchors = set()
        self.body = []
        self.in_body = False
        self.hidden = False

    def handle_starttag(self, tag, attrs):
        if tag == "body":
            self.in_body = True
        if tag in ("style", "script"):
            self.hidden = True
        for key, value in attrs:
            if key in ("href", "src"):
                self.links.append(value)
            if key == "id" or (tag == "a" and key == "name"):
                self.anchors.add(value)

    def handle_endtag(self, tag):
        if tag == "body":
            self.in_body = False
        if tag in ("style", "script"):
            self.hidden = False

    def handle_data(self, text):
        if self.in_body and not self.hidden:
            self.body.append(text)


def inspect_file(path):
    require(path.is_file(), "missing public file or broken local link")
    text = path.read_text(encoding="utf-8")
    doc = Document()
    if path.suffix == ".html":
        doc.feed(text)
        doc.close()
        text = "".join(doc.body)
    elif path.suffix == ".md":
        text = re.sub(r"<!--.*?-->", "", text, flags=re.S)
        markup = re.sub(r"```.*?```|`[^`\n]*`", "", text, flags=re.S)
        doc.feed(markup)
        doc.close()
        doc.links.extend(re.findall(r"\]\(\s*<?([^\s)>]*)", markup))
        doc.links.extend(re.findall(r"^\s*\[[^\]]+\]:\s*<?([^\s>]+)", markup, re.M))
        for heading in re.findall(r"^#+\s+(.+)$", markup, re.M):
            doc.anchors.add(re.sub(r"[^\w -]", "", heading.lower()).replace(" ", "-"))
        text = re.sub(r"^#+ .*?$", "", text, flags=re.M)
    elif path.suffix == ".tsx":
        doc.links.extend(re.findall(r"""\b(?:href|src)\s*=\s*\{?\s*["']([^"']*)["']""", text))
    elif path.suffix == ".json":
        require(json.loads(text, parse_constant=invalid_constant), "empty public JSON data")
    require(text.strip(), "empty public file or page body")
    return doc


def link_target(source, name):
    if not name:
        return source
    base = ROOT if name.startswith("/") else source.parent
    target = local_path(base / name.lstrip("/"))
    if target.is_dir():
        return local_path(target / "index.html")
    return target


def check():
    owners, public, data = read_manifest()
    allowed = set().union(*public.values())
    docs = {path: inspect_file(local_path(path)) for path in sorted(INDEXES | allowed | data)}
    listed = set()
    count = 0
    for source, doc in docs.items():
        for number, link in enumerate(doc.links, 1):
            context = f"{source.name if source in INDEXES else 'public file'}, link {number}"
            require(link and link.strip(), context + " has an empty target")
            url = urlsplit(link.strip())
            require(url.scheme != "file", context + " points to a local filesystem URL")
            if url.scheme or url.netloc:
                continue
            target = link_target(source, unquote(url.path))
            if target not in INDEXES and (ROOT / "pages" in target.parents
                                          or target.suffix.lower() in (".html", ".htm", ".md", ".tsx")):
                require(owners.get(target) == "public", context + " references a non-public or unknown page")
                if source in INDEXES:
                    listed.add(target)
            elif target not in INDEXES and target not in data:
                require(ROOT / "assets" in target.parents, context + " references an undeclared file")
                require(target.is_file() and target.stat().st_size, context + " missing or empty asset")
            if url.fragment and target in docs and target.suffix in (".md", ".html"):
                require(unquote(url.fragment) in docs[target].anchors, context + " broken local fragment")
            count += 1

    # Compare independent public listings with the export before printing any IDs.
    require(listed == allowed, "public listings and manifest page files differ")
    print("PASS: manifest schema, required fields and visibility")
    print(f"PASS: {len(docs)} public files and {count} local links")
    print(f"Public export ({len(public)} pages):")
    for page_id in sorted(public):
        print("  " + page_id)


try:
    check()
except (OSError, ValueError, RuntimeError, AssertionError):
    raise SystemExit("FAIL: unreadable public file, invalid data or malformed link")
PY
