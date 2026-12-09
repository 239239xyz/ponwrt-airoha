# ponwrt-airoha（精简版）

Nokia **XG-040G-MD**（Airoha AN7581）光猫固件的云端自动编译。

- 仓库里**没有源码树**，只有工作流、配置和几个脚本，全部公开可查
- 每 **6 小时**检查一次上游提交，**有更新才编译、才发版**，没更新直接跳过
- 版本标签由上游提交哈希生成（`ponwrt-1a2b3c4d`），同一个标签不会重复构建
- **只出精简版**：只保留 Argon 主题、ONU 菜单、软件包页和时区，其余附加插件不装

## 产物

产物直接挂在 Release 里，**不用解压**：

| 文件 | 说明 |
| --- | --- |
| `ponwrt-airoha-an7581-nokia_xg-040g-md-ubi-squashfs-sysupgrade.itb` | **要刷的就是它** |
| `ponwrt-airoha-an7581-nokia_xg-040g-md-ubi-initramfs-recovery.itb` | 恢复镜像，救砖时在 U-Boot Web 恢复里用 |
| `sha256sums` | 校验和，`sha256sum -c sha256sums` |

`.itb` 是 U-Boot 可直接加载的 FIT 镜像
（gzip 内核 + squashfs 根文件系统 + 设备树 + 元数据），
U-Boot Web 恢复和 LuCI 升级都认它。

刷写方式见上游的 [AN758x-Stock2UBI](https://github.com/pbs05/an758x-stock2ubi)
与 [AN758x U-Boot](https://github.com/pbs05/uboot-an758x)。

## 刷机

**第一次装必须先把原厂布局改成 UBI**：用
[AN758x-Stock2UBI](https://github.com/pbs05/an758x-stock2ubi) 备份原厂固件并建立 UBI 卷。
**务必先备份**，原厂校准和身份数据丢了很难还原。

之后两种刷法：

1. **U-Boot Web 恢复**（推荐，刷坏了也能进）：断电按住复位键上电，进网页界面上传 `.itb`
2. **LuCI 升级**：系统 → 备份/升级，上传 `.itb`

## 登录

| 项目 | 值 |
| --- | --- |
| 后台 | `http://192.168.1.1` |
| 用户名 | `root` |
| 密码 | **无** |

⚠️ 默认没有密码，**首次登录请立刻设置**。接公网前务必先设密码，别把 80/22 暴露出去。

## 精简版包含什么

| 功能 | 入口 |
| --- | --- |
| Argon 主题 | 系统 → Argon 主题 |
| **ONU 菜单** | 状态 / 硬件身份 / 认证 / 上网 / IPTV / 语音 / 诊断 |
| PON 状态卡片 | 状态 → 概览页顶部 |
| 软件包管理 | 系统 → 软件包 |
| 时区 / 中文 / NTP | 首次启动自动配好 |

上游基础系统照常保留：内核、PON 驱动、`airoha-pond`/`ponctl`、防火墙、dnsmasq、
odhcpd、ppp、apk、dropbear、uhttpd。共 **184 个包**，清单见
[docs/packages.md](docs/packages.md)。

## 首次启动做了什么

根文件系统带了一个一次性默认值脚本，只在首次启动（升级后）执行：

| 项目 | 值 |
| --- | --- |
| 时区 | `Asia/Shanghai`（`CST-8`），装了 `zoneinfo-asia` |
| NTP | 阿里云 / `cn.pool.ntp.org` / Cloudflare |
| 界面语言 | 简体中文 |
| 主题 | Argon |

改默认值就改 `files/etc/uci-defaults/92-ponwrt-defaults`，已经跑过的设备不会重跑。

## 恢复 PON 校准（刷完必做）

全新刷入后 PON 一般**注册不上**，因为校准和身份数据在另外的 UBI 卷里：

1. 用 Stock2UBI 备份出来的原厂数据，按上游文档转换格式
2. 进 **ONU → 硬件身份**
3. 写入 `bosa`（光模块校准）和 `ri`（序列号 / MAC），两个卷各 256 KiB

写好后重启，PON 才会正常起。

## 想加功能

两条路：

1. **网页装**：系统 → 软件包，选包安装（需要联网，走 apk）
2. **编进固件**：在 `configs/custom.config` 里加 `CONFIG_PACKAGE_xxx=y`，推上来重新构建

SSH 里也可以 `apk update && apk add luci-app-xxx`。

## 触发方式

| 方式 | 说明 |
| --- | --- |
| 定时 | 每 6 小时（`17 */6 * * *`）检查上游，有更新才编译 |
| 手动 | Actions → *PonWrt 云编译* → Run workflow，可勾选 `force` 强制重编 |
| 推送 | 改动 `scripts/`、`configs/` 或工作流本身会跑一次（上游没变会自动跳过） |

判定逻辑：三个上游仓库的最新提交算出 8 位哈希当标签，标签已存在就不再编译。

## 目录结构

```
.github/workflows/build.yml   检查上游 → 编译 → 发布
scripts/check-upstream.sh     比对上游提交，决定是否编译
scripts/configure.sh          生成 .config（上游配置 + 本仓库覆盖）
scripts/build-local.sh        本地一键复现
configs/custom.config         精简版保留项（主题 / ONU / 软件包页 / 时区）
configs/devices/an7581.config 设备范围（只编 XG-040G-MD）
configs/devices/an7583.config 设备范围（AN7583，默认沿用上游）
files/                        rootfs 覆盖层（时区、中文、NTP 默认值）
docs/packages.md              固件里装了哪些包（184 个）
docs/firmware.md              使用说明
```

## 本地复现

Ubuntu 22.04/24.04 或 WSL，建议 20 GB 空闲磁盘、8 GB 以上内存：

```sh
./scripts/build-local.sh an7581
```

也可以照上游文档手动来一遍：

```sh
git clone https://github.com/pbs05/ponwrt.git && cd ponwrt
./scripts/feeds update -a && ./scripts/feeds install -a
bash /path/to/ponwrt-airoha/scripts/configure.sh an7581
make -j"$(nproc)"
```

## 注意事项

- 首次全量编译约 **2–4 小时**，工作流超时设的 6 小时
- 并行编译失败会自动用 `make -j1 V=s` 重试一次
- `openwrt/dl` 有缓存，第二次起下载快很多
- 只保留最近 **3** 个 Release，更早的自动删除
- GitHub 定时任务：仓库 **60 天没有提交**会被暂停，改一行 README 或手动跑一次即可恢复

## 免责声明

本项目只是上游固件的自动构建，**不修改上游代码**。

PonWrt 是用于研究和开发的开源光猫固件项目。刷写固件或修改 PON 相关配置有风险，
可能导致设备无法启动、数据丢失或 PON 无法注册；请先备份原厂固件与校准/身份数据。
请自行确保操作符合当地法律法规与运营商规定，勿用于未经授权的网络接入或冒用他人设备身份。

## 许可

[GPL-2.0-only](LICENSE)，与上游 ImmortalWrt / PonWrt 一致。固件与源码版权归上游作者。
