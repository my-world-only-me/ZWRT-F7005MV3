#!/bin/sh
# 将 F7005MV3 的 PON 身份伪装成原厂光猫
#   原厂: SN=SCTY6E43AEC8  PON-MAC=5C:FC:6E:43:AE:C8  LOID=7694814172
#   本机: SN=ZTEGD27D34FB  PON-MAC=30:40:74:6A:24:51  LOID=7694814172
#
# 只改 PON 网卡 MAC 与 uci 里的 SN，不动 mtd2/parameter tags，
# 因此可完全回滚（重启或重新 apply 即恢复出厂 MAC）。

set -u

ORIG_SN="ZTEGD27D34FB"
ORIG_MAC="30:40:74:6a:24:51"
SPOOF_SN="SCTY6E43AEC8"
SPOOF_MAC="5c:fc:6e:43:ae:c8"

echo "################ 修改前 ################"
echo -n "  zte-ponctl sn : "; zte-ponctl sn
echo -n "  zte-ponctl mac: "; zte-ponctl mac
echo -n "  pon 网卡 MAC  : "; cat /sys/class/net/pon/address 2>/dev/null
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|Active SN|IRQ / Recoveries'

echo
echo "################ 写入伪装身份 ################"
uci set pon.main.vendor_id="SCTY"
uci set pon.main.serial_number="$SPOOF_SN"
uci set pon.main.loid="7694814172"
uci commit pon
echo "  uci 已写入："
uci show pon | grep -E 'vendor_id|serial_number|loid' | sed 's/^/    /'

echo
echo "################ 设置 PON 网卡 MAC ################"
ip link set pon down 2>/dev/null || true
if ip link set pon address "$SPOOF_MAC" 2>&1; then
    echo "  MAC 已设置为 $SPOOF_MAC"
else
    echo "  !! ip link 设置失败，改由 zte-ponctl apply 处理"
fi
ip link set pon up 2>/dev/null || true
echo -n "  pon 网卡 MAC 现为: "; cat /sys/class/net/pon/address 2>/dev/null

echo
echo "################ 应用到 PON 硬件 ################"
zte-ponctl apply --reinit 2>&1
echo "  rc=$?"
sleep 8

echo
echo "################ 应用后状态 ################"
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|Active SN|Signal|PLOAM / OMCI|IRQ / Recoveries|Optical DDM' | sed 's/^/  /'
echo "  --- 最近 Deactivate ---"
dmesg | grep 'Deactivate_ONU-ID' | tail -1 | sed 's/^/  /'

echo
echo "################ 观察 60 秒 ################"
i=0
STABLE=0
while [ $i -lt 12 ]; do
    i=$((i+1))
    sleep 5
    line=$(zte-ponctl status 2>/dev/null | grep -E 'PON Mode')
    printf '[%02ds] %s\n' $((i*5)) "$(printf '%s' "$line" | sed 's/.*xgpon -> //')"
    case "$line" in
        *O5*) STABLE=$((STABLE+1)) ;;
    esac
done

echo
echo "################ 结果 ################"
echo "  O5 采样次数: $STABLE / 12"
zte-ponctl status 2>/dev/null | head -12

if [ "$STABLE" -ge 10 ]; then
    echo
    echo "  ✓ 已稳定在 O5 —— 伪装成功"
    echo "  --- 检查业务流 ---"
    zte-ponctl datapath 2>/dev/null | head -c 600
    echo
    echo "  --- 检查 WAN ---"
    ubus call network.interface.wan status 2>/dev/null | tr ',' '\n' | grep -E '"up"|"address"|proto' | head -6
else
    echo
    echo "  ✗ 仍未稳定在 O5，需继续排查"
fi
