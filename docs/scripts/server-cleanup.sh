#!/usr/bin/env bash
# ==============================================================================
# server-cleanup.sh — Linux 服务器常规空间清理
#
# 适用环境: Ubuntu 22.04 / 24.04，systemd + nginx + conda/npm 工具链
# 实测来源: catpd.cn (2026-12-10)，29G->18G，占用 76%->49%
#
# 设计原则:
#   1. 默认 dry-run，只统计不删除；加 --apply 才真正执行。
#   2. 只清"可再生"的缓存与"自有"的日志，不碰业务目录、不碰 conda 包源。
#   3. 用官方命令（journalctl --vacuum / conda clean / truncate），不用 rm -rf 扫目录。
#   4. 任何一步失败都继续往下走，最后汇总退出码，不因单点失败中断整轮。
#
# 用法:
#   scp server-cleanup.sh root@host:/root/
#   ssh root@host 'bash /root/server-cleanup.sh'              # 干跑，看能省多少
#   ssh root@host 'bash /root/server-cleanup.sh --apply'      # 真的清
#
# 常用参数:
#   --apply                       真正执行（默认 dry-run）
#   --journal-size=300M           journald 保留上限，默认 300M
#   --nginx-days=14               nginx 轮转日志保留天数，默认 14
#   --atop-days=7                 atop 采样保留天数，默认 7
#   --skip=pip,npm,conda,...      跳过指定步骤
#   --log-file=/var/log/xxx.log   --apply 时的日志路径（默认按时间戳生成，cron 建议固定路径）
#   --set-journal-limit          额外写入 journald 上限配置（防止日志再涨回去）
#   -h | --help                  查看帮助
#
# 退出码: 0 全部成功 / 1 有步骤报错 / 2 参数或环境错误
# ==============================================================================

set -uo pipefail

APPLY=0
JOURNAL_SIZE="300M"
NGINX_DAYS=14
ATOP_DAYS=7
SKIP=""
SET_JOURNAL_LIMIT=0
LOG_FILE="/var/log/ops-cleanup_$(date +%Y%m%d_%H%M%S).log"
ERRORS=0

for arg in "$@"; do
  case "$arg" in
    --apply)                 APPLY=1 ;;
    --journal-size=*)        JOURNAL_SIZE="${arg#*=}" ;;
    --nginx-days=*)          NGINX_DAYS="${arg#*=}" ;;
    --atop-days=*)           ATOP_DAYS="${arg#*=}" ;;
    --skip=*)                SKIP=",${arg#*=}," ;;
    --log-file=*)            LOG_FILE="${arg#*=}" ;;
    --set-journal-limit)     SET_JOURNAL_LIMIT=1 ;;
    -h|--help)               awk 'NR>1 && /^#/{sub(/^# ?/,"");print;next} NR>1{exit}' "$0"; exit 0 ;;
    *) echo "未知参数: $arg（-h 查看帮助）" >&2; exit 2 ;;
  esac
done

# ---------- 基础校验 ----------
[[ $EUID -eq 0 ]] || { echo "需要 root 权限执行" >&2; exit 2; }
command -v du >/dev/null || { echo "缺少 du" >&2; exit 2; }

# APPLY 时把全过程同时写入日志文件（终端照常输出）
if [[ $APPLY -eq 1 && -z "${_CLEANUP_TEE:-}" ]]; then
  export _CLEANUP_TEE=1
  exec > >(tee -a "$LOG_FILE") 2>&1
fi

# ---------- 输出工具 ----------
C_GRN=$'\033[32m'; C_YEL=$'\033[33m'; C_RED=$'\033[31m'; C_DIM=$'\033[2m'; C_RST=$'\033[0m'
[[ -t 1 ]] || { C_GRN=""; C_YEL=""; C_RED=""; C_DIM=""; C_RST=""; }

log()  { echo "$*"; }
step() { echo; echo "${C_GRN}== $* ==${C_RST}"; }
skip() { echo "${C_DIM}  -- 跳过 $1（参数指定或不存在）${C_RST}"; }
warn() { echo "${C_YEL}  !! $*${C_RST}"; }
err()  { echo "${C_RED}  xx $*${C_RST}"; ERRORS=$((ERRORS+1)); }

# 是否跳过某步骤
skipping() { [[ "$SKIP" == *",$1,"* ]]; }

# 目录大小，不存在返回 0
size_of() {
  if [[ -e "$1" ]]; then du -sh "$1" 2>/dev/null | cut -f1; else echo "0"; fi
}

# 执行或干跑。注意: 先捕获输出再判断退出码，
# 不能写成 `cmd | sed`，否则 $? 取到的是 sed 的状态，失败会被吞掉。
act() {
  local desc="$1" out; shift
  if [[ $APPLY -eq 1 ]]; then
    if out=$("$@" 2>&1); then
      [[ -n "$out" ]] && printf '%s\n' "$out" | sed 's/^/  /'
      echo "  ${C_GRN}done${C_RST} $desc"
    else
      [[ -n "$out" ]] && printf '%s\n' "$out" | sed 's/^/  /'
      err "$desc 执行失败"
    fi
  else
    echo "  ${C_DIM}[dry-run]${C_RST} $desc"
  fi
}

# ---------- 开始 ----------
echo "服务器清理脚本  $(date '+%F %T')"
echo "模式: $([[ $APPLY -eq 1 ]] && echo 'APPLY 实际执行' || echo 'DRY-RUN 仅统计')  主机: $(hostname)"
[[ $APPLY -eq 1 ]] && echo "日志: $LOG_FILE"

DF_BEFORE=$(df -h / | awk 'NR==2{print $3" / "$2" ("$5")"}')
declare -a REPORT=()

measure() { # measure <名称> <路径>
  REPORT+=("$1|$(size_of "$2")")
}

# 1. pip 缓存 ---------------------------------------------------------------
step "1. pip 缓存 /root/.cache/pip"
measure "pip 缓存" /root/.cache/pip
if skipping pip; then
  skip "pip 缓存"
elif [[ -d /root/.cache/pip ]]; then
  act "删除 pip 下载缓存（重装依赖时才需重新下载）" \
      bash -c 'rm -rf /root/.cache/pip && mkdir -p /root/.cache/pip'
else
  skip "pip 缓存目录不存在"
fi

# 2. systemd journal -------------------------------------------------------
step "2. systemd journal（保留上限 $JOURNAL_SIZE）"
if skipping journal; then
  skip "journal"
else
  echo "  当前: $(journalctl --disk-usage 2>/dev/null | grep -oE '[0-9.]+[KMG]' | tail -1)"
  if [[ $APPLY -eq 1 ]]; then
    journalctl --vacuum-size="$JOURNAL_SIZE" 2>&1 | tail -2 | sed 's/^/  /'
  else
    echo "  ${C_DIM}[dry-run]${C_RST} journalctl --vacuum-size=$JOURNAL_SIZE"
  fi
fi

# 3. conda 包缓存 ----------------------------------------------------------
step "3. conda 包缓存"
CONDA_BIN=""
for c in /home/miniconda3/bin/conda /opt/miniconda3/bin/conda /root/miniconda3/bin/conda; do
  [[ -x "$c" ]] && CONDA_BIN="$c" && break
done
[[ -z "$CONDA_BIN" ]] && CONDA_BIN=$(command -v conda 2>/dev/null || true)
CONDA_PKGS=$(dirname "$(dirname "${CONDA_BIN:-/home/miniconda3/bin/conda}")")/pkgs
measure "conda 包缓存" "$CONDA_PKGS"
if skipping conda || [[ -z "$CONDA_BIN" ]]; then
  skip "conda（未安装或已指定跳过）"
else
  echo "  ${C_DIM}注意: 只清未在用的包；环境正在硬链接的包源不动，du 仍会算进去${C_RST}"
  act "conda clean --all（清无用包与索引缓存）" \
      "$CONDA_BIN" clean --all -y
fi

# 4. npm 缓存 --------------------------------------------------------------
step "4. npm 缓存 /root/.npm"
measure "npm 缓存" /root/.npm
if skipping npm; then
  skip "npm 缓存"
elif [[ -d /root/.npm ]]; then
  act "删除 _cacache 与 _logs（重装依赖时才需重新下载）" \
      bash -c 'rm -rf /root/.npm/_cacache /root/.npm/_logs'
else
  skip "npm 缓存目录不存在"
fi

# 5. 云效 runner 日志 ------------------------------------------------------
step "5. 云效 runner 流水线日志"
RUNNER_LOGS=$(find /root/yunxiao -type f -path '*/runner/__flow_logs/runner.log' 2>/dev/null)
if skipping runner; then
  skip "runner 日志"
elif [[ -z "$RUNNER_LOGS" ]]; then
  skip "未找到 runner.log"
else
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    echo "  $f $(size_of "$f")"
    # 只截断不删除：文件没了 runner 服务会写入失败
    act "截断 $f（保留 inode）" truncate -s 0 "$f"
  done <<< "$RUNNER_LOGS"
fi

# 6. nginx 日志 ------------------------------------------------------------
step "6. nginx 日志（轮转保留 $NGINX_DAYS 天）"
measure "nginx 日志" /var/log/nginx
if skipping nginx || [[ ! -d /var/log/nginx ]]; then
  skip "nginx 日志"
else
  # 6.1 未压缩的历史轮转文件先压缩
  shopt -s nullglob
  for f in /var/log/nginx/*.log.[0-9]*; do
    [[ "$f" == *.gz ]] && continue
    [[ -f "$f" ]] || continue
    echo "  压缩 $f $(size_of "$f")"
    act "gzip $f" gzip -f "$f"
  done
  shopt -u nullglob
  # 6.2 删除过期轮转
  echo "  过期轮转: $(find /var/log/nginx -name '*.gz' -mtime +"$NGINX_DAYS" 2>/dev/null | wc -l) 个"
  act "删除 $NGINX_DAYS 天前的 *.gz 轮转日志" \
      find /var/log/nginx -name '*.gz' -mtime +"$NGINX_DAYS" -delete
  # 当前 access.log 不碰，由 logrotate 负责
fi

# 7. atop 采样 -------------------------------------------------------------
step "7. atop 采样日志（保留 $ATOP_DAYS 天）"
measure "atop 日志" /var/log/atop
if skipping atop || [[ ! -d /var/log/atop ]]; then
  skip "atop"
else
  echo "  过期采样: $(find /var/log/atop -name 'atop_*' -mtime +"$ATOP_DAYS" 2>/dev/null | wc -l) 个"
  act "删除 $ATOP_DAYS 天前的 atop_* 采样文件" \
      find /var/log/atop -name 'atop_*' -mtime +"$ATOP_DAYS" -delete
fi

# 8. 可选：固化 journald 上限 ---------------------------------------------
if [[ $SET_JOURNAL_LIMIT -eq 1 ]]; then
  step "8. 固化 journald 上限"
  DROPIN=/etc/systemd/journald.conf.d/99-size.conf
  if [[ $APPLY -eq 1 ]]; then
    mkdir -p /etc/systemd/journald.conf.d
    printf '[Journal]\nSystemMaxUse=%s\n' "$JOURNAL_SIZE" > "$DROPIN"
    systemctl restart systemd-journald && echo "  done 写入 $DROPIN 并重启 journald"
  else
    echo "  ${C_DIM}[dry-run]${C_RST} 写入 $DROPIN 并重启 journald"
  fi
fi

# ---------- 汇总 ----------
step "结果"
DF_AFTER=$(df -h / | awk 'NR==2{print $3" / "$2" ("$5")"}')
echo "  清理前: $DF_BEFORE"
echo "  清理后: $DF_AFTER"
echo
printf "  %-16s %s\n" "项目" "占用"
for row in "${REPORT[@]}"; do
  printf "  %-16s %s\n" "${row%%|*}" "${row##*|}"
done

if [[ $APPLY -eq 1 ]]; then
  echo
  echo "  服务健康检查:"
  for s in nginx systemd-journald docker mariadb; do
    if systemctl list-unit-files "$s.service" >/dev/null 2>&1 && systemctl is-active --quiet "$s"; then
      echo "    ${C_GRN}active${C_RST}   $s"
    fi
  done
  command -v nginx >/dev/null && echo "    $(nginx -t 2>&1 | tail -1)"
fi

if [[ $ERRORS -gt 0 ]]; then
  echo
  echo "${C_YEL}完成，但有 $ERRORS 个步骤失败，请核对上方输出${C_RST}"
  [[ $APPLY -eq 1 ]] && { echo "日志: $LOG_FILE"; }
  exit 1
fi

echo
echo "${C_GRN}完成，无异常。${C_RST}"
if [[ $APPLY -eq 0 ]]; then
  echo "以上均为 dry-run 统计，确认无误后加 --apply 执行。"
fi
exit 0