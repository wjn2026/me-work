---
title: Docker Compose
---

```
services:
  school-etl:
    build:
      context: .
      dockerfile: Dockerfile
    image: school-etl   # 指定镜像名称和标签
```