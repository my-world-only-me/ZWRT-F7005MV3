# ZWRT-F7005MV3

GitHub Actions 在线编译 [fxfall/ZWRT](https://github.com/fxfall/ZWRT) 的 **ZTE ZXHN F7005MV3** 固件，
并在纯上游代码的基础上额外内置猫饭主题与配套面板。

工作流骨架来自 [NARIO520/zwrt-f7005mv3](https://github.com/NARIO520/zwrt-f7005mv3)，
插件与主题以**源码包**形式从各自上游仓库动态拉取，编译进固件（不是刷完机再 opkg install）。

---

> ## ⚠️ 使用风险：本项目「不定时更新」且「活跃跟随上游」
>
> **这是一个自用构建仓库，不是稳定发行版。** 开始使用前请务必阅读以下内容。
>
> ### 1. 构建时机不定
>
> 本仓库只在作者本人需要时更新和构建，**没有固定发版节奏**，也不承诺任何维护周期。
> 你看到的 Release 可能是几周前的，也可能是当天刚出的。
>
> ### 2. 上游是活跃开发分支，随时可能引入回归
>
> 工作流跟踪 `fxfall/ZWRT` 的 **`next` 分支**（该仓库默认分支，且**仍在活跃开发**）。
> `next` 每天都在合入大量提交——NPU、PON、无线、eBPF 微码等底层改动频繁。
>
> **这不是理论风险，本项目实际踩过坑：**
>
> 2026-12-13 构建的那版固件（`r0-d3e7302`）在真机上表现为
> **PON 卡在 O3 无法注册、`PLOAM tx=0`、OMCI 零交互、反复 Deactivate**——
> 光猫完全无法上网。上游随后用三个提交（`562de7e` / `05062f7` / `55416e4`）
> 才修好 O3 laser TX blackout 与 CPU PLL/SerDes 竞态。
> 也就是说：**上游一次改动，就可能让固件在真机上直接失去拨号能力。**
>
> 类似性质的底层变更还会继续发生。你今天能用的镜像，不代表明天新构建的也能用。
>
> ### 3. 刷机本身有变砖风险
>
> 本仓库**只负责编译**，不对任何机型的刷机安全性作保证。
> 分区布局、U-Boot、光模块校准等一旦写错，可能导致设备无法启动。
> 刷机前请自行确认分区表、备份原厂固件，并自担风险。
>
> ### 4. 建议：自行 Fork 并构建你自己的固件
>
> 强烈建议**不要直接依赖本仓库的 Release 刷机**，而是：
>
> 1. **Fork 本仓库**到你自己账号下
> 2. 按需修改 `.config`（增删插件）、菜单名、上游分支等
> 3. 用你自己的 Actions 构建，产物进你自己的 Releases
>
> 这样做的好处：
>
> - **版本可控**——你能把 `UPSTREAM_REF` 固定到某个验证过的 commit，而不是被动跟随 `next`
> - **改动可追溯**——出问题时你知道自己改了什么
> - **责任明确**——你对自己设备的固件负责
> - **不受本项目更新节奏影响**——作者停更也不影响你
>
> 若要锁定可复现的上游版本，把工作流里
> `UPSTREAM_REF: next` 改成 `UPSTREAM_REF: <commit-sha>`，
> 或把 `git clone --branch "$UPSTREAM_REF"` 改为 `--branch <tag>` 即可。
>
> **总之：本仓库适合作为「怎么搭一套自动构建」的参考起点，不适合当作长期依赖的固件来源。**

---

> **上游分支：`next`**（该仓库的默认分支，受保护）。
> `next` 比 `master` 领先约 58 个提交，包含 ZFP v3.0 微码、3 层 flowtable/NPU 加速、
> zte-core 拆分为 7 个 APK 包、去品牌化 GE 驱动、FTTR/Mesh 预留等。
> 就 F7005MV3 而言 **DTS 与分区布局与 `master` 完全一致**
> （16 MiB `kernel` @ `0x00700000` + 233 MiB `ubi` @ `0x01700000`），
> 所以切换上游分支**不影响刷机布局与已刷入的机器**。

## 分支与版本

只有一个分支 `full`、一个工作流 `build-f7005mv3-full.yml`，产出：

| 分支 | 内容 | Release tag |
|---|---|---|
| `full` | 上游 6 个插件 + 猫饭主题与面板 + WireGuard + WoL 监控 | `zwrt-F7005MV3-full-<日期>-<sha>` |

> 原来的 `main` 分支（不带上游 6 插件的 plus 精简版）已移除，
> 因为实际使用中只用 full 版，维护两套反而不利于保持一致性。

内置的 6 个上游插件（都是上游树内置包，无 feed、无源码改动）：

- `luci-app-zte-iptv` + `zte-iptv-omcproxy` + `zte-iptv-msd` — ZTE IPTV（二层桥 / fw4 组播代理 / MSD Hub）
- `luci-app-prism` — 轻量透明代理 + NPU TUN 直通
- `luci-app-flowproxy` — 流量分流
- `dae` — eBPF 透明代理
- `mcfast` — 组播入口 eBPF 快转
- `luci-app-lumen` — 轻量纯 C 边缘网关（DNS/DDNS/ACME/TLS 反代/中继）

另外内置：

- **WireGuard VPN** — `kmod-wireguard`（内核模块）+ `wireguard-tools`（`wg` 用户态）+ `luci-proto-wireguard`（LuCI 配置页）
- **`luci-app-wolmon`** — 局域网唤醒监控（[my1639963/luci-app-wolmon](https://github.com/my1639963/luci-app-wolmon)），ARP 发现 + ping 实时设备状态

为支持 eBPF 额外启用宿主 LLVM 工具链（`CONFIG_BPF_TOOLCHAIN_HOST`，避免源码编译 LLVM）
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

- **Actions → Build ZWRT F7005MV3 full → Run workflow**（在 `full` 分支）
- 编译成功后自动发布到 **Releases**，tag 见上表；同名 tag 重复构建会覆盖资产。
- `tag` 输入可选：留空自动生成，填了就用你的 tag。
- 修改 `.md` 或工作流文件本身不会触发构建（`paths-ignore`）。

## 产物

同时出现在 **Releases** 和 Actions artifact（保留 30 天）里：

- `*squashfs-sysupgrade.bin` — 网页升级（保留配置刷写）
- `*initramfs.itb` — 内存引导（TTL / TFTP 救砖用）
- `sha256sums`、`*manifest`、`profiles.json`

打包后校验 16 个包（含内核 BTF 与 WireGuard 内核符号）是否真的进了镜像，缺一个就判构建失败。

## 产物与 manifest 预期

`*squashfs-sysupgrade.bin` 约 27 MB（含 6 个上游插件 + BTF + WireGuard + 猫饭套件）。

manifest 应包含（16 个目标包，另含自动带入的中文语言包）：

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

构建日志同时确认：
- 内核 `CONFIG_DEBUG_INFO_BTF=y` 已落地（dae / mcfast 的 eBPF 依赖它）
- 内核 `CONFIG_WIREGUARD` 已启用（`kmod-wireguard` 的前提）

## 实测记录

| 版本 | 上游 | 结果 |
|---|---|---|
| `r0-d3e7302` | `fxfall/ZWRT@d3e7302` | ❌ **PON 卡 O3，无法注册**（上游 PON 回归，已在后续提交修复） |
| `r0-55416e4` | `fxfall/ZWRT@55416e4` | ✅ PON 正常进 O5，PPPoE 拨号成功，双栈在线 |

> 这两条记录正是本 README 顶部风险提示的实证：
> **同一套配置，只因上游 `next` 前进几十个提交，就从「无法上网」变成「完全正常」。**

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
`sn_alloc_en` / `tx_enabled` / `aux_gpon_tx_synced` / `serdes_live` / `0x940cc`
这几个关键标记，缺一即中止构建。

> 注意不要用 `burst_en` 作关键字 —— 该词在补丁里并不存在，会误判成缺失。

## ⚠️ 已知陷阱：切换 `pon.main.mode` 后卡 O3（软件无法恢复）

**不要反复切换 `pon.main.mode`。** 这是本机实测踩到的坑。

### 症状

```
PON Mode    : xgpon -> O3 (Serial_Number)   ← 卡在 O3，deact 疯涨（实测到 359 次）
service_ready : 0   flows : 0
mib_count   : 108（仅固件内置静态表，完整应为 233）
tcont_reg[5943c..59458] : 全部 00000000     ← 硬件层无 T-CONT
MIB 里 gem_ctps / gem_iwtps / mappers / bridge_ports / evtocd 全为空
dmesg 中 PLOAM Assign_Alloc-ID 出现 0 次     ← 正常时应出现 3 次（alloc=1075）
```

### 易误判的假象

此时下列指标**看起来都正常**，会把人引向错误方向：

| 误判方向 | 实际 |
|---|---|
| 光功率不足 | TX 1.7~2.0 dBm、Bias 13~15 mA，**属正常**（issue #116 证实 MV3 正常值 1.5~2.5 dBm） |
| 校准错误 | `calib_status=applied`，GN28L97 + `bob_GN28L96_gpon.bin`（解密头标 `ZTE_XGPON1ASY`，是 XG-PON 校准） |
| `latched_tx=0` 是根因 | **不是**。上游作者澄清：该字段对应 `omci_active_tx_path`，是 OMCI 建立后的**结果标志**，非原因 |
| 增强安全协商失败 | `enh_sec.status=0` 在**正常工作状态下也是 0**，不是判据 |
| OLT 拒绝设备指纹 | 伪装 SN / MAC / 型号（`TEWA-800G-C`）/ 软版本（`V4.1.0`）后**仍失败** |
| LOID 认证失败 | OMCI 抓包 `CTC_LOIDAuth` 响应正确；补 `loid_password='00'` 也无效 |

### 关键差异指标（故障 vs 正常）

| 指标 | 故障时 | 正常时 |
|---|---|---|
| `Assign_Alloc-ID`（dmesg） | **0 次** | **3 次（alloc=1075）** |
| `mib_count` | 108 | **233** |
| `rx_stat`（init 日志） | **`0x1000706`** | **`0x304`** |
| `pll_stat`（init 日志） | `0xc67e`/`0xc77e`/`0xc57e`（不稳定） | **`0xc97d`** |
| `tcont_reg[5943c]` | `00000000` | **`00004033`** |
| `latched_tx` | 0 | 1（伴随现象） |

`rx_stat` 与 `pll_stat` 的差异说明：切到 `gpon` 再切回 `xgpon` 后，
**SerDes 没有干净地恢复 XG-PON 配置**，残留状态导致 OLT 不下发 `Assign_Alloc-ID`。

### 恢复方式：只有重刷或冷启动

以下命令**全部实测无效**，不要再浪费时间：

```
zte-ponctl init xgpon          ✗
zte-ponctl reinit xgpon        ✗
zte-ponctl reregister          ✗
zte-ponctl apply --reinit      ✗
zte-ponctl apply --reinit --require-sn  ✗
zte-ponctl calibrate           ✗
zte-ponctl recalibrate         ✗
/etc/init.d/zte-pond restart   ✗
改 operator_id / omci_tx_mode / omci_ik_mode / enh_sec_psk / loid_password  ✗
```

**唯一有效**：重新刷写固件，或彻底断电冷启动。

恢复后 `mib_count` 从 108 涨到 233，`Assign_Alloc-ID` 出现，`service_ready=1`，业务流出现。

### 实操建议

- `pon.main.mode` 确认线路类型后**只设一次**，不要来回试
- 若已卡 O3 且上述软件命令无效，直接重刷
- 判断是否同类故障，先看 `Bias` 与 `TX 功率`：
  - `Bias=0` / `TX<0` → 激光器不亮（属 issue #278 那类）
  - `Bias>10 mA` / `TX>1 dBm` → 激光器正常，问题在 OMCI / OLT 层

> 完整案例归档（含两次诊断包、28 个排查脚本、逐项排除依据）见
> [`docs/pon-case/PON-CASE-ARCHIVE.md`](docs/pon-case/PON-CASE-ARCHIVE.md)。

## IPv6 PMTU 黑洞修复（`ra_mtu=1480`）

`files/uci-defaults/99-ipv6-ra-mtu` 会在首次启动时把 `dhcp.lan.ra_mtu` 设为 `1480`，
随 `luci-app-wolmon` 包一起安装（挂在该包的 `root/etc/uci-defaults/` 下）。

### 为什么需要

本机 PPPoE 实际 MTU 是 **1492**（以太网 1500 − PPPoE 8）。
但 odhcpd 若没设 `ra_mtu`，会按接口默认 **1500** 组 RA 通告给局域网客户端。

客户端信了 1500，直接发 1500 字节的 IPv6 包。IPv6 规定中间设备**不允许分片**，
只能靠 `ICMPv6 Packet Too Big` 通知发送端降 MTU —— 而本线路实测上游**从不回 PTB**：

```
Icmp6InPktTooBigs = 0
Icmp6OutPktTooBigs = 0
```

于是所有 > 1492 的 IPv6 包被静默丢弃，形成 **PMTU 黑洞**。

### 症状：小包全通，大包全丢

这就是最迷惑的地方 —— `ping6` 小包 0% 丢包，网页也能打开，看起来 IPv6 完全正常，
但一传大文件就废。实测 B 站视频分片：

```
[Dash] Fragment Loaded Error 4105
received=474005  total=1268196  downloadTime=10002   ← 只下到 37% 就 10 秒超时
首帧耗时 25936 ms                                     ← 等 26 秒
```

### 修复后实测边界

修好后从 PC 打 B 站 CDN（`2408:8756:d0fe:400::48`），`-l` 是 ICMP 数据部分，
实际包大小 = `-l + 48`（IPv6 头 40 + ICMPv6 头 8）：

| `-l` | 实际包 | 结果 |
|---|---|---|
| 1440 | 1488 | ✅ OK |
| 1450 | 1498 | ❌ FAIL |

**分界点正好落在 1492**，与 PPPoE MTU 吻合，证实因果。

### 验证方法

```sh
# 光猫侧：确认 ra_mtu 已应用
uci get dhcp.lan.ra_mtu          # 期望 1480

# 客户端侧：确认 RA 下发了新 MTU
netsh interface ipv6 show subinterface
#   期望该接口 MTU = 1480

# 大包连通性（Windows 的 ping -6 不支持 -f，直接看能否收到 Reply）
ping -6 -n 2 -l 1440 2408:8756:d0fe:400::48
```

### 排查时踩过的坑

- **Windows `ping -6` 不支持 `-f`**，加了会直接报
  `The option -f is only supported for IPv4.`，这不是网络故障，
  容易被误读成「大包不通」。
- **ping 成功输出是英文 `Reply from ... time=`**，若按 `TTL=` / `时间=` 匹配会误判为失败。
- 光猫上 `ping6 -M do` 对部分 CDN 也不可靠（对方不响应 ICMP），
  判断 PMTU 应以上面的**尺寸递减法**为准。
