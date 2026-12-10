---
title: 网络
---


## 网络桥接

###  NetworkManager 命令行客户端

```bash
nmcli con show
nmcli con mod <连接名> ipv4.gateway 192.168.3.2
nmcli con up <连接名>
```