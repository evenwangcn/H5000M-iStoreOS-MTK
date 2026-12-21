#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
# Keep iStoreOS base files, version handling and system services. Import the 6.6 BSP as a unit.
for path in target/linux target/toolchain package/mtk package/kernel package/boot package/firmware package/network package/libs/libnftnl package/emortal package/utils/mhz dl; do
  [[ -d mtk/$path ]] || continue
  mkdir -p router/$path
  rsync -a --delete mtk/$path/ router/$path/
done
grep -Fxq 'PKG_VERSION:=1.3.1' router/package/libs/libnftnl/Makefile || { echo '::error::Expected MTK libnftnl 1.3.1 for nftables'; exit 1; }
cp mtk/include/kernel-6.6 router/include/
cp -r mtk/defconfig router/
cp mtk/feeds.conf.default router/feeds.conf
echo 'src-git store https://github.com/linkease/istore.git^a97ace34f2da358a015b094d326bba2697697f2e' >> router/feeds.conf
mv router/package/mtk/applications/5g-modem/ndisc ndisc-original
getrepo() {
 git init -q "$1"
 git -C "$1" fetch --depth=1 "https://github.com/$2.git" "$3"
 git -C "$1" checkout -q --detach FETCH_HEAD
}
getrepo nas linkease/nas-packages f27dbe6f937200b95fc628b2d32d933558b5a02d
getrepo ui linkease/nas-packages-luci 89934aa92a0da9231a654cae00f34ae2441d9e61
getrepo modem FUjr/QModem cf4185da37e4b4c55d91508b359baaccb0ed8a86
mkdir -p router/package/h5000
cp -a nas/network/services/quickstart ui/luci/luci-app-{quickstart,istorerouter} modem router/package/h5000/
mv router/package/diy/ntfs3-mount istore-ntfs3-mount
# Reconcile two consecutive MTK patch contexts on Linux 6.6.94.
patchdir=router/target/linux/mediatek/patches-6.6
sed -i '54{/^$/d;}' "$patchdir/9996-ext-hnat.patch"
sed -i '13s/+2490,11/+2490,12/;16i\ 		sent_ppd = 0;
17d' "$patchdir/9998-dsa.patch"
# PCIe MT7992 does not use the RBUS utility.
sed -i 's/^+obj-y += wifi_utility\//+obj-$(CONFIG_MTK_WIFI_UTILITY_RBUS) += wifi_utility\//' "$patchdir/0101-add-mtk-wifi-utility-rbus.patch"
test -f router/package/utils/mhz/Makefile
python3 prepare.py
printf '%s\n' mhz autocore-arm >> required.txt
cd router
./scripts/feeds update -a
./scripts/feeds install -a
for pkg in dnsdist knot-resolver snort3 openappid; do
  link="package/feeds/packages/$pkg"
  if [[ -L "$link" ]]; then unlink "$link"; fi
done
make defconfig 2>&1 | tee ../config.log
while read -r pkg; do
  grep -Fqx "CONFIG_PACKAGE_$pkg=y" .config || echo "CONFIG_PACKAGE_$pkg=y" >> .config
done < ../required.txt
make defconfig 2>&1 | tee -a ../config.log
! grep -q 'recursive dependency detected' ../config.log || exit 1
grep -Fx CONFIG_TARGET_mediatek_filogic_DEVICE_hiveton-h5000m=y .config
bad=0
while read -r pkg; do
  grep -Fqx "CONFIG_PACKAGE_$pkg=y" .config || { echo "::error::Missing $pkg"; grep -F -A12 "config PACKAGE_$pkg" tmp/.config-package.in | head -13 || true; bad=1; }
done < ../required.txt
test "$bad" = 0
if grep -E '^CONFIG_PACKAGE_(luci-app-(Airpifanctrl|modem|passwall2?|mosdns|mtk)|mosdns|wifi-profile)=y' .config; then exit 1; fi
./scripts/feeds list -sf > ../feeds.txt
