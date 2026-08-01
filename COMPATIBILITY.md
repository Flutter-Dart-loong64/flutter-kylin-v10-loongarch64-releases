# Compatibility

## Supported ABI

This release targets the old-world LoongArch64 ABI:

```text
uname -m: loongarch64
dpkg architecture: loongarch64
ELF interpreter: /lib64/ld.so.1
Flutter target platform: linux-loong64
```

The Linux distribution architecture name and Flutter target name are
intentionally different. Do not replace `linux-loong64` with
`linux-loongarch64` in Flutter commands.

## Validated System

| Item | Value |
| --- | --- |
| Distribution | Kylin V10 SP1 |
| Release id | `2503` |
| Kernel | `5.4.18-142-generic` |
| glibc | `2.28` |
| CPU | Loongson-3A5000 |
| Desktop | UKUI on X11 |
| GTK | `3.24.23` |
| fontconfig | `2.13.1` |
| libepoxy | `1.5.4` |

## C++ Runtime Boundary

The old-world Engine was built using GCC 13.4 and binutils 2.42. GCC language
support is linked statically into Engine binaries. The engine cache and
generated application bundles do not ship `libstdc++.so*` or `libgcc_s.so*`.

The GTK runner resolves the distribution C++ runtime. This avoids loading a
newer process-wide `libstdc++` into old-world proprietary GPU drivers.

## Graphics

The Kylin validation machine used Virtio GPU with Mesa llvmpipe:

```text
OpenGL renderer: llvmpipe (LLVM 8.0.1, 128 bits)
Accelerated: no
```

Impeller OpenGLES rendered the Flutter smoke window correctly. This validates
the software-rendering path and desktop integration, not physical LoongGPU
acceleration. LoongGPU hardware behavior should be tested separately on a
machine exposing the native LoongGPU DRM and Mesa stack.

## Unsupported Combinations

- new-world `loong64` distributions
- `/lib64/ld-linux-loongarch-lp64d.so.1` runtime environments
- mixing new-world Dart or Engine binaries into this SDK
- copying a newer shared `libstdc++.so.6` into an application bundle
