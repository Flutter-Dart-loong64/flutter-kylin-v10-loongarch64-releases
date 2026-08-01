# Source Patch

`oldworld-loongarch64-support.patch` records the source changes used by the
current old-world SDK build.

Apply it from the root of the matching clean Flutter checkout:

```bash
patch -p1 < patches/oldworld-loongarch64-support.patch
```

The patch covers:

- old-world `/lib64/ld.so.1` build compatibility;
- GCC 13.4 and binutils 2.42 compatibility;
- LoongArch builds without mandatory LSX/LASX compiler flags;
- GCC-specific include, warning, Vulkan, SwiftShader, and ANGLE fixes;
- static GCC runtime support inside old-world Engine binaries;
- Linux GTK `linux-loong64` Engine artifact plumbing;
- optional Flutter tool/CMake handling for GCC shared runtimes;
- native-assets CMake install migration handling.

Patch SHA256:

```text
9d1224e5547048db643ca2eb6f11506a502260576579d517b734f68c4d1aa653
```

The maintained Flutter fork already contains LoongArch support. Do not apply
this archival patch on top of the fork a second time.
