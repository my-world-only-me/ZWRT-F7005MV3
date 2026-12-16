#!/bin/sh
# 查 mtd2 里的校准数据种类，确认是否有 XG-PON 的校准文件

echo "=== 1. parameter tags 里的校准文件名 ==="
strings /dev/mtd2 2>/dev/null | grep -iE 'bob_|GN28L9|\.bin|calib' | sort -u | head -20

echo
echo "=== 2. 所有以 .bin 结尾的条目 ==="
strings /dev/mtd2 2>/dev/null | grep -iE '\.bin$' | sort -u

echo
echo "=== 3. 当前校准状态 ==="
zte-ponctl ddm 2>/dev/null | grep -E 'calib|chip|mode'

echo
echo "=== 4. zte-ponctl 校准相关命令 ==="
zte-ponctl 2>&1 | grep -iE 'calib|bin' | sed 's/^/  /'

echo
echo "=== 5. 模块型号与能力 ==="
zte-ponctl i2c 2>/dev/null | head -20

echo
echo "=== 6. 校准文件大小对比 ==="
echo "  当前用: bob_GN28L96_gpon.bin (854 字节)"
ls -la /etc/zte-pon* /usr/share/zte* 2>/dev/null | head

echo
echo "=== 7. 内核里是否有 XG-PON 校准的支持 ==="
strings /lib/modules/*/npu_pon.ko 2>/dev/null | grep -iE 'bob_|calib.*bin|gpon.*bin|xgpon.*bin' | sort -u | head -15
