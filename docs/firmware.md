# 固件说明

云端自动编译的 PonWrt 精简版固件，面向 Airoha AN7581 / AN7583 平台的 GPON/EPON 光猫。

## 一、这是什么

- 上游：[pbs05/ponwrt](https://github.com/pbs05/ponwrt)，每次构建锁定到具体提交；
- 精简版：只保留 **ONU 菜单 + Argon 主题 + 软件包页 + 时区**，不装任何附加插件；
- 其余功能可以在刷机后从[软件源](kmod.md)按需安装，不用重刷。

## 二、支持设备

**AN7581（全编）**

| 设备 | 备注 |
|---|---|
| `nokia_xg-040g-md-ubi` | 本项目主要验证机型 |
| `nokia_xg-040g-md-ubi-usb-sfp` | 同上，带 USB/SFP |
| `nokia_xg-040g-tf-ubi` | 同芯片不同变体 |
| `fiberhome_an4475-g2` | 烽火 |
| `fiberhome_hg5382a` | 烽火 |
| `fiberhome_hg5585f-ct` / `-ct-usb-sfp` | 烽火 |
| `fiberhome_hg5585f-cu` / `-cu-usb-sfp` | 烽火 |
| `gemtek_xg2010g` | Gemtek |
| `gemtek_w1700k-ubi` | Gemtek |
| `quantum_q1000k-ubi` | Quantum |
| `nokia_valyrian` | Nokia |
| `unionman_ung00a` | Unionman |
| `znxt_zn504xg-d` | ZNXT |
| `znxt_zn515xg-d` | ZNXT |

**AN7583（XG-040G-MF）**：`targets` 默认已包含 `an7581,an7583`，会一并编译。
机型：`nokia_xg-040g-mf`、`nokia_xg-040g-mf-ubi`（见 `configs/devices/an7583.config`）。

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

## 四、刷入

**第一次**必须先把原厂分区改成 UBI：

1. 用 [AN758x-Stock2UBI](https://github.com/pbs05/an758x-stock2ubi) 备份原厂固件、建立 UBI 卷；
2. **务必先备份**，原厂校准和身份数据丢了很难恢复；
3. 之后用 [AN758x U-Boot](https://github.com/pbs05/uboot-an758x) 的 Web 恢复页刷 `.itb`。

已经在跑 UBI 版固件的机器：直接在 LuCI「系统 → 备份/升级」里刷 `sysupgrade` 包即可。

## 五、首次启动做了什么

`files/` 覆盖层会写入：

- 时区 `Asia/Shanghai`、国内 NTP、LuCI 默认简体中文；
- 删除官方 target 源（那里的 kmod 与本固件 vermagic 不同，装了也用不了）；
- 软件源 `/etc/apk/repositories.d/90-kmod.list` 指向本项目的 kmod 源。

这些只在首次启动（或升级后首次启动）执行一次。

## 六、登录

- 后台：**http://192.168.1.1**
- 用户：`root`，密码：**无** —— 首次登录请立刻设置密码

## 七、恢复 PON 校准数据（必做）

全新刷入后 PON 一般**注册不上**，需要先写入原厂校准：

- 位置：LuCI → **ONU → 硬件身份**
- 需要 `bosa` / `ri` 等校准文件，从原厂固件里备份出来
- 写入后重启，再去做认证

## 八、拨号 / 上网

- 认证：LuCI → **ONU → 认证**（GPON SN / 密码、EPON 逻辑 ID）
- 拨号：**网络 → 接口**，PPPoE 或 DHCP
- 常见问题：认证成功但没网 → 检查 VLAN、检查 `pon-status` 页的光功率

## 九、预装了什么

精简版只包含：

| 类别 | 内容 |
|---|---|
| PON | `luci-app-onu`、`luci-app-pon-status` |
| 主题 | `luci-theme-argon` |
| 系统 | `zoneinfo-asia`、国内 NTP、简体中文 |
| 软件包页 | `luci-app-package-manager` |

完整包清单见 [packages.md](packages.md)。

## 十、装额外软件

固件已内置软件源，直接：

```sh
apk update
apk add luci-app-tailscale-ng tailscale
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
| `apk add` 提示 kernel 版本不符 | 固件内核与本源目录名里的 `~vermagic` 不一致，等两边一起构建 |
| `UNTRUSTED signature` | 固件里缺 `/etc/apk/keys/kmod-core.pem`，或索引签名不对 |
| 想退回旧版本 | Release 里保留最近 3 个版本，直接刷旧的 `.itb` |

## 十三、许可

固件源码沿用上游许可（GPL-2.0）；本仓库的脚本与配置见 [../LICENSE](../LICENSE)。
