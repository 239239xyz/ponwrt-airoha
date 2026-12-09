# kmod 软件源（内核模块）

固件里的官方 target 源在本机型上是没用的：那里 `airoha` 的 kmod 由官方配置编译，
内核包版本（`6.18.x~<vermagic>-r1`）和我们的固件对不上，`apk add` 必然失败。

所以我们自己编一套：**同一份上游提交、同一套 feeds、同一份 `.vermagic`**，
编出来的 kmod 依赖版本与固件完全一致，可以直接装。

## 组成

| 文件 | 作用 |
|---|---|
| `.github/workflows/kmod-core.yml` | 每 6 小时检查上游；有变化就编内核 + `CONFIG_ALL_KMODS`，过滤白名单后推到 feed 仓库 |
| `scripts/fix-vermagic.sh` | 把 vermagic 从「选了哪些包」改成「内核源码 + 补丁内容」的指纹 |
| `scripts/kmod/select-kmods.sh` | 只保留 `kmods.list` 里的包（自动补依赖闭包），重建并签名索引 |
| `kmods.list` | 白名单，一行一个包名，`#` 注释 |
| `files/etc/apk/keys/kmod-core.pem` | 索引签名公钥（固件内置） |
| `files/etc/uci-defaults/93-kmod-repo` | 首次启动删掉官方 `/targets/` 源 |

## 为什么必须两边都固定 vermagic

OpenWrt 默认按 `.config` 里所有 `=y/=m` 算 md5 当 `kernel` 包版本，
固件和 core 的 `.config` 天然不同，版本号就对不上。
`fix-vermagic.sh` 把 `.vermagic` 换成

```
md5( 内核 tarball hash + target/linux/airoha 与 generic 补丁内容 hash )
```

两份构建都用它，版本号才一致；补丁一变，目录名也跟着变，不会混。

## 签名

- 私钥：仓库 secret `PONWRT_APK_PRIVATE_KEY`（EC P-256）
- 公钥：`files/etc/apk/keys/kmod-core.pem`，随固件下发
- 推送 kmod 仓库用部署密钥，私钥在 secret `CORE_DEPLOY_KEY`
- 构建末尾会做一次「设备视角」验签：`apk --keys-dir … update` 必须输出 `OK: N distinct packages available`，
  否则直接失败，不推送。

## 源地址

固件构建时写入 `/etc/apk/repositories.d/90-kmod.list`：

```
https://239239xyz.github.io/kmod/snapshot/targets/airoha/an7581/<内核版本~vermagic-r1>/packages.adb
```

装包：`apk update && apk add kmod-tun`（白名单见 `kmods.list`；
白名单外的包需要的话加进 `kmods.list` 重跑一次工作流）。
