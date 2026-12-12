# 固件说明

云端自动编译的 PonWrt 精简版固件，面向 Airoha AN7581 / AN7583 平台的 GPON/EPON 光猫。

## 一、这是什么

- 上游：[pbs05/ponwrt](https://github.com/pbs05/ponwrt)，每次构建锁定到具体提交
- **精简版**：只保留 ONU 菜单 + Argon 主题 + 软件包页 + 时区，不装任何附加插件
- 其余功能刷机后从[软件源](kmod.md)按需安装，不用重刷
- 15 台设备共用同一份内核和 kmod，一轮构建约 2 小时

## 二、支持设备

**AN7581（13 台）**

| 设备 | 备注 |
|---|---|
| `nokia_xg-040g-md-ubi` | 本项目主要验证机型 |
| `nokia_xg-040g-tf-ubi` | 同芯片不同变体 |
| `nokia_valyrian` | Nokia |
| `fiberhome_an4475-g2` | 烽火 |
| `fiberhome_hg5382a` | 烽火 |
| `fiberhome_hg5585f-ct` | 烽火 |
| `fiberhome_hg5585f-cu` | 烽火 |
| `gemtek_xg2010g` | Gemtek |
| `gemtek_w1700k-ubi` | Gemtek |
| `quantum_q1000k-ubi` | Quantum |
| `unionman_ung00a` | Unionman |
| `znxt_zn504xg-d` | ZNXT |
| `znxt_zn515xg-d` | ZNXT |

**AN7583（2 台）**

| 设备 | 备注 |
|---|---|
| `nokia_xg-040g-mf` | Nokia XG-040G-MF |
| `nokia_xg-040g-mf-ubi` | 同上，UBI 分区 |

### 为什么没有 `-usb-sfp` 变体

上游为部分机型提供了 `-usb-sfp` 变体。这块芯片的 **USB3 通道和一个 2.5G 口共用 PCS**，
二选一：

| 镜像 | USB | 2.5G 口 |
|---|---|---|
| 普通版（本仓库编的） | USB0 可跑 USB3 | 只有 `lan1` |
| `-usb-sfp` 版 | 两路都降到 USB2 | `lan1` + `lan5`（SFP 笼子那条） |

SFP 笼子就是插光模块的金属槽。如果你的机器没焊这个槽，普通版更划算（保住 USB3）；
需要第二个 2.5G 口才要 `-usb-sfp`。两者 `SUPPORTED_DEVICES` 互相包含，可以互刷。

需要时在 `configs/devices/an7581.config` 里打开对应机型即可。

## 三、镜像文件

命名规则：

```
ponwrt-airoha-<平台>-<设备>-<类型>.itb
```

| 类型 | 用途 |
|---|---|
| `squashfs-sysupgrade` | **刷这个**，U-Boot Web 恢复和 LuCI 升级都认 |
| `initramfs-recovery` | 恢复镜像，救砖时在 U-Boot Web 恢复里用 |

Release 里另有两个文件：

- `sha256sums` —— 全部镜像的校验和，`sha256sum -c sha256sums`
- `manifest.json` —— 每个镜像的平台 / 设备 / 类型 / 大小 / sha256，供脚本或工具读取

Release 只保留最近 3 个版本。

## 四、刷入

**第一次**必须先把原厂分区改成 UBI：

1. 用 [AN758x-Stock2UBI](https://github.com/pbs05/an758x-stock2ubi) 备份原厂固件、建立 UBI 卷
2. **务必先备份**，原厂校准和身份数据丢了很难恢复
3. 之后用 [AN758x U-Boot](https://github.com/pbs05/uboot-an758x) 的 Web 恢复页刷 `.itb`

已经在跑 UBI 版固件的机器：直接在 LuCI「系统 → 备份/升级」里刷 `sysupgrade` 包即可。

## 五、首次启动做了什么

`files/etc/uci-defaults/` 里的脚本会在首次启动时跑一次（跑完自动删除）：

| 脚本 | 作用 |
|---|---|
| `92-ponwrt-defaults` | 时区 `Asia/Shanghai`、国内 NTP、LuCI 默认简体中文 |
| `93-kmod-repo` | 写入 `/etc/apk/repositories.d/90-kmod.list`，指向本项目的源 |
| `94-clean-feeds` | 注释掉公开镜像上不存在的 feed（`pon_drivers` / `pon_userspace` / `video`），避免 `apk update` 刷 404 警告 |

## 六、登录

- 后台：**http://192.168.1.1**（默认 LAN 地址，按需修改）
- 用户：`root`，密码：**无** —— 首次登录请立刻设置密码

## 七、恢复 PON 校准数据（必做）

全新刷入后 PON 一般**注册不上**，需要先写入原厂校准：

- 位置：LuCI → **ONU → 硬件身份**
- 需要 `bosa` / `ri` 等校准文件，从原厂固件里备份出来
- 写入后重启，再去做认证

校准数据不随固件走，每次全新刷机都要重写。

## 八、拨号 / 上网

- 认证：LuCI → **ONU → 认证**（GPON SN / 密码、EPON 逻辑 ID）
- 拨号：**网络 → 接口**，PPPoE 或 DHCP
- 认证成功但没网 → 检查 VLAN、看 `pon-status` 页的光功率

## 九、预装了什么

| 类别 | 内容 |
|---|---|
| PON | `luci-app-onu`、`luci-app-pon-status` |
| 主题 | `luci-theme-argon` |
| 系统 | `zoneinfo-asia`、国内 NTP、简体中文 |
| 软件包页 | `luci-app-package-manager` |

其余是上游基线带出来的基础件（内核、`base-files`、`dnsmasq`、`firewall4`、`odhcpd`、
PON 驱动与用户态栈等）。完整说明见 [packages.md](packages.md)。

## 十、装额外软件

固件已内置软件源，直接：

```sh
apk update
apk add luci-app-tailscale-ng luci-i18n-tailscale-ng-zh-cn
apk add kmod-tun
```

可装清单见 [软件源说明](kmod.md) 的「发布内容」一节。

> **只建议 `apk add`，不要 `apk upgrade`。**
> 源里已强制排除 `kernel` / `libc` / `base-files`，但整机升级仍应由刷固件完成。

## 十一、已知限制

| 限制 | 影响 |
|---|---|
| **纯 nftables，无 iptables** | passwall、ssr-plus、mwan3、syncdial 等装不了（空壳） |
| **本机无 WiFi** | wifischedule、wifihistory 之类没意义 |
| **旁路由模式** | 只有把网关指向它的设备，防火墙规则和 DNS 才经过它 |
| **PON 校准数据不随固件走** | 每次全新刷机都要重新写 |

## 十二、出问题

| 现象 | 排查 |
|---|---|
| 刷完起不来 | 用 `initramfs-recovery.itb` 进 Web 恢复，再刷 sysupgrade |
| PON 注册不上 | 先确认校准数据写了（ONU → 硬件身份） |
| `apk add` 提示内核版本不符 | 固件内核与源目录名里的 `~vermagic` 不一致：两边不是同一次上游提交 |
| `UNTRUSTED signature` | 固件里缺 `/etc/apk/keys/kmod-core.pem`，或索引签名不对 |
| `apk update` 有 404 警告 | `94-clean-feeds` 没跑（升级后首次启动才跑），可手动注释对应行 |
| 想退回旧版本 | Release 里保留最近 3 个版本，直接刷旧的 `.itb` |

## 十三、许可

固件源码沿用上游许可（GPL-2.0）；本仓库的脚本与配置见 [../LICENSE](../LICENSE)。
