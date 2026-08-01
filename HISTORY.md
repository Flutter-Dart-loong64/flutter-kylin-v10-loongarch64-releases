# Release History

## v3.46.0-1.0.pre-328

- Flutter `3.46.0-1.0.pre-328`
- Framework/Engine `1215a75c452ad31502e146f8e621c70b3f2b3689`
- Dart `3.13.0-edge.bede5b5178ecb4e0307a9ad81a8026abcf34df24`
- Asset `flutter-3.46.0-1.0.pre-328-loongarch64-oldworld-kylin-v10-sp1.tar.gz`
- SHA256 `c1d58dcd8a5e7f682f6ed754ec2d5d54bd87cd4b4c46287f68c0088640c13d5c`

Validated on Kylin V10 SP1 release id `2503`:

- old-world `/lib64/ld.so.1` ABI
- Dart JIT, AOT snapshot, `dartaotruntime`, and compiled executable
- 20 repeated AOT workload runs
- Flutter Linux project creation
- debug, profile, and release `linux-loong64` builds
- debug, profile, and release GTK window startup
- `$ORIGIN/lib` runner RUNPATH
- no bundled `libstdc++.so*` or `libgcc_s.so*`
- no unresolved dynamic symbols in the release runner or Engine library
- 1920x1080 headless UKUI desktop and VNC startup after reboot

The Kylin asset is byte-identical to the corrected UOS 20-class old-world SDK
published by `flutter-loongarch64-releases`. The separate asset records the
additional Kylin validation without modifying the tested SDK bytes.
