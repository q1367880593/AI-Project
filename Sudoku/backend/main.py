#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""数独存档后端：FastAPI 接口 + 静态前端。
启动: .venv/bin/uvicorn backend.main:app --host 127.0.0.1 --port 8000
"""
import sys
import threading
from contextlib import asynccontextmanager
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))  # 保证可导入 service

from fastapi import FastAPI
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel

import service

ROOT = Path(__file__).resolve().parent.parent


class StatusIn(BaseModel):
    date: str
    done: bool
    time_sec: int = 0


@asynccontextmanager
async def lifespan(app: FastAPI):
    service.load()
    if service.is_stale():
        # 后台自动拉取，不阻塞启动
        threading.Thread(target=service.refresh, daemon=True).start()
    yield


app = FastAPI(title="每日数独存档", lifespan=lifespan)


@app.get("/api/meta")
def api_meta():
    return service.meta()


@app.get("/api/puzzles")
def api_puzzles():
    return service.puzzles()


@app.post("/api/refresh")
def api_refresh():
    try:
        return JSONResponse(service.refresh())
    except Exception as e:  # 抓取失败时给出明确错误
        return JSONResponse({"error": f"{type(e).__name__}: {e}"}, status_code=500)


@app.post("/api/status")
def api_status(st: StatusIn):
    return service.set_status(st.date, st.done, st.time_sec)


# 静态资源：截图 与 前端页面（放在最后挂载，避免遮蔽 /api）
app.mount("/img", StaticFiles(directory=ROOT / "source" / "images"), name="img")
app.mount("/", StaticFiles(directory=ROOT / "front", html=True), name="web")
