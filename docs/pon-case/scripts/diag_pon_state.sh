#!/bin/sh
# 排查刷机后 PON 相关持久化状态是否丢失

echo "=== 1. parameter tags (mtd2) 完整性 ==="
cat /var/zte-pon-factory 2>/dev/null
echo "--- mtd2 大小与是否可读 ---"
cat /proc/mtd | grep mtd2

echo
echo "=== 2. 当前 pon 配置 vs 出厂默认 差异 ==="
echo "--- 当前 /etc/config/pon ---"
cat /etc/config/pon
echo "--- 出厂 /rom/etc/config/pon ---"
cat /rom/etc/config/pon

echo
echo "=== 3. overlay 里 pon 相关是否只有 config ==="
find /overlay/upper -path '*pon*' -o -path '*lumen*' 2>/dev/null | head -20

echo
echo "=== 4. zte-pond 运行时状态文件 ==="
ls -la /var/run/zte-pond* /tmp/zte-pon* 2>/dev/null
echo "--- 是否有持久化的 pon state ---"
find /etc /var -maxdepth 3 -name '*pon*state*' -o -maxdepth 3 -name '*pon*.json' 2>/dev/null | head

echo
echo "=== 5. 内核模块加载情况 ==="
lsmod | grep -E 'npu|pon|zx279133'

echo
echo "=== 6. BOSA 校准数据是否还在 ==="
zte-ponctl ddm 2>/dev/null | grep -E 'calib|ddm_valid|calibrated'

echo
echo "=== 7. 最近的 PON 日志（含 OLT 侧交互）==="
dmesg | grep -i 'ZTE PON' | tail -12
