#!/usr/bin/env bash
# Sign a LineageOS 24.0 release build with Termorola's release keys (same keys as 22.2 so
# existing 22.2 installs can test upgrading without a data wipe).
# Run inside the bonsai-build distrobox, after:
#   TERMOROLA_RELEASE=1 scripts/build24.sh target-files-package otatools
# Usage: scripts/release24.sh [version]       (default: date-based, e.g. 20261220)
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd); ROOT=${ROOT#/run/host}
exec > >(tee "$ROOT/release24.log") 2>&1
S=$ROOT/src/lineage-24.0
K=${TERMOROLA_KEYS:-$HOME/.android-certs/termorola}
VER=${1:-$(date +%Y%m%d)}; VER=${VER#24.0-}
OUT=$ROOT/out/release/24.0-$VER
for c in releasekey platform shared media networkstack sdk_sandbox bluetooth nfc; do
  [ -f "$K/$c.pk8" ] && [ -f "$K/$c.x509.pem" ] || { echo "missing key $K/$c"; exit 1; }
done
TF=$(ls -t "$S"/out/target/product/amami/obj/PACKAGING/target_files_intermediates/*-target_files*.zip 2>/dev/null | head -1)
[ -n "$TF" ] || { echo "no target-files zip: build with target-files-package first"; exit 1; }
if unzip -p "$TF" SYSTEM/build.prop | grep -q '^ro.adb.secure=0'; then
  echo "refusing: $TF is a dev build (insecure adb); rebuild with TERMOROLA_RELEASE=1"; exit 1
fi
D=$(unzip -p "$TF" SYSTEM/build.prop | sed -n 's/^ro.build.date.utc=//p')
if [ "$D" != "$(cat "$S/out/build_date.txt")" ]; then
  echo "refusing: build.prop has an old date ($D), the Updater would not offer this build"; exit 1
fi
mkdir -p "$OUT"
export PATH=$S/out/host/linux-x86/bin:$PATH
export TMPDIR=$ROOT/out/release/tmp; rm -rf "$TMPDIR"; mkdir -p "$TMPDIR"
cd "$S"
NAME=termorola-24.0-$VER-amami
echo "== signing $(basename "$TF") with $K"
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
cp "$TF" "$WORK/tf.zip"
if ! unzip -p "$WORK/tf.zip" META/misc_info.txt | grep -q '^avb_avbtool='; then
  (cd "$WORK" && mkdir META && unzip -p tf.zip META/misc_info.txt > META/misc_info.txt \
    && echo avb_avbtool=avbtool >> META/misc_info.txt && zip -q tf.zip META/misc_info.txt)
fi
sign_target_files_apks -o -d "$K" "$WORK/tf.zip" "$OUT/$NAME-signed-target_files.zip"
# LineageOS 24.0 dropped BOARD_KERNEL_SEPARATED_DT from mkbootimg, leaving dt_size=0 in
# boot.img and recovery.img. Repack both inside the signed target-files zip with dt.img
# before building the OTA zip so boot.img, recovery.img and the OTA all carry the DTB.
DT=$S/kernel/sony/termorola-prebuilt/dt.img
if [ -f "$DT" ]; then
  echo "== injecting dt.img into boot.img and recovery.img"
  mkdir -p "$WORK/IMAGES"
  for part in boot recovery; do
    unzip -p "$OUT/$NAME-signed-target_files.zip" "IMAGES/$part.img" > "$WORK/$part.orig.img"
    python3 "$ROOT/scripts/bootimg.py" unpack "$WORK/$part.orig.img" "$WORK/u-$part" >/dev/null
    python3 "$ROOT/scripts/bootimg.py" pack "$WORK/u-$part" "$WORK/IMAGES/$part.img" --dt "$DT" >/dev/null
  done
  (cd "$WORK" && zip -q -0 "$OUT/$NAME-signed-target_files.zip" IMAGES/boot.img IMAGES/recovery.img)
fi
echo "== building the OTA zip"
ota_from_target_files -k "$K/releasekey" --block "$OUT/$NAME-signed-target_files.zip" "$OUT/$NAME.zip"
echo "== extracting boot and recovery images"
unzip -p "$OUT/$NAME-signed-target_files.zip" IMAGES/boot.img > "$OUT/$NAME-boot.img"
unzip -p "$OUT/$NAME-signed-target_files.zip" IMAGES/recovery.img > "$OUT/$NAME-recovery.img"
echo "== checking that recovery can start and has USB"
for part in boot recovery; do
  python3 "$ROOT/scripts/bootimg.py" unpack "$OUT/$NAME-$part.img" "$WORK/c-$part" >/dev/null
  xz --format=lzma -dc "$WORK/c-$part/ramdisk" > "$WORK/c-$part.cpio"
done
need() { grep -aqF -- "$2" "$1" || { echo "refusing: $3"; exit 1; }; }
need "$WORK/c-boot.cpio" /dev/block/mmcblk0p16 "init_sony in boot.img doesn't know FOTAKernel"
need "$WORK/c-boot.cpio" led:rgb_red "init_sony in boot.img has no LED paths"
need "$WORK/c-recovery.cpio" "setprop sys.usb.configfs 0" "recovery doesn't select the android_usb gadget"
need "$WORK/c-recovery.cpio" "on charger" "recovery would hang when booted in charger mode"
mkdir -p "$OUT/test-images"
unzip -p "$OUT/$NAME-signed-target_files.zip" IMAGES/system.img > "$OUT/test-images/system.img"
rm -f "$OUT/$NAME-signed-target_files.zip"
(cd "$OUT" && sha256sum "$NAME.zip" "$NAME-boot.img" "$NAME-recovery.img" > SHA256SUMS)
ls -la "$OUT"
cat "$OUT/SHA256SUMS"
