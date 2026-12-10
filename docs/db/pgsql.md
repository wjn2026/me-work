---
title: PostgreSQL
---
## 安装


=== "docker compose"

    === "13"
        ```
        # Use postgres/example user/password credentials
        version: '3.1'
        services:
            db:
                image: postgres:13
                restart: always
                network_mode: "host"
                environment:
                    POSTGRES_PASSWORD: Pgsql@2024
                    TZ: Asia/Shanghai
                volumes:
                    - ./data:/var/lib/postgresql/data
        ```

    === "18"
        ```
        # Use postgres/example user/password credentials
        version: '3.1'
        services:
            db:
                image: postgres:18
                restart: always
                network_mode: "host"
                environment:
                    POSTGRES_PASSWORD: Pgsql@2024
                    TZ: Asia/Shanghai
                volumes:
                    - ./data:/var/lib/postgresql
        ```

| 命令 | 说明 |
| :--- | :--- |
| `\l` | 列出所有数据库<websource>source_group_web_2</websource> |
| `\c dbname` | 切换到指定的数据库<websource>source_group_web_3</websource> |
| `\conninfo` | 显示当前连接的详细信息（库、用户、IP等）<websource>source_group_web_4</websource> |
| `\dt` | 列出当前数据库中的所有表<websource>source_group_web_5</websource> |
| `\d table_name` | 查看指定表的结构（字段、类型、索引、约束等）<websource>source_group_web_6</websource> |
| `\dn` | 列出所有模式（Schema）<websource>source_group_web_7</websource> |
| `\di` | 列出所有索引<websource>source_group_web_8</websource> |
| `\dv` | 列出所有视图<websource>source_group_web_9</websource> |
| `\du` | 列出所有角色/用户及其权限<websource>source_group_web_10</websource> |

