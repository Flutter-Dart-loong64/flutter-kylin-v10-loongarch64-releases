# Build and Validate from Source

This document records the old-world LoongArch64 route used by the current SDK.
The Kylin release reuses the generic old-world source patch and validates the
result on Kylin V10 SP1.

## 1. Verify the Host ABI

Build on an old-world LoongArch64 system:

```bash
uname -m
readelf -l /bin/ls | grep interpreter
ldd --version | head -n 1
```

The interpreter must be `/lib64/ld.so.1`.

## 2. Install System Dependencies

```bash
sudo apt-get update
sudo apt-get install -y \
  g++ clang cmake ninja-build git pkg-config python3 \
  libgtk-3-dev libfontconfig1-dev libepoxy-dev \
  libgl1-mesa-dev libegl1-mesa-dev libglu1-mesa-dev \
  liblzma-dev curl wget unzip xz-utils zip rsync file
```

The validated Kylin packages provide GCC 8.3, Clang 8.0.1, CMake 3.16.3,
Ninja 1.10.0, GTK 3.24.23, and fontconfig 2.13.1. These packages are sufficient
for building Flutter applications with a prebuilt SDK.

Rebuilding the old-world Engine uses an old-world GCC 13.4 toolchain and
binutils 2.42. Keep them in a dedicated prefix and place them before the system
compiler for the Engine build:

```bash
export PATH="/opt/loongarch64-oldworld-gcc-13.4/bin:/opt/loongarch64-oldworld-binutils-2.42/bin:$PATH"
```

Use prefixes appropriate for the build host.

## 3. Check Out Matching Sources

The current release uses:

```text
Flutter/Engine 1215a75c452ad31502e146f8e621c70b3f2b3689
Dart           bede5b5178ecb4e0307a9ad81a8026abcf34df24
```

Repositories:

- `https://github.com/Flutter-Dart-loong64/flutter`
- `https://github.com/Flutter-Dart-loong64/sdk`
- `https://github.com/Flutter-Dart-loong64/native`

The current Flutter repository contains Engine sources under `engine/src`.
Keep the Dart SDK and native-assets package revisions aligned with the Flutter
checkout.

`patches/oldworld-loongarch64-support.patch` is an archival source diff for the
release. Apply it only to the corresponding clean base. The maintained Flutter
fork already contains LoongArch support and must not receive the same patch a
second time.

```bash
patch -p1 < patches/oldworld-loongarch64-support.patch
```

## 4. Build the Dart SDK

From the Dart SDK checkout:

```bash
./tools/build.py \
  -m release \
  -a loong64 \
  --no-rbe \
  -j "$(nproc)" \
  create_sdk \
  dart \
  dartaotruntime \
  gen_snapshot \
  analyze_snapshot \
  ffi_test_functions \
  run_vm_tests
```

Verify the SDK before using it as the Engine prebuilt Dart SDK:

```bash
out/ReleaseLOONG64/dart-sdk/bin/dart --version
readelf -l out/ReleaseLOONG64/dart-sdk/bin/dart | grep interpreter
readelf -l out/ReleaseLOONG64/dart-sdk/bin/dartaotruntime | grep interpreter
```

Both executables must report `/lib64/ld.so.1` on the old-world build.

## 5. Configure the Engine

From `engine/src`, configure release mode:

```bash
python3 ./flutter/tools/gn \
  --linux \
  --linux-cpu loong64 \
  --runtime-mode release \
  --enable-fontconfig \
  --no-enable-unittests \
  --no-goma \
  --no-clang \
  --target-sysroot / \
  --prebuilt-dart-sdk \
  --target-dir linux_release_loong64_gtk_oldworld \
  --gn-args='is_qnx=false system_libdir="lib/loongarch64-linux-gnu" skia_use_vulkan=false shell_enable_vulkan=false impeller_enable_vulkan=false test_enable_vulkan=false glfw_vulkan_library=""'
```

Repeat the configuration for debug and profile, changing `--runtime-mode` and
`--target-dir`.

## 6. Build Engine Artifacts

For release mode:

```bash
ninja -C out/linux_release_loong64_gtk_oldworld \
  gen_snapshot \
  libflutter_linux_gtk.so \
  zip_archives/linux-loong64-release/linux-loong64-flutter-gtk.zip \
  zip_archives/linux-loong64/font-subset.zip
```

Build the corresponding debug and profile GTK archives. Build and extract
`zip_archives/flutter_patched_sdk.zip` from the debug output so the Kernel
binary format matches the packaged Dart SDK.

## 7. Assemble the Flutter SDK

Copy the built Dart SDK to:

```text
flutter/bin/cache/dart-sdk/
```

Install the three Engine caches as:

```text
flutter/bin/cache/artifacts/engine/linux-loong64/
flutter/bin/cache/artifacts/engine/linux-loong64-profile/
flutter/bin/cache/artifacts/engine/linux-loong64-release/
```

Do not package shared GCC runtime libraries:

```bash
cache=flutter/bin/cache/artifacts/engine
for mode in linux-loong64 linux-loong64-profile linux-loong64-release; do
  rm -f "$cache/$mode"/libstdc++.so*
  rm -f "$cache/$mode"/libgcc_s.so*
done
```

Confirm that the Engine binaries contain their GCC 13.4 support statically:

```bash
for binary in \
  engine/src/out/linux_release_loong64_gtk_oldworld/libflutter_linux_gtk.so \
  engine/src/out/linux_release_loong64_gtk_oldworld/gen_snapshot \
  engine/src/out/linux_release_loong64_gtk_oldworld/impellerc; do
  if readelf -d "$binary" | grep -q 'libstdc++.so'; then
    echo "unexpected dynamic libstdc++ dependency: $binary" >&2
    exit 1
  fi
done
```

The final archive must retain the Flutter checkout's `.git` directory.

## 8. Resolve Flutter Tool Packages

The LoongArch native-assets packages are kept in the Flutter tree under
`third_party/pub-packages` and selected through relative path overrides.

When the default Pub endpoint is not reachable:

```bash
export PUB_HOSTED_URL="https://pub.flutter-io.cn"
```

Regenerate the Flutter tool package configuration and snapshot:

```bash
flutter/bin/cache/dart-sdk/bin/dart pub \
  --directory flutter/packages/flutter_tools get --example
rm -f flutter/bin/cache/flutter_tools.stamp flutter/bin/cache/flutter_tools.snapshot
flutter/bin/flutter --version --no-version-check
```

## 9. Validate

Run the repository validation scripts on the Kylin desktop:

```bash
export PUB_HOSTED_URL="https://pub.flutter-io.cn"
export DISPLAY=:0
export XAUTHORITY="$HOME/.Xauthority"
export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus"

scripts/validate-dart-sdk.sh /path/to/flutter
scripts/validate-flutter-sdk.sh /path/to/flutter
```

The Dart script checks JIT, AOT snapshot, `dartaotruntime`, compiled executable,
old-world loaders, and repeated AOT runs. The Flutter script builds and runs
debug, profile, and release GTK bundles and checks loader and runtime-library
boundaries.

## 10. Package

From the directory containing the assembled `flutter/` SDK:

```bash
version=3.46.0-1.0.pre-328
archive=flutter-$version-loongarch64-oldworld-kylin-v10-sp1.tar.gz

tar -czf "$archive" flutter
sha256sum "$archive" > "$archive.sha256"
sha256sum -c "$archive.sha256"
```
