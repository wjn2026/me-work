---
title: Python
---


## venv

!!! tip 
    venv 环境不能迁移使用

### venv 没有激活环境的脚本

```
sudo apt install python3-venv
```

**激活环境**

```
source .venv/bin/activate
```

deactivate

## conda


### install


https://www.anaconda.com/docs/getting-started/miniconda/main

=== "linux"

    ```
    mkdir -p ~/miniconda3
    wget https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh -O ~/miniconda3/miniconda.sh
    bash ~/miniconda3/miniconda.sh -b -u -p ~/miniconda3
    rm ~/miniconda3/miniconda.sh
    ```

    ```
    source ~/miniconda3/bin/activate
    ```
    ```
    conda init --all
    ```


### Use

删除环境

```
conda remove -n xinference --all
```


指定镜像

conda install 包名 -c defaults

### 普通用户使用

* 把 Conda 初始化写进自己的 shell 配置
```
echo 'source /opt/miniconda3/etc/profile.d/conda.sh' >> ~/.bashrc
```
* 刷新
```
source ~/.bashrc
```

* 测试

```
conda activate 
```

### 命令

conda env remove -n aidog


conda create --name aidog --clone aidogs
conda remove --name aidogs --all


### 环境迁移


=== "ubuntu"

    conda-pack -n aidog -o aidog_env.tar.gz

conda install -c conda-forge conda-pack

* 打包环境
conda pack -n aidog -o aidog.tar.gz

conda-pack -n aidog -o aidog_env.tar.gz

拷贝到新机器 envs 下

* 解压

=== "powershell"

    mkdir aidog
    tar -xzvf C:\Users\juwei\Downloads\aidog.tar.gz -C aidog

* 修复路径
cd D:\envs\aidog
Scripts\conda-unpack.exe

## pip

```
-i https://mirrors.aliyun.com/pypi/simple/ --trusted-host=mirrors.aliyun.com
```