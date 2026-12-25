"""Validate the generated MenuBox manual without a browser or third-party packages.

Checks HTML structure, required document metadata, duplicate IDs, local links and
anchors, and every entry in the offline search index. Exits nonzero on errors.
Run from the repository root after rebuilding the manual and search index.
"""

from html.parser import HTMLParser
import json
from pathlib import Path
import re
import sys
from urllib.parse import unquote, urlsplit


if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")


ROOT = Path(__file__).resolve().parents[2]
VOID_ELEMENTS = {
    "area", "base", "br", "col", "embed", "hr", "img",
    "input", "link", "meta", "param", "source", "track", "wbr",
}
EXTERNAL_SCHEMES = ("https://", "http://", "mailto:", "data:", "javascript:")


class DocumentScanner(HTMLParser):
    """Collect element IDs and resource references while checking tag nesting."""

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.ids: list[str] = []
        self.references: list[tuple[str, str, int]] = []
        self.stack: list[str] = []
        self.errors: list[str] = []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        values = dict(attrs)
        if "id" in values and values["id"] is not None:
            self.ids.append(str(values["id"]))
        for key in ("href", "src"):
            url = values.get(key)
            if url is not None:
                self.references.append((key, url, self.getpos()[0]))
                if not url:
                    self.errors.append(f"empty {key} at line {self.getpos()[0]}")
        if tag not in VOID_ELEMENTS:
            self.stack.append(tag)

    def handle_startendtag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        self.handle_starttag(tag, attrs)
        if tag not in VOID_ELEMENTS:
            self.handle_endtag(tag)

    def handle_endtag(self, tag: str) -> None:
        if tag in VOID_ELEMENTS:
            return
        if self.stack and self.stack[-1] == tag:
            self.stack.pop()
            return
        self.errors.append(f"mismatched </{tag}> at {self.getpos()}; open tail {self.stack[-5:]}")
        if tag in self.stack:
            while self.stack and self.stack[-1] != tag:
                self.stack.pop()
            if self.stack:
                self.stack.pop()


def validate_documents(pages: dict[str, tuple[set[str], list[tuple[str, str, int]]]]) -> list[str]:
    """Return errors found in parsed pages."""
    errors: list[str] = []
    for relative, (_ids, references) in pages.items():
        base = (ROOT / relative).parent
        for key, url, line in references:
            if url.startswith(EXTERNAL_SCHEMES):
                continue
            parts = urlsplit(url)
            if not parts.path and not parts.fragment:
                continue
            target = base.joinpath(unquote(parts.path)).resolve() if parts.path else ROOT / relative
            if not target.exists():
                errors.append(f"{relative}:{line}: missing {key} target {url}")
                continue
            if not parts.fragment or target.suffix != ".html":
                continue
            try:
                target_rel = target.relative_to(ROOT).as_posix()
            except ValueError:
                errors.append(f"{relative}:{line}: target escapes docs: {url}")
                continue
            if target_rel in pages and unquote(parts.fragment) not in pages[target_rel][0]:
                errors.append(f"{relative}:{line}: missing anchor {url}")
    return errors


def validate_search_index(
    pages: dict[str, tuple[set[str], list[tuple[str, str, int]]]],
) -> tuple[int, list[str]]:
    """Return search entry count and any broken fields or destinations."""
    script = (ROOT / "assets/search-index.js").read_text(encoding="utf-8")
    entries = json.loads(script[script.index("["):script.rindex("]") + 1])
    errors: list[str] = []
    for index, entry in enumerate(entries):
        if set(entry) != {"p", "g", "h", "t", "u"}:
            errors.append(f"index {index}: wrong fields")
            continue
        if not entry["h"] or not entry["p"]:
            errors.append(f"index {index}: missing heading")
        if entry["g"] == "类参考" and not entry["t"]:
            errors.append(f"index {index}: empty class content {entry['u']}")
        parts = urlsplit(entry["u"])
        target = (ROOT / unquote(parts.path)).resolve()
        try:
            target_rel = target.relative_to(ROOT).as_posix()
        except ValueError:
            errors.append(f"index {index}: page escapes docs {entry['u']}")
            continue
        if not target.exists() or target_rel not in pages:
            errors.append(f"index {index}: missing page {entry['u']}")
        elif parts.fragment and unquote(parts.fragment) not in pages[target_rel][0]:
            errors.append(f"index {index}: bad anchor {entry['u']}")
    return len(entries), errors


def main() -> int:
    """Validate all HTML pages and the generated search index."""
    pages: dict[str, tuple[set[str], list[tuple[str, str, int]]]] = {}
    errors: list[str] = []
    for path in sorted(ROOT.rglob("*.html")):
        relative = path.relative_to(ROOT).as_posix()
        text = path.read_text(encoding="utf-8")
        scanner = DocumentScanner()
        scanner.feed(text)
        scanner.close()
        if scanner.stack:
            scanner.errors.append(f"unclosed elements {scanner.stack[-8:]}")
        duplicates = sorted({item for item in scanner.ids if scanner.ids.count(item) > 1})
        if duplicates:
            scanner.errors.append(f"duplicate ids {duplicates}")
        if not text.startswith("<!DOCTYPE html>"):
            scanner.errors.append("missing doctype")
        if 'lang="zh-CN"' not in text:
            scanner.errors.append("missing document language")
        if text.count("<main") != 1 or text.count("</main>") != 1:
            scanner.errors.append("document must contain exactly one main element")
        title = re.search(r"<title>(.*?)</title>", text, re.S)
        if not title or not title.group(1).strip():
            scanner.errors.append("missing document title")
        pages[relative] = (set(scanner.ids), scanner.references)
        errors.extend(f"{relative}: {error}" for error in scanner.errors)
    errors.extend(validate_documents(pages))
    count, index_errors = validate_search_index(pages)
    errors.extend(index_errors)
    links = sum(len(references) for _ids, references in pages.values())
    print(f"HTML pages {len(pages)}, local links/resources {links}, search entries {count}, errors {len(errors)}")
    for error in errors:
        print(" -", error)
    return int(bool(errors))


if __name__ == "__main__":
    raise SystemExit(main())
