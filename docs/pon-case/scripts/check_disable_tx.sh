#!/bin/sh
# 检查 disable_tx 与 latched_tx（issue #278 的两个关键点）

echo "=== 1. disable_tx 参数（issue #278 第一层根因）==="
for p in /sys/module/npu_pon/parameters/disable_tx /sys/module/npu/parameters/disable_tx; do
    if [ -e "$p" ]; then
        printf '  %s = ' "$p"
        cat "$p" 2>/dev/null
        ls -l "$p" | awk '{print "    权限:", $1}'
    fi
done

echo
echo "=== 2. preinit 光口门控脚本 ==="
if [ -f /lib/preinit/85_zte_pon_optical_gate ]; then
    echo "  存在，内容关键部分："
    grep -nE 'is_on|disable_tx|config/pon' /lib/preinit/85_zte_pon_optical_gate | head -12 | sed 's/^/    /'
else
    echo "  (不存在)"
fi

echo
echo "=== 3. 当前 /etc/config/pon 是否存在（首次刷机时会缺）==="
ls -l /etc/config/pon /overlay/upper/etc/config/pon 2>/dev/null

echo
echo "=== 4. latched_tx 与 TX 相关寄存器 ==="
cat /sys/kernel/debug/zx279133_pon/hw_regs 2>/dev/null | head -1 | tr ' ' '\n' | \
    grep -iE 'latched_tx|tx_mode|tx_enabled|state=|onu_id=|ik_mode'

echo
echo "=== 5. 完整 status 的关键行 ==="
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|Signal|PLOAM|Optical DDM|Datapath|calib'

echo
echo "=== 6. TX 功率与偏置（判断是否真发射）==="
echo "  判据：TX > 0 dBm 且 Bias > 5 mA 才是真发射"
zte-ponctl ddm 2>/dev/null | grep -E 'tx_power_dbm|tx_bias_ma|tx_power_raw'

echo
echo "=== 7. 是否有 sn_alloc / tx_enable 相关 sysfs ==="
find /sys/module/npu_pon -name '*tx*' -o -name '*sn*' 2>/dev/null | head -10
ls /sys/kernel/debug/zx279133_pon/ 2>/dev/null | head -10
