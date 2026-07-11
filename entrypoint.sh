#!/usr/bin/env bash
set -euo pipefail

# ====== 启动时创建普通用户（幂等）======
USER_NAME="${USER_NAME:-jile1997}"
USER_PASS="${USER_PASS:-123456}"

if ! id -u "$USER_NAME" >/dev/null 2>&1; then
  useradd -m -s /bin/bash -G video,audio,render,tty "$USER_NAME"
  echo "${USER_NAME}:${USER_PASS}" | chpasswd
fi
# =======================================

export DISPLAY="${DISPLAY:-:0}"

# tty7（可通过环境变量 VT 覆盖）
VT="${VT:-7}"
TTY="/dev/tty${VT}"

# 供 pipewire 使用的 runtime dir（容器里没 systemd-logind 时自己建）
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp/xdg-runtime}"
mkdir -p "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"

# dbus runtime dir
mkdir -p /run/dbus
chown messagebus:messagebus /run/dbus 2>/dev/null || true

# 基本检查（按你原逻辑保留）
for p in /dev/dri/card0 /dev/dri/renderD128; do
  if [ ! -e "$p" ]; then
    echo "[ERR] 缺少 $p：请确认 docker run 已映射 /dev/dri" >&2
    exit 1
  fi
done

if [ ! -e /dev/snd ]; then
  echo "[ERR] 缺少 /dev/snd：请确认 docker run 已映射 /dev/snd" >&2
  exit 1
fi

if [ ! -e "$TTY" ]; then
  echo "[ERR] 缺少 $TTY：请确认 docker run 已映射 /dev/tty${VT}" >&2
  exit 1
fi

# dbus system（plasma/很多组件依赖）
if ! pgrep -x dbus-daemon >/dev/null 2>&1; then
  mkdir -p /run/dbus
  dbus-daemon --system --fork
fi

# 清理可能残留的 X lock
rm -f /tmp/.X0-lock /tmp/.X11-unix/X0 || true

echo "[INFO] 启动 Xorg 到 vt${VT}..."
Xorg "$DISPLAY" \
  vt"$VT" \
  -keeptty \
  -novtswitch \
  -nolisten tcp \
  -configdir /etc/X11/xorg.conf.d \
  +extension GLX +extension RANDR +extension RENDER \
  &

# 等 X ready
for _ in $(seq 1 80); do
  if xdpyinfo >/dev/null 2>&1; then
    break
  fi
  sleep 0.1
done
if ! xdpyinfo >/dev/null 2>&1; then
  echo "[ERR] Xorg 没起来，检查容器输出或 /var/log/Xorg.0.log" >&2
  exit 1
fi

# 用 su 切到普通用户启动（避免 sudo/audit 相关问题）
exec su - "$USER_NAME" -c "env \
  DISPLAY='$DISPLAY' \
  XDG_RUNTIME_DIR='$XDG_RUNTIME_DIR' \
  PULSE_RUNTIME_PATH='$XDG_RUNTIME_DIR/pulse' \
  bash -lc '
set -e

mkdir -p \"\$XDG_RUNTIME_DIR\" \"\$PULSE_RUNTIME_PATH\"
chmod 700 \"\$XDG_RUNTIME_DIR\" \"\$PULSE_RUNTIME_PATH\"

pipewire >/tmp/pipewire.log 2>&1 &
wireplumber >/tmp/wireplumber.log 2>&1 &
pipewire-pulse >/tmp/pipewire-pulse.log 2>&1 &

sleep 1

exec dbus-run-session -- startplasma-x11
'"
