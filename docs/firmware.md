# 固件说明 · Nokia XG-040G-MD

本仓库云端编译产出的固件，本页是给使用者看的说明书。
装了什么包见 [packages.md](packages.md)，构建流程见 [../README.md](../README.md)。

---

## 一、这是什么

- 基底：上游 [PonWrt](https://github.com/pbs05/ponwrt)（ImmortalWrt 衍生）
- SoC：Airoha **AN7581**
- 机型 profile：`nokia_xg-040g-md-ubi`
- 版本号：每次构建用上游提交算出的 8 位哈希，如 `ponwrt-1a2b3c4d`
- 系统类型：**apk** 包管理体系（不是 opkg），内核 6.18

## 二、镜像文件

Release 里直接下载，不用解压，刷机只用这一个：

```
nokia_xg-040g-md-ubi-squashfs-sysupgrade.itb
```

`.itb` 是 U-Boot 能直接加载的 FIT 镜像，内含
**gzip 压缩内核 + squashfs 根文件系统 + 设备树 + 校验元数据**，
U-Boot 的 Web 恢复界面和 LuCI 的「备份/刷机」都认它。

同批发布的还有（供核对，不用刷）：

| 文件 | 用途 |
| --- | --- |
| `nokia_xg-040g-md-ubi.manifest` | 该镜像的软件包清单 |
| `an7581-profiles.json` | 设备 profile 与镜像映射 |
| `an7581-*.buildinfo` | 源码 / 配置 / feeds 指纹 |
| `sha256sums` | 校验和 |

## 三、硬件与接口

| 项目 | 说明 |
| --- | --- |
| 闪存 | 256 MiB NAND，UBI 分区 |
| 网口 | `lan1`～`lan4`（桥接为 `br-lan`） |
| 上行 | `pon0`（PON 光口，设为 `wan`） |
| USB | 有 USB3，支持 U 盘/移动硬盘（ext4 / vfat / exfat） |
| 无 Wi-Fi | 这台机器没有无线硬件，固件里也没有无线相关插件 |

## 四、刷入

**第一次装必须先把原厂布局改成 UBI**，用上游的
[AN758x-Stock2UBI](https://github.com/pbs05/an758x-stock2ubi) 备份原厂固件并建立 UBI 卷。
**务必先备份**，原厂校准和身份数据丢了很难还原。

之后两种刷法：

1. **U-Boot Web 恢复**（推荐，刷坏了也能进）
   断电按住复位键上电，进 U-Boot 的网页界面，上传 `.itb`。
2. **LuCI 在线升级**
   「系统 → 备份/升级」，取消勾选「保留配置」做干净刷入，上传 `.itb`。

## 五、首次启动做了什么

根文件系统里带了一个一次性的默认值脚本，只在首次启动（或大版本升级后）执行：

| 项目 | 值 |
| --- | --- |
| 时区 | `Asia/Shanghai`（`CST-8`），装了 `zoneinfo-asia` |
| NTP | 阿里云 / `cn.pool.ntp.org` / Cloudflare |
| 界面语言 | 简体中文 |
| 主题 | Argon（该主题自带脚本会自动设为默认） |
| Tailscale | 守护进程设为开机自启（未登录） |

想改这些默认值，改仓库里的 `files/etc/uci-defaults/92-ponwrt-defaults`。
已经跑过的设备不会重跑，要重新生效就恢复出厂或手动 `uci set`。

## 六、登录

| 项目 | 值 |
| --- | --- |
| 后台地址 | `http://192.168.1.1` |
| 用户名 | `root` |
| 密码 | **无**（首次登录时设置） |
| SSH | 已开，`dropbear`，端口 22 |

⚠️ 默认没有密码。接上公网前务必先设密码，或者干脆别把 80/22 暴露出去。

## 七、恢复 PON 校准数据（必做）

全新刷入后 PON 一般**注册不上**，因为校准和身份数据在另外的 UBI 卷里：

1. 用 AN758x-Stock2UBI 备份出来的原厂数据，按上游文档转换格式
2. 进 LuCI「网络 → PON → 配置 → PON board data」
3. 把数据写进两个 256 KiB 的卷：`bosa`（光模块校准）和 `ri`（设备序列号 / MAC）

写好后重启，PON 才会正常起。

## 八、拨号 / 上网

这台机器是光猫，WAN 口是 `pon0`，不是网线：

1. 「网络 → PON」里填运营商给的 LOID / PLOAM / 密码等注册信息
2. 注册成功后 `pon0` 拿到链路
3. 「网络 → 接口 → wan」按需选 DHCP / PPPoE / 静态

LAN 侧默认 `192.168.1.1/24` 自带 DHCP。

## 九、预装了什么

| 功能 | 入口 |
| --- | --- |
| Argon 主题 | 系统 → Argon 主题 |
| **ONU 菜单**（顶级） | 状态 / 硬件身份 / 认证 / 上网 / IPTV / 语音 / 诊断 |
| Tailscale | 网络 → Tailscale（NG 界面） |
| DDNS 动态域名 | 服务 → 动态 DNS |
| 局域网唤醒 | 网络 → 网络唤醒 |
| 每设备流量统计 | 统计 → 流量监控 |
| 网页终端 | 系统 → 终端 |
| 改后台端口 / HTTPS | 系统 → Web 管理 |
| SQM 限速降延迟 | 网络 → SQM QoS |
| 单设备限速 | 网络 → Easy QoS |
| ARP 绑定 | 网络 → ARP 绑定 |
| 指定网关 | 网络 → 指定网关 |
| 家长控制 | 服务 → 家长控制 |
| NPU / PPE 状态 | 状态 → Airoha NPU |
| 出厂分区 | 系统 → 出厂分区 |
| U-Boot 恢复 | 系统 → U-Boot 恢复 |
| 客户端列表 | 状态 → Net Clients |
| 网络向导 | 网络 → 网络向导 |
| smartdns | 服务 → SmartDNS |
| UPnP | 服务 → UPnP |

共 **205 个包**（上游 181 + 本项目调整 24），完整清单和模块清单见
[packages.md](packages.md)。

## 十、装额外软件

系统用的是 **apk**，不是 opkg。网上那些 `.ipk` 装不上去，需要重新打包成 `.apk`。

```sh
apk update
apk add luci-app-xxx
```

也可以直接上 [OpenWrt 官方包索引](https://downloads.openwrt.org/) 找对应
`aarch64_cortex-a53` 的 apk，但**架构和内核版本要匹配**，跨版本装容易起不来。
稳妥做法：把包加进 `configs/custom.config` 重新云编译。

## 十一、已知限制

- **没有 Wi-Fi**：硬件就没有，不用找无线设置
- **没有 Docker**：256 MiB 闪存 + 无大容量存储，overlay 撑不住
- **AdGuard Home 未装**：要装得先把 dnsmasq 挪到 5353，否则 DHCP 一起挂
- **Tailscale 未登录**：第一次用 `tailscale up --authkey=...` 或网页里扫码
- **家长控制是第三方 nft 改版**（v1.7.6），规则是重写的，未做真机验证
- 没装 `luci-app-statistics`、`luci-app-wifischedule`（按需求删掉了）

## 十二、出问题

| 现象 | 处理 |
| --- | --- |
| PON 注册不上 | 检查 `bosa` / `ri` 两个卷的数据是否写入正确 |
| 收不到 IP | 电脑手动设 `192.168.1.2/24` 再访问 `192.168.1.1` |
| 后台进不去 / 启动失败 | 上电时按住复位键进 U-Boot Web 恢复 |
| 配错了还能 SSH | `ssh root@192.168.1.1`，或 failsafe 模式 |
| 想回原厂 | 用 AN758x-Stock2UBI 的备份线刷回去 |

failsafe：上电时快速连发按键，或开机后 `uci -c /overlay` 修配置。

## 十三、许可

固件与源码版权归上游 ImmortalWrt / PonWrt 作者，许可证 GPL-2.0-only。
本项目只是自动化构建，不修改上游代码。
