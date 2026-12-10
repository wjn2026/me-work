---
title: Scheduler Prefect
---


## [Prefect](https://www.prefect.io/docs/v3/get-started/install){target="_blank"}

### 安装

=== "服务端"

    ``` 
    pip install prefect
    ```

=== "客户端"

    ``` 
    pip install prefect-client
    ```

??? tip "prefect-server.service"

    ```
    [Unit]
    Description=Prefect Server
    After=network-online.target postgresql.service
    Wants=network-online.target

    [Service]
    Type=simple
    User=wjn
    Group=wjn
    WorkingDirectory=/home/wjn/cs_prefect

    # 关键环境变量：必须显式声明，systemd 不读取 .bashrc
    Environment="PREFECT_API_HOST=0.0.0.0"
    Environment="PREFECT_API_PORT=4200"
    Environment="PREFECT_UI_API_URL=http://192.168.3.140:4200/api"
    Environment="PYTHONUNBUFFERED=1"
    Environment="PATH=/home/wjn/cs_prefect/.venv/bin:/usr/bin:/bin"

    # 用 venv 里的绝对路径，不走 shell
    ExecStart=/home/wjn/cs_prefect/.venv/bin/prefect server start --host 0.0.0.0 --port 4200

    Restart=always
    RestartSec=10

    StandardOutput=journal
    StandardError=journal

    NoNewPrivileges=true
    PrivateTmp=true

    [Install]
    WantedBy=multi-user.target
    ```


### [配置](https://www.prefect.io/docs/v3/how-to-guides/configuration/manage-settings){target="_blank"}

> prefect config set ```<setting>=<value>```

* 设置ip端口

```
prefect config set PREFECT_SERVER_API_HOST=192.168.3.140
```


### Work Pools

* 创建 work pool
```
prefect work-pool create prod-pool --type process
```
* 启动 worker
```
prefect worker start --pool "prod-pool"
```

??? tip "prefect-worker.service"

    ```
    [Unit]
    Description=Prefect Worker (prod-pool)
    After=network-online.target
    Wants=network-online.target

    [Service]
    Type=simple
    User=wjn
    Group=wjn
    WorkingDirectory=/home/wjn/cs_prefect

    # 关键：环境变量必须显式声明，systemd 不会读取你的 .bashrc
    Environment="PREFECT_API_URL=http://192.168.3.140:4200/api"
    Environment="PATH=/home/wjn/cs_prefect/.venv/bin:/usr/bin:/bin"
    Environment="PYTHONUNBUFFERED=1"

    # 直接用 venv 里的 prefect 绝对路径，不依赖 source activate
    ExecStart=/home/wjn/cs_prefect/.venv/bin/prefect worker start --pool prod-pool --type process

    # 崩溃自动重启
    Restart=always
    RestartSec=10

    # 日志交给 journald
    StandardOutput=journal
    StandardError=journal

    # 安全加固
    NoNewPrivileges=true
    PrivateTmp=true

    [Install]
    WantedBy=multi-user.target
    ```

### prefect.yaml 声明式部署

```
cs_prefect/
├── flows/
│   └── main.py          # 纯业务代码，不含任何 deploy/serve 调用
├── prefect.yaml         # 部署声明（调度、镜像、参数都在这里）
└── requirements.txt
```

```
from prefect import flow, task
from prefect.logging import get_run_logger
from datetime import datetime


@task(retries=2, retry_delay_seconds=10)
def hello():
    logger = get_run_logger()
    logger.info(f"hello current time is {datetime.now().isoformat(' ')}")


@flow
def main() -> None:
    hello()
```
```
deployments:
  - name: hello-minute
    entrypoint: flows/main.py:main
    work_pool:
      name: prod-pool
      type: process
    schedules:
      - interval: 60          # 每 60 秒
        # 或者用 cron: "* * * * *"
    tags:
      - prod
      - hello
    parameters: {}
    description: 每分钟打印当前时间
```

cron 指定时区
```
    schedules:
      - cron: "0 1 * * *"    # 每天凌晨 1 点执行
        timezone: "Asia/Shanghai"
```




## 样例

```
from prefect import flow, task
from prefect.logging import get_run_logger
from prefect.futures import wait
from prefect.task_runners import ThreadPoolTaskRunner
from prefect.tasks import task_input_hash  # 引入缓存键生成器
from datetime import timedelta              # 引入时间模块
import subprocess

def run_docker_cmd(cmd: list, task_name: str):
    logger = get_run_logger()
    logger.info(f"[{task_name}] 开始执行命令: {' '.join(cmd)}")
    result = subprocess.run(cmd, capture_output=True, text=True, check=True)
    logger.info(f"[{task_name}] 执行成功！")
    return result.stdout

def run_datax_job(json_file: str, task_name: str):
    cmd = [
        "docker", "run", "--rm",
        "-v", f"/data/etl/{json_file}:/job.json",
        "--add-host", "db.shingi:10.10.8.45",
        "datax-yd", "/job.json"
    ]
    return run_docker_cmd(cmd, task_name)

# ==========================================
# 核心改动：为 DataX 任务增加缓存配置
# ==========================================
@task(name="拉取组织机构数据", retries=0, cache_key_fn=task_input_hash, cache_expiration=timedelta(days=1))
def get_zzjg():
    return run_datax_job("ods_sjzx_zzjg.json", "组织机构数据")

@task(name="拉取班级数据", retries=0, cache_key_fn=task_input_hash, cache_expiration=timedelta(days=1))
def get_bj():
    return run_datax_job("ods_sjzx_bj.json", "班级数据")

@task(name="拉取学生数据", retries=0, cache_key_fn=task_input_hash, cache_expiration=timedelta(days=1))
def get_xs():
    return run_datax_job("ods_sjzx_xs.json", "学生数据")

@task(name="拉取教职工数据", retries=0, cache_key_fn=task_input_hash, cache_expiration=timedelta(days=1))
def get_jzg():
    return run_datax_job("ods_sjzx_jzg.json", "教职工数据")

@task(retries=0)
def run_etl(task_name: str, **dependencies):
    cmd = [
        "docker", "run", "--rm",
        "--add-host", "db.shingi:10.10.8.45",
        "etl-yd",
        "--conf", "config/config_pro.yaml",
        "--task", task_name
    ]
    return run_docker_cmd(cmd, f"ETL任务({task_name})")

@flow(
    name="数据中心数据清洗", 
    log_prints=True,
    task_runner=ThreadPoolTaskRunner(max_workers=6) 
)
def main():
    logger = get_run_logger()
    logger.info("开始执行数据清洗流程...")
    
    # 1. 提交 DataX 任务（第二次运行时会直接命中缓存）
    future_zzjg = get_zzjg.submit()
    future_bj = get_bj.submit()
    future_xs = get_xs.submit()
    future_jzg = get_jzg.submit()
    
    # 2. 提交下游 ETL 任务
    future_depart = run_etl.with_options(name="ETL任务(t_depart)").submit(
        task_name="t_depart", 
        dep_zzjg=future_zzjg, 
        dep_bj=future_bj
    )
    
    future_user = run_etl.with_options(name="ETL任务(t_user)").submit(
        task_name="t_user", 
        dep_xs=future_xs, 
        dep_jzg=future_jzg
    )
    
    # 3. 等待所有任务达到终止状态
    all_futures = [future_zzjg, future_bj, future_xs, future_jzg, future_depart, future_user]
    wait(all_futures)
    
    # 4. 【核心修复】检查每个任务的结果，如果有失败，会在这里抛出异常导致 Flow 失败
    for future in all_futures:
        # 调用 result() 会触发异常抛出（如果任务失败的话）
        future.result() 
        
    logger.info("所有任务已完成且无异常。")


```