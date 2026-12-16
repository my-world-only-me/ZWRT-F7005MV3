#!/bin/sh
# 只改身份不改模式：xgpon 保持，SN/MAC 伪装成原厂 TEWA-800G-C
# 目的：单变量验证「OLT 是否按 SN 白名单校验」

set -u
SPOOF_SN="SCTY6E43AEC8"
SPOOF_MAC="5c:fc:6e:43:ae:c8"
LOID="7694814172"

echo "################ 修改前 ################"
echo -n "  mode: "; uci get pon.main.mode
echo -n "  SN  : "; zte-ponctl sn
echo -n "  MAC : "; cat /sys/class/net/pon/address 2>/dev/null
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|PLOAM / OMCI|IRQ / Recoveries' | sed 's/^/  /'

echo
echo "################ 设定：xgpon + 伪装身份 ################"
uci set pon.main.mode='xgpon'
uci set pon.main.vendor_id='SCTY'
uci set pon.main.serial_number="$SPOOF_SN"
uci set pon.main.loid="$LOID"
uci commit pon
uci show pon | grep -E 'mode|vendor_id|serial_number|loid' | sed 's/^/  /'

ip link set pon down 2>/dev/null || true
ip link set pon address "$SPOOF_MAC" 2>/dev/null || true
ip link set pon up 2>/dev/null || true
echo -n "  pon MAC -> "; cat /sys/class/net/pon/address 2>/dev/null

echo
echo "################ 应用 ################"
zte-ponctl apply --reinit 2>&1
echo "  rc=$?"
sleep 10

echo
echo "################ 应用后 ################"
zte-ponctl status 2>/dev/null | head -12 | sed 's/^/  /'

echo
echo "################ 观察 100 秒 ################"
i=0; O5=0; MAXOMCI=0
while [ $i -lt 20 ]; do
    i=$((i+1)); sleep 5
    st=$(zte-ponctl status 2>/dev/null)
    m=$(printf '%s' "$st" | grep 'PON Mode' | sed 's/.*-> //')
    om=$(printf '%s' "$st" | grep 'PLOAM / OMCI' | sed 's/.*Cnts *: //')
    printf '[%03ds] %-40s | %s\n' $((i*5)) "$m" "$om"
    case "$m" in *O5*) O5=$((O5+1)) ;; esac
done

echo
echo "################ 结果 ################"
echo "  O5 采样: $O5 / 20"
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|Active SN|Signal|PLOAM|IRQ|Optical DDM|Datapath'

echo
echo "  --- datapath ---"
zte-ponctl datapath 2>/dev/null | head -c 700; echo

echo
echo "  --- Deactivate 最新 ---"
dmesg | grep 'Deactivate_ONU-ID' | tail -2 | sed 's/^/  /'

echo
if [ "$O5" -ge 16 ]; then
    echo "  ✓ 稳定 O5 —— SN 伪装有效，OLT 认这个身份"
    echo
    echo "  --- WAN ---"
    ubus call network.interface.wan status 2>/dev/null | tr ',' '\n' | grep -E '"up"|"address"|"proto"' | head -6 | sed 's/^/  /'
    echo "  --- 连通性 ---"
    ping -c 2 -W 3 223.5.5.5 >/dev/null 2>&1 && echo "  ping OK" || echo "  ping 失败，试 network restart"
else
    echo "  ✗ 仍不稳定 —— OLT 拒绝的原因不只是 SN"
fi
