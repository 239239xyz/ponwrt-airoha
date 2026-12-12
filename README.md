# PonWrt 自动构建（Airoha AN7581 / AN7583）

Airoha **AN7581 / AN7583** 平台光猫（Nokia XG-040G-MD、XG-040G-MF 等）的固件云端编译，
以及配套的内核模块软件源。

- 仓库里**没有源码树**，只有工作流、配置和脚本，全部公开可查
- 两条流水线：**固件**（出 `.itb`）→ 成功后**自动触发** kmod 源（出 `.apk` 索引）
- 固件每周一 01:00（北京时间）检查一次上游，有更新才编，没更新直接跳过
- 推送不会触发构建，改配置后需要手动 `Run workflow`

## 两条流水线

| 工作流 | 编什么 | 产物 | 触发方式 |
|---|---|---|---|
| **PonWrt 云编译** | 整个固件（精简版，15 台设备） | Release 里的 `.itb` | 每周一 01:00 / 手动 |
| **KMOD 软件源** | 内核 + 白名单 kmod + 插件 | `.apk` + 签名索引 → GitHub Pages | **固件构建成功后自动** / 手动 |

```
周一 01:00（北京时间）
      │
      ▼
┌──────────────────┐   上游有更新    ┌──────────────────┐
│ PonWrt 云编译     │ ─────────────► │ KMOD 软件源       │
│ 15 台设备 · 约 2h │   构建成功      │ 拉插件最新版 · 约 2h│
└──────────────────┘                └──────────────────┘
      │ 上游没变则跳过                      │
      ▼                                   ▼
  Release 里的 .itb              kmod.198168.xyz 上的 .apk
```

两条流水线用**同一个上游提交、同一套 feeds、同一份 `.vermagic`**，所以固件刷好后可以直接
`apk add kmod-xxx` 装模块，不会出现「内核版本不匹配」。

第三方插件（Tailscale 界面、MosDNS、maofan 主题等）**不锁版本**，但只在固件重建时才会
拉最新——源跟着固件走，不会自己更新。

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
https://kmod.198168.xyz/                    浏览 / 搜索
https://kmod.198168.xyz/state.json          最新版本信息
/etc/apk/repositories.d/90-kmod.list         固件里已内置
```

## 快速开始

```sh
# 1. 刷机（第一次要先做 Stock2UBI，见 docs/firmware.md）

# 2. 登录后装插件
apk update
apk add luci-app-tailscale-ng luci-i18n-tailscale-ng-zh-cn
apk add kmod-tun

# 3. 只建议 apk add，不要 apk upgrade
```

## 设备支持

| 平台 | 台数 | 机型 |
|---|---|---|
| AN7581 | 12 | Nokia XG-040G-MD / TF；烽火 AN4475-g2 / HG5382a / HG5585f-ct / HG5585f-cu；Gemtek XG2010G / W1700K；Quantum Q1000K；Unionman UNG00A；ZNXT ZN504XG-D / ZN515XG-D |
| AN7583 | 2 | Nokia XG-040G-MF、XG-040G-MF-ubi |

`-usb-sfp` 变体和 `nokia_valyrian` 不编（前者 USB3 与第二个 2.5G 口二选一，后者上游没有固件镜像）。

所有设备**共用同一套 kmod**：vermagic 只与内核源码和板级补丁有关，与选了哪些设备无关。

## 目录

```
.github/workflows/
  build.yml            固件：检查上游 → 编译 15 台设备 → 发布 Release
  kmod-core.yml        软件源：编译 → 白名单筛选 → 签名 → 推 Pages
configs/
  devices/an7581.config   AN7581 要编哪 12 台
  devices/an7583.config   AN7583 要编哪 2 台
  custom.config           精简版覆盖层（ONU 菜单、主题、软件包页、时区）
kmods.list             软件源发布白名单（89 条，按功能分组）
scripts/
  check-upstream.sh      三个上游提交 → 发布标签
  configure.sh           合并配置（上游基线 + 设备范围 + 自定义）
  fix-vermagic.sh        固定 vermagic（固件与 kmod 共用）
  build-local.sh         本地复现云端构建
  kmod/select-kmods.sh   从构建树收集包 + 依赖闭包 + 重建签名索引
  kmod/kmod-closure.py   白名单 → 实际发布集合
files/etc/
  apk/keys/kmod-core.pem 软件源公钥，随固件下发
  uci-defaults/92-…      首次启动：时区、NTP、简体中文
  uci-defaults/93-…      首次启动：写入软件源地址
  uci-defaults/94-…      首次启动：注释掉公开镜像上 404 的 feed
tools/push.py          没有 git 时用 API 推送本仓库
docs/                  固件、软件源、包清单说明
```

> 平台的基线配置（`configs/an7581.config`、`configs/release.config`）在上游源码里，
> 本仓库只提供设备范围和自定义覆盖层。

## 上游

| 上游 | 用途 |
|---|---|
| [pbs05/ponwrt](https://github.com/pbs05/ponwrt) | 固件源码（GPL-2.0） |
| [pbs05/openwrt-pon-drivers](https://github.com/pbs05/openwrt-pon-drivers) | PON 驱动 |
| [naoki66/OpenWrt_ONU_CONFIG](https://github.com/naoki66/OpenWrt_ONU_CONFIG) | PON 用户态 + ONU 菜单 |

每次构建都会锁定到这三个仓库的具体提交，标签由三个提交哈希算出。

## 文档

- [docs/firmware.md](docs/firmware.md) —— 固件：设备、镜像、刷机、PON 校准、限制
- [docs/kmod.md](docs/kmod.md) —— 软件源：原理、白名单、签名、更新、排错
- [docs/packages.md](docs/packages.md) —— 预装了什么、想加包改哪里

## 许可与声明

固件源码沿用上游许可（GPL-2.0）；本仓库的脚本与配置见 [LICENSE](LICENSE)。

**使用前请阅读 [郑重声明与合规免责条款](docs/DISCLAIMER.md)。** 刷机有变砖与数据丢失风险，
本项目按「现状」提供、不提供任何担保，也不收集任何用户数据。
