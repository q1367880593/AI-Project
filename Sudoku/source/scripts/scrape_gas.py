#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
抓取 GMPuzzles GAS（Genuinely Approachable Sudoku）每日数独数据。

用法:
    python3 scrape_gas.py 2026 08        # 抓取 2026 年 8 月的每日数独
    python3 scrape_gas.py 2026 08 --json data.json   # 指定输出文件

输出 JSON 字段:
    date: 发布日期 "YYYY/MM/DD"
    title: 帖子标题
    author: 作者显示名 (Wild Bill / Philip Newman / clover!)
    author_slug: 作者 URL 名
    theme: 主题
    rules_en: 规则原文（英文）
    post_url: gmpuzzles 帖子链接
    solve_url: gmpuzzles.com/s/XXX 跳转链接
    sudokupad_url: 解析后的 sudokupad.app 最终链接
    image_url: 盘面截图 PNG 链接
    solution_url: 解法 PDF 链接
"""
import json
import os
import re
import sys
import time
import urllib.request

BASE = "https://www.gmpuzzles.com"
UA = {"User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36"}
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))  # 项目根目录
CONFIG_FILE = os.path.join(ROOT, "config.json")


def get_proxy() -> str:
    """读取项目根 config.json 的 proxy 配置（如 http://192.168.1.10:7890），空字符串表示直连。"""
    try:
        with open(CONFIG_FILE, encoding="utf-8") as f:
            return (json.load(f).get("proxy") or "").strip()
    except Exception:
        return ""


def build_opener():
    """按 config.json 配置构建 opener：配了 proxy 走代理，否则直连。"""
    proxy = get_proxy()
    if proxy:
        return urllib.request.build_opener(
            urllib.request.ProxyHandler({"http": proxy, "https": proxy})
        )
    return urllib.request.build_opener()


def fetch(url: str, timeout: int = 30) -> bytes:
    req = urllib.request.Request(url, headers=UA)
    with build_opener().open(req, timeout=timeout) as r:
        return r.read()


def resolve(url: str) -> str:
    """跟随重定向，返回最终 URL。"""
    import urllib.error
    req = urllib.request.Request(url, headers=UA, method="HEAD")
    try:
        with build_opener().open(req, timeout=30) as r:
            return r.geturl()
    except urllib.error.HTTPError as e:
        if e.code in (301, 302, 303, 307, 308) and e.headers.get("Location"):
            loc = e.headers["Location"]
            if loc.startswith("/"):
                loc = BASE + loc
            return resolve(loc)
        return url
    except Exception:
        return url


def parse_post(div) -> dict:
    h3 = div.find("h3", class_="posttitle")
    a = h3.find("a") if h3 else None
    post_url = a["href"] if a else ""
    title = a.get_text(strip=True) if a else ""

    body = div.select_one(".entrybody")
    body_html = str(body) if body else ""
    html = str(div)  # 完整帖子（含 postmetadata 作者日期行）

    # 盘面截图：正文第一张图（puzzles2026 目录）
    m = re.search(r'<img[^>]+src="([^"]*puzzles20\d\d/[^"]+)"', body_html)
    image_url = m.group(1) if m else ""

    # solve online 跳转链接 gmpuzzles.com/s/XXX（有无 www 均可）
    m = re.search(r'href="(https://(?:www\.)?gmpuzzles\.com/s/[^"]+)"', body_html)
    solve_url = m.group(1) if m else ""
    # 兜底：正文里若直接嵌 sudokupad.app 链接，也作为在线链接
    m2 = re.search(r'href="(https://sudokupad\.app/[^"]+)"', body_html)
    sudokupad_direct = m2.group(1) if m2 else ""

    def get_bold(label: str) -> str:
        mm = re.search(
            rf"<b>\s*{re.escape(label)}\s*</b>\s*(.*?)(?:</p>|<b>|$)",
            body_html, re.S,
        )
        if not mm:
            return ""
        txt = re.sub(r"<[^>]+>", "", mm.group(1))
        txt = re.sub(r"\s+", " ", txt).strip()
        return txt

    rules = get_bold("Rules:")
    theme = get_bold("Theme:")
    opus = get_bold("Author/Opus:")

    # 作者显示名与发布日期（postmetadata 中 by X, MM/DD/YY，日月可能无前导零）
    author, date = "", ""
    m = re.search(r'rel="author">([^<]+)</a>,\s*(\d{1,2})/(\d{1,2})/(\d\d)', html)
    if not m:
        m = re.search(r"by\s+([^,<]+),\s*(\d{1,2})/(\d{1,2})/(\d\d)", html)
    if m:
        author = m.group(1).strip()
        date = f"20{m.group(4)}/{int(m.group(2)):02d}/{int(m.group(3)):02d}"

    # 解法 PDF
    m = re.search(r'href="([^"]*-soln\.pdf)"', html)
    solution_url = m.group(1) if m else ""

    author_slug = ""
    m = re.search(r'/author/([^/"]+)/', html)
    if m:
        author_slug = m.group(1)

    return {
        "date": date,
        "title": title,
        "author": author,
        "author_slug": author_slug,
        "theme": theme,
        "opus": opus,
        "rules_en": rules,
        "post_url": post_url,
        "solve_url": solve_url,
        "sudokupad_direct": sudokupad_direct,
        "image_url": image_url,
        "solution_url": solution_url,
    }


def scrape_month(year: str, month: str) -> list:
    posts = []
    seen = set()
    for page in range(1, 8):
        url = f"{BASE}/blog/{year}/{month}/"
        if page > 1:
            url = f"{BASE}/blog/{year}/{month}/page/{page}/"
        try:
            raw = fetch(url).decode("utf-8", "ignore")
        except Exception as e:
            print(f"[warn] {url} 抓取失败: {e}", file=sys.stderr)
            break
        from bs4 import BeautifulSoup
        soup = BeautifulSoup(raw, "lxml")
        divs = soup.select("#blog div.post")
        if not divs:
            break
        new = 0
        for div in divs:
            p = parse_post(div)
            key = p["post_url"]
            if key and key not in seen:
                seen.add(key)
                posts.append(p)
                new += 1
        print(f"[info] {url} -> {new} 篇")
        if new == 0:
            break
        time.sleep(1)
    posts.sort(key=lambda x: x["date"])
    return posts


def main():
    year = sys.argv[1] if len(sys.argv) > 1 else "2026"
    month = sys.argv[2] if len(sys.argv) > 2 else "08"
    out = sys.argv[sys.argv.index("--json") + 1] if "--json" in sys.argv else os.path.join(ROOT, "source", "json", f"gas_{year}_{month}.json")

    posts = scrape_month(year, month)
    print(f"[info] 共 {len(posts)} 篇")

    # 解析 sudokupad 最终链接
    for i, p in enumerate(posts):
        if p.get("sudokupad_direct"):
            p["sudokupad_url"] = p["sudokupad_direct"]
        elif p["solve_url"]:
            p["sudokupad_url"] = resolve(p["solve_url"])
            print(f"[{i+1}/{len(posts)}] {p['date']} {p['title'][:40]} -> {p['sudokupad_url']}")
            time.sleep(0.3)
        else:
            p["sudokupad_url"] = ""

    with open(out, "w", encoding="utf-8") as f:
        json.dump(posts, f, ensure_ascii=False, indent=2)
    print(f"[done] 已保存 {out}")


if __name__ == "__main__":
    main()
