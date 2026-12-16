#!/bin/sh
# ============================================================
# F7005MV3：切换为 GPON 模式 + 伪装原厂身份
#
# 依据：
#  1. 原厂 TEWA-800G-C 显示线路协议为 GPON（运营商实际配置）
#  2. F7005MV3 光模块校准文件是 bob_GN28L96_gpon.bin，
#     calib_requested_mode=gpon —— 硬件按 GPON 校准
#  3. OLT 已更换为华为(HWTC)，当前 xgpon 模式下 OMCI 必然失败
#  4. TX 仅 1.7 dBm（标准 +2~+5），符合模式不匹配特征
#
# 原厂身份：SN=SCTY6E43AEC8  PON-MAC=5C:FC:6E:43:AE:C8  LOID=7694814172
# 用法：sh gpon_mode_fix.sh [restore]
# ============================================================

set -u

SPOOF_SN="SCTY6E43AEC8"
SPOOF_MAC="5c:fc:6e:43:ae:c8"
LOID="7694814172"
ORIG_SN="ZTEGD27D34FB"

ACTION="${1:-apply}"

echo "################ 当前状态 ################"
echo -n "  mode   : "; uci get pon.main.mode 2>/dev/null
echo -n "  SN     : "; zte-ponctl sn 2>/dev/null
echo -n "  pon MAC: "; cat /sys/class/net/pon/address 2>/dev/null
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|Signal|PLOAM / OMCI|IRQ / Recoveries|Optical DDM' | sed 's/^/  /'

if [ "$ACTION" = "restore" ]; then
    echo
    echo "################ 回滚到出厂身份 ################"
    uci set pon.main.mode='xgpon'
    uci set pon.main.vendor_id='ZTEG'
    uci set pon.main.serial_number="$ORIG_SN"
    uci commit pon
    ip link set pon down 2>/dev/null || true
    ip link set pon address 30:40:74:6a:24:51 2>/dev/null || true
    ip link set pon up 2>/dev/null || true
    zte-ponctl apply --reinit >/dev/null 2>&1
    sleep 6
    zte-ponctl status 2>/dev/null | grep -E 'PON Mode|Active SN' | sed 's/^/  /'
    echo "  已回滚"
    exit 0
fi

echo
echo "################ 1. 切换为 GPON 模式 ################"
uci set pon.main.mode='gpon'
echo "  mode: xgpon -> gpon"

echo
echo "################ 2. 伪装原厂身份 ################"
uci set pon.main.vendor_id='SCTY'
uci set pon.main.serial_number="$SPOOF_SN"
uci set pon.main.loid="$LOID"
uci commit pon
uci show pon | grep -E 'mode|vendor_id|serial_number|loid' | sed 's/^/    /'

echo
echo "################ 3. PON 网卡 MAC ################"
ip link set pon down 2>/dev/null || true
ip link set pon address "$SPOOF_MAC" 2>&1 && echo "  -> $SPOOF_MAC" || echo "  设置失败（不致命）"
ip link set pon up 2>/dev/null || true
echo -n "  pon MAC: "; cat /sys/class/net/pon/address 2>/dev/null

echo
echo "################ 4. 应用为 GPON ################"
zte-ponctl apply --reinit 2>&1
echo "  rc=$?"
sleep 12

echo
echo "################ 5. 应用后状态 ################"
zte-ponctl status 2>/dev/null | head -13 | sed 's/^/  /'

echo
echo "################ 6. 观察 90 秒 ################"
i=0; O5=0
while [ $i -lt 18 ]; do
    i=$((i+1)); sleep 5
    m=$(zte-ponctl status 2>/dev/null | grep 'PON Mode' | sed 's/.*-> //')
    printf '[%02ds] %s\n' $((i*5)) "$m"
    case "$m" in *O5*) O5=$((O5+1)) ;; esac
done

echo
echo "################ 7. 结果 ################"
echo "  O5 采样: $O5 / 18"
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|Active SN|Signal|PLOAM|IRQ|Optical DDM|Datapath'

echo
echo "  --- datapath ---"
zte-ponctl datapath 2>/dev/null | head -c 700; echo

echo
echo "  --- 内核日志 ---"
dmesg | grep -i 'ZTE PON' | tail -10 | sed 's/^/  /'

echo
if [ "$O5" -ge 15 ]; then
    echo "  ✓✓ 稳定在 O5 —— GPON 模式切换成功"
    echo
    echo "  --- WAN 状态 ---"
    ubus call network.interface.wan status 2>/dev/null | tr ',' '\n' | grep -E '"up"|"address"|"proto"' | head -6 | sed 's/^/  /'
    echo
    echo "  --- 网络连通性 ---"
    ping -c 2 -W 3 223.5.5.5 >/dev/null 2>&1 && echo "  ping 223.5.5.5: OK" || echo "  ping: 失败（可能需重启 WAN）"
else
    echo "  ✗ 仍未稳定，尝试 /etc/init.d/network restart 后再观察"
fi
