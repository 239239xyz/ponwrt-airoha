# 固件软件包清单

由 `scripts/configure.sh an7581` 的 `.config` 整理（XG-040G-MD）。

- 实际安装的软件包：**205 个**（上游 181 + 本仓库调整 24）
- 以模块形式编译（`=m`，按需加载）：63 个
- 配置开关（`CONFIG_PACKAGE_xxx=y` 但不是独立包）：26 个

## 本仓库追加（相对上游）

| 包 | 用途 |
| --- | --- |
| `luci-app-onu` | ONU 菜单：身份/认证/上网/IPTV/语音 |
| `luci-app-pon-status` | 状态页 PON 卡片：光功率、端口速率 |
| `luci-i18n-onu-zh-cn` | ONU 菜单中文翻译 |
| `luci-app-airoha-npu` | NPU / PPE 硬件卸载状态 |
| `luci-app-airoha-factory` | 出厂分区身份与校准数据 |
| `luci-app-airoha-recovery` | U-Boot HTTP 恢复入口 |
| `luci-app-clients` | 客户端列表与流量 |
| `luci-app-device-gateway` | 按设备指定 IPv4 网关/DNS（第三方） |
| `luci-app-parentcontrol` | 按时段控制上网（第三方） |
| `luci-compat` | Lua 老界面支持（parentcontrol 用） |
| `tailscale` | Tailscale VPN 本体 |
| `luci-app-tailscale-ng` | Tailscale 新版管理界面（第三方） |
| `luci-app-netwizard` | 网络向导（第三方） |
| `smartdns` | 多上游并发 DNS 解析 |
| `luci-app-smartdns` | smartdns 界面 |
| `zoneinfo-asia` | Asia/Shanghai 时区数据 |
| `luci-app-ddns` | 动态域名 |
| `luci-app-wol` | 局域网唤醒 |
| `luci-app-nlbwmon` | 每设备流量统计 |
| `luci-app-ttyd` | 网页终端 |
| `luci-app-uhttpd` | 改后台端口 / HTTPS |
| `luci-app-sqm` | 智能队列（cake） |
| `luci-app-eqos` | 单设备限速 |
| `luci-app-arpbind` | ARP 绑定 |

## 按类别

### PON / 光模块（本平台核心）（6）

```
airoha-en7581-npu-firmware        airoha-pon-debug
airoha-ponctl                     airoha-pond
kmod-airoha-pon-frontend          kmod-airoha-xpon
```

### 引导与固件（6）

```
openwrt-keyring                   trusted-firmware-a-an7581-bl2
trusted-firmware-a-an7581-bl31    u-boot-an7581_nokia_xg-040g-md
uboot-envtools                    usign
```

### 内核模块（49）

```
kmod-crypto-aead                  kmod-crypto-chacha20poly1305
kmod-crypto-hash                  kmod-crypto-kpp
kmod-crypto-lib-chacha20          kmod-crypto-lib-chacha20poly1305
kmod-crypto-lib-curve25519        kmod-crypto-lib-poly1305
kmod-crypto-manager               kmod-crypto-null
kmod-crypto-sha1                  kmod-gpio-button-hotplug
kmod-inet-diag                    kmod-leds-gpio
kmod-lib-crc-ccitt                kmod-macvlan
kmod-mppe                         kmod-netlink-diag
kmod-nf-conntrack                 kmod-nf-conntrack-bridge
kmod-nf-conntrack-netlink         kmod-nf-flow
kmod-nf-log                       kmod-nf-log6
kmod-nf-nat                       kmod-nf-reject
kmod-nf-reject6                   kmod-nf-socket
kmod-nf-tproxy                    kmod-nfnetlink
kmod-nft-bridge                   kmod-nft-core
kmod-nft-fib                      kmod-nft-fullcone
kmod-nft-nat                      kmod-nft-offload
kmod-nft-socket                   kmod-nft-tproxy
kmod-ovpn-backports               kmod-ppp
kmod-pppoe                        kmod-pppox
kmod-sched-cake                   kmod-slhc
kmod-tcp-bbr                      kmod-tun
kmod-udptunnel4                   kmod-udptunnel6
kmod-wireguard
```

### LuCI 界面（40）

```
luci-app-airoha-factory           luci-app-airoha-npu
luci-app-airoha-recovery          luci-app-arpbind
luci-app-clients                  luci-app-ddns
luci-app-device-gateway           luci-app-eqos
luci-app-firewall                 luci-app-netwizard
luci-app-nlbwmon                  luci-app-onu
luci-app-package-manager          luci-app-parentcontrol
luci-app-pon-status               luci-app-smartdns
luci-app-sqm                      luci-app-tailscale-ng
luci-app-ttyd                     luci-app-uhttpd
luci-app-upnp                     luci-app-wol
luci-base                         luci-compat
luci-i18n-base-zh-cn              luci-i18n-firewall-zh-cn
luci-i18n-onu-zh-cn               luci-i18n-package-manager-zh-cn
luci-i18n-pon-zh-cn               luci-lib-nixio_openssl
luci-lib-uqr                      luci-light
luci-mod-admin-full               luci-mod-network
luci-mod-status                   luci-mod-system
luci-proto-ipv6                   luci-proto-ppp
luci-theme-argon                  luci-theme-bootstrap
```

### 网络基础服务（15）

```
cgi-io                            conntrack
dnsmasq-full                      dropbear
firewall4                         ip-bridge
ip-full                           netifd
nftables-json                     odhcp6c
odhcpd-ipv6only                   ppp
ppp-mod-pppoe                     uhttpd
uhttpd-mod-ubus
```

### 系统与运行环境（23）

```
autocore                          base-files
busybox                           fstools
fwtool                            getrandom
jansson                           jshn
jsonfilter                        logd
mtd                               nand-utils
procd                             procd-seccomp
procd-ujail                       rpcd
ubi-utils                         ubox
ubus                              ubusd
uci                               urandom-seed
urngd
```

### 网络工具（7）

```
ethtool-full                      i2c-tools
iperf3                            tcpdump
uclient-fetch                     wget-ssl
zlib
```

### 动态库 / ucode（44）

```
libatomic                         libblobmsg-json
libbpf                            libc
libelf                            libgcc
libgmp                            libiperf3
libiwinfo                         libiwinfo-data
libjson-c                         libjson-script
liblucihttp                       liblucihttp-ucode
libmnl                            libnetfilter-conntrack
libnetfilter-cthelper             libnetfilter-cttimeout
libnetfilter-queue                libnettle
libnfnetlink                      libnftnl
libnl-tiny                        libopenssl
libpcap                           libpcre2
libpthread                        librt
libubox                           libubus
libuci                            libuclient
libucode                          libudebug
libustream-openssl                ucode
ucode-mod-digest                  ucode-mod-fs
ucode-mod-html                    ucode-mod-log
ucode-mod-math                    ucode-mod-ubus
ucode-mod-uci                     ucode-mod-uloop
```

### 其它（15）

```
apk-openssl                       ca-bundle
knot-resolver_dnstap              luci
mount-utils                       rpcd-mod-file
rpcd-mod-iwinfo                   rpcd-mod-luci
rpcd-mod-rpcsys                   rpcd-mod-rrdns
rpcd-mod-ucode                    shellsync
smartdns                          tailscale
zoneinfo-asia
```

## 模块形式（=m，63 个）

```
airoha-en8811h-firmware           block-mount
fit-check-sign                    fitblk
hostapd-common                    iw
kmod-airoha-en7572                kmod-airoha-paged-bosa
kmod-cfg80211                     kmod-crypto-ccm
kmod-crypto-cmac                  kmod-crypto-crc32c
kmod-crypto-ctr                   kmod-crypto-gcm
kmod-crypto-geniv                 kmod-crypto-gf128
kmod-crypto-ghash                 kmod-crypto-hmac
kmod-crypto-rng                   kmod-crypto-seqiv
kmod-crypto-sha3                  kmod-crypto-sha512
kmod-fs-exfat                     kmod-fs-ext4
kmod-fs-vfat                      kmod-hwmon-core
kmod-i2c-core                     kmod-lib-crc16
kmod-libphy                       kmod-mac80211
kmod-mt76-connac                  kmod-mt76-core
kmod-mt7915e                      kmod-mt7916-firmware
kmod-nls-base                     kmod-nls-cp437
kmod-nls-iso8859-1                kmod-nls-utf8
kmod-phy-airoha-en8811h           kmod-phy-maxlinear
kmod-phy-realtek                  kmod-polynomial
kmod-regulator-userspace-consumer  kmod-scsi-core
kmod-thermal                      kmod-usb-common
kmod-usb-core                     kmod-usb-ledtrig-usbport
kmod-usb-storage                  kmod-usb-storage-uas
kmod-usb-xhci-hcd                 kmod-usb-xhci-mtk
kmod-usb3                         libi2c
libopenssl-conf                   libopenssl-legacy
rtl826x-firmware                  ucode-mod-nl80211
ucode-mod-rtnl                    wifi-scripts
wireless-regdb                    wpad-openssl
znxt-zn515-mt7916-eeprom
```

## 配置开关（不是独立软件包，26 个）

```
MAC80211_DEBUGFS  MAC80211_MESH  TAR_BZIP2  TAR_GZIP  TAR_POSIX_ACL
TAR_XATTR  TAR_XZ  TAR_ZSTD  dnsmasq_full_auth  dnsmasq_full_conntrack
dnsmasq_full_dhcp  dnsmasq_full_dhcpv6  dnsmasq_full_dnssec
dnsmasq_full_nftset  dnsmasq_full_noid  dnsmasq_full_tftp
luci-app-passwall_INCLUDE_Haproxy
luci-app-passwall_INCLUDE_Shadowsocks_Rust_Client
luci-app-passwall_INCLUDE_Shadowsocks_Rust_Server
luci-app-passwall_INCLUDE_Simple_Obfs  luci-app-passwall_INCLUDE_SingBox
luci-app-passwall_INCLUDE_V2ray_Geoview
luci-app-passwall_INCLUDE_V2ray_Plugin  luci-app-passwall_INCLUDE_Xray
luci-app-rclone_INCLUDE_rclone-ng  luci-app-rclone_INCLUDE_rclone-webui
```
