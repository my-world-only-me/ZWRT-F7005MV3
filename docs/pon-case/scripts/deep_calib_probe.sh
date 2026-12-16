#!/bin/sh
# 深挖 mtd2 (parameter tags)：找所有可能的校准数据块

echo "=== 1. mtd2 全部可读字符串（前 80 条）==="
strings -n 4 /dev/mtd2 2>/dev/null | head -80 | sed 's/^/  /'

echo
echo "=== 2. mtd2 里的 TAG 标记 ==="
strings /dev/mtd2 2>/dev/null | grep -E '^TAG[A-Z0-9]+|^[A-Z]{4}0201|TAGH0201' | sort -u | sed 's/^/  /'

echo
echo "=== 3. mtd2 非零区域分布 ==="
# 找非 0xFF 的区块起始
dd if=/dev/mtd2 bs=4096 count=512 2>/dev/null | od -An -tx1 -v | \
  awk '{for(i=1;i<=NF;i++){if($i!="ff"){c++}}} END{print "  非 FF 字节数:", c+0}'

echo
echo "=== 4. 搜索 GN28 相关二进制签名 ==="
for sig in 'bob_GN28L96' 'bob_GN28L97' 'GN28L96' 'GN28L97' 'xgpon' 'XGPON' 'gpon_calib'; do
    cnt=$(strings /dev/mtd2 2>/dev/null | grep -c "$sig" 2>/dev/null || echo 0)
    printf '  %-14s 出现 %s 次\n' "$sig" "$cnt"
done

echo
echo "=== 5. 854 字节校准 blob 的实际位置 ==="
# 在 mtd2 里找 854 字节 blob（heur：找 0x01 0x00 0x01 0x01 = apd_lut_head）
od -An -tx1 -v -w16 /dev/mtd2 2>/dev/null | grep -n '01 00 01 01' | head -5 | sed 's/^/  /'

echo
echo "=== 6. 本机 mtd 分区表 ==="
cat /proc/mtd | sed 's/^/  /'

echo
echo "=== 7. 是否有其它分区存校准（如 factory / calib）==="
for p in /dev/mtd1 /dev/mtd2 /dev/mtd3; do
    [ -r "$p" ] || continue
    n=$(strings "$p" 2>/dev/null | grep -c 'GN28' 2>/dev/null || echo 0)
    echo "  $p : GN28 出现 $n 次"
done
