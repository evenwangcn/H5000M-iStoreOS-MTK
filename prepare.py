from pathlib import Path
import shutil, re
tree=Path('router')
img=tree/'target/linux/mediatek/image/filogic.mk'
s=img.read_text()
i=s.index('define Device/hiveton-h5000m\n')
j=s.index('\nendef',i)
block=s[i:j]
off='luci-app-Airpifanctrl luci-app-modem quectel-CM-5G sms-tool luci-i18n-modem-zh-cn luci-app-mtk wifi-profile ip-tiny default-settings default-settings-chn luci-app-passwall luci-app-mosdns mosdns luci-app-qmodem'.split()
for name in off:
 block=block.replace(' '+name+' ',' ')
img.write_text(s[:i]+block+s[j:])
required="""istoreos-files luci-app-store luci-app-istorerouter luci-app-quickstart quickstart luci-theme-argon luci-mod-admin-full qmodem luci-app-qmodem-next luci-app-qmodem-monitor mwan3 luci-app-mwan3 kmod-wireguard wireguard-tools luci-proto-wireguard kmod-mt_wifi7 kmod-mt_wifi_cmn kmod-mt7992 kmod-mt_hwifi kmod-mediatek_hnat kmod-warp kmod-hwmon-pwmfan mt798x-2p5g-phy-firmware-internal mtkhqos_util mtwifi-cfg netdata nlbwmon""".split()
required+=['luci-app-'+n for n in 'fancontrol gwswitch modemwebui smsforward bandix onliner netdata nlbwmon turboacc-mtk eqos-mtk mtwifi-cfg'.split()]
pkgmap={}
for line in Path('ownership.txt').read_text().splitlines():
 name,file=line.split(' ',1)
 if name.startswith('luci-i18n-'):name='luci-app-'+name[10:-6]
 pkgmap.setdefault(name,[]).append(file)
deps={'fancontrol':'kmod-hwmon-pwmfan','luci-app-fancontrol':'fancontrol','luci-app-modemwebui':'sendat webuiserver usbutils','luci-app-smsforward':'smsforward','luci-app-bandix':'bandix curl luci-lib-jsonc','luci-app-onliner':'nlbwmon'}
for name,files in pkgmap.items():
 d=tree/'package/oem'/name
 for file in files:
  dest=d/'payload'/file[1:]
  dest.parent.mkdir(parents=True,exist_ok=True)
  shutil.copy2('files'+file,dest)
 deplist=deps.get(name,'').split()+(['luci-compat'] if name.startswith('luci-app-') else [])
 (d/'Makefile').write_text('''include $(TOPDIR)/rules.mk
PKG_NAME:='''+name+'''
PKG_VERSION:=20251231
PKG_RELEASE:=1
include $(INCLUDE_DIR)/package.mk
RSTRIP:=:
define Package/$(PKG_NAME)
  SECTION:=utils
  CATEGORY:=Utilities
  TITLE:=H5000M $(PKG_NAME)
  DEPENDS:=+libgcc '''+' '.join('+'+x for x in deplist)+'''
endef
define Build/Prepare
	mkdir -p $(PKG_BUILD_DIR)
endef
define Build/Compile
endef
define Package/$(PKG_NAME)/install
	$(CP) ./payload/* $(1)/
endef
$(eval $(call BuildPackage,$(PKG_NAME)))
''')
assert set(pkgmap)==set('luci-app-fancontrol luci-app-gwswitch luci-app-modemwebui luci-app-smsforward luci-app-bandix luci-app-onliner bandix fancontrol sendat webuiserver smsforward'.split()),pkgmap.keys()
required=sorted(set(required+list(pkgmap)))
Path('required.txt').write_text('\n'.join(required)+'\n')
extra='luci luci-compat luci-lua-runtime luci-lib-taskd luci-lib-xterm taskd ip-full xz-utils tar curl usbutils bash uqmi umbim luci-proto-qmi luci-proto-mbim rpcd-mod-wireguard kmod-usb-net-qmi-wwan kmod-usb-net-cdc-mbim kmod-usb-serial-option qmodem_INCLUDE_generic-qmi-wwan luci-lib-jsonc luci-lib-chartjs'.split()
opts={'CONFIG_PACKAGE_'+k:'y' for k in required+extra}
opts.update({'CONFIG_PACKAGE_'+k:'n' for k in off})
opts.update(CONFIG_LUCI_LANG_zh_Hans='y',CONFIG_TARGET_ROOTFS_SQUASHFS='y',CONFIG_AUTOREMOVE='y')
base=(tree/'defconfig/mt7987_mt7992.config').read_text().splitlines()
with open('router/.config','w') as o:
 for l in base:
  m=re.match(r'(?:# )?(CONFIG_[^ =]+)',l)
  if not m or m[1] not in opts:print(l,file=o)
 for k,v in opts.items(): print(k+'='+v if v!='n' else '# '+k+' is not set',file=o)
