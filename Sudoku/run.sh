#!/bin/bash
# 启动数独存档服务：首次自动创建 venv 并安装依赖
cd "$(dirname "$0")"

if [ ! -d .venv ]; then
  echo "[setup] 创建虚拟环境 .venv ..."
  python3 -m venv .venv
fi
source .venv/bin/activate

if ! python -c "import fastapi, uvicorn, bs4, lxml" 2>/dev/null; then
  echo "[setup] 安装 fastapi / uvicorn / beautifulsoup4 / lxml ..."
  pip install --quiet fastapi uvicorn beautifulsoup4 lxml
fi

echo "[run] 服务已启动: http://127.0.0.1:8000  (Ctrl+C 停止)"
exec uvicorn backend.main:app --host 127.0.0.1 --port 8000
