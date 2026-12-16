#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
从《数独存档2026.pdf》提取 2026/1/1–7/21 的现有中文规则。
思路：按 y 坐标把词聚类成"行"，行间大空隙分隔出"记录行组"，
再在组内按 x 分列（日期/作者/规则/链接）。
输出 json/archive_cn.json: [{date, author, cn, slug}]
"""
import json
import os
import re
import unicodedata

import pdfplumber

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PDF = os.path.join(ROOT, "source", "数独存档2026.pdf")
OUT = os.path.join(ROOT, "source", "json", "archive_cn.json")

AUTHOR_FIX = {
    "Wild Bill": "Wild Bill",
    "clover！": "clover！",
    "Philip Newman": "Philip Newman",
}


def norm_date(tok):
    tok = unicodedata.normalize("NFKC", tok).strip()
    m = re.fullmatch(r"26\.(\d{1,2})\.(\d{1,2})", tok)
    if m:
        return f"2026/{int(m.group(1)):02d}/{int(m.group(2)):02d}"
    m = re.fullmatch(r"2026/(\d{1,2})/(\d{1,2})", tok)
    if m:
        return f"2026/{int(m.group(1)):02d}/{int(m.group(2)):02d}"
    return None


def build_rows(words):
    """words: [(top, x0, text)] 已按 top 排序。
    以日期词为锚点，记录边界取相邻日期 top 的中点。"""
    date_tops = []  # (top, date)
    for top, x0, text in words:
        if x0 < 115:
            d = norm_date(text)
            if d:
                date_tops.append((top, d))
    if not date_tops:
        return []
    records = []
    n = len(date_tops)
    for i, (top, d) in enumerate(date_tops):
        if d > "2026/07/21":
            continue
        lo = top - 60 if i == 0 else (top + date_tops[i - 1][0]) / 2
        hi = 10**9 if i == n - 1 else (top + date_tops[i + 1][0]) / 2
        ws = [(x0, t) for t2, x0, t in words if lo <= t2 < hi]
        author = " ".join(t for x0, t in ws if 115 <= x0 < 175)
        author = re.sub(r"\s+", " ", author).strip()
        cn = "".join(unicodedata.normalize("NFKC", t) for x0, t in ws if 175 <= x0 < 355)
        link = "".join(t for x0, t in ws if x0 >= 355).replace("https://", "").strip()
        full = ("https://" + link).rstrip("/") if link else ""
        slug = link.rstrip("/").split("/")[-1] if link else ""
        records.append({"date": d, "author": author, "cn": cn, "link": full, "slug": slug})
    return records


def extract_pdf(min_date="2026/01/01", max_date="2026/07/21"):
    """从 PDF 提取 [min_date, max_date] 范围内的存档翻译。"""
    all_records = []
    pdf = pdfplumber.open(PDF)
    for page in pdf.pages:
        words = [(w["top"], w["x0"], w["text"]) for w in page.extract_words() if w["top"] > 80]
        words.sort(key=lambda w: (w[0], w[1]))
        all_records.extend(build_rows(words))
    pdf.close()
    kept = []
    for r in all_records:
        if not r["date"] or not (min_date <= r["date"] <= max_date):
            continue
        if not r["cn"]:
            continue
        author = AUTHOR_FIX.get(r["author"], r["author"])
        if author not in AUTHOR_FIX:
            continue
        kept.append({"date": r["date"], "author": author, "cn": r["cn"], "link": r.get("link", ""), "slug": r["slug"]})
    return kept


if __name__ == "__main__":
    kept = extract_pdf()
    json.dump(kept, open(OUT, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print(f"提取 {len(kept)} 条存档翻译 -> {OUT}")
    from collections import Counter
    print(Counter(r["author"] for r in kept))
    for r in kept[:5]:
        print(r["date"], "|", r["author"], "|", r["cn"][:35], "|", r["slug"][:45])
