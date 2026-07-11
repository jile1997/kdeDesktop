FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive
ENV LANG=C.UTF-8
ENV LC_ALL=C.UTF-8

RUN apt-get update && apt-get install -y --no-install-recommends \
    dbus dbus-x11 \
    udev kbd \
    # Xorg + 工具
    xserver-xorg-core \
    xserver-xorg-video-all \
    x11-xserver-utils \
    xauth xinit \
    mesa-utils \
    libgl1-mesa-dri libgl1-mesa-glx libegl1-mesa \
    # KDE Plasma (X11)
    plasma-desktop \
    kde-plasma-desktop \
    plasma-workspace \
    konsole dolphin \
    # 浏览器
    firefox \
    # 声音：PipeWire + Pulse 兼容 + 会话管理
    pipewire pipewire-pulse wireplumber \
    alsa-utils pavucontrol \
    fonts-dejavu \
    && rm -rf /var/lib/apt/lists/*

# Xorg: intel modesetting + glamor（可选但一般更稳）
RUN mkdir -p /etc/X11/xorg.conf.d && cat > /etc/X11/xorg.conf.d/10-intel.conf <<'EOF'
Section "Device"
  Identifier  "IntelGPU"
  Driver      "modesetting"
  Option      "AccelMethod" "glamor"
EndSection
EOF

# entrypoint.sh 会在 docker run 时用 -v 挂载到 /entrypoint.sh
CMD ["/entrypoint.sh"]
