#!/usr/bin/env bash
set -euo pipefail
mkdir -p out
cp router/.config out/build.config
cp required.txt feeds.txt out/
cd router/bin/targets/mediatek/filogic
images=(*hiveton*h5000m*squashfs-sysupgrade.bin)
test "${#images[@]}" -eq 1
image=${images[0]}
test -s "$image"
grep -F "$image" sha256sums | sha256sum -c -
../../../../staging_dir/host/bin/fwtool -i metadata.json "$image"
grep -F 'hiveton,h5000m' metadata.json
tar -xOf "$image" --wildcards 'sysupgrade-*/root' > "$RUNNER_TEMP/root.sqfs"
unsquashfs -no-progress -d "$RUNNER_TEMP/fs" "$RUNNER_TEMP/root.sqfs" bin etc usr www >/dev/null
cd "$RUNNER_TEMP/fs"
grep -i 'istoreos' etc/openwrt_release
for path in usr/bin/{bandix,fancontrol,webuiserver,smsforward,gwswitch.sh} bin/sendat usr/sbin/quickstart; do test -x "$path" || { echo "Missing $path"; exit 1; }; done
while read -r pkg path; do test -s ".$path" || { echo "Missing $path"; exit 1; }; done < "$GITHUB_WORKSPACE/ownership.txt"
awk '/^Package: / { print $2 }' usr/lib/opkg/status | sort -u > "$GITHUB_WORKSPACE/out/installed.txt"
cd "$GITHUB_WORKSPACE/out"
while read -r pkg; do grep -Fx "$pkg" installed.txt || { echo "Missing $pkg"; exit 1; }; done < required.txt
if grep -Ex '(luci-app-)?(passwall2?|mosdns)|xray-core|luci-app-Airpifanctrl' installed.txt; then exit 1; fi
base=../router/bin/targets/mediatek/filogic
cp "$base/$image" "$base/metadata.json" "$base"/*.manifest .
sha256sum *.bin > SHA256SUMS
