FROM python:3.13-slim

WORKDIR /app

# 仅安装运行时依赖；代码与数据通过 -v 挂载整个项目目录提供
RUN pip install --no-cache-dir fastapi uvicorn beautifulsoup4 lxml

EXPOSE 8000
CMD ["uvicorn", "backend.main:app", "--host", "0.0.0.0", "--port", "8000"]
