# zwrt-f7005mv3-plus

GitHub Actions 在线编译 [fxfall/ZWRT](https://github.com/fxfall/ZWRT) 的 **ZTE ZXHN F7005MV3** 固件，
并在纯上游代码的基础上额外内置猫饭主题与配套面板。

工作流骨架来自 [NARIO520/zwrt-f7005mv3](https://github.com/NARIO520/zwrt-f7005mv3)，
插件与主题以**源码包**形式从各自上游仓库动态拉取，编译进固件（不是刷完机再 opkg install）。

> **上游分支：`next`**（该仓库的默认分支，受保护）。
> `next` 比 `master` 领先约 58 个提交，包含 ZFP v3.0 微码、3 层 flowtable/NPU 加速、
> zte-core 拆分为 7 个 APK 包、去品牌化 GE 驱动、FTTR/Mesh 预留等。
> 就 F7005MV3 而言 **DTS 与分区布局与 `master` 完全一致**
> （16 MiB `kernel` @ `0x00700000` + 233 MiB `ubi` @ `0x01700000`），
> 所以切换上游分支**不影响刷机布局与已刷入的机器**。

## 两个分支，两个版本

| 分支 | 工作流 | 内容 | Release tag |
|---|---|---|---|
| `main` | `build-f7005mv3-plus.yml` | 上游默认配置 + 猫饭主题与面板 | `zwrt-F7005MV3-plus-<日期>-<sha>` |
| `full` | `build-f7005mv3-full.yml` | 上游 **full** 的 6 个插件 + 猫饭主题与面板 + WireGuard + WoL 监控 | `zwrt-F7005MV3-full-<日期>-<sha>` |

两个工作流的 `push` 触发**按分支隔离**（plus 只听 `main`，full 只听 `full`），
所以往哪个分支推代码，就只出哪个版本的镜像，互不覆盖。

full 版比 plus 版多出来的 6 个插件（都是上游树内置包，无 feed、无源码改动）：

- `luci-app-zte-iptv` + `zte-iptv-omcproxy` + `zte-iptv-msd` — ZTE IPTV（二层桥 / fw4 组播代理 / MSD Hub）
- `luci-app-prism` — 轻量透明代理 + NPU TUN 直通
- `luci-app-flowproxy` — 流量分流
- `dae` — eBPF 透明代理
- `mcfast` — 组播入口 eBPF 快转
- `luci-app-lumen` — 轻量纯 C 边缘网关（DNS/DDNS/ACME/TLS 反代/中继）

full 版另外内置：

- **WireGuard VPN** — `kmod-wireguard`（内核模块）+ `wireguard-tools`（`wg` 用户态）+ `luci-proto-wireguard`（LuCI 配置页）
- **`luci-app-wolmon`** — 局域网唤醒监控（[my1639963/luci-app-wolmon](https://github.com/my1639963/luci-app-wolmon)），ARP 发现 + ping 实时设备状态

full 版为支持 eBPF 额外启用宿主 LLVM 工具链（`CONFIG_BPF_TOOLCHAIN_HOST`，避免源码编译 LLVM）
与内核 `CONFIG_DEBUG_INFO_BTF`；编译后会校验 manifest 里 16 个包全部进镜像、内核 BTF 已落地，缺一即失败。


## 机型信息

| 项 | 值 |
|---|---|
| Target | `zte / zx279133` |
| Profile | `DEVICE_zte_f7005mv3` |
| SoC | ZX279133（双核 A53）/ 512 MiB |
| 网口 | 10G XG-PON / 10G-EPON 光口 + 1× 2.5G + 3× 1G |
| 闪存 | 256 MiB SPI-NAND：16 MiB kernel + 233 MiB 共享动态 UBI |
| 架构 | `aarch64_cortex-a53` |

## 内置内容

| 包 | 来源 | 说明 |
|---|---|---|
| `luci-theme-maofan` | [huladabang/luci-theme-maofan](https://github.com/huladabang/luci-theme-maofan) | 猫点饭主题（含登录页 / 移动端适配） |
| `luci-app-maofan` | 同上仓库 | 猫饭首页仪表盘，注册 `admin/dashboard` → `maofan/overview` |
| `maofan-data` | 同上仓库 | ucode 后端 + `maofan-collector` 服务；**`luci-app-maofan` 的硬依赖** |
| `maofan-stun` | 同上仓库 | C 实现的 RFC 5780 NAT 类型探测 |
| `luci-mod-dashboard` | 上游 luci feed | 首页节点兜底 |
| `kmod-wireguard` | 上游内核包 | WireGuard 内核模块，由 `CONFIG_WIREGUARD` 生成 |
| `wireguard-tools` | 上游树 | `wg` 用户态工具 + netifd 协议脚本（**依赖 `kmod-wireguard`**） |
| `luci-proto-wireguard` | 上游 luci feed | WireGuard 的 LuCI 接口配置页 |
| `luci-app-wolmon` | [my1639963/luci-app-wolmon](https://github.com/my1639963/luci-app-wolmon) | WoL 监控面板（ARP 发现 + ping 实时状态） |

> **WireGuard 三者缺一不可**：`kmod-wireguard` 提供内核模块，`wireguard-tools` 提供 `wg` 命令，
> `luci-proto-wireguard` 提供 LuCI 配置页。`wireguard-tools` 的 `DEPENDS` 里写死了
> `+kmod-wireguard`，所以选中它时内核符号会自动打开——**不需要手工写 `CONFIG_KERNEL_WIREGUARD=y`**。
> 构建后会额外检查内核 `.config` 里的 `CONFIG_WIREGUARD`，未生效会打 warning。
>
> **`luci-app-wolmon` 需要改一处 Makefile**：上游仓库的包在 `src/luci-app-wolmon` 子目录（不是仓库根），
> 且 Makefile 写的是 `include ../../luci.mk`——这个相对路径是按 luci feed 内的目录深度推的，
> 挪到 `package/zthird/` 下会失效。工作流会把它改写为 `$(TOPDIR)/feeds/luci/luci.mk`（已确认该文件存在），
> 并回读校验；改写失败直接中止构建，避免白跑一小时。

> **四个 maofan 包必须同版本一起装。** `luci-app-maofan` 的 Makefile 写死了
> `DEPENDS:=+luci-base +maofan-data`，首页所有 rpcd 方法（`snapshot` / `connections` /
> `nat_start` / `static_ip_*` / `settings_save` …）都由 `maofan-data` 实现；只装 app 不装 data
> 会从 404 变成一片空白或一直转圈。
>
> `maofan-stun` 不是硬依赖，但强烈建议装：`stun.uc` 优先调用 `/usr/libexec/maofan-stun`
> 这个 C 二进制；否则退回纯 ucode 实现，那需要 `ucode-mod-socket`（本仓库也一并选中）。
>
> `luci-mod-dashboard` 与 `luci-app-maofan` 都注册 `admin/dashboard`。猫饭的菜单文件是
> `zzz-luci-app-maofan.json`，后缀 `zzz-` 让它在 `luci-mod-dashboard.json` 之后加载并取胜，
> 所以首页是猫饭面板；官方模块留作兜底，万一猫饭的 menu.d 加载失败也不会退回 404。

## 与上游的关系

- **固件源码零改动**：克隆 `fxfall/ZWRT` 后用 `git diff --quiet` + `git status --untracked-files=no`
  双重校验工作树，只用 `.config` 选机型。
- 三方包在构建时从各自仓库 `git clone --depth 1` 拉取，落到 `ZWRT/package/zthird/` 这个**新建的未跟踪目录**，
  因此上面的“零改动”校验依然成立（校验只针对已跟踪文件）。
- **唯一的上游适配**：`feeds.conf.default` 里 `fxfall/luci` 是 pin 到某个 commit 的。
  工作流先探测这个 pin 能不能取到（用 `git fetch --depth 1`，与 feeds 取包方式一致）：
  取得到就**原样保留**，保证构建可复现；只有取不到时（历史上 `master` 的 `960e733f`
  就被 force-push 抹掉过，`feeds update` 会报 `upload-pack: not our ref`）才回退到
  `fxfall/luci` 的 `master`/`main` HEAD。这一步只改构建配置里的版本指向，不动任何源码；
  改写后还会回读校验，失败即中止。
- **三方包内的一处路径修正**：`luci-app-wolmon` 的 Makefile 用 `include ../../luci.mk`，
  这个相对路径假定包位于 luci feed 内。落到 `package/zthird/` 后工作流把它改写为
  `$(TOPDIR)/feeds/luci/luci.mk`，改完回读校验，失败即中止。这属于**构建期路径适配**，
  同样不涉及上游源码。

## 触发方式

- 在 `main` 分支：**Actions → Build ZWRT F7005MV3 plus → Run workflow**
- 在 `full` 分支：**Actions → Build ZWRT F7005MV3 full → Run workflow**
- 编译成功后自动发布到 **Releases**，tag 见上面的分支表；同名 tag 重复构建会覆盖资产。
- `tag` 输入可选：留空自动生成，填了就用你的 tag。
- 修改 `.md` 或工作流文件本身不会触发构建（`paths-ignore`）。

## 产物

同时出现在 **Releases** 和 Actions artifact（保留 30 天）里：

- `*squashfs-sysupgrade.bin` — 网页升级（保留配置刷写）
- `*initramfs.itb` — 内存引导（TTL / TFTP 救砖用）
- `sha256sums`、`*manifest`、`profiles.json`

plus 版打包后校验 6 个包、full 版校验 16 个包（含内核 BTF 与 WireGuard 内核符号）是否真的进了镜像，缺一个就判构建失败。

## 已验证

| run | 分支 | 上游 | 结果 | 耗时 |
|---|---|---|---|---|
| [#1](https://github.com/my-world-only-me/zwrt-f7005mv3-plus/actions/runs/48527962181) | `main` | `fxfall/ZWRT@45e64f2` | ✅ 全绿，已发 Release | 1h28m |
| [#3](https://github.com/my-world-only-me/zwrt-f7005mv3-plus/actions/runs/48548600519) | `main` | `fxfall/ZWRT@f85cb71` | ✅ 全绿，已发 Release | 50m |
| [#1](https://github.com/my-world-only-me/zwrt-f7005mv3-plus/actions/runs/48560040812) | `full` | `fxfall/ZWRT@7e5ef9d` | ✅ 全绿，已发 Release | 1h41m |

> 上表是**移除 7Dollar / OxiDNS、集成猫饭面板、加入 WireGuard 与 WoL 之前**的历史记录。
> 这次改动后需重新构建才会产出修正版镜像。

plus 版产物 `*squashfs-sysupgrade.bin` 约 15 MB，full 版约 27 MB（多 6 个插件 + BTF）。
plus 版 manifest 应包含（`luci-mod-dashboard` 用 feed 日期版本，形如 `25.***.***~<sha>`）：

```
luci-theme-maofan - 1.3.0-r1
luci-app-maofan - 1.3.0-r1
maofan-data - 1.3.0-r1
maofan-stun - 1.3.0-r1
luci-mod-dashboard - <日期型版本>
```

full 版 manifest 应包含（16 个目标包，另含自动带入的中文语言包）：

```
luci-app-zte-iptv - 2.0.0-r10      zte-iptv-omcproxy - 1.0.0-r2
zte-iptv-msd - 1.0.0-r3            luci-app-prism - 2.0.0-r12
luci-app-flowproxy - 1.0.3-r15     dae - 2.1.1-r2
mcfast - 1                         luci-app-lumen - 1.2.1-r4
luci-theme-maofan - 1.3.0-r1       luci-app-maofan - 1.3.0-r1
maofan-data - 1.3.0-r1             maofan-stun - 1.3.0-r1
luci-mod-dashboard - <日期型版本>
kmod-wireguard - <内核版本>        wireguard-tools - 1.0.20260223-r1
luci-proto-wireguard - <日期型版本>  luci-app-wolmon - <版本>
```

> **不要加 `kmod-tun`**：本树内核把 `CONFIG_TUN` 编成了 `=y`（内置），没有独立的
> `kmod-tun` 包，写进 `.config` 会被 Kconfig 静默丢弃，导致符号校验失败。
> WireGuard 自身也不依赖 TUN 设备。

full 版构建日志同时确认：
- 内核 `CONFIG_DEBUG_INFO_BTF=y` 已落地（dae / mcfast 的 eBPF 依赖它）
- 内核 `CONFIG_WIREGUARD` 已启用（`kmod-wireguard` 的前提）

## 刷机红线

TTL 刷机教程与分区说明见上游 [`docs/README.md`](https://github.com/fxfall/ZWRT/blob/next/docs/README.md)。
本仓库只负责编译，**不保证**任何机型的刷机安全性。

## 编译加速（ccache）

工作流按上游 [issue #269](https://github.com/fxfall/ZWRT/issues/269) 的建议启用了 **ccache + dl 双缓存**：

| 缓存 | 作用 |
|---|---|
| `ZWRT/dl` | 源码压缩包，省下载 |
| `ZWRT/.ccache` | 编译出的目标文件，**省编译时间（大头）** |

上游给的四条避坑要点都已落实：

1. **`CONFIG_DEVEL=y` 与 `CONFIG_CCACHE=y` 必须同时写** —— `CCACHE` 挂在 `if DEVEL` 下，
   漏写 `DEVEL` 会被 `make defconfig` 静默清掉。两个符号都进了 `for sym` 校验。
2. **`CCACHE_COMPILERCHECK=content`** —— GitHub runner 每次重建 toolchain，`gcc` 的 mtime
   都不同；沿用默认 `mtime` 校验会让缓存**全部失效**。
3. **`key` 末尾带 `run_id` + `restore-keys`** —— key 写死的话命中后不会回写，
   缓存永远停在第一次的状态。
4. **`CCACHE_MAXSIZE=4G`** —— GitHub 每仓库缓存总额 10 GB，不限制会互相挤掉。

> **首次编译仍需 45–90 分钟**（要生成完整缓存），从第二次起通常降到 **15–25 分钟**。
> 构建日志末尾的 `ccache -s` 会打印命中率，可据此确认缓存是否生效。

## 注意

- runner 用 `ubuntu-24.04`（对齐上游教程），依赖清单也按上游版本补齐了
  `cmake` / `ninja-build` / `squashfs-tools` / `python3-pyelftools` 等；
  `python3-distutils` 在 24.04 已移除，不再列出。
- **首次**编译约 45–90 分钟；启用 ccache 后**第二次起** 15–25 分钟。`timeout-minutes: 355`。
- 构建前会校验 PON 关键补丁是否在上游树里（见下节），缺失直接中止。
- 第三方包按上游 `main` 分支每次构建时实时拉取，上游更新会自动跟进；要固定版本就把工作流里
  `git clone --depth 1 --branch main` 换成具体 tag，或改用 `^<commit>` 写法。
- 本仓库不保存任何账号密码，只用 GitHub 自带的 `GITHUB_TOKEN`，属于纯公开构建配置。

## PON 关键补丁校验

2026-12-13 那版固件（`r0-d3e7302`）在本机 F7005MV3 上出现过：**PON 卡在 O3、`PLOAM tx=0`
（上行完全发不出去）、OMCI 零交互、反复 `Deactivate_ONU-ID`**。上游随后修了三处：

| 提交 | 内容 |
|---|---|
| `562de7e` | `zte-pon: fix single-BoB XG-PON O3 laser TX blackout` (#215) |
| `05062f7` | `zte-pon: add idempotent GPON O3 TX/SN-alloc self-heal guard` (#229) |
| `55416e4` | `zte: clk, pon: serialize CPU PLL/A53 mux with PON SerDes reconfig` (#266) |

刷入含这些修复的固件后同日恢复 O5 正常运行。为防将来 pin 到旧提交又编出卡 O3 的固件，
工作流加了 `Verify PON critical patches present` 步骤，检查
`738-net-zx279133-gpon-dual-bob-and-omci-crc.patch` 里是否存在
`sn_alloc_en` / `serdes_live` / `burst_en` / `txp-gpios` 这几个关键标记，缺一即中止构建。
