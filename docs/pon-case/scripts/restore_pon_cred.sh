#!/bin/sh
# 恢复 PON 凭据并重注册

echo "=== 修改前 ==="
uci show pon | grep -E 'serial_number|vendor_id|loid'

echo
echo "=== 写入凭据（对齐原厂：SN=ZTEGD27D34FB, vendor=ZTEG）==="
# 原厂 SN 是 ZTEGD27D34FB，拆成 vendor_id=ZTEG + serial=D27D34FB 的写法也常见，
# 但本固件的 serial_number 接受完整 12 位，直接写全更直观。
uci set pon.main.serial_number='ZTEGD27D34FB'
uci set pon.main.vendor_id='ZTEG'
uci set pon.main.loid='7694814172'
uci commit pon
echo "  已写入"

echo
echo "=== 修改后 ==="
uci show pon | grep -E 'serial_number|vendor_id|loid'

echo
echo "=== 应用到硬件 ==="
zte-ponctl apply --reinit 2>&1
echo "rc=$?"
sleep 6

echo
echo "=== 应用后状态 ==="
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|ONU-ID|Active SN|PLOAM|Optical DDM|Datapath'

echo
echo "=== 观察 40 秒 ==="
i=0
while [ $i -lt 8 ]; do
    i=$((i+1))
    sleep 5
    printf '[%02ds] ' $((i*5))
    zte-ponctl status 2>/dev/null | grep -E 'PON Mode|PLOAM / OMCI|Datapath' | tr '\n' ' | '
    echo
done

echo
echo "=== 最终 ==="
zte-ponctl status 2>/dev/null | head -11

echo
echo "=== 日志 ==="
logread 2>/dev/null | grep -i 'zte-pond\|ZTE PON' | tail -12
