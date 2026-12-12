# kmod 软件源说明

给这套固件用的**内核模块 + 插件源**，GitHub Pages 发布，带签名索引。

```
浏览：https://kmod.198168.xyz/
索引：https://kmod.198168.xyz/state.json
```

固件里已内置源地址（`/etc/apk/repositories.d/90-kmod.list`），刷好机直接：

```sh
apk update
apk add kmod-tun
apk add luci-app-tailscale-ng luci-i18n-tailscale-ng-zh-cn
```

## 一、为什么需要它

OpenWrt 的 kmod 在 **apk 层**被绑到精确的内核版本上：

```make
# include/kernel.mk
EXTRA_DEPENDS := kernel (==$(LINUX_VERSION)~$(LINUX_VERMAGIC)-r$(LINUX_RELEASE))
```

而 `LINUX_VERMAGIC` 默认是「`.config` 里所有 `=y/=m` 排序后的 md5」——固件和 kmod
两份配置天然不同，版本号就对不上，装不进去。官方源里的 airoha kmod 更是另一个 kernel，
更装不上。

本项目的做法：把 vermagic 改成

```
md5( 内核 tarball 的 hash + target/linux/{airoha,generic} 全部文件内容的 hash )
```

只与「内核源码 + 板级补丁」有关。固件和 kmod 两条流水线都用它，版本号就一致了；
补丁一变，目录名跟着变，新旧 kmod 不会混在一起。

## 二、发布内容

发布清单是 `kmods.list`，**89 条**，按功能分组：

| 组 | 数量 | 内容 |
|---|---|---|
| 一、内核模块 | 39 | 隧道/VPN、虚拟接口、nftables、USB、存储、拨号、流控 |
| 二、组网 / 远程 | 14 | Tailscale、ZeroTier、WireGuard、frpc、ttyd |
| 三、DNS | 12 | MosDNS、SmartDNS、AdGuardHome、DDNS |
| 四、网络工具 | 10 | UPnP、WOL、natmapt、banip |
| 五、共享 / 存储 | 5 | Samba4、hd-idle |
| 六、IPTV / 授权 | 6 | rtp2httpd、vlmcsd |
| 七、主题 | 3 | maofan 主题 + 设置面板 + 数据包 |

实际发布的包会更多：脚本会**自动补齐依赖闭包**。当前一版发布 **205 个包**（81 个 kmod
+ 124 个插件和依赖库），共约 58 MB。

**没在源里的**：ONU 菜单（固件自带）、dufs、p910nd。前两个依赖 Rust 工具链，会让整轮
构建多花半小时；需要时把它们加回 `kmods.list` 即可。

**系统包强制排除**：`kernel`、`libc`、`base-files`、`libgcc1`、`libpthread`、`librt`、
`libatomic1`、`libxtables12`、`luci-base` 等由固件提供，索引里一旦出现就构建失败——
这是为了避免 `apk upgrade` 把内核/基础库换掉。

## 三、目录与体积

```
snapshot/targets/airoha/an7581/<内核版本~vermagic-r1>/
├── packages.adb     已签名索引（apk 认这个）
├── index.json       包名 → 版本
├── index.html       包列表页（搜索 + 分组 + 复制命令）
├── *.buildinfo      构建配置 / feeds 版本
└── *.apk            包本体
state.json           最新目录、上游提交、保留列表
CNAME                自定义域名
scripts/index.py     生成首页与版本页
```

| 项 | 数值 |
|---|---|
| 单个版本 | 约 58 MB（205 个包） |
| 保留版本 | **最近 3 个**，第 4 个出现时自动删最旧 |
| Pages 上限 | 1 GB 站点 / 100 GB 月流量 |

保留 3 个是为了照顾「刷了上一版固件」的机器：目录名里的 `~vermagic` 必须与固件内核一致。

## 四、签名

- 私钥：仓库 secret `PONWRT_APK_PRIVATE_KEY`（EC P-256）
- 公钥：`files/etc/apk/keys/kmod-core.pem`，随固件下发
- 推送 kmod 仓库用部署密钥（secret `CORE_DEPLOY_KEY`）
- **推送前自检**：`apk verify --keys-dir … packages.adb` 必须是 `OK`，否则构建失败、不推送

> `apk verify` 的 `--keys-dir` **只认绝对路径**，传相对路径会静默返回 `UNTRUSTED signature`。

## 五、第三方包

官方 feed 里没有的四个来源，构建时**拉各自默认分支的最新提交**（不锁版本）：

| 包 | 来源 |
|---|---|
| `luci-app-tailscale-ng` | `vad-b/luci-app-tailscale-ng` |
| `luci-app-mosdns` + `mosdns` | `sbwml/luci-app-mosdns` |
| `natmapt` + `luci-app-natmapt` | `muink/openwrt-natmapt`、`muink/luci-app-natmapt` |
| `luci-theme-maofan` 等 | `huladabang/luci-theme-maofan` |

**什么时候会升级它们**：只在 **PonWrt 云编译成功之后**才更新（`workflow_run` 触发），
这时会拉第三方的最新版。源没有独立定时任务——固件不更新，源就不动。
第三方插件自己更新**不会**触发任何构建。想立刻升级，手动跑一次 `KMOD 软件源` 并勾 force。

构建日志里会打印实际拉到的提交：

```
  luci-app-tailscale-ng                      8dd21114
  luci-app-mosdns                            a8a6caff
```

`mosdns` 有个坑：官方 feed 里是 5.3.3，与第三方的同名会重复定义，构建时会把 feed 的
那份删掉。

## 六、怎么更新

**加/去一个包——只改一处**

`kmods.list` 是唯一来源：工作流会把它里面的 `kmod-*` 当内核模块、其余当插件，
自动拼出 `CONFIG_PACKAGE_<包名>=y`。所以：

1. 改 `kmods.list`（加一行，或整段删掉）
2. 跑一次 `KMOD 软件源`，勾 **force**

如果这个包是第三方仓库的，还要在「拉取第三方插件源码」那一步补一句 `git clone`
（不锁版本，跟随默认分支最新提交）。

**为什么必须勾 force**

`state.json` 里记录了上次构建的标签（三个上游提交的哈希）。上游没变时 workflow 会直接
跳过，所以要手动勾 `force` 强制重编。

**构建概况**

| 项 | 数值 |
|---|---|
| 编译范围 | 只编白名单（39 个 kmod + 50 个插件），不再编一千多个 |
| 耗时 | 冷启动约 130 分钟；有 ccache 缓存会更快 |
| 超时上限 | 6 小时 |
| 触发 | 固件构建成功后自动，或手动 |

**产物怎么验证**

构建结束看这几处：`apk verify` 是否 OK、索引条数是否等于包数、系统包检查是否通过、
推送后 `https://kmod.198168.xyz/state.json` 是否更新。

## 七、常见问题

| 现象 | 原因 |
|---|---|
| `kernel` 版本不符 / 依赖无法满足 | 固件内核与目录名里的 `~vermagic` 不一致：两边不是同一次上游提交 |
| `apk add` 找不到包 | 不在白名单里，或者旧版本目录已被清理 |
| `UNTRUSTED signature` | 固件缺 `/etc/apk/keys/kmod-core.pem`，或索引来自别的密钥 |
| 装了插件没入口 | 缺 `luci-i18n-*` 或 `luci-compat`，看 `apk info` 确认依赖 |
| 想装白名单外的包 | 加进 `kmods.list` 重跑一次 |
| 页面显示的还是旧版本 | Pages 构建排队中，等 1–2 分钟；或浏览器缓存，硬刷 |
