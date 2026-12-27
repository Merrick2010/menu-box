#!/usr/bin/env python3
"""从插件 GDScript 文档注释生成 Godot 风格的类参考。

只使用 Python 3 标准库。源码里的 ``##`` 是唯一事实来源；生成结果会写到
``docs/classes/<类名小写>.html``。源码或类目录变化后，在仓库根目录执行：

    python docs/assets/tools/build_class_reference.py

生成器不会改写 GDScript。签名处理器只读取顶层公开声明，不会把函数体内的
局部变量或私有辅助方法当成公开 API。
"""
from __future__ import annotations

import html
import re
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any


DOCS = Path(__file__).resolve().parents[2]
ROOT = DOCS.parent
SOURCE = ROOT / "addons" / "menu_box"
OUTPUT = DOCS / "classes"

GROUPS = [
    ("components", "节点组件", [
        "MenuController", "MenuPage", "MenuEntry", "MenuInputRouter",
        "MenuSceneHost", "MenuPresenter", "MenuPlacementLayout", "MenuEntryView",
        "MenuEntryViewDefault", "MenuEntryViewControl", "MenuEntryViewNative",
        "MenuEntryViewEmbedded",
    ]),
    ("data", "数据与流程", [
        "MenuContext", "MenuState", "MenuEntryState", "MenuEntryViewState",
        "MenuIntent", "MenuResult", "MenuSession", "MenuStack", "MenuPlacementItem",
    ]),
    ("appearance", "外观与声音资源", [
        "MenuEntryStyle", "MenuSkin", "MenuSound", "MenuSceneRegistration",
        "MenuEmbeddedConfig",
    ]),
    ("navigation", "导航策略与预设", [
        "NavigationPolicy", "GridNavigationPolicy", "LayoutNavigationPolicy",
        "LinearNavigationPolicy", "SpatialNavigationPolicy", "WindowNavigationPolicy",
        "PagedNavigationPolicy", "ScrollingNavigationPolicy", "CoordinateNavigationPolicy",
        "MenuNavigationPreset",
    ]),
]

EXTERNAL_CHAINS = {
    "Node": ["Node", "Object"],
    "Object": ["Object"],
    "RefCounted": ["RefCounted", "Object"],
    "Resource": ["Resource", "RefCounted", "Object"],
    "Control": ["Control", "CanvasItem", "Node", "Object"],
    "PanelContainer": ["PanelContainer", "Container", "Control", "CanvasItem", "Node", "Object"],
}

OVERRIDABLE_PRIVATE = {"_render_entry_view"}


@dataclass
class Member:
    kind: str
    name: str
    signature: str
    doc: str
    exported: bool = False
    values: list[tuple[str, str, str]] = field(default_factory=list)

    @property
    def anchor(self) -> str:
        prefixes = {"property": "property", "method": "method", "signal": "signal",
                    "constant": "constant", "enum": "enum"}
        return f"{prefixes[self.kind]}-{self.name.lower()}"


@dataclass
class ClassInfo:
    name: str
    parent: str
    path: str
    summary: str
    members: list[Member]
    group: str = ""
    group_title: str = ""

    @property
    def slug(self) -> str:
        return self.name.lower()

    def by_kind(self, kind: str) -> list[Member]:
        return [m for m in self.members if m.kind == kind]


def _strip_doc(line: str) -> str:
    return line[3:] if line.startswith("## ") else line[2:]


def _clean_doc(lines: list[str]) -> str:
    text = "\n".join(_strip_doc(line).rstrip() for line in lines)
    paragraphs = [re.sub(r"[ \t]+", " ", block.strip()) for block in re.split(r"\n\s*\n", text)]
    return "\n\n".join(block for block in paragraphs if block)


def _balanced(text: str) -> int:
    """返回括号净值；忽略字符串字面量里的括号。"""
    value = 0
    quote = ""
    escaped = False
    for char in text:
        if quote:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == quote:
                quote = ""
        elif char in "\"'":
            quote = char
        elif char in "([{":
            value += 1
        elif char in ")]}":
            value -= 1
    return value


def _statement(lines: list[str], start: int) -> tuple[str, int]:
    """读取一个顶层声明，支持多行注解、签名和默认值，不含函数体。"""
    parts: list[str] = []
    balance = 0
    index = start
    while index < len(lines):
        raw = lines[index]
        if index > start and raw and not raw[0].isspace():
            break
        part = raw.strip()
        parts.append(part)
        balance += _balanced(part)
        joined = " ".join(parts)
        if balance <= 0 and not re.search(r"(?:=|,|\()\s*$", joined):
            break
        index += 1
    return " ".join(parts), index + 1


def _parse_enum(lines: list[str], start: int, doc: str) -> tuple[Member, int]:
    """解析多行 enum，并保留每个成员的行内 ## 文档。"""
    header = lines[start]
    name = re.search(r"\benum\s+(\w+)", header).group(1)
    parts = [header.strip()]
    index = start + 1
    balance = _balanced(lines[start])
    while index < len(lines) and balance > 0:
        raw = lines[index]
        parts.append(raw.strip())
        balance += _balanced(raw)
        index += 1
    values: list[tuple[str, str, str]] = []
    auto = 0
    for raw in parts[1:]:
        if raw.startswith("}"):
            continue
        match = re.match(r"^(\w+)\s*,?\s*(?:##\s*(.*))?$", raw)
        if match:
            values.append((match.group(1), str(auto), match.group(2) or ""))
            auto += 1
            continue
        match = re.match(r"^(\w+)\s*=\s*(.+?)\s*,?\s*(?:##\s*(.*))?$", raw)
        if match:
            value = match.group(2).strip().rstrip(",")
            values.append((match.group(1), value, match.group(3) or ""))
            try:
                auto = int(value, 0) + 1
            except ValueError:
                auto += 1
    return Member("enum", name, " ".join(parts), doc, values=values), index


def parse_class(path: Path) -> ClassInfo | None:
    text = path.read_text(encoding="utf-8")
    name_match = re.search(r"^class_name\s+(\w+)\s*$", text, re.M)
    parent_match = re.search(r"^extends\s+(\w+)\s*$", text, re.M)
    if not name_match or not parent_match:
        return None
    lines = text.splitlines()
    start = parent_match.end()  # type: ignore[union-attr]
    # 从 extends 的下一行开始扫描。class_name/extends 自身永远不会成为成员。
    start_line = text[:start].count("\n") + 1
    # 类概述是紧跟在 extends 后面的第一个连续 ## 块；成员注释不属于概述。
    while start_line < len(lines) and not lines[start_line].strip():
        start_line += 1
    summary_lines: list[str] = []
    while start_line < len(lines) and lines[start_line].strip().startswith("##"):
        summary_lines.append(lines[start_line])
        start_line += 1
    doc_lines: list[str] = []
    members: list[Member] = []
    index = start_line
    while index < len(lines):
        raw = lines[index]
        stripped = raw.strip()
        if stripped.startswith("##"):
            doc_lines.append(raw)
            index += 1
            continue
        if not stripped:
            index += 1
            continue
        if raw[0].isspace():
            # 属于上一声明的函数体、枚举成员或属性 setter，已由读取器跳过。
            index += 1
            continue
        if stripped.startswith("enum "):
            member, index = _parse_enum(lines, index, _clean_doc(doc_lines))
            members.append(member)
            doc_lines = []
            continue
        statement, next_index = _statement(lines, index)
        plain = re.sub(r"@[A-Za-z_]\w*(?:\([^)]*\))?\s*", "", statement).strip()
        is_exported = "@export" in statement and re.search(r"\bvar\s", plain) is not None
        match: re.Match[str] | None = None
        kind = ""
        for candidate, pattern in (
            ("signal", r"^signal\s+(\w+)"),
            ("constant", r"^const\s+(\w+)"),
            ("method", r"^(?:static\s+)?func\s+(\w+)"),
            ("property", r"^var\s+(\w+)"),
        ):
            match = re.search(pattern, plain)
            if match:
                kind = candidate
                break
        if match and not match.group(1).startswith("_"):
            member_name = match.group(1)
            if kind == "method" and member_name in OVERRIDABLE_PRIVATE:
                kind = "method"
            signature = statement.strip()
            members.append(Member(kind, member_name, signature, _clean_doc(doc_lines), exported=is_exported))
        doc_lines = []
        index = next_index
        # 跳过函数体、属性 setter 和多行初始化器；枚举已单独处理。
        while index < len(lines) and (not lines[index].strip() or lines[index][0].isspace()):
            if lines[index].strip().startswith("##"):
                break
            index += 1
    summary = _clean_doc(summary_lines)
    return ClassInfo(name_match.group(1), parent_match.group(1),
                     path.relative_to(ROOT).as_posix(), summary,
                     members)


def load_classes() -> list[ClassInfo]:
    infos = [parse_class(path) for path in sorted(SOURCE.rglob("*.gd"))]
    classes = [info for info in infos if info is not None]
    ordered: list[ClassInfo] = []
    for group, title, names in GROUPS:
        for name in names:
            found = [item for item in classes if item.name == name]
            if not found:
                raise ValueError(f"类参考目录列出的 {name} 在源码中不存在")
            info = found[0]
            info.group, info.group_title = group, title
            ordered.append(info)
    missing = sorted({item.name for item in classes} - {item.name for item in ordered})
    if missing:
        raise ValueError(f"源码中存在未归组的类：{missing}")
    return ordered


def inline_doc(text: str, current: ClassInfo, classes: dict[str, ClassInfo]) -> str:
    """把源码注释中的 Godot 风格标签转成安全的 HTML。"""
    protected: list[str] = []
    source = text
    code_pattern = re.compile(r"\[code\](.*?)\[/code\]", re.S)

    def protect_code(match: re.Match[str]) -> str:
        protected.append("<code>" + html.escape(match.group(1), quote=False) + "</code>")
        return f"\x00{len(protected) - 1}\x00"

    source = code_pattern.sub(protect_code, source)
    source = html.escape(source, quote=False)
    source = source.replace("[br]", "\x01").replace("[b]", "<strong>").replace("[/b]", "</strong>")

    def local_href(owner: ClassInfo, kind: str, member_name: str) -> tuple[str, str] | None:
        for member in owner.members:
            if member.kind == kind and member.name.lower() == member_name.lower():
                return owner.slug + ".html#" + member.anchor, member_name
            if member.kind == "enum":
                for enum_member, _, _ in member.values:
                    if kind == "constant" and enum_member.lower() == member_name.lower():
                        return owner.slug + ".html#constant-" + member.name.lower() + "-" + enum_member.lower(), enum_member
        return None

    def tag(match: re.Match[str]) -> str:
        kind, value = match.group(1), (match.group(2) or "").strip()
        if kind in ("param",):
            return f"<code>{value}</code>"
        if "." in kind:
            # 源码里常见的 ``[MenuState.page_id]`` / ``[MenuResult.RejectionReason]``
            # 没有 kind 前缀，也能直接跳到对应成员或枚举。
            owner_name, path_text = kind.split(".", 1)
            owner = classes.get(owner_name)
            parts = path_text.split(".")
            linked = None
            if owner is not None and not value:
                if len(parts) == 1:
                    for member in owner.members:
                        if member.name.lower() == parts[0].lower():
                            linked = (f"{owner.slug}.html#{member.anchor}", kind)
                            break
                elif len(parts) == 2:
                    enum_member = local_href(owner, "constant", parts[0] + "." + parts[1])
                    if enum_member:
                        linked = (f"{owner.slug}.html#{enum_member[0].split('#', 1)[1]}", kind)
            if linked:
                url, label = linked
                if owner is not current:
                    url = "../classes/" + url
                return f'<a href="{html.escape(url, quote=True)}"><code>{html.escape(label)}</code></a>'
            return f"<code>{html.escape(kind + ((' ' + value) if value else ''))}</code>"
        if kind in ("member", "method", "signal", "constant", "enum"):
            lookup_kind = {"member": "property"}.get(kind, kind)
            target_name = value
            owner = current
            linked = None
            if kind == "constant" and "." in value:
                class_part = value.split(".", 1)[0]
                if class_part in classes:
                    owner = classes[class_part]
                enum_name, enum_member = value.rsplit(".", 1)
                enum_name = enum_name.split(".", 1)[-1] if "." in enum_name else enum_name
                for candidate in owner.members:
                    if candidate.kind == "enum" and candidate.name.lower() == enum_name.lower():
                        for name, _, _ in candidate.values:
                            if name.lower() == enum_member.lower():
                                linked = (
                                    f"{owner.slug}.html#constant-{candidate.name.lower()}-{name.lower()}",
                                    f"{candidate.name}.{name}",
                                )
            elif "." in value:
                first, rest = value.split(".", 1)
                if first in classes:
                    owner, target_name = classes[first], rest
                linked = local_href(owner, lookup_kind, target_name)
            else:
                linked = local_href(owner, lookup_kind, target_name)
            if linked:
                url, label = linked
                if owner is not current:
                    url = "../classes/" + url
                suffix = "()" if kind == "method" else ""
                return f'<a href="{html.escape(url, quote=True)}"><code>{html.escape(label)}{suffix}</code></a>'
            suffix = "()" if kind == "method" else ""
            return f"<code>{html.escape(value)}{suffix}</code>"
        if kind in classes:
            if value:
                owner = classes[kind]
                wanted = value.split()[0]
                member_kind = {"member": "property", "constant": "constant",
                               "signal": "signal", "method": "method", "enum": "enum"}.get(wanted, "property")
                member_name = value.split()[-1]
                linked_member = local_href(owner, member_kind, member_name)
                if linked_member:
                    return f'<a href="{owner.slug}.html#{linked_member[0].split("#", 1)[1]}">{html.escape(kind + "." + linked_member[1])}</a>'
            return f'<a href="{classes[kind].slug}.html">{html.escape(kind)}</a>'
        # Godot 引擎内建类与未知标签不伪造站内链接。
        return f"<code>{html.escape(kind if not value else kind + ' ' + value)}</code>"

    source = re.sub(r"\[([A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*)(?:\s+([^\]]+))?\]", tag, source)
    source = source.replace("\x01", "<br>")
    for index, fragment in enumerate(protected):
        source = source.replace(f"\x00{index}\x00", fragment)
    return source


def paragraphs(doc: str, current: ClassInfo, classes: dict[str, ClassInfo]) -> str:
    blocks = [block for block in doc.split("\n\n") if block.strip()]
    return "\n".join("<p>" + inline_doc(block, current, classes) + "</p>" for block in blocks)


def esc(text: str) -> str:
    return html.escape(text, quote=True)


def sidebar(classes: list[ClassInfo], prefix: str, current: str) -> str:
    """生成与现有手册一致的侧栏。prefix 指向 docs/，类页用 ../ 时链接目标不同。"""
    # 类页在 classes/ 中，手册页在 manual/ 中。统一返回相对 docs 的路径。
    guide = "manual/"
    home = prefix + "index.html"
    link = lambda path: prefix + guide + path
    groups_html: list[str] = []
    for title, items in [
        ("开始", [("install", "安装与目录"), ("concepts", "核心对象与数据流"),
                   ("getting-started", "最小可运行菜单")]),
        ("使用", [("sessions", "页面、会话与条目状态"), ("actions", "动作与返回值"),
                   ("input", "输入、焦点与鼠标")]),
        ("导航", [("navigation", "方向导航策略"), ("window-navigation", "翻页与滚动")]),
        ("外观与视图", [("skins", "皮肤与条目样式"), ("views", "自定义条目视图"),
                         ("native", "原生控件、富文本与提示音"), ("editor-preview", "编辑器预览与外观")]),
        ("场景子菜单", [("submenus", "独立场景的子菜单"), ("persistent", "常驻面板与递归子菜单")]),
        ("实战", [("examples", "示例、演示与测试"), ("troubleshooting", "排查问题")]),
    ]:
        groups_html.append((title, items))
    # 编号与既有手册一致：按展示顺序递增。
    number = 1
    html_parts = ['<nav class="sidebar" id="sidebar" aria-label="手册目录">',
                  f'<a class="side-home" href="{home}">手册首页</a>']
    for title, items in groups_html:
        html_parts.append(f'<div class="nav-group">\n<p class="nav-group-title">{title}</p>\n<ul>')
        for stem, label in items:
            current_attr = ' aria-current="page"' if current == stem else ""
            html_parts.append(f'<li><a href="{link(stem + ".html")}"{current_attr}><span class="nav-num">{number:02d}</span><span>{label}</span></a></li>')
            number += 1
        html_parts.append("</ul></div>")
    current_attr = ' aria-current="page"' if current == "api" else ""
    html_parts.append('<div class="nav-group">\n<p class="nav-group-title">参考</p>\n<ul>')
    html_parts.append(f'<li><a href="{link("api.html")}"{current_attr}><span class="nav-num">17</span><span>API 速查</span></a></li>')
    current_attr = ' aria-current="page"' if current == "classes" or current.startswith("class:") else ""
    html_parts.append(f'<li><a href="{link("classes.html")}"{current_attr}><span class="nav-num">18</span><span>Godot 风格类参考</span></a></li>')
    html_parts.append('<li class="class-side-list"><details><summary>全部 32 个类</summary><ul>')
    for info in classes:
        active = ' aria-current="page"' if current == "class:" + info.name else ""
        target = ("" if prefix == "../" and current.startswith("class:") else prefix + "classes/") + info.slug + ".html"
        html_parts.append(f'<li><a href="{target}"{active}><span>{info.name}</span></a></li>')
    html_parts.append("</ul></details></li></ul></div></nav>")
    return "\n".join(html_parts)


def header_html(prefix: str) -> str:
    """站点顶栏与正文容器起点。"""
    asset = prefix + "assets/"
    return f'''<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{{title}} · MenuBox 使用手册</title>
<meta name="description" content="{{description}}">
<meta name="color-scheme" content="light dark">
<link rel="stylesheet" href="{asset}manual.css">
<script>document.documentElement.classList.add("js");</script>
<script src="{asset}search-index.js" defer></script>
<script src="{asset}manual.js" defer></script>
</head>
<body data-root="{prefix}" data-page="{{page}}">
<a class="skip-link" href="#content">跳到正文</a>
<header class="site-header">
  <a class="brand" href="{prefix}index.html" aria-label="MenuBox 使用手册首页">
    <svg width="22" height="22" viewBox="0 0 22 22" aria-hidden="true" focusable="false"><rect x="2" y="2" width="8" height="8" rx="2" fill="currentColor"/><rect x="12" y="2" width="8" height="8" rx="2" fill="currentColor" opacity=".45"/><rect x="2" y="12" width="8" height="8" rx="2" fill="currentColor" opacity=".45"/><rect x="12" y="12" width="8" height="8" rx="2" fill="currentColor" opacity=".18"/></svg>
    <span>MenuBox</span><small>使用手册</small>
  </a>
  <button type="button" class="header-btn" data-search-open aria-haspopup="dialog" hidden>
    <svg viewBox="0 0 20 20" aria-hidden="true" focusable="false"><circle cx="9" cy="9" r="5.5" fill="none" stroke="currentColor" stroke-width="1.8"/><path d="M13.2 13.2 17 17" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg>
    <span>搜索</span><kbd class="search-kbd">Ctrl K</kbd>
  </button>
  <button type="button" class="header-btn" data-nav-toggle aria-controls="sidebar" aria-expanded="false" hidden>目录</button>
</header>'''


def footer_html(prefix: str) -> str:
    asset = prefix + "assets/"
    return f'''<footer class="site-footer">
  <div class="site-footer-inner">
    <p>MenuBox 使用手册 · 适用于 Godot 4.8 · 离线可读，无需联网</p>
    <nav aria-label="页脚快捷链接">
      <a href="{prefix}index.html">首页</a>
      <a href="{prefix}manual/install.html">安装</a>
      <a href="{prefix}manual/examples.html">示例</a>
      <a href="{prefix}manual/api.html">API 速查</a>
      <a href="{prefix}manual/classes.html">类参考</a>
      <a href="{prefix}manual/troubleshooting.html">排障</a>
    </nav>
  </div>
</footer>
<dialog class="search-dialog" id="site-search" aria-labelledby="search-title">
  <div class="search-box">
    <svg viewBox="0 0 20 20" aria-hidden="true" focusable="false"><circle cx="9" cy="9" r="5.5" fill="none" stroke="currentColor" stroke-width="1.8"/><path d="M13.2 13.2 17 17" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg>
    <label class="visually-hidden" for="search-input" id="search-title">搜索手册</label>
    <input class="search-input" id="search-input" type="search" placeholder="搜索条目、方法或概念…" autocomplete="off" spellcheck="false">
    <button type="button" class="search-close" data-search-close>Esc</button>
  </div>
  <p class="search-hint">例如：viewport_rows、viewport_columns、MenuNavigationPreset、payload、reuse_session。多个词用空格分开。</p>
  <ul class="search-results" id="search-results" aria-label="搜索结果" hidden></ul>
  <p class="search-empty" id="search-empty"></p>
  <p class="search-status" id="search-status" role="status"></p>
  <p class="search-foot"><span><kbd>↑</kbd> <kbd>↓</kbd> 选择</span><span><kbd>Enter</kbd> 打开</span><span><kbd>Esc</kbd> 关闭</span><span>查找范围：手册与类参考的正文、代码和成员</span></p>
</dialog>
</body>
</html>'''


def chain(info: ClassInfo, classes: dict[str, ClassInfo]) -> str:
    names = [info.name]
    parent = info.parent
    while parent:
        names.append(parent)
        if parent in classes:
            parent = classes[parent].parent
        else:
            names.extend(EXTERNAL_CHAINS.get(parent, [])[1:])
            break
    result: list[str] = []
    for name in names:
        if name in classes:
            result.append(f'<a href="{classes[name].slug}.html">{name}</a>')
        else:
            result.append(f"<code>{name}</code>")
    return " → ".join(result)


def render_member(info: ClassInfo, member: Member, classes: dict[str, ClassInfo]) -> str:
    """生成一个属性的可链接条目、详情以及右侧目录项。"""
    labels = {"signal": "信号", "enum": "枚举", "constant": "常量", "property": "属性", "method": "方法"}
    label = labels[member.kind]
    extra = " · 导出" if member.exported else ""
    title = f"{label} {member.name}{extra}"
    if member.kind == "enum":
        values = "\n".join(
            f'    {esc(name)},  # {esc(value)}   {esc(desc)}'
            for name, value, desc in member.values
        )
        body_code = f"enum {member.name} {{\n{values}\n}}"
    else:
        body_code = member.signature
    return (
        f'<section class="class-member" aria-labelledby="{member.anchor}">\n'
        f'  <h3 id="{member.anchor}"><code>{esc(member.name)}</code><span class="api-kind">{title}</span></h3>\n'
        f'  <figure class="code-block class-signature"><figcaption>{label}声明</figcaption>\n'
        f'<pre><code>{esc(body_code)}</code></pre></figure>\n'
        f'{paragraphs(member.doc, info, classes)}\n'
        f'</section>'
    )


def render_class(info: ClassInfo, classes: dict[str, ClassInfo], index: int, ordered: list[ClassInfo]) -> str:
    prefix = "../"
    doc = info.summary
    paragraphs_html = paragraphs(doc, info, classes) if doc else "<p>源码尚未提供类概述。</p>"
    parts: list[str] = []
    parts.append(header_html(prefix).format(
        title=esc(info.name), description=esc(f"{info.name} 的 MenuBox 类参考：属性、方法、信号与枚举。"), page=f"class-{info.slug}"))
    parts.append('<div class="layout">')
    parts.append(sidebar(classes_list, prefix, "class:" + info.name))
    parts.append('<div class="main-column">\n<main id="content">\n<article class="class-reference">')
    parts.append(
        f'<nav class="class-breadcrumb" aria-label="面包屑"><a href="../manual/classes.html">类参考总览</a>'
        f'<span aria-hidden="true">/</span><span>{info.group_title}</span><span aria-hidden="true">/</span><span>{info.name}</span></nav>'
    )
    parts.append(
        f'<header class="page-header"><p class="eyebrow">类参考 · {info.group_title}</p>'
        f'<h1>{info.name} <span class="api-kind">{info.parent if info.parent not in classes else classes[info.parent].parent}</span></h1>'
        f'<p class="class-chain"><strong>继承链：</strong>{chain(info, classes)}</p>'
        f'<p class="class-source">源码：<code>{esc(info.path)}</code></p></header>'
    )
    parts.append('<aside class="callout class-generated"><p>本页由源码的 <code>##</code> 文档注释生成；属性默认值、方法参数和返回值以源码为准。返回<a href="../manual/classes.html">全部类</a>可按职责查入口，也可以从<a href="../manual/api.html">API 速查</a>按旧写法查找。</p></aside>')
    parts.append('<h2 id="summary">概述</h2>')
    parts.append(paragraphs_html)

    # 本页快速跳转放在导航区，不占 h2/h3，避免右侧目录重复每个成员。
    groups = [("signal", "信号"), ("enum", "枚举"), ("constant", "常量"),
              ("property", "属性"), ("method", "方法")]
    for kind, title in groups:
        items = info.by_kind(kind)
        if not items:
            continue
        section_id = {"signal": "signals", "enum": "enums", "constant": "constants",
                      "property": "properties", "method": "methods"}[kind]
        parts.append(f'<section class="class-group" aria-labelledby="{section_id}">\n<h2 id="{section_id}">{title} <span class="class-count">{len(items)} 项</span></h2>')
        parts.append('<nav class="member-index" aria-label="本页' + title + '快速跳转">')
        for item in items:
            parts.append(f'<a href="#{item.anchor}"><code>{esc(item.name)}</code></a>')
        parts.append("</nav>")
        for item in items:
            parts.append(render_member(info, item, classes))
            if item.kind == "enum":
                # 枚举成员各有独立锚点，便于从 [constant Enum.VALUE] 跳转。
                rows = []
                for name, value, desc in item.values:
                    anchor = f"constant-{item.name.lower()}-{name.lower()}"
                    rows.append(
                        f'<tr id="{anchor}"><td><code>{esc(name)}</code></td><td><code>{esc(value)}</code></td>'
                        f'<td>{inline_doc(desc, info, classes)}</td></tr>'
                    )
                parts.append('<div class="table-wrap class-enum-values"><table><thead><tr><th>成员</th><th>值</th><th>说明</th></tr></thead><tbody>' + "\n".join(rows) + '</tbody></table></div>')
        parts.append("</section>")

    # 前后类顺序与总览完全一致。
    prev = ordered[index - 1] if index > 0 else None
    nxt = ordered[index + 1] if index + 1 < len(ordered) else None
    parts.append('<nav class="pager" aria-label="类翻页">')
    if prev:
        parts.append(f'<a class="prev" href="{prev.slug}.html"><span class="dir-label">上一个类</span><span class="title">{prev.name}</span></a>')
    else:
        parts.append('<a class="prev" href="../manual/classes.html"><span class="dir-label">返回</span><span class="title">类参考总览</span></a>')
    if nxt:
        parts.append(f'<a class="next" href="{nxt.slug}.html"><span class="dir-label">下一个类</span><span class="title">{nxt.name}</span></a>')
    else:
        parts.append('<a class="next" href="../manual/classes.html"><span class="dir-label">返回</span><span class="title">类参考总览</span></a>')
    parts.append("</nav>")
    parts.append('</article>\n    </main>\n    <aside class="page-toc" id="page-toc" aria-label="本页目录" hidden>\n      <p class="toc-title">本页目录</p>\n      <ol></ol>\n    </aside>\n  </div>\n</div>')
    parts.append(footer_html(prefix))
    return "\n".join(parts)


def render_overview(ordered: list[ClassInfo], classes: dict[str, ClassInfo]) -> str:
    prefix = "../"
    parts: list[str] = []
    parts.append(header_html(prefix).format(
        title="类参考总览", description="MenuBox 全部 32 个公开类的 Godot 风格参考，按职责分组，含属性、方法、信号与枚举的源码说明。",
        page="classes"))
    parts.append('<div class="layout">')
    parts.append(sidebar(ordered, prefix, "classes"))
    parts.append('<div class="main-column">\n<main id="content">\n<article class="class-reference">')
    parts.append('''<header class="page-header">
<p class="eyebrow">参考 · Godot 风格类参考</p>
<h1>类参考总览</h1>
<p class="lead">这 36 个公开类按职责分组。刚开始用，优先读「节点组件」里的入口类；只想知道某个参数或返回值，搜索类名或成员名即可。每个类都有继承关系、用途、属性、方法、信号和枚举，说明与源码里的 <code>##</code> 注释保持一致。</p>
</header>
<aside class="callout"><p><strong>怎么读：</strong>属性是可在检查器、资源或运行时设置的字段；方法是要调用的函数；信号是发生事件时发出的通知；枚举是可选的命名常量。标签「导出」表示 Godot 检查器会显示该属性。带下划线的内部实现不在公开参考中，基类留给子类覆写的 <code>_render_entry_view()</code> 是例外。</p></aside>
<h2 id="guide">先看哪几个类</h2>
<div class="table-wrap"><table><thead><tr><th>我想……</th><th>先看</th><th>接着看</th></tr></thead><tbody>
<tr><td>搭出一个菜单</td><td><a href="menucontroller.html">MenuController</a>、<a href="menupage.html">MenuPage</a>、<a href="menuentry.html">MenuEntry</a></td><td><a href="../manual/getting-started.html">最小可运行菜单</a>、<a href="menupresenter.html">MenuPresenter</a></td></tr>
<tr><td>处理确认、改值或切换页面</td><td><a href="menucontext.html">MenuContext</a>、<a href="menuresult.html">MenuResult</a></td><td><a href="../manual/actions.html">动作与返回值</a>、<a href="menusession.html">MenuSession</a></td></tr>
<tr><td>配置键盘、手柄或鼠标</td><td><a href="menuinputrouter.html">MenuInputRouter</a></td><td><a href="../manual/input.html">输入、焦点与鼠标</a></td></tr>
<tr><td>选一个简单导航方式</td><td><a href="menunavigationpreset.html">MenuNavigationPreset</a></td><td><a href="windownavigationpolicy.html">WindowNavigationPolicy</a>、<a href="../manual/window-navigation.html">翻页与滚动</a></td></tr>
<tr><td>自定义外观或原生控件</td><td><a href="menuentrystyle.html">MenuEntryStyle</a>、<a href="menuentryviewnative.html">MenuEntryViewNative</a></td><td><a href="menuskin.html">MenuSkin</a>、<a href="../manual/native.html">原生控件、富文本与提示音</a></td></tr>
<tr><td>打开独立场景或常驻子菜单</td><td><a href="menuscenehost.html">MenuSceneHost</a>、<a href="menusceneregistration.html">MenuSceneRegistration</a></td><td><a href="../manual/submenus.html">独立场景的子菜单</a>、<a href="../manual/persistent.html">常驻面板</a></td></tr>
</tbody></table></div>
<p class="class-conventions"><strong>约定：</strong>信号与方法里的 <code>p_</code> 前缀只是 GDScript 参数命名习惯，不改变调用方式；资源属性的 <code>null</code> 通常表示「不覆盖，继续回退」。返回值写 <code>-> void</code> 的方法不返回值；写 <code>bool</code> 的修改方法通常返回是否真的改变了状态。默认值以各属性声明为准，资源预设会显式覆盖默认值。</p>''')
    number = 1
    for group, title, names in GROUPS:
        items = [classes[name] for name in names]
        parts.append(f'<section class="class-catalog" aria-labelledby="{group}">\n<h2 id="{group}">{title} <span class="class-count">{len(items)} 个类</span></h2>')
        parts.append('<div class="class-cards">')
        for item in items:
            methods = len(item.by_kind("method"))
            properties = len(item.by_kind("property"))
            first = item.summary.split("\n\n")[0] if item.summary else "（源码暂无概述）"
            plain = re.sub(r"\[([^\]]+)\]", lambda m: m.group(1).split()[-1], first)
            plain = re.sub(r"\s+", " ", plain)
            parts.append(
                f'<article class="class-card"><p class="class-card-number">{number:02d}</p>'
                f'<h3><a href="{item.slug}.html">{item.name}</a></h3>'
                f'<p>{esc(plain)}</p>'
                f'<p class="class-card-meta"><span>继承 {esc(item.parent)}</span><span>{properties} 个属性</span><span>{methods} 个方法</span></p></article>'
            )
            number += 1
        parts.append('</div></section>')
    parts.append('<nav class="pager" aria-label="章节翻页"><a class="prev" href="../manual/api.html"><span class="dir-label">上一页</span><span class="title">API 速查</span></a></nav>')
    parts.append('</article>\n    </main>\n    <aside class="page-toc" id="page-toc" aria-label="本页目录" hidden>\n      <p class="toc-title">本页目录</p>\n      <ol></ol>\n    </aside>\n  </div>\n</div>')
    parts.append(footer_html(prefix))
    # 总览位于 manual/，类页位于 classes/；正文中的简写类名链接统一补目录。
    return re.sub(r'href="([a-z]+)\.html"', r'href="../classes/\1.html"', "\n".join(parts))


classes_list: list[ClassInfo] = []


def patch_manual_navigation() -> None:
    """把手册的侧栏、页脚和末尾翻页接到新类参考。"""
    marker = 'classes.html'
    for path in sorted((DOCS / "manual").glob("*.html")):
        text = path.read_text(encoding="utf-8")
        if 'href="../manual/classes.html"' not in text:
            pattern = r'(<li><a href="\.\./manual/api\.html"[^>]*><span class="nav-num">17</span><span>API 速查</span></a></li>)'
            if not re.search(pattern, text):
                continue
            text = re.sub(pattern, r'\1\n<li><a href="../manual/classes.html"><span class="nav-num">18</span><span>Godot 风格类参考</span></a></li>', text, count=1)
        if 'href="../manual/classes.html">类参考</a>' not in text:
            text = text.replace('<a href="../manual/api.html">API 速查</a>\n      <a href="../manual/troubleshooting.html">排障</a>',
                                '<a href="../manual/api.html">API 速查</a>\n      <a href="../manual/classes.html">类参考</a>\n      <a href="../manual/troubleshooting.html">排障</a>')
        # 只有 API 页原本是末页，给它补下一页指向总览。
        if path.stem == "api" and 'class="next"' not in text:
            text = text.replace('    <a class="prev" href="troubleshooting.html"><span class="dir-label">上一页</span><span class="title">排查问题</span></a>\n  </nav>',
                                '    <a class="prev" href="troubleshooting.html"><span class="dir-label">上一页</span><span class="title">排查问题</span></a>\n    <a class="next" href="classes.html"><span class="dir-label">下一页</span><span class="title">类参考总览</span></a>\n  </nav>')
        # 搜索提示补上新的常见入口。
        text = text.replace('例如：mouse_input_enabled、payload、MenuResult、reuse_session、子菜单返回值。',
                            '例如：viewport_rows、MenuNavigationPreset、MenuEntryState、payload、reuse_session。')
        path.write_text(text, encoding="utf-8", newline="\n")


def main() -> int:
    global classes_list
    classes_list = load_classes()
    if len(classes_list) != 36:
        raise ValueError(f"类参考应覆盖 36 个公开类，实际为 {len(classes_list)}")
    classes = {item.name: item for item in classes_list}
    OUTPUT.mkdir(parents=True, exist_ok=True)
    # 清理已经不再属于公开类的旧生成页，避免死链。
    expected = {item.slug + ".html" for item in classes_list}
    for stale in OUTPUT.glob("*.html"):
        if stale.name not in expected:
            stale.unlink()
    for index, info in enumerate(classes_list):
        (OUTPUT / f"{info.slug}.html").write_text(render_class(info, classes, index, classes_list), encoding="utf-8", newline="\n")
    # 生成总览页并放到手册目录，使搜索、翻页、样式路径和原来的 17 章统一。
    (DOCS / "manual" / "classes.html").write_text(render_overview(classes_list, classes), encoding="utf-8", newline="\n")
    patch_manual_navigation()
    print(f"生成 {len(classes_list)} 个类页和 1 个总览页。")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
