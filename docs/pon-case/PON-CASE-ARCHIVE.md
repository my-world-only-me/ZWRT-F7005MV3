# F7005MV3 PON 卡 O3 故障案例归档

> 归档日期：2026-12-17
> 设备：ZTE ZXHN F7005MV3 (HW V3.0)，SoC ZX279133，BOSA GN28L97
> 固件：ZWRT 25.12-SNAPSHOT，Linux 7.3.9
> 线路：中国联通 XG-PON，OLT 厂商 HWTC（华为）

---

## 一、结论摘要

**故障已恢复**（重刷固件）。但根因未完全定位，现有证据指向：

> 切换 `pon.main.mode`（`xgpon` → `gpon` → `xgpon`）后，SerDes 未能干净地恢复 XG-PON 配置，
> 残留状态导致 OLT 不下发 `Assign_Alloc-ID`，OMCI 永远到不了 MIB Upload 阶段。

**只有重刷固件（或彻底冷启动）能恢复。** 所有软件层命令实测无效。

---

## 二、故障现象

```
PON Mode / State   : xgpon -> O3 (Serial_Number)
Signal / SerDes    : LOS=0 OPSD=0 PLL=1 CDR=1 SYNC=1     ← 下行同步正常
ONU-ID / EqD       : 1023 (0x3ff) / 0                   ← 从未分配
PLOAM / OMCI Cnts  : PLOAM rx=3778 tx=349 | OMCI rx=685 tx=799
IRQ / Recoveries   : deact=359                           ← 反复掉线数百次
Optical DDM        : RX=-21.87 dBm TX=1.98 dBm Bias=14.52 mA Temp=57.67 C
Datapath           : service_ready=0 flows=0
```

### 关键：看似正常但实际失败的指标

| 指标 | 值 | 看似 |
|---|---|---|
| TX 光功率 | 1.98 dBm | ✅ 正常（MV3 正常范围 1.5~2.5，见 issue #116） |
| Bias 电流 | 14.52 mA | ✅ 正常（对比 issue #278 的 0.00 mA） |
| PLOAM tx | 349 | ✅ 在发 |
| OMCI rx/tx | 685/799 | ✅ 有交互 |
| `calib_status` | applied | ✅ 校准已应用 |
| `mic_ok` | 0/1 跳动 | ⚠️ 部分通过 |

---

## 三、决定性差异（故障 vs 正常）

| 项目 | 故障时 | 正常时 | 判读 |
|---|---|---|---|
| **`Assign_Alloc-ID`** | **0 次** | **3 次（alloc=1075 slot=1）** | ★ 核心差异 |
| **`mib_count`** | **108** | **233** | OLT 未下发 125 条 MIB |
| **`rx_stat`** | **`0x1000706`** | **`0x304`** | ★ SerDes 残留状态 |
| **`pll_stat`** | `0xc67e`/`0xc77e`/`0xc57e` | `0xc97d` | ★ PLL 锁定状态不同 |
| `tcont_reg[5943c]` | `00000000` | `00004033` | 硬件无 T-CONT |
| `tconts[0].alloc_id` | 65535（无效） | 1075 | |
| `gem_ctps` | `[]` | 6 个 | |
| `gem_iwtps` | `[]` | 5 个 | |
| `mappers` | `[]` | 5 个 | |
| `bridge_ports` | `[]` | 11 个（含 ME84 VLAN 过滤） | |
| `evtocd` | `[]` | 5 组完整规则 | |
| `service_ready` | 0 | 1 | |
| `flows` | 0 | 5 | |
| `latched_tx` | 0 | 1 | **伴随现象，非根因**（作者澄清） |
| `channel_available` | false | true | |
| `backend_state` | waiting_o5 | ready | |
| `auth` | unreported | authenticated | |

### 关于 `latched_tx` 的重要澄清

上游作者在 issue #278 的回复中明确说明：

> **`latched_tx=0` 不是 SerDes TX 锁存状态**：该字段对应 `omci_active_tx_path`，
> **仅在进入 O5 并收到 OMCI 流后才置位**。

即：`latched_tx` 是 OMCI 通道建立后的**结果标志**，不是原因。故障时它为 0 只是"OMCI 没建立"的体现。

---

## 四、已排除的原因（附排除依据）

| 假设 | 排除依据 |
|---|---|
| **光功率不足** | TX 1.98 dBm、Bias 14.52 mA 属正常；原厂 TEWA-800G-C 在 RX -24.1 dBm 下能稳定工作，本机 RX -21.87 更优 |
| **BOSA 校准错误** | `bob_GN28L96_gpon.bin` 解密后头标为 `ZTE_XGPON1ASY`，是 XG-PON 校准（issue #116 证实）；`calib_status=applied` |
| **mtd2 数据损坏** | 设备 mtd2 与两份备份逐字节相同（`0x160000` 区域 `85 19 02 e0 44 00 00 00 1d fb f7 98...`） |
| **公开备份缺 XG-PON 校准** | `D:\F7005MV3.7z` 全部 6 个小分区扫描，只有 GPON 校准引用，但其 mtd2 只有 172 字节启动标志（分区错位），与校准无关 |
| **增强安全协商失败** | `enh_sec.status=0` 在**正常工作状态下也是 0**，不是判据 |
| **OLT 拒绝设备指纹** | 伪装 SN `SCTY6E43AEC8` + MAC `5c:fc:6e:43:ae:c8` + 型号 `TEWA-800G-C` + 软版本 `V4.1.0` 后**仍失败** |
| **LOID 认证失败** | OMCI 抓包 `CTC_LOIDAuth` 响应正确；补 `loid_password='00'`（对齐原厂 `backupsettings.conf`）也无效 |
| **SN 白名单** | 伪装后无效，见上 |
| **模式选错** | `mode=gpon` 更糟（`SYNC=0`，停 O1）；`xgpon` 是对的 |
| **`disable_tx` 门控** | `/sys/module/npu_pon/parameters/disable_tx = N`，激光器正常发光 |
| **`operator_id`** | 空 / CTC / CUCC 三种值表现一致 |
| **`omci_tx_mode`** | 0 / 1 / 5 三种值表现一致 |
| **`omci_ik_mode`** | 0 / 1 两种值表现一致 |
| **`enh_sec_psk`** | `sn_sn` / `zero` 两种合法值表现一致 |

---

## 五、无效的恢复命令（实测）

```
zte-ponctl init xgpon                                    ✗
zte-ponctl reinit xgpon                                  ✗
zte-ponctl reregister                                    ✗
zte-ponctl apply --reinit                                ✗
zte-ponctl apply --reinit --require-sn                   ✗
zte-ponctl calibrate                                     ✗
zte-ponctl recalibrate                                   ✗
/etc/init.d/zte-pond restart                             ✗
```

**唯一有效：重刷固件 / 彻底断电冷启动。**

---

## 六、故障过程时间线

```
12-16 早上    正常上网，PON O5，deact=13，RX=-20.32 dBm
              ↓
12-16 晚      排查时切换 pon.main.mode: xgpon → gpon
              此时 mode=gpon，SYNC=0，停在 O1
              ↓
切回 xgpon    O3 卡死，latched_tx=0，deact 开始暴涨
              ↓
12-16 22:00   尝试 7 种软件命令 + 改 5 类参数，全部无效，deact 到 359
              ↓
12-17 00:xx   重刷固件
              ↓
12-17 00:52   恢复：O5，deact=0，service_ready=1，flows=5，PPPoE up
```

**触发操作：切换 `pon.main.mode`。**

---

## 七、与 issue #278 的关系

**症状部分重叠，但根因不同。**

| 项目 | issue #278 | 本案例 |
|---|---|---|
| SoC | **ZX279132** | **ZX279133** |
| BOSA | GN28L95 | GN28L97 |
| SerDes 序列 | `zx279132-an1` | `oem-xgpon` |
| 卡在 | O3 | O3（但曾进 O5 再被踢） |
| **Bias** | **0.00 mA（激光器不亮）** | 14.52 mA（正常） |
| **TX 功率** | **-8.16 dBm（关断态）** | 1.98 dBm（正常） |
| **PLOAM tx** | **0（一条都发不出）** | 349 |
| `disable_tx` | 1（首启误判） | N（正常） |
| 认证方式 | password | LOID |
| OLT | 移动 | 联通（HWTC） |
| 软件命令能否恢复 | 否 | 否 |
| 重刷能否恢复 | 未验证 | **已验证有效** |

### 作者对 #278 的关键澄清（本案例同样适用）

1. 首启 `disable_tx=1` 是**有意的安全门**，`/etc/config/pon` 未配置前禁止上行发光
2. `npu_pon` **全部开源**，位于 `target/linux/zte/patches-7.3/{420,737,738}`；`zx279133-npu.bin` 仅含 PPU 微码，不含 PON 驱动
3. **`latched_tx=0` 不是 SerDes TX 锁存状态**，对应 `omci_active_tx_path`，仅进入 O5 且收到 OMCI 流后置位
4. `738-net-zx279133-gpon-dual-bob-and-omci-crc.patch:1024` 有 ZX279132 特殊分支：
   ```c
   if (!pon->is_zx279132 || zx279133_pon_mode_is_epon(mode))
       zx279133_pon_serdes_unlock(pon);
   ```
   ZX279132 在 XG-PON 下跳过 `serdes_unlock()`。**ZX279133 不受影响。**

---

## 八、未解之谜 / 后续可查方向

1. **切 mode 后 SerDes 为何无法恢复？**
   - `rx_stat` 从 `0x304` 变成 `0x1000706`，多出哪些位待查
   - `pll_stat` 从 `0xc97d` 变成 `0xc67e`/`0xc77e`/`0xc57e` 且不稳定
   - 触发点可能在 `zx279133_pon_serdes_apply()` 的模式切换路径

2. **OLT 为何不下发 `Assign_Alloc-ID`？**
   - OMCI 侧：OLT 读完 ONU-G/LOIDAuth/ONU2-G/SoftwareImage 后从第一条重来，永不推进
   - 可能是 OLT 检测到某种链路质量指标不达标，但 DDM 数据显示正常

3. **`latched native mcode_intel IDM OMCI TX path` 日志在两种状态下都出现**，说明 IDM TX 路径已切换，但故障时不产生后续交互

---

## 九、归档文件

本目录下的文件：

| 文件 | 说明 |
|---|---|
| `diag-broken-20261216-224824.tar.gz` | 故障时完整诊断包（11 个文件） |
| `diag-ok-20261217-005206.tar.gz` | 恢复正常后完整诊断包 |
| `scripts/` | 本次排查使用的 28 个脚本 |
| `PON-CASE-ARCHIVE.md` | 本文档 |

诊断包解开后内含：`01-summary.txt`、`02-hw-regs.txt`、`03-status.json`、`04-omci-ring.txt`、
`05-omci-ring.json`、`05b-omci-mib.json`、`06-pond-events.json`、`07-uci-pon.txt`、
`09-uci-network.txt`、`10-dmesg-pon.txt`、`11-logread-pon.txt`。

### scripts 目录说明

| 脚本 | 用途 |
|---|---|
| `snapshot_pon_ok.sh` | ★ 采集完整正常状态快照（本文档对比数据的来源） |
| `check_mib_sync.sh` | ★ 查 OMCI MIB 与 `Assign_Alloc-ID` |
| `check_disable_tx.sh` | 查 `disable_tx` 门控与 `latched_tx` |
| `check_calib_files.sh` / `deep_calib_probe.sh` | 查 mtd2 校准文件 |
| `verify_calib_header.sh` | 查校准 blob 头标（`ZTE_XGPON1ASY`） |
| `check_pon_modes.sh` | 查支持的 PON 模式 |
| `check_pon_tools_ver.sh` | 查 zte-pon-tools 版本（确认是否含 GN28L97 修复） |
| `diag_pon_state.sh` | 通用 PON 状态诊断 |
| `try_operator_id.sh` / `try_omci_mode.sh` / `try_disable_enhsec.sh` / `try_psk_zero.sh` / `try_loid_password.sh` | 逐个试配置项（**均已验证无效**，留作记录） |
| `gpon_mode_fix.sh` | 切 GPON + 伪装身份（**危险，会导致 SerDes 状态残留**） |
| `spoof_*.sh` | SN/MAC 伪装变体（**已验证无效**） |
| `pon_reinit.sh` / `pon_reregister.sh` / `pon_cred.sh` / `pon_restore_cred.sh` | 早期重注册脚本 |
| `ftp_list_ont.py` / `ftp_browse_ont.py` | 原厂光猫 FTP 浏览（端口 1 或 21，账号 `main`/`main`） |
| `pmtu_probe.sh` / `pmtu_measure.py` | MTU 探测（与本故障无关，顺手归档） |

> ⚠️ `gpon_mode_fix.sh` 与本目录下多个 `try_*.sh` 是**导致本次故障的操作**。
> 保留它们是为了记录"什么试过、为什么不work"，**不要在新环境中直接执行**。

---

## 十、实操建议（写给未来的自己）

1. **`pon.main.mode` 确认线路类型后只设一次**，不要来回试
2. 若卡 O3 且软件命令无效，**直接重刷**，不要浪费几小时试参数
3. 排查 PON 问题优先看这四个指标，比 `latched_tx` 更有诊断价值：
   - **`Assign_Alloc-ID` 是否出现**（dmesg）
   - **`mib_count`**（108 = 空，233 = 完整）
   - **`tcont_reg[5943c]`**（全 0 = 无 T-CONT）
   - **`rx_stat` / `pll_stat`**（SerDes 状态）
4. 判断"是否同一故障"时，先看 `Bias` 和 `TX 功率`：
   - `Bias=0` / `TX<0` → 激光器不亮，属 issue #278 那类
   - `Bias>10mA` / `TX>1` → 激光器正常，是 OMCI/OLT 层问题
