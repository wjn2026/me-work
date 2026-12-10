---
title: Docker File
---

    
[Dockerfile reference](https://docs.docker.com/reference/dockerfile/){target="_blank"}


!!! tip "Entrypoint和CMD的区别"

    - CMD: 在 docker run 后面直接加命令即可完全覆盖
    - ENTRYPOINT: 默认不会被覆盖，docker run 后面的参数会作为参数传递给它




## 案例

### java





### python 

=== "base"

    ```
    FROM python:3.11-slim

    COPY requirements.txt /app/requirements.txt
    WORKDIR /app
    RUN pip install --no-cache-dir -r requirements.txt
    COPY . /app

    CMD ["python", "main.py"]
    ```

=== "uv"

    ```
    FROM astral/uv:python3.12-bookworm-slim as build

    COPY pyproject.toml /app/
    WORKDIR /app
    RUN uv sync
    COPY . /app/
    CMD [".venv/bin/python", "main.py"]

    ```