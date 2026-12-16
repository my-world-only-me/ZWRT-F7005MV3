#!/bin/sh
# 恢复正确的 PON 凭据并应用
echo "=== 修改前 ==="
uci show pon | grep -E 'serial_number|vendor_id|equipment_id|loid'

echo
echo "=== 写入正确凭据 ==="
uci set pon.main.vendor_id='SCTY'
uci set pon.main.serial_number='SCTY6E43AEC8'
uci set pon.main.loid='7694814172'
uci commit pon
echo "  已写入"

echo
echo "=== 修改后 uci ==="
uci show pon | grep -E 'serial_number|vendor_id|loid'

echo
echo "=== 应用到硬件（apply --reinit）==="
zte-ponctl apply --reinit 2>&1
echo "rc=$?"
sleep 5

echo
echo "=== 应用后状态 ==="
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|ONU-ID|PLOAM|Active SN'

echo
echo "=== 观察 30 秒 ==="
i=0
while [ $i -lt 6 ]; do
    i=$((i+1))
    sleep 5
    printf '[%02ds] ' $((i*5))
    zte-ponctl status 2>/dev/null | grep -E 'PLOAM / OMCI' | sed 's/PLOAM \/ OMCI Cnts *: //'
done

echo
echo "=== 最终状态 ==="
zte-ponctl status 2>/dev/null | head -10

echo
echo "=== 日志 ==="
logread 2>/dev/null | grep -iE 'zte-pond|zte PON' | tail -12
