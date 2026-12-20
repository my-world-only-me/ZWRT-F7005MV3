# 故障记录归档（已从根 README 移出）

> 本文件收纳历史上遇到的具体故障与排查过程。
> 根 README 只保留项目结构、构建方式等长期有效的说明，
> 故障类内容一律放这里，不再写回根 README。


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
