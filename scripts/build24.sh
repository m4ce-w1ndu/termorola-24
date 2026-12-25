#!/usr/bin/env bash
# 24.0 build (inside the bonsai-build distrobox). Usage: scripts/build24.sh [make args]  e.g. -j12 -k
# Dev build (default): adb on at boot, no auth, adb root allowed (WITH_ADB_INSECURE).
# Release build: TERMOROLA_RELEASE=1 scripts/build24.sh target-files-package otatools
#   (userdebug like official LineageOS, without the insecure adb settings). Log: build24.log
set -o pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd); ROOT=${ROOT#/run/host}
cd "$ROOT/src/lineage-24.0" || exit 1
[ "${TERMOROLA_RELEASE:-}" = 1 ] || export WITH_ADB_INSECURE=true
# Neutral build user/host (they end up in ro.build.user/host and the build number)
export BUILD_USERNAME=termorola BUILD_HOSTNAME=termorola
source build/envsetup.sh >/dev/null
lunch lineage_amami-cp2a-userdebug >/dev/null 2>&1 || { echo LUNCH FAILED; exit 1; }
export USE_CCACHE=1 CCACHE_DIR=$ROOT/src/.ccache CCACHE_EXEC=/usr/bin/ccache
export SOONG_GOMEMLIMIT_GB=${SOONG_GOMEMLIMIT_GB:-16}
# The build date alone doesn't regenerate build.prop, and the Updater only offers newer dates
[ "${TERMOROLA_RELEASE:-}" != 1 ] || rm -f out/soong/.intermediates/build/soong/*-build.prop/android_common/build.prop
m "$@" 2>&1 | tee "$ROOT/build24.log"
exit ${PIPESTATUS[0]}
