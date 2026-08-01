# Flutter for Kylin V10 LoongArch64

[简体中文](README.zh-CN.md)

This repository publishes and validates Flutter SDK builds for Kylin V10
old-world LoongArch64 systems.

## Current Release

| Component | Version |
| --- | --- |
| Flutter | `3.46.0-1.0.pre-328` |
| Framework/Engine revision | `1215a75c452ad31502e146f8e621c70b3f2b3689` |
| Dart SDK | `3.13.0-edge.bede5b5178ecb4e0307a9ad81a8026abcf34df24` |
| Linux package architecture | `loongarch64` |
| Flutter target platform | `linux-loong64` |
| Dynamic linker | `/lib64/ld.so.1` |

The SDK was built using the old-world LoongArch64 build route and then tested
on Kylin V10 SP1. The Kylin asset contains the same validated SDK bytes as the
corresponding generic old-world release; it is published under a Kylin-specific
name so the tested platform is unambiguous.

Do not install this SDK on a new-world LoongArch system. New-world systems use
`loong64` packages and normally use
`/lib64/ld-linux-loongarch-lp64d.so.1`.

## Install

Confirm that the system is old-world LoongArch64:

```bash
uname -m
readelf -l /bin/ls | grep interpreter
```

Expected values are `loongarch64` and `/lib64/ld.so.1`.

Install the Linux desktop build dependencies:

```bash
sudo apt-get update
sudo apt-get install -y \
  g++ clang cmake ninja-build git pkg-config \
  libgtk-3-dev libfontconfig1-dev libepoxy-dev \
  libgl1-mesa-dev libegl1-mesa-dev liblzma-dev \
  curl wget unzip xz-utils zip
```

Download and verify the SDK:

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

Put Flutter on `PATH` using the directory where the archive was extracted:

```bash
install_dir="$HOME/flutter-sdk"
export PATH="$install_dir/flutter/bin:$PATH"
export FLUTTER_GIT_URL="https://github.com/Flutter-Dart-loong64/flutter.git"
```

When `pub.dev` is not reachable from the local network, configure a reachable
Pub mirror before the first Flutter command:

```bash
export PUB_HOSTED_URL="https://pub.flutter-io.cn"
```

The SDK contains local copies of the LoongArch native-assets packages. Public
Flutter tool dependencies are resolved into the current user's Pub cache on
first use; no build-machine home path is required.

Enable Linux desktop support and check the installation:

```bash
flutter config --enable-linux-desktop
flutter --version --no-version-check
flutter doctor -v --no-version-check
```

## Build a Linux Application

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

The release bundle is written to:

```text
build/linux/loong64/release/bundle/
```

## Validated on Kylin V10

The current release was tested on:

- Kylin V10 SP1, release id `2503`
- Loongson-3A5000, LSX and LASX available
- kernel `5.4.18-142-generic`
- glibc `2.28`
- GTK `3.24.23`
- GCC/G++ `8.3.0`, Clang `8.0.1`
- CMake `3.16.3`, Ninja `1.10.0`

The validation covered:

- Dart VM JIT execution
- AOT snapshot compilation and `dartaotruntime`
- `dart compile exe`
- 20 repeated AOT workload runs
- Flutter project creation
- debug, profile, and release Linux builds
- debug, profile, and release GTK window startup
- old-world ELF interpreter checks
- unresolved dynamic symbol checks
- application bundle runtime-library checks

The tested Kylin virtual machine exposed a Virtio GPU using Mesa llvmpipe.
Window rendering was verified, but this environment does not establish
LoongGPU hardware-acceleration support.

## Documentation

- [Source build procedure](BUILDING.md)
- [Compatibility boundaries](COMPATIBILITY.md)
- [Headless display and VNC setup](REMOTE_DESKTOP.md)
- [Release history](HISTORY.md)
- [Source patch](patches/README.md)
