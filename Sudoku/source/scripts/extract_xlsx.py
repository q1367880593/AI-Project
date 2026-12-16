#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""解析《导出.xlsx》存档表：规则文本被自动换行拆成多行，合并回完整文本。
输出 json/archive_cn.json: [{date, author, cn, link, slug}]"""
import json
import os
import re
import datetime

import openpyxl

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
XLSX = os.path.join(ROOT, "source", "导出.xlsx")
OUT = os.path.join(ROOT, "source", "json", "archive_cn.json")

AUTHOR_MAP = {"Wild Bill": "Wild Bill", "clover！": "clover！", "Philip Newman": "Philip Newman"}


def norm_date(v):
    if v is None:
        return None
    if isinstance(v, datetime.datetime):
        return f"{v.year}/{v.month:02d}/{v.day:02d}"
    s = str(v).strip()
    m = re.fullmatch(r"26\.(\d{1,2})\.(\d{1,2})", s)
    if m:
        return f"2026/{int(m.group(1)):02d}/{int(m.group(2)):02d}"
    m = re.fullmatch(r"2026/(\d{1,2})/(\d{1,2})", s)
    if m:
        return f"2026/{int(m.group(1)):02d}/{int(m.group(2)):02d}"
    return None


wb = openpyxl.load_workbook(XLSX, data_only=True)
ws = wb["Sheet1"]

records = []
cur = None
for row in ws.iter_rows(min_row=2, values_only=True):
    d_raw, author_raw, rule_raw, link_raw = (row + (None,) * 4)[:4]
    d = norm_date(d_raw)
    if d:
        if cur:
            records.append(cur)
        cur = {"date": d,
               "author": str(author_raw).strip() if author_raw else "",
               "cn": "",
               "link": str(link_raw).strip() if link_raw else ""}
    if cur is None:
        continue
    if rule_raw:
        cur["cn"] += str(rule_raw).strip()
    if link_raw and not cur["link"]:
        cur["link"] = str(link_raw).strip()
if cur:
    records.append(cur)

# 清理：去第X题前缀、规范作者、slug
kept = []
for r in records:
    cn = re.sub(r"^第[一二三四五六七八九十]+题[:：]", "", r["cn"])
    author = AUTHOR_MAP.get(r["author"], r["author"])
    if author not in AUTHOR_MAP:
        continue
    link = (r["link"] or "").replace("https://", "").strip()
    if link and not link.startswith("sudokupad"):
        link = ""
    full = ("https://" + link).rstrip("/") if link else ""
    slug = link.rstrip("/").split("/")[-1] if link else ""
    kept.append({"date": r["date"], "author": author, "cn": cn, "link": full, "slug": slug})

# xlsx 已覆盖 1/1–7/21，无需 PDF 补充；但若 xlsx 有缺，用 PDF 兜底
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extract_archive import extract_pdf
pdf_rows = extract_pdf("2026/01/01", "2026/07/21")
have = {(r["date"], r["author"], r["slug"]) for r in kept}
for r in pdf_rows:
    if (r["date"], r["author"], r["slug"]) not in have:
        kept.append(r)
kept.sort(key=lambda r: (r["date"], r["author"], r["slug"]))

json.dump(kept, open(OUT, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print(f"合并后共 {len(kept)} 条记录 -> {OUT}")
print("范围:", kept[0]["date"], "->", kept[-1]["date"])
from collections import Counter
print(Counter(r["author"] for r in kept))
empty = [r for r in kept if not r["cn"]]
print("空规则条数:", len(empty), [r["date"] for r in empty][:10])
for r in kept[:3]:
    print(r["date"], "|", r["author"], "|", r["cn"][:45], "|", r["slug"][:40])
