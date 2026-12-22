---
title: Docker
---


## docker 安装


=== "Ubuntu"

    ```shell
    # step 1: 安装必要的一些系统工具
    sudo apt-get update
    sudo apt-get install ca-certificates curl gnupg

    # step 2: 信任 Docker 的 GPG 公钥
    sudo install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://mirrors.aliyun.com/docker-ce/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    sudo chmod a+r /etc/apt/keyrings/docker.gpg

    # Step 3: 写入软件源信息
    echo \
      "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://mirrors.aliyun.com/docker-ce/linux/ubuntu \
      "$(. /etc/os-release && echo "$VERSION_CODENAME")" stable" | \
      sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

    # Step 4: 安装Docker
    sudo apt-get update
    sudo apt-get install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    ```

=== "Binaries安装"

    https://docs.docker.com/engine/install/binaries/#install-static-binaries

    ```shell
    wget https://download.docker.com/linux/static/stable/x86_64/docker-26.1.4.tgz
    tar -xzvf docker-26.1.4.tgz
    sudo cp docker/* /usr/bin/
    ```

    `sudo vi /etc/systemd/system/docker.service`

    ```ini
    [Unit]
    Description=Docker Application Container Engine
    Documentation=https://docs.docker.com
    # BindsTo=containerd.service
    # After=network-online.target firewalld.service containerd.service
    After=network-online.target firewalld.service
    Wants=network-online.target
    # Requires=docker.socket

    [Service]
    Type=notify
    # the default is not to use systemd for cgroups because the delegate issues still
    # exists and systemd currently does not support the cgroup feature set required
    # for containers run by docker
    # ExecStart=/usr/bin/dockerd -H fd:// --containerd=/run/containerd/containerd.sock
    ExecStart=/usr/bin/dockerd
    ExecReload=/bin/kill -s HUP $MAINPID
    TimeoutSec=0
    RestartSec=2
    Restart=always

    # Note that StartLimit* options were moved from "Service" to "Unit" in systemd 229.
    # Both the old, and new location are accepted by systemd 229 and up, so using the old location
    # to make them work for either version of systemd.
    StartLimitBurst=3

    # Note that StartLimitInterval was renamed to StartLimitIntervalSec in systemd 230.
    # Both the old, and new name are accepted by systemd 230 and up, so using the old name to make
    # this option work for either version of systemd.
    StartLimitInterval=60s

    # Having non-zero Limit*s causes performance problems due to accounting overhead
    # in the kernel. We recommend using cgroups to do container-local accounting.
    LimitNOFILE=infinity
    LimitNPROC=infinity
    LimitCORE=infinity

    # Comment TasksMax if your systemd version does not support it.
    # Only systemd 226 and above support this option.
    # TasksMax=infinity

    # set delegate yes so that systemd does not reset the cgroups of docker containers
    Delegate=yes

    # kill only the docker process, not all processes in the cgroup
    KillMode=process

    [Install]
    WantedBy=multi-user.target
    ```

    ```shell
    systemctl daemon-reload
    ```

    1. docker-compose

    https://docs.docker.com/compose/install/linux/#install-the-plugin-manually

    ```shell
    DOCKER_CONFIG=${DOCKER_CONFIG:-$HOME/.docker}
    mkdir -p $DOCKER_CONFIG/cli-plugins
    curl -SL https://github.com/docker/compose/releases/download/v2.32.0/docker-compose-linux-x86_64 -o $DOCKER_CONFIG/cli-plugins/docker-compose

    chmod +x $DOCKER_CONFIG/cli-plugins/docker-compose
    ```



-e TZ=Asia/Shanghai


打包容器

docker save openjdk:8u342-slim -o openjdk-8u342-slim.tar

调试镜像

docker run --rm -it 镜像名 /bin/bash

docker run --rm -it --entrypoint /bin/bash 镜像名

## 执行shell

```
docker exec 容器名 sh -c 'echo "2026-04-08" > /etc/nginx/license.valid'
```

```
docker exec  容器名 sh -c 'rm -rf /etc/nginx/license.valid'
```
## 清理

```
docker system prune -a -f
```


## 网络

=== "docker run"

    ```
    docker run --add-host=<域名>:<IP地址>  镜像名
    ```

=== "docker compose"

    ```
    version: '3.8'
    services:
    app:
        image: your-image
        extra_hosts:
        - "db.local:192.168.1.100"
        - "host.docker.internal:host-gateway"
    ```

## 所有用户使用

groupadd docker
usermod -aG docker shingi
newgrp docker


## 阿里云acr

```
docker login --username=wjn_0918 registry.cn-hangzhou.aliyuncs.com

docker pull registry.cn-hangzhou.aliyuncs.com/wjn0918/ai:[镜像版本号]
```