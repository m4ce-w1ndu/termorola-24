# Termorola 24

**Android 17 (LineageOS 24.0, API 37) for the Sony Xperia Z1 Compact (`D5503` / `amami`)**, on the phone's original 32-bit Linux 3.4 kernel.

The Z1 Compact (`amami`, 32-bit Snapdragon 800 `msm8974`, 2 GB RAM) officially stopped at Android 5.1.
Termorola 24 brings it to **Android 17** by backporting modern kernel interfaces (eBPF, `cgroup2-lite`,
SELinux `AVTAB_XPERMS_NLMSG`, LPM trie `get_next_key`, OFD locks, `renameat2`, FunctionFS AIO) onto
Linux 3.4 and bridging the gaps between 2014-era 32-bit Sony/Qualcomm blobs and Android 17.

## Current status (live bring-up verified on `D5503`)

| Area | State |
|---|---|
| Boot | Boots to Android 17 launcher (`sys.boot_completed=1`), SELinux **Enforcing**, in-place upgrade from Termorola 22.2 without wiping `/data` |
| Display, touch, GPU | Adreno 330, 720×1280 @ 60 Hz, legacy Gralloc2 (`SOONG_CONFIG_libui_legacy_gralloc`), RenderEngine ES2 shader fallback |
| eBPF & networking | Full eBPF backport (`bpf.progs_loaded=1`, 31 `netd` maps + `offload.o` + `clatd.o` + `dscpPolicy.o`) |
| Wi-Fi | 5 GHz WPA2 connection, DHCP, internet (`wlan0` up at 433 Mbps) |
| Bluetooth | Turns on cleanly (`com.android.bluetooth` running with 0 crashes after disabling `CONFIG_RT_GROUP_SCHED`) |
| Camera | `mm-qcamera-daemon` running via C11 `libc_util.so` atomic shim; both Back and Front cameras enumerated via HAL1→HAL3 adapter |
| Audio & Media | `audioserver`, `android.hardware.audio.service`, and `mediaserver` running |
| HALs | AIDL light, vibrator, power, touch, LiveDisplay, Wi-Fi; HIDL sensors, audio, bluetooth, RIL, DRM, CAS, thermal, GNSS |

## Key Android 17 / LineageOS 24.0 changes beyond Termorola 22.2

- **Kernel 3.4**:
  - SELinux `AVTAB_XPERMS_NLMSG` (`0x03`) support so Android 17 policy v30 loads without triggering Android M compat desync.
  - Backported `trie_get_next_key()` into `kernel/bpf/lpm_trie.c` for Android 17's `local_net_access` LPM trie map.
  - Disabled `CONFIG_RT_GROUP_SCHED` so `SCHED_FIFO` succeeds for `com.android.bluetooth` and `SurfaceFlinger`.
- **Userspace & HALs**:
  - `packages/modules/Connectivity`: relaxed 64-bit / kernel ≥5.4 checks, allowed interpreted eBPF (`jitLen == 0`), extended 4.9/4.14 `netd` stats programs to `MAXAPI`, guarded missing 5.8 BPF ringbufs.
  - `system/bpf` & `system/memory/libmeminfo`: non-fatal `/vendor/etc/bpf` load failures and `access()` guard for optional `gpu_mem_total` BPF map.
  - `system/core`, `system/linkerconfig`, `build/soong`: non-Treble legacy linker config (`ro.treble.enabled=false`), `blkio`/memcg v1 compatibility, writable `/metadata` tmpfs for `aconfigd-system`.
  - `bionic` & `frameworks/base`: 3.4 fallbacks for `MADV_WIPEONFORK`, `close_range`, `fs-verity`, unix-socket `splice`, and 64-bit `AnrTimer`.
  - `device/sony/rhine-common` & `msm8974-common`: explicit C11 `<stdatomic.h>` exports in `libc_util.so`, `soong_config_set_bool` for `libui` `legacy_gralloc`, AIDL HAL migrations, `odm_mac_permissions.xml` labeling.
  - `hardware/interfaces`: preserve V1 dual-mode Wi-Fi chip modes (`kV1Sta` / `kV1Ap`) during `retrieveDynamicIfaceCombination()`.

## Building

Termorola 24 is a set of patches and local manifests on top of LineageOS 24.0 (`android-17.0.0_r1`).
See [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md) for the build environment (`bonsai-build` distrobox),
kernel workflow, and testing.

```sh
./scripts/sync.sh lineage-24.0
./scripts/apply-patches.sh lineage-24.0
./scripts/kernel.sh build && ./scripts/kernel.sh prebuilt
TERMOROLA_RELEASE=1 ./scripts/build24.sh -j12 target-files-package
./scripts/release24.sh
```
