#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""数据服务：加载/查询/刷新（抓取+合并+翻译），供 FastAPI 调用。"""
import datetime
import json
import os
import re
import sys
import threading
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS = str(ROOT / "source" / "scripts")
sys.path.insert(0, SCRIPTS)

import scrape_gas          # noqa: E402
import merge_translations  # noqa: E402

JSON_DIR = ROOT / "source" / "json"
DATA_FILE = JSON_DIR / "gas.json"
STATUS_FILE = JSON_DIR / "status.json"
IMG_ROOT = ROOT / "source" / "images"

SUDOKU_RE = re.compile(r"(?i)(standard.*sudoku rules|insert a number from \d+ to \d+ into each)")

_lock = threading.Lock()
_cache = {"data": [], "total": 0, "min_date": None, "max_date": None}
_status = {}  # {date: {"done": True, "time_sec": 123}}


def load() -> list:
    """从 JSON 加载数据到内存缓存。"""
    global _status
    data = []
    if DATA_FILE.exists():
        data = json.load(open(DATA_FILE, encoding="utf-8"))
    if STATUS_FILE.exists():
        _status = json.load(open(STATUS_FILE, encoding="utf-8"))
    with _lock:
        _cache["data"] = data
        _cache["total"] = len(data)
        _cache["min_date"] = data[0]["date"] if data else None
        _cache["max_date"] = data[-1]["date"] if data else None
    return data


def meta() -> dict:
    with _lock:
        return {
            "total": _cache["total"],
            "min_date": _cache["min_date"],
            "max_date": _cache["max_date"],
        }


def puzzles() -> list:
    """返回给前端的题目列表（图片路径转为 /img/ URL，附带完成状态）。"""
    with _lock:
        data = list(_cache["data"])
        status = dict(_status)
    out = []
    for p in data:
        img = p.get("image_file") or ""
        if img.startswith("source/images/"):
            img = "/img/" + img[len("source/images/"):]
        st = status.get(p["date"]) or {}
        out.append({
            "date": p["date"],
            "date_display": p.get("date_display") or p["date"],
            "author": p.get("author_display") or p["author"],
            "title": p.get("title") or "",
            "theme": p.get("theme") or "",
            "rules_en": p.get("rules_en") or "",
            "rules_cn": p.get("rules_cn") or "",
            "link": p.get("sudokupad_url") or "",
            "img": img,
            "done": bool(st.get("done")),
            "time_sec": st.get("time_sec") or 0,
        })
    return out


def set_status(date: str, done: bool, time_sec: int) -> dict:
    """更新某题完成状态与用时，持久化到 json/status.json。"""
    global _status
    time_sec = max(0, int(time_sec or 0))
    if done:
        _status[date] = {"done": True, "time_sec": time_sec}
    else:
        _status.pop(date, None)
    json.dump(_status, open(STATUS_FILE, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    return {"date": date, "done": done, "time_sec": time_sec}


def is_stale() -> bool:
    """数据是否落后（最新日期早于昨天，说明可能有新题未抓）。"""
    with _lock:
        max_date = _cache["max_date"]
    if not max_date:
        return True
    yesterday = (datetime.date.today() - datetime.timedelta(days=1)).isoformat()
    return max_date < yesterday


def _months_since(max_date: str) -> list:
    """从 max_date 所在月到当前月的 'YYYYMM' 列表。"""
    y, m = int(max_date[:4]), int(max_date[5:7])
    today = datetime.date.today()
    out = []
    while (y, m) <= (today.year, today.month):
        out.append(f"{y:04d}{m:02d}")
        m += 1
        if m > 12:
            y, m = y + 1, 1
    return out


def _rebuild_year_json():
    """用各月 JSON 重建全量 gas.json（过滤非数独、补翻译）。
    保留现有 gas.json 中的 image_file，并用本地数据补齐缺失链接。"""
    old_map = {}
    link_map = {}
    if DATA_FILE.exists():
        for p in json.load(open(DATA_FILE, encoding="utf-8")):
            old_map[(p["date"], p.get("title"))] = p.get("image_file")
            if p.get("sudokupad_url"):
                link_map[(p["date"], p.get("title"))] = p["sudokupad_url"]
    # 本地来源2：用户存档（导出.xlsx / 数独存档2026.pdf），按 日期+作者
    arch_link = {}
    arch_file = JSON_DIR / "archive_cn.json"
    if arch_file.exists():
        for r in json.load(open(arch_file, encoding="utf-8")):
            if r.get("link"):
                arch_link.setdefault((r["date"], r["author"]), r["link"])

    all_posts = []
    for f in sorted(JSON_DIR.glob("gas_20*.json")):
        if not re.fullmatch(r"gas_\d{4}_\d{2}\.json", f.name):
            continue  # 跳过 gas.json 与其他非月份文件
        for p in json.load(open(f, encoding="utf-8")):
            r = re.sub(r"\ufffd", "", p.get("rules_en") or "").strip()
            p["rules_en"] = r
            if SUDOKU_RE.search(r):
                all_posts.append(p)
    all_posts.sort(key=lambda x: x["date"])
    for p in all_posts:
        if not p.get("image_file"):
            p["image_file"] = old_map.get((p["date"], p.get("title")))
        if not p.get("sudokupad_url"):
            p["sudokupad_url"] = (
                link_map.get((p["date"], p.get("title")))
                or arch_link.get((p["date"], merge_translations.AUTHOR_MAP.get(p["author"], p["author"])))
                or ""
            )
    merge_translations.merge(all_posts)
    json.dump(all_posts, open(DATA_FILE, "w", encoding="utf-8"), ensure_ascii=False, indent=2)


def _download_images(data) -> int:
    """为缺图的题目下载盘面截图到 images/YYYY/MM/，返回下载张数。"""
    import time
    import urllib.parse
    import urllib.request
    UA = {"User-Agent": "Mozilla/5.0"}
    n = 0
    for p in data:
        if p.get("image_file") and (ROOT / p["image_file"]).exists():
            continue
        base = os.path.basename(urllib.parse.unquote(p.get("image_url") or ""))
        if not base:
            continue
        base = re.sub(r"^20\d{6}-(?=\d{6}-)", "", base)
        year, month = p["date"][:4], p["date"][5:7]
        d = IMG_ROOT / year / month
        d.mkdir(parents=True, exist_ok=True)
        dest = d / base
        if dest.exists():
            p["image_file"] = str(dest.relative_to(ROOT))
            n += 1
            continue
        url = urllib.parse.quote(p["image_url"], safe=":/")
        try:
            req = urllib.request.Request(url, headers=UA)
            img = scrape_gas.build_opener().open(req, timeout=30).read()
            dest.write_bytes(img)
            p["image_file"] = str(dest.relative_to(ROOT))
            n += 1
        except Exception as e:
            print(f"[warn] 图片下载失败 {p['date']}: {e}")
        time.sleep(0.1)
    return n


def refresh() -> dict:
    """抓取缺失月份的数据并重建全年 JSON，然后重新加载。"""
    with _lock:
        max_date = _cache["max_date"] or "2025/12/31"
    months = _months_since(max_date)
    summary = {"months": months, "scraped": 0, "new": 0, "total": 0, "untranslated": []}
    for ym in months:
        year, month = ym[:4], ym[4:]
        posts = scrape_gas.scrape_month(year, month)
        for p in posts:
            if p.get("sudokupad_direct"):
                p["sudokupad_url"] = p["sudokupad_direct"]
            elif p.get("solve_url"):
                p["sudokupad_url"] = scrape_gas.resolve(p["solve_url"])
        json.dump(posts, open(JSON_DIR / f"gas_{year}_{month}.json", "w", encoding="utf-8"),
                  ensure_ascii=False, indent=2)
        summary["scraped"] += len(posts)
    _rebuild_year_json()
    data = json.load(open(DATA_FILE, encoding="utf-8"))
    summary["images"] = _download_images(data)
    json.dump(data, open(DATA_FILE, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    data = load()
    summary["total"] = len(data)
    summary["new"] = _cache["total"]
    summary["untranslated"] = [p["date"] for p in data if not p.get("rules_cn")]
    return summary
