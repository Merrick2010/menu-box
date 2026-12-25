#!/usr/bin/env python3
"""重新生成 docs/assets/search-index.js。

手册是静态 HTML，直接用浏览器打开 file:// 时无法 fetch 本地 JSON，
所以把检索用的数据写成一段普通脚本，由 <script> 加载。

改完 docs/ 下的 HTML 后，在项目任意位置执行（只需要 Python 3，标准库）：

    python docs/assets/tools/build_search_index.py

打开手册本身不需要运行这个脚本，也不需要 Python。
"""
from __future__ import annotations

import json
import re
import sys
from html.parser import HTMLParser
from pathlib import Path

DOCS_ROOT = Path(__file__).resolve().parents[2]
OUTPUT = DOCS_ROOT / "assets" / "search-index.js"

# 与侧栏一致的阅读顺序；没列在这里的 manual/*.html 会按文件名排在最后。
MANUAL_ORDER = [
    "install", "concepts", "getting-started", "sessions", "actions", "input",
    "navigation", "window-navigation", "skins", "views", "native",
    "editor-preview", "submenus", "persistent", "examples", "troubleshooting", "api",
    "classes",
]

WHITESPACE = re.compile(r"\s+")
CHAPTER_SUFFIX = re.compile(r"\s*·\s*第\s*\d+\s*章\s*$")
SKIP_TAGS = {"script", "style", "button", "noscript", "nav", "template", "svg"}


def clean(text: str) -> str:
    return WHITESPACE.sub(" ", text).strip()


class SectionParser(HTMLParser):
    """把 <main> 里（页眉与翻页条之外）的 h2/h3 切成检索条目。"""

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.entries: list[dict] = []
        self._heading_tag: str | None = None
        self._entry_open = False
        self._heading_attrs: dict = {}
        self._heading_text: list[str] = []
        self._text: list[str] = []
        self._skip_depth = 0
        self._current_anchor: str | None = None
        self._last_h2_anchor: str = ""

    # ---- 小工具 ----
    @staticmethod
    def _has_class(attrs: dict, name: str) -> bool:
        return name in (attrs.get("class") or "").split()

    def _finish(self) -> None:
        if not self._entry_open:
            return
        self._entry_open = False
        text = clean("".join(self._text))
        heading = clean("".join(self._heading_text))
        if heading or text:
            self.entries.append({"h": heading, "a": self._current_anchor or "", "t": text})

    # ---- HTMLParser 回调 ----
    def handle_starttag(self, tag, attrs_list):
        attrs = {k: (v or "") for k, v in attrs_list}
        if tag in SKIP_TAGS or self._has_class(attrs, "pager"):
            self._skip_depth += 1
            return
        if self._skip_depth:
            if tag not in {"br", "img", "hr", "meta", "link", "input", "wbr"}:
                self._skip_depth += 1
            return
        if self._has_class(attrs, "api-kind"):
            self._skip_depth += 1
            return
        if tag in ("h2", "h3") and self._heading_tag is None:
            self._finish()
            self._heading_tag = tag
            self._entry_open = True
            self._heading_attrs = attrs
            self._heading_text = []
            self._text = []
            anchor = attrs.get("id", "")
            if tag == "h2":
                self._last_h2_anchor = anchor
                self._current_anchor = anchor or None
            else:
                self._current_anchor = anchor or self._last_h2_anchor or None
            return
        if tag in ("td", "th", "li", "p", "pre", "figcaption", "dt", "dd", "br", "h4"):
            self._text.append(" ")
        elif tag == "code":
            self._text.append(" ")

    def handle_startendtag(self, tag, attrs_list):
        if self._heading_tag is not None and self._skip_depth == 0 and tag in ("br", "img"):
            self._text.append(" ")

    def handle_endtag(self, tag):
        if self._skip_depth:
            self._skip_depth -= 1
            return
        if self._heading_tag is not None:
            if tag == self._heading_tag:
                self._heading_tag = None
            elif tag in ("td", "th", "li", "p", "pre", "figcaption", "dt", "dd", "h4"):
                self._text.append(" ")
        elif tag in ("td", "th", "li", "p", "pre", "figcaption", "dt", "dd"):
            self._text.append(" ")

    def handle_data(self, data):
        if self._skip_depth:
            return
        if self._heading_tag is not None:
            self._heading_text.append(data)
        else:
            self._text.append(data)

    def close(self):
        super().close()
        # 关闭最后一个仍未结束的标题
        if self._heading_tag is not None:
            self._heading_tag = None
        self._finish()


def _first(pattern: str, text: str, flags: int = re.S) -> str:
    match = re.search(pattern, text, flags)
    if not match:
        return ""
    return clean(re.sub(r"<[^>]+>", " ", match.group(1)))


def parse_page(path: Path, rel_url: str, group: str) -> list[dict]:
    html = path.read_text(encoding="utf-8")
    title = _first(r"<h1[^>]*>(.*?)</h1>", html)
    lead = _first(r'<p class="lead">(.*?)</p>', html)
    eyebrow = _first(r'<p class="eyebrow">(.*?)</p>', html)
    group = group or CHAPTER_SUFFIX.sub("", eyebrow) or "手册"

    entries: list[dict] = []
    if lead:
        entries.append({"p": title, "g": group, "h": title, "t": lead, "u": rel_url})

    main = re.search(r'<main id="content">(.*?)</main>', html, re.S)
    body = main.group(1) if main else html
    # 丢开头的页眉（标题、导语已经单独收录）和末尾的翻页条
    body = re.sub(r"<header class=\"page-header\">.*?</header>", "", body, count=1, flags=re.S)
    body = re.sub(r"<nav class=\"pager\".*?</nav>", "", body, flags=re.S)

    parser = SectionParser()
    parser.feed(body)
    parser.close()
    seen: set[str] = set()
    for item in parser.entries:
        # 类页的「属性 N 项／方法 N 项」只是分组标题；成员本身已经逐项收录。
        if group == "类参考" and not item["t"].strip():
            continue
        heading = item["h"] or title
        anchor = item["a"]
        url = f"{rel_url}#{anchor}" if anchor else rel_url
        # 同名标题链接到同一处时只留内容更完整的一条，避免重复结果
        key = url + "\0" + heading
        if key in seen:
            continue
        seen.add(key)
        entries.append({
            "p": title,
            "g": group,
            "h": heading,
            "t": item["t"],
            "u": url,
        })
    return entries


def main() -> int:
    pages: list[tuple[str, str, str]] = [("index.html", "index.html", "首页")]
    available = {p.stem: p for p in (DOCS_ROOT / "manual").glob("*.html")}
    ordered = [name for name in MANUAL_ORDER if name in available]
    ordered += sorted(name for name in available if name not in MANUAL_ORDER)
    for name in ordered:
        pages.append((f"manual/{name}.html", f"manual/{name}.html", ""))
    for path in sorted((DOCS_ROOT / "classes").glob("*.html")):
        pages.append((f"classes/{path.name}", f"classes/{path.name}", "类参考"))

    entries: list[dict] = []
    for rel_path, rel_url, group in pages:
        path = DOCS_ROOT / rel_path
        if not path.exists():
            print(f"缺少页面：{rel_path}", file=sys.stderr)
            return 1
        page_entries = parse_page(path, rel_url, group)
        entries.extend(page_entries)
        print(f"{rel_path}: {len(page_entries)} 条")

    payload = json.dumps(entries, ensure_ascii=False, separators=(",", ":"))
    payload = payload.replace("\u2028", "\\u2028").replace("\u2029", "\\u2029")
    header = (
        "/* MenuBox 使用手册 · 站内搜索索引（由 assets/tools/build_search_index.py 生成，勿手改）\n"
        "   每项：p 页面标题，g 分组，h 标题，t 正文，u 相对 docs/ 的地址。 */\n"
    )
    OUTPUT.write_text(f"{header}window.MENUBOX_SEARCH_INDEX = {payload};\n", encoding="utf-8", newline="\n")
    size = OUTPUT.stat().st_size
    print(f"写入 {OUTPUT.relative_to(DOCS_ROOT)}：{len(entries)} 条，{size} 字节")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
