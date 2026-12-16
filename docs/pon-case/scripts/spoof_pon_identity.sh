#!/bin/sh
# 伪装成原厂光猫的 PON 身份（SN + PON MAC）
# 原厂：SN=SCTY6E43AEC8  MAC=5C:FC:6E:43:AE:C8  LOID=7694814172

set -u

echo "########## 修改前 ##########"
echo -n "  SN   : "; zte-ponctl sn
echo -n "  MAC  : "; zte-ponctl mac
echo -n "  LOID : "; zte-ponctl loid
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|IRQ / Recoveries'

echo
echo "########## 写入原厂身份 ##########"
# vendor_id 只取前 4 位，serial_number 用完整 12 位（本固件接受完整写法）
uci set pon.main.vendor_id='SCTY'
uci set pon.main.serial_number='SCTY6E43AEC8'
uci set pon.main.loid='7694814172'
uci commit pon
echo "  uci:"
uci show pon | grep -E 'vendor_id|serial_number|loid' | sed 's/^/    /'

echo
echo "########## 只改 PON 侧 MAC（不动 LAN 口）##########"
# 注意：apply-mac 默认会同时改 lan1..lanN，这里只改 pon 网卡本身
ip link set pon down 2>/dev/null || true
ip link set pon address 5c:fc:6e:43:ae:c8 2>&1 || echo "  (pon mac 设置失败，可能需在 apply 时处理)"
ip link set pon up 2>/dev/null || true
echo -n "  pon 网卡 MAC: "; cat /sys/class/net/pon/address 2>/dev/null

echo
echo "########## 应用 ##########"
zte-ponctl apply --reinit 2>&1
echo "  rc=$?"
sleep 8

echo
echo "########## 应用后 ##########"
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|Active SN|PLOAM / OMCI|IRQ / Recoveries|Optical DDM' | sed 's/^/  /'
dmesg | grep 'Deactivate_ONU-ID' | tail -1 | sed 's/^/  /'

echo
echo "########## 观察 40 秒 ##########"
i=0
while [ $i -lt 8 ]; do
    i=$((i+1))
    sleep 5
    printf '[%02ds] ' $((i*5))
    zte-ponctl status 2>/dev/null | grep -E 'PON Mode|PLOAM / OMCI' | tr '\n' ' ' | sed 's/  */ /g'
    echo
done

echo
echo "########## 最终 ##########"
zte-ponctl status 2>/dev/null | head -11

echo
echo "########## 最近日志 ##########"
dmesg | grep -i 'ZTE PON' | tail -8
