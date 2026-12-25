/* MenuBox 使用手册 · 共用脚本（原生 JS，无外部请求）
   做的事很少：移动端目录开合、本页目录与滚动高亮、代码复制、全站搜索。
   搜索索引是同目录下的 search-index.js，直接以 file:// 打开也能用。 */
(function () {
  "use strict";

  var root = document.body.getAttribute("data-root") || "./";
  var index = Array.isArray(window.MENUBOX_SEARCH_INDEX) ? window.MENUBOX_SEARCH_INDEX : [];
  var hasDom = typeof document.querySelector === "function";

  if (!hasDom) {
    return;
  }

  /* ---------- 移动端目录 ---------- */

  var navToggle = document.querySelector("[data-nav-toggle]");
  function setNav(open) {
    document.body.classList.toggle("nav-open", open);
    if (navToggle) {
      navToggle.setAttribute("aria-expanded", open ? "true" : "false");
    }
  }
  if (navToggle) {
    navToggle.hidden = false;
    navToggle.addEventListener("click", function () {
      setNav(!document.body.classList.contains("nav-open"));
    });
  }
  window.addEventListener("resize", function () {
    if (window.innerWidth >= 1000) {
      setNav(false);
    }
  });

  /* ---------- 本页目录与滚动高亮 ---------- */

  var toc = document.getElementById("page-toc");
  var article = document.querySelector("main article");
  var headings = article ? Array.prototype.slice.call(article.querySelectorAll("h2[id], h3[id]")) : [];

  if (toc && headings.length > 0) {
    var tocList = toc.querySelector("ol");
    var linkById = {};
    var currentH2 = null;
    headings.forEach(function (heading) {
      var link = document.createElement("a");
      link.href = "#" + heading.id;
      var label = heading.cloneNode(true);
      Array.prototype.forEach.call(label.querySelectorAll(".api-kind"), function (badge) {
        badge.remove();
      });
      link.textContent = label.textContent.replace(/\s+/g, " ").trim();
      linkById[heading.id] = link;
      var item = document.createElement("li");
      item.appendChild(link);
      if (heading.tagName === "H2") {
        tocList.appendChild(item);
        currentH2 = item;
      } else if (currentH2) {
        var sublist = currentH2.querySelector("ol");
        if (!sublist) {
          sublist = document.createElement("ol");
          currentH2.appendChild(sublist);
        }
        sublist.appendChild(item);
      } else {
        tocList.appendChild(item);
      }
    });
    toc.hidden = false;

    var ticking = false;
    function markHeading() {
      ticking = false;
      var activeId = headings.length > 0 ? headings[0].id : "";
      for (var i = 0; i < headings.length; i++) {
        if (headings[i].getBoundingClientRect().top <= 118) {
          activeId = headings[i].id;
        } else {
          break;
        }
      }
      headings.forEach(function (heading) {
        var link = linkById[heading.id];
        if (heading.id === activeId) {
          link.setAttribute("aria-current", "location");
        } else {
          link.removeAttribute("aria-current");
        }
      });
    }
    function requestMark() {
      if (!ticking) {
        ticking = true;
        window.requestAnimationFrame(markHeading);
      }
    }
    window.addEventListener("scroll", requestMark, { passive: true });
    window.addEventListener("resize", requestMark);
    markHeading();
  }

  /* ---------- 代码复制 ---------- */

  function legacyCopy(text) {
    var area = document.createElement("textarea");
    area.value = text;
    area.setAttribute("readonly", "");
    area.style.position = "fixed";
    area.style.top = "-2000px";
    area.style.opacity = "0";
    document.body.appendChild(area);
    area.select();
    var ok = false;
    try {
      ok = document.execCommand("copy");
    } catch (error) {
      ok = false;
    }
    area.remove();
    return ok;
  }

  function copyText(text) {
    if (navigator.clipboard && navigator.clipboard.writeText) {
      return navigator.clipboard.writeText(text).then(
        function () { return true; },
        function () { return legacyCopy(text); }
      );
    }
    return Promise.resolve(legacyCopy(text));
  }

  Array.prototype.forEach.call(document.querySelectorAll("pre"), function (pre) {
    var button = document.createElement("button");
    button.type = "button";
    button.className = "copy-btn";
    button.textContent = "复制";
    button.setAttribute("aria-label", "复制这段代码");
    var figure = pre.closest ? pre.closest("figure.code-block") : null;
    var caption = figure ? figure.querySelector("figcaption") : null;
    if (caption) {
      caption.appendChild(button);
    } else {
      var shell = document.createElement("div");
      shell.className = "code-shell";
      pre.parentNode.insertBefore(shell, pre);
      shell.appendChild(pre);
      shell.appendChild(button);
    }
    var timer = 0;
    button.addEventListener("click", function () {
      copyText(pre.textContent).then(function (ok) {
        window.clearTimeout(timer);
        button.textContent = ok ? "已复制" : "复制失败";
        button.classList.toggle("is-done", ok);
        timer = window.setTimeout(function () {
          button.textContent = "复制";
          button.classList.remove("is-done");
        }, 1800);
      });
    });
  });

  /* ---------- 全站搜索 ---------- */

  var dialog = document.getElementById("site-search");
  var input = document.getElementById("search-input");
  if (!dialog || !input) {
    return;
  }

  var resultList = document.getElementById("search-results");
  var emptyBox = document.getElementById("search-empty");
  var statusLine = document.getElementById("search-status");
  var closeButton = dialog.querySelector("[data-search-close]");

  var entries = index.map(function (raw) {
    return {
      heading: String(raw.h || ""),
      where: String(raw.g || "") + " · " + String(raw.p || ""),
      page: String(raw.p || ""),
      text: String(raw.t || ""),
      url: root + String(raw.u || ""),
      lowerHeading: String(raw.h || "").toLowerCase(),
      lowerWhere: (String(raw.p || "") + " " + String(raw.g || "")).toLowerCase(),
      lowerText: String(raw.t || "").toLowerCase()
    };
  });

  var MAX_RESULTS = 14;
  var selected = -1;
  var currentLinks = [];

  function escapeHtml(text) {
    return text
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;");
  }

  function countOccurrences(haystack, needle) {
    if (!needle) {
      return 0;
    }
    var count = 0;
    var from = 0;
    while (count < 8) {
      var at = haystack.indexOf(needle, from);
      if (at === -1) {
        break;
      }
      count += 1;
      from = at + needle.length;
    }
    return count;
  }

  function buildSnippet(entry, tokens) {
    var text = entry.text;
    var lower = entry.lowerText;
    var at = -1;
    var tokenLength = 0;
    tokens.forEach(function (token) {
      var found = lower.indexOf(token);
      if (found !== -1 && (at === -1 || found < at)) {
        at = found;
        tokenLength = token.length;
      }
    });
    if (at === -1) {
      text = text.slice(0, 130);
      return escapeHtml(text) + (entry.text.length > 130 ? "…" : "");
    }
    var start = Math.max(0, at - 46);
    var end = Math.min(text.length, at + tokenLength + 96);
    var snippet = escapeHtml(text.slice(start, end));
    var highlightTokens = tokens.slice().sort(function (a, b) { return b.length - a.length; });
    highlightTokens.forEach(function (token) {
      var safe = escapeHtml(token).replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
      try {
        snippet = snippet.replace(new RegExp("(" + safe + ")", "gi"), "<mark>$1</mark>");
      } catch (error) {
        /* 无效的正则只影响高亮，不影响结果 */
      }
    });
    return (start > 0 ? "…" : "") + snippet + (end < text.length ? "…" : "");
  }

  function search(query) {
    var normalized = query.trim().toLowerCase();
    if (!normalized) {
      return null;
    }
    var tokens = normalized.split(/\s+/).filter(Boolean);
    var found = [];
    entries.forEach(function (entry, order) {
      var score = 0;
      for (var i = 0; i < tokens.length; i++) {
        var token = tokens[i];
        var inHeading = entry.lowerHeading.indexOf(token) !== -1;
        var inWhere = entry.lowerWhere.indexOf(token) !== -1;
        var inText = entry.lowerText.indexOf(token) !== -1;
        if (!inHeading && !inWhere && !inText) {
          return;
        }
        if (entry.lowerHeading === normalized) {
          score += 40;
        } else if (entry.lowerHeading.indexOf(normalized) !== -1) {
          score += 16;
        }
        if (inHeading) {
          score += entry.lowerHeading.indexOf(token) === 0 ? 14 : 9;
        }
        if (inWhere) {
          score += 3;
        }
        if (inText) {
          score += 2 + countOccurrences(entry.lowerText, token) * 0.8;
        }
      }
      if (score > 0) {
        found.push({ entry: entry, score: score, order: order });
      }
    });
    found.sort(function (a, b) {
      return b.score - a.score || a.order - b.order;
    });
    return { tokens: tokens, hits: found };
  }

  function selectResult(next) {
    if (currentLinks.length === 0) {
      selected = -1;
      return;
    }
    selected = (next + currentLinks.length) % currentLinks.length;
    currentLinks.forEach(function (link, i) {
      if (i === selected) {
        link.setAttribute("aria-selected", "true");
      } else {
        link.removeAttribute("aria-selected");
      }
    });
    currentLinks[selected].scrollIntoView({ block: "nearest" });
  }

  function showStartState() {
    selected = -1;
    currentLinks = [];
    resultList.hidden = true;
    resultList.textContent = "";
    emptyBox.hidden = false;
    emptyBox.textContent = "";
    var hint = document.createElement("p");
    hint.style.margin = "0 0 4px";
    hint.textContent = "输入关键词开始搜索。可以搜控件名、方法名或一个概念，多个词用空格分开。";
    emptyBox.appendChild(hint);
    var quick = [
      ["manual/install.html", "安装"],
      ["manual/getting-started.html", "最小菜单"],
      ["manual/input.html", "鼠标开关"],
      ["manual/actions.html", "MenuResult"],
      ["manual/skins.html", "皮肤"],
      ["manual/submenus.html", "子菜单"],
      ["manual/api.html", "API 速查"]
    ];
    var wrap = document.createElement("p");
    wrap.className = "search-quick";
    wrap.style.margin = "0";
    quick.forEach(function (pair) {
      var link = document.createElement("a");
      link.href = root + pair[0];
      link.textContent = pair[1];
      wrap.appendChild(link);
    });
    emptyBox.appendChild(wrap);
    statusLine.textContent = entries.length > 0
      ? "索引已就绪：" + new Set(entries.map(function (e) { return e.page; })).size + " 个页面、" + entries.length + " 个章节。"
      : "搜索索引没有加载，请确认 assets/search-index.js 与本页放在一起。";
  }

  function render() {
    var outcome = search(input.value);
    if (outcome === null) {
      showStartState();
      return;
    }
    var tokens = outcome.tokens;
    var shown = outcome.hits.slice(0, MAX_RESULTS);
    currentLinks = [];
    selected = -1;
    resultList.textContent = "";
    if (shown.length === 0) {
      resultList.hidden = true;
      emptyBox.hidden = false;
      emptyBox.textContent = "";
      var none = document.createElement("p");
      none.style.margin = "0";
      none.textContent = "没有找到同时包含这些词的内容。换一个更短的词，或者少写几个限定词试试。";
      emptyBox.appendChild(none);
      statusLine.textContent = "0 条结果";
      return;
    }
    emptyBox.hidden = true;
    resultList.hidden = false;
    shown.forEach(function (hit) {
      var entry = hit.entry;
      var item = document.createElement("li");
      var link = document.createElement("a");
      link.href = entry.url;
      var heading = document.createElement("span");
      heading.className = "sr-heading";
      heading.textContent = entry.heading;
      var where = document.createElement("span");
      where.className = "sr-where";
      where.textContent = entry.where;
      var snippet = document.createElement("span");
      snippet.className = "sr-snippet";
      snippet.innerHTML = buildSnippet(entry, tokens);
      link.appendChild(heading);
      link.appendChild(where);
      link.appendChild(snippet);
      item.appendChild(link);
      resultList.appendChild(item);
      currentLinks.push(link);
    });
    statusLine.textContent = outcome.hits.length > MAX_RESULTS
      ? "共 " + outcome.hits.length + " 条结果，显示前 " + MAX_RESULTS + " 条。再输入一些词可以缩小范围。"
      : "共 " + outcome.hits.length + " 条结果";
  }

  function openSearch() {
    if (dialog.open) {
      input.focus();
      input.select();
      return;
    }
    if (typeof dialog.showModal === "function") {
      dialog.showModal();
    } else {
      dialog.setAttribute("open", "");
    }
    input.focus();
    input.select();
  }

  function closeSearch() {
    if (typeof dialog.close === "function" && dialog.open) {
      dialog.close();
    } else {
      dialog.removeAttribute("open");
    }
  }

  Array.prototype.forEach.call(document.querySelectorAll("[data-search-open]"), function (button) {
    button.hidden = false;
    button.addEventListener("click", openSearch);
  });

  if (closeButton) {
    closeButton.addEventListener("click", closeSearch);
  }

  dialog.addEventListener("click", function (event) {
    if (event.target === dialog) {
      closeSearch();
    }
  });

  input.addEventListener("input", render);
  input.addEventListener("keydown", function (event) {
    if (event.key === "ArrowDown") {
      event.preventDefault();
      selectResult(selected + 1);
    } else if (event.key === "ArrowUp") {
      event.preventDefault();
      selectResult(selected - 1);
    } else if (event.key === "Enter") {
      event.preventDefault();
      var target = currentLinks[selected >= 0 ? selected : 0];
      if (target && input.value.trim() !== "") {
        window.location.href = target.href;
      }
    }
  });

  document.addEventListener("keydown", function (event) {
    if ((event.ctrlKey || event.metaKey) && !event.altKey && event.key.toLowerCase() === "k") {
      event.preventDefault();
      openSearch();
    } else if (event.key === "Escape" && document.body.classList.contains("nav-open")) {
      setNav(false);
    }
  });

  showStartState();
})();
