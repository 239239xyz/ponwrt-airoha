# ponwrt-airoha

基于 [pbs05/ponwrt](https://github.com/pbs05/ponwrt) 与
[pbs05/openwrt-pon-drivers](https://github.com/pbs05/openwrt-pon-drivers)
的 **Airoha AN7581 / AN7583 光猫固件云编译仓库**。

- 仓库里**没有源码树**，只有工作流、配置和几个脚本，全部公开可查
- 每 **6 小时**检查一次上游提交，**有更新才编译、才发版**，没更新直接跳过
- 版本标签由上游提交哈希生成（`ponwrt-1a2b3c4d`），同一个标签不会重复构建
- 构建过程只有十几个步骤，随时可以自己复现（见[本地复现](#本地复现)）

## 产物

默认只编 **AN7581 的 Nokia XG-040G-MD**，产物直接挂在 Release 里，**不用解压**：

| 文件 | 说明 |
| --- | --- |
| `nokia_xg-040g-md-ubi-squashfs-sysupgrade.itb` | **要刷的就是它** |
| `nokia_xg-040g-md-ubi.manifest` | 这个镜像的软件包清单 |
| `an7581-profiles.json` | 设备 profile 与镜像映射 |
| `an7581-*.buildinfo` | 源码 / 配置 / feeds 指纹 |
| `sha256sums` | 校验和，`sha256sum -c sha256sums` |

`.itb` 是 U-Boot 可直接加载的 FIT 镜像
（gzip 内核 + squashfs 根文件系统 + 设备树 + 元数据），
U-Boot Web 恢复和 LuCI 升级都认它。
刷写方式见上游的 [AN758x-Stock2UBI](https://github.com/pbs05/an758x-stock2ubi)
与 [AN758x U-Boot](https://github.com/pbs05/uboot-an758x)。

## 触发方式

| 方式 | 说明 |
| --- | --- |
| 定时 | 每 6 小时（`17 */6 * * *`）检查上游，有更新才编译 |
| 手动 | Actions → *PonWrt 云编译* → Run workflow，可勾选 `force` 强制重编，平台默认只有 `an7581` |
| 推送 | 改动 `scripts/`、`configs/` 或工作流本身会跑一次（上游没变会自动跳过） |

判定逻辑很简单：四个上游仓库的最新提交算出 8 位哈希当标签，标签已存在就不再编译。

## 目录结构

```
.github/workflows/build.yml   检查上游 → 编译 → 发布，全部逻辑都在这里
scripts/check-upstream.sh     比对上游提交，决定是否编译
scripts/configure.sh          生成 .config（上游配置 + 本仓库覆盖）
scripts/fetch-extras.sh       取不在 feeds 里的第三方插件（指定网关）
scripts/build-local.sh        本地一键复现
configs/devices/an7581.config 设备范围（当前：只编 XG-040G-MD）
configs/devices/an7583.config 设备范围（AN7583，默认沿用上游）
configs/custom.config         附加软件包（argon / zoneinfo / tailscale）
files/                        打进 rootfs 的覆盖层（默认值脚本）
docs/firmware.md              固件说明书（刷入、登录、PON 校准、已知限制）
docs/packages.md              固件里到底装了哪些包（205 个，自动导出）
tools/push.py                 从本机（github.com 直连不通时）推送到 GitHub
```

## 本地复现

Ubuntu 22.04/24.04 或 WSL，建议 20 GB 空闲磁盘、8 GB 以上内存：

```sh
./scripts/build-local.sh an7581          # 源码克隆到 ./ponwrt
./scripts/build-local.sh an7583 ./w/owrt # 指定目录
```

也可以完全照上游文档手动来一遍：

```sh
git clone https://github.com/pbs05/ponwrt.git && cd ponwrt
./scripts/feeds update -a && ./scripts/feeds install -a
bash /path/to/ponwrt-airoha/scripts/configure.sh an7581
make -j"$(nproc)"
```

## 设备支持

上游支持下面这些机型，**本仓库当前只编 Nokia XG-040G-MD**（`nokia_xg-040g-md-ubi`）。
要加别的机型，改 `configs/devices/an7581.config`，把对应行改成 `=y` 就行。

| SoC | 设备 | Profile |
| --- | --- | --- |
| AN7581 | FiberHome AN4475-G2 | `fiberhome_an4475-g2` |
| AN7581 | FiberHome HG5382A | `fiberhome_hg5382a` |
| AN7581 | FiberHome HG5585F CT | `fiberhome_hg5585f-ct` |
| AN7581 | FiberHome HG5585F CU | `fiberhome_hg5585f-cu` |
| AN7581 | Gemtek XG2010G | `gemtek_xg2010g` |
| AN7581 | Nokia XG-040G-MD | `nokia_xg-040g-md-ubi` |
| AN7581 | Nokia XG-040G-TF | `nokia_xg-040g-tf-ubi` |
| AN7581 | UnionMan UNG00A | `unionman_ung00a` |
| AN7581 | ZNXT ZN504XG-D | `znxt_zn504xg-d` |
| AN7581 | ZNXT ZN515XG-D | `znxt_zn515xg-d` |
| AN7583 | Nokia XG-040G-MF | `nokia_xg-040g-mf` / `-ubi` |

## 默认带了什么

在上游精简配置上，除了主题、时区、Tailscale，再加一组家庭网络插件：

| 项目 | 做法 |
| --- | --- |
| **Argon 主题** | `luci-theme-argon`，首次启动自动设为默认主题，登录页背景/配色可在「系统 → Argon 主题」里调 |
| **时区 Asia/Shanghai** | 装 `zoneinfo-asia`，并用 `files/etc/uci-defaults/92-ponwrt-defaults` 设 `zonename=Asia/Shanghai`、`timezone=CST-8`，NTP 默认阿里云 / 公共池 / Cloudflare |
| **Tailscale** | `tailscale` 本体 + `luci-app-tailscale-ng` 新版界面（旧的社区版已移除），守护进程设为开机自启 |
| **ONU 菜单** | PON 用户态栈换成 [naoki66 的 fork](https://github.com/naoki66/OpenWrt_ONU_CONFIG)：顶级「ONU」菜单取代 `luci-app-pon`，多出上网 / IPTV / 语音 / 硬件身份页，另加状态页 PON 卡片 |
| **Airoha 专用页** | 加 [naoki66/luci-app-airoha](https://github.com/naoki66/luci-app-airoha) feed：NPU/PPE 状态、出厂分区、U-Boot 恢复、客户端列表 |

另外默认开了一组「装了不占地、日常真用得上」的家庭网络插件（约 +8 MB）：

| 插件 | 干什么 | 备注 |
| --- | --- | --- |
| `luci-app-ddns` | 动态域名，公网 IP 变了自动更新 | 支持阿里云 / Cloudflare / DNSPod |
| `luci-app-wol` | 局域网唤醒，远程开 NAS、游戏机 | 目标设备要支持 WOL |
| `luci-app-nlbwmon` | 按设备/按天统计流量 | 走 netlink，几乎不占 CPU |
| `luci-app-ttyd` | 网页终端 | 排障免拆机 |
| `luci-app-uhttpd` | 改后台端口、开 HTTPS | 暴露公网前建议先改端口 |
| `luci-app-sqm` | 智能队列（cake），降延迟 | 千兆以下效果最明显 |
| `luci-app-eqos` | 单设备限速 | 防一个人占满带宽 |
| `luci-app-arpbind` | 把设备 IP/MAC 钉死 | 防止改地址绕过限速 |
| `luci-app-device-gateway` | 按设备指定网关/DNS（旁路由分流） | 第三方插件，构建时拉取 |
| `luci-app-parentcontrol` | 按时段限制指定设备上网 | 第三方插件，nftables 版 |

UPnP 上游配置里本来就有（`luci-app-upnp`），不用另外加。

完整清单（上游 181 个 + 本仓库调整 24 个 = 205 个，另 63 个模块）见 [`docs/packages.md`](docs/packages.md)。

**默认关掉、需要时在 `configs/custom.config` 里取消注释**的：

| 插件 | 什么时候值得开 | 代价 |
| --- | --- | --- |
| `luci-app-samba4` | 插 USB 硬盘当简易 NAS | 约 30 MB，需插盘 |
| `luci-app-adguardhome` | 全屋 DNS 去广告 + 家长控制 | 约 30 MB，**抢 53 端口**，要把 dnsmasq 挪到 5353 |
| `luci-app-aria2` / `luci-app-qbittorrent` | 把光猫当下载机 | 需 USB 存储，BT 对闪存磨损大 |
| `luci-app-filebrowser-go` | 网页管理 USB 盘里的文件 | 约 15 MB |
| `luci-app-zerotier` | 异地组网 | 与 Tailscale 功能重叠，二选一 |

## DNS 加速

装了 `smartdns`，默认监听 **6053**，由 dnsmasq 把上游转发过去，不动 53 端口，
所以不会影响 DHCP。打开「服务 → SmartDNS」加几个上游（阿里 223.5.5.5、
腾讯 119.29.29.29、Cloudflare 一类），并开「双栈 IP 优选」就能明显加快解析。

要用它接管 53 端口，得先把 dnsmasq 的端口改成 5353，否则 DHCP 会一起挂。

## 小孩上网控制

三件事要分开做，**只靠一个插件都不够**：

| 目标 | 用什么 | 说明 |
| --- | --- | --- |
| 到点断网 | `luci-app-parentcontrol` | 按 MAC + 时间段断网，网页里配 |
| 更细的规则 | firewall 时间规则（原生） | nftables 支持 `meta hour`，可手写 |
| 不让一个娃占满带宽 | `luci-app-eqos` | 按 IP 限速，配合 `arpbind` 钉死地址 |
| 过滤网站 | `luci-app-adguardhome` 或 `luci-app-adblock-fast` | DNS 层过滤，前者能按客户端分组做「家长控制」 |
| 只看别管 | `luci-app-nlbwmon`（已内置） | 看谁在什么时候刷了什么量 |

几个实战要点：

- **先钉 IP**：`arpbind` 把孩子的设备固定下来，不然改个地址就绕过限速
- **关掉 IPv6 或一起管**：只做 IPv4 规则的话，手机走 IPv6 会直接绕过
- **防 DoH 绕过**：AdGuard Home 里把 `dns.google`、`cloudflare-dns.com`、`doh.pub` 这类域名拉黑，否则系统浏览器自带加密 DNS 就绕过去了
- **别指望 IP 黑名单**：`luci-app-banip` 对国内 App（抖音、游戏内购页面）基本没用，它只按 IP/地域封
- `luci-app-appfilter`（OpenAppFilter）在 immortalwrt 的包里已经**没有后端 `appfilter`**，开了会编译失败，本项目不提供

不建议加 Docker：这台机器是 256 MiB NAND + 无大容量存储，overlay 空间撑不住。

Tailscale 第一次用：

```sh
tailscale up --authkey=tskey-auth-xxxx   # 或登录后网页里「网络 → Tailscale」扫码
tailscale status
```

没认证时守护进程只是空转，不影响上网。

## 第三方插件

四个插件不在 ponwrt 的 feeds 里，构建时由
[`scripts/fetch-extras.sh`](scripts/fetch-extras.sh) 按固定提交取源码，
放进 `package/` 后一起编译。

| 插件 | 来源 | 用途 |
| --- | --- | --- |
| `luci-app-device-gateway` | [huladabang](https://github.com/huladabang/luci-app-device-gateway) | 按设备指定网关 / DNS（旁路由分流） |
| `luci-app-parentcontrol` | [AresDown](https://github.com/AresDown/luci-app-parentcontrol) | 按时间段控制指定设备能否上网 |
| `luci-app-netwizard` | [sirpdboy](https://github.com/sirpdboy/luci-app-netwizard) | 网络向导：改 LAN 地址、切模式前的引导页 |
| `luci-app-tailscale-ng` | [vad-b](https://github.com/vad-b/luci-app-tailscale-ng) | Tailscale 新版管理界面（取代社区版） |

### 指定网关

在「网络 → 指定网关」里给单台设备指定旁路由网关和 DNS，
比如只让电视走旁路由，其他设备照常。依赖 dnsmasq 的 DHCP 标签和
busybox 的 `flock`，这两样本项目都带了。

### 家长控制

「家长控制」用的是 **AresDown 的 nftables 改版**（v1.7.6），不是原版 sirpdboy：

- 原版和最新 fork 都依赖 `iptables-mod-filter` + `kmod-ipt-filter`，
  而本固件是 firewall4 / nftables，没有 iptables，装上也不生效
- AresDown 分支把规则整体改写成了 `nft` 命令（init 脚本里 0 处 iptables），
  依赖变成 `conntrack` + `firewall4` + `nftables`，本固件都有
- 它靠 `/etc/crontabs/root` 每分钟跑一次 `parentcontrol reload`，
  busybox 的 `crond`/`crontab` 在本固件是开着的，`/etc/init.d/cron` 由 busybox 提供

界面是 Lua 老式 CBI，所以额外装了 `luci-compat`（`luci-lua-runtime` 由 `luci.mk`
自动带上）。功能按 MAC + 时间段断网，和 `luci-app-eqos`、`arpbind` 搭配就是完整的一套。

### 版本与许可

两个包都固定在各自工作流顶部的 `*_REF` 里，提交号会计入发布标签——
**改了 REF 就会自动触发一次新构建**。

device-gateway 上游没有声明许可证，parentcontrol 的 AresDown 分支是 MIT；
版权都归原作者，本仓库只在构建时取用，不重新分发源码。

## 想加点东西

- **换机型**：`configs/devices/an7581.config` 里 `=y` 的那行就是本镜像的设备
- **加插件**：`configs/custom.config` 里写 `CONFIG_PACKAGE_xxx=y`，会被合并到上游配置后面
  （后写覆盖前写）。留空或全注释就不生效
- **两个平台都编**：手动触发时选 `an7581,an7583`，或用 push 改 `TARGETS` 的默认值

改完这几个文件不用管别的，工作流会自动带上。

## files/ 覆盖层

`files/` 会原样合并到固件根目录（等于 OpenWrt 的 `files/` 机制），当前只有一个
`etc/uci-defaults/92-ponwrt-defaults`：首次启动设时区、NTP、中文界面、Tailscale 自启。
要改默认值就直接改它；注意 uci-defaults 脚本只在首次启动（或升级后）执行一次，
已经跑过的设备不会重跑。

## 签名密钥（可选）

上游用私钥给 apk 包签名。把自己的密钥放进仓库 Secret：

- 名称：`PONWRT_APK_PRIVATE_KEY`
- 内容：PEM 格式的 EC 私钥

没有配置就跳过签名，目标设备需要 `--allow-untrusted` 才能装包。

## 注意事项

- 首次全量编译约 **2–4 小时**，工作流超时设的 6 小时
- 并行编译失败会自动用 `make -j1 V=s` 重试一次，日志更完整，方便定位
- `openwrt/dl` 有缓存，第二次起下载快很多；缓存键跟着标签走
- 只保留最近 **3** 个 Release，更早的自动删除（固件包不小）
- 编译失败不会打标签，下一轮定时任务（6 小时后）会自动重试
- GitHub 的定时任务：仓库 **60 天没有提交**会被自动暂停，改一行 README 或手动跑一次即可恢复
- 编译目标是上游 `configs/*.config`，不在这里另造一套，上游改了这里跟着变
- 设备裁剪只影响出哪些 `.itb` 镜像，编进去的软件包仍是上游那份配置
- Tailscale 走 Go 编译，首次构建会多花几分钟；`zoneinfo` 让 rootfs 大约多 1 MB
- Tailscale 本体约 35–40 MB（Go 静态链接），rootfs 偏小时可以把它从
  `configs/custom.config` 注释掉；也可以只留 `tailscale` 去掉 LuCI 页

## 免责声明

本项目只是上游固件的自动构建，**不修改上游代码**。
装好之后怎么用，看 [`docs/firmware.md`](docs/firmware.md)。

PonWrt 是用于研究和开发的开源光猫固件项目。刷写固件或修改 PON 相关配置有风险，
可能导致设备无法启动、数据丢失或 PON 无法注册；请先备份原厂固件与校准/身份数据。
请自行确保操作符合当地法律法规与运营商规定，勿用于未经授权的网络接入或冒用他人设备身份。
因刷写、配置、使用产生的后果由使用者自行承担。

## 许可

[GPL-2.0-only](LICENSE)，与上游 ImmortalWrt / PonWrt 一致。固件与源码版权归上游作者。
