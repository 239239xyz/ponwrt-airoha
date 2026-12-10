# PonWrt 自动构建 · XG-040G-MD / AN7581 系列

Nokia **XG-040G-MD**（Airoha AN7581）及其同平台光猫的固件云端编译 + 内核模块软件源。

- 仓库里**没有源码树**，只有工作流、配置和脚本，全部公开可查
- 两条独立流水线：**固件**（出 `.itb`）和 **kmod 源**（出 `.apk` 索引）
- **每周一自动检查上游**：kmod 源 00:30、固件 01:00（均为北京时间），有更新才编，
  没更新直接跳过；推送触发关闭（改配置不会自动编），需要时手动 `Run workflow`
- 两个定时错开半小时，保证固件编新内核时源里已有同版本的 kmod
- 手动触发时勾 `force` 可强制重编（不勾则按「上游是否变更」判断）

## 两条流水线

| 工作流 | 编什么 | 产物 | 文档 |
|---|---|---|---|
| **PonWrt 云编译** | 整个固件（精简版） | Release 里的 `.itb` 镜像 | [docs/firmware.md](docs/firmware.md) |
| **KMOD 软件源** | 内核 + 全部 kmod + 白名单插件 | `.apk` + 签名索引 → GitHub Pages | [docs/kmod.md](docs/kmod.md) |

两条流水线用**同一个上游提交、同一套 feeds、同一份 `.vermagic`**，所以固件刷好后可以直接
`apk add kmod-xxx` 装模块，不会出现“内核版本不匹配”。

## 产物在哪

**固件**

```
https://github.com/239239xyz/ponwrt-airoha/releases
  ├── ponwrt-airoha-<平台>-<设备>-squashfs-sysupgrade.itb   刷这个
  ├── ponwrt-airoha-<平台>-<设备>-initramfs-recovery.itb    救砖用
  ├── sha256sums                                            校验
  └── manifest.json                                         设备清单 + 哈希
```

**软件源**

```
https://kmod.198168.xyz/                       浏览 / 搜索
https://kmod.198168.xyz/state.json             最新版本信息
/etc/apk/repositories.d/90-kmod.list            固件里已内置
```

## 快速开始

```sh
# 1. 刷机（第一次要先做 Stock2UBI，见 docs/firmware.md）

# 2. 登录后装插件
apk update
apk add luci-app-tailscale-ng tailscale
apk add luci-app-mosdns mosdns
apk add kmod-tun

# 3. 注意：只建议 apk add，不要 apk upgrade
```

## 设备支持

AN7581 平台参与构建的机型（13 台，不含 `-usb-sfp` 变体，见 `configs/devices/an7581.config`）以及
AN7583 沿用上游默认（Nokia XG-040G-MF 两个变体）。

所有设备**共用同一套 kmod**：vermagic 只与内核源码和板级补丁有关，与选了哪些设备无关。

## 目录

```
.github/workflows/
  build.yml          固件：检查上游 → 编译 → 发布 Release
  kmod-core.yml      内核模块：编译 → 过滤白名单 → 签名 → 推 Pages
configs/
  an7581.config      上游配置（平台基线）
  devices/           每平台要编哪些机型
  custom.config      精简版覆盖层（ONU 菜单、主题、软件包页、时区）
  release.config     发布构建开关
scripts/
  check-upstream.sh  三个上游提交 → 标签
  configure.sh       合并配置
  fix-vermagic.sh    固定 vermagic（固件与 kmod 共用）
  kmod/              白名单筛选、依赖闭包
kmods.list           软件源发布白名单（90 条，按功能分组）
files/               打进 rootfs 的覆盖层（APK 公钥、默认值、源地址模板）
docs/                固件、软件源、包清单说明
```

## 上游

| 上游 | 用途 |
|---|---|
| [pbs05/ponwrt](https://github.com/pbs05/ponwrt) | 固件源码 |
| [pbs05/openwrt-pon-drivers](https://github.com/pbs05/openwrt-pon-drivers) | PON 驱动 |
| [naoki66/OpenWrt_ONU_CONFIG](https://github.com/naoki66/OpenWrt_ONU_CONFIG) | PON 用户态 + ONU 菜单 |

## 许可

固件源码沿用上游许可（GPL-2.0）；本仓库的脚本与配置见 [LICENSE](LICENSE)。
