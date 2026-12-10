# 软件包说明

这份文档回答三件事：**固件里预装了什么**、**哪些包挪到了软件源**、**想加包该改哪里**。

## 一、固件里预装的（精简版）

只保留四类，全部在 `configs/custom.config` 里显式选中：

| 类别 | 包 | 作用 |
|---|---|---|
| PON | `luci-app-onu` + `luci-i18n-onu-zh-cn` | 配置、状态、认证、IPTV、语音 |
| PON | `luci-app-pon-status` | 状态页的 PON 卡片（光功率、速率） |
| 主题 | `luci-theme-argon` | 默认主题 |
| 系统 | `zoneinfo-asia` | 时区数据 |
| 界面 | `luci-app-package-manager` + 中文 | 「系统 → 软件包」页面 |

其余都是上游 `configs/an7581.config` + `release.config` 带出来的基础件（内核、`base-files`、
`dnsmasq`、`firewall4`、`odhcpd`、PON 驱动与用户态栈等），不在这里重复列。

## 二、挪到软件源的

下面这些**不在镜像里**，刷完机按需 `apk add`：

- 全部 `kmod-*`（40 条白名单 + 依赖闭包）
- Tailscale / ZeroTier / WireGuard / EasyTier / frpc / ttyd
- MosDNS / SmartDNS / AdGuardHome / DDNS
- UPnP / WOL / natmapt / banip
- Samba4 / dufs / hd-idle / p910nd
- rtp2httpd / vlmcsd
- maofan 主题

完整清单和分类见 [kmod.md](kmod.md)。

**为什么这样分**

镜像要小、要稳定；插件各自依赖不同，装进镜像就得为所有人编译，还占 flash。
放源里则「用得着装、不用不占」。两者用同一份源码、同一套 feeds 编，依赖版本一致。

## 三、想加包？先决定加在哪

| 目标 | 改哪里 | 效果 |
|---|---|---|
| 开箱就有 | `configs/custom.config` 加 `CONFIG_PACKAGE_xxx=y` | 进镜像，占 flash，刷机后即存在 |
| 用得着装 | `kmods.list` + 工作流配置里的 `for p in …` | 进软件源，`apk add` 才装 |

**别混**：加进 `kmods.list` 不会进镜像；加 `custom.config` 也不会让它在源里出现。

### 加进固件（预装）

1. 编辑 `configs/custom.config`：
   ```
   CONFIG_PACKAGE_luci-app-xxx=y
   CONFIG_PACKAGE_luci-i18n-xxx-zh-cn=y
   ```
2. 跑一次 **PonWrt 云编译**（勾 `force`）；
3. 产物 Release 里刷新的 `.itb`。

### 加进软件源（按需安装）

1. 编辑 `kmods.list`，按现有分组加包名（顺带加中文包）；
2. 编辑 `.github/workflows/kmod-core.yml` 的「生成 core 配置」步骤，在
   `for p in …` 里加 `CONFIG_PACKAGE_xxx=y`；
3. 跑一次 **KMOD 软件源**（勾 `force`）；
4. 设备上 `apk update && apk add xxx`。

第三方包（官方 feed 没有的）还要在「拉取第三方插件源码」步骤里 clone + 锁提交，
写法照现有的 `luci-app-mosdns` / `natmapt` / `maofan`。

## 四、怎么确认真的装上了

```sh
apk info -e <包名>                 # 是否已安装
ls /usr/share/luci/menu.d/ | grep xxx   # 菜单是否写入
ls /usr/lib/lua/luci/i18n/ | grep xxx   # 中文翻译是否在
```

LuCI 界面刷新（强刷 `Ctrl+F5`）后菜单才会出现。

## 五、已知装不了的

| 包 | 原因 |
|---|---|
| `passwall` / `ssr-plus` / `mwan3` / `syncdial` | 依赖 iptables，本固件是纯 nftables，内核里没有 `xt_*`/`iptable_*` |
| `luci-app-appfilter`（OAF） | 后端 `appfilter` 不在官方 feed，且历史实现是 iptables |
| 需要 WiFi 的插件（`wifischedule` 等） | 本机没有 WiFi |
| `docker` / `dockerman` | 要额外 kmod 和较大存储 |
