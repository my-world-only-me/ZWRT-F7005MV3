#!/bin/sh
# 验证 mtd2 里校准文件的真实头标（issue #116 说应该是 ZTE_XGPON1ASY）
# 校准 blob 854/1028 字节，位于 mtd2 的 parameter tag 内

echo "=== 1. mtd2 中所有可读头标 ==="
strings /dev/mtd2 2>/dev/null | grep -E 'ZTE_|XGPON|XEPON|ASY' | sort -u

echo
echo "=== 2. 在 mtd2 里搜 ZTE_XGPON / ZTE_XEPON 字节序列 ==="
for sig in ZTE_XGPON1ASY ZTE_XEPON_ASY ZTE_GPON ZTE_XGPON; do
    n=$(grep -c "$sig" /dev/mtd2 2>/dev/null || echo 0)
    printf '  %-16s %s\n' "$sig" "$n"
done

echo
echo "=== 3. 用 hexdump 定位校准 blob（找 ZTE_ 的 ASCII 位置）==="
# ZTE_ = 5A 54 45 5F
dd if=/dev/mtd2 bs=4096 count=512 2>/dev/null | hexdump -Cv | grep -n '5a 54 45 5f' | head -5

echo
echo "=== 4. 校准相关运行时信息 ==="
zte-ponctl ddm 2>/dev/null | grep -E 'calib_|chip|bytes|apd_lut'

echo
echo "=== 5. 从 parameter tag 提取 blob 并看头 32 字节 ==="
# tag 区在 0x160000，校准 blob 紧跟文件名之后
dd if=/dev/mtd2 bs=1 skip=1441792 count=2048 2>/dev/null | hexdump -Cv | head -40
