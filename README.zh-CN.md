# 麒麟 V10 旧世界 LoongArch64 Flutter SDK

[English](README.md)

本仓库发布并验证适用于银河麒麟 V10 旧世界 LoongArch64 系统的 Flutter
SDK。

## 当前版本

| 组件 | 版本 |
| --- | --- |
| Flutter | `3.46.0-1.0.pre-328` |
| Framework/Engine revision | `1215a75c452ad31502e146f8e621c70b3f2b3689` |
| Dart SDK | `3.13.0-edge.bede5b5178ecb4e0307a9ad81a8026abcf34df24` |
| Linux 包架构名 | `loongarch64` |
| Flutter target platform | `linux-loong64` |
| 动态加载器 | `/lib64/ld.so.1` |

SDK 使用旧世界 LoongArch64 构建路线生成，并在银河麒麟 V10 SP1 上完成完整
验证。麒麟发布资产与对应的旧世界通用 SDK 字节一致，只使用麒麟专用文件名标明
已验证的目标平台。

此 SDK 不能用于新世界龙芯系统。新世界使用 `loong64` 包架构名，动态加载器通常
为 `/lib64/ld-linux-loongarch-lp64d.so.1`。

## 安装

先确认系统属于旧世界：

```bash
uname -m
readelf -l /bin/ls | grep interpreter
```

预期结果为 `loongarch64` 和 `/lib64/ld.so.1`。

安装 Flutter Linux 桌面构建依赖：

```bash
sudo apt-get update
sudo apt-get install -y \
  g++ clang cmake ninja-build git pkg-config \
  libgtk-3-dev libfontconfig1-dev libepoxy-dev \
  libgl1-mesa-dev libegl1-mesa-dev liblzma-dev \
  curl wget unzip xz-utils zip
```

下载并校验 SDK：

```bash
version=3.46.0-1.0.pre-328
base=https://github.com/Flutter-Dart-loong64/flutter-kylin-v10-loongarch64-releases/releases/download/v$version
archive=flutter-$version-loongarch64-oldworld-kylin-v10-sp1.tar.gz

wget "$base/$archive"
wget "$base/$archive.sha256"
sha256sum -c "$archive.sha256"
install_dir="$HOME/flutter-sdk"
mkdir -p "$install_dir"
tar -xzf "$archive" -C "$install_dir"
```

根据实际解压位置设置环境变量：

```bash
install_dir="$HOME/flutter-sdk"
export PATH="$install_dir/flutter/bin:$PATH"
export FLUTTER_GIT_URL="https://github.com/Flutter-Dart-loong64/flutter.git"
```

如果当前网络无法稳定访问 `pub.dev`，在首次执行 Flutter 命令前设置可用镜像：

```bash
export PUB_HOSTED_URL="https://pub.flutter-io.cn"
```

SDK 内已经包含 LoongArch native-assets 本地包。Flutter tool 的公开依赖会在首次
使用时解析到当前用户的 Pub cache，不依赖构建机器的用户目录。

启用 Linux 桌面并检查环境：

```bash
flutter config --enable-linux-desktop
flutter --version --no-version-check
flutter doctor -v --no-version-check
```

## 构建 Linux 应用

```bash
flutter create --platforms=linux my_app
cd my_app

flutter build linux --debug \
  --target-platform linux-loong64 --no-version-check
flutter build linux --profile \
  --target-platform linux-loong64 --no-version-check
flutter build linux --release \
  --target-platform linux-loong64 --no-version-check
```

release 产物目录为：

```text
build/linux/loong64/release/bundle/
```

## 麒麟 V10 验证结果

验证环境：

- 银河麒麟桌面操作系统 V10 SP1，release id `2503`
- Loongson-3A5000，支持 LSX/LASX
- 内核 `5.4.18-142-generic`
- glibc `2.28`
- GTK `3.24.23`
- GCC/G++ `8.3.0`、Clang `8.0.1`
- CMake `3.16.3`、Ninja `1.10.0`

已完成：

- Dart VM JIT 执行
- AOT snapshot 编译和 `dartaotruntime` 执行
- `dart compile exe`
- AOT 负载连续运行 20 轮
- 创建 Flutter Linux 工程
- debug、profile、release 三种构建
- debug、profile、release 三种 GTK 窗口启动
- 旧世界 ELF loader 检查
- 动态符号完整性检查
- 应用 bundle 运行库检查

本次麒麟虚拟机使用 Virtio GPU，Mesa 实际 renderer 为 llvmpipe。Flutter 窗口已
确认完整显示，但该环境不能作为 LoongGPU 硬件加速验证结论。

## 文档

- [源码构建步骤](BUILDING.md)
- [兼容性边界](COMPATIBILITY.md)
- [无屏显示与 VNC 配置](REMOTE_DESKTOP.md)
- [发布历史](HISTORY.md)
- [源码补丁说明](patches/README.md)
