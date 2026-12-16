#!/bin/sh
# 先查清 F7005MV3 支持哪些 PON 模式，再决定是否切换
# 关键疑问：本机是 10G XG-PON ONU，而原厂机是 GPON（2.5G），
# 两者上下行波长不同（XG-PON: 1270/1577nm，GPON: 1310/1490nm），
# 若光模块只支持 XG-PON，切成 gpon 也无法注册。

echo "=== 1. zte-ponctl 支持的模式列表 ==="
strings /usr/sbin/zte-ponctl /usr/sbin/zte-pond 2>/dev/null \
  | grep -iE '^(xgpon|xgs-pon|xgspon|gpon|epon|10g-epon|auto)$' | sort -u | sed 's/^/  /'

echo
echo "=== 2. init/apply 的模式参数说明 ==="
zte-ponctl 2>&1 | grep -A2 -iE 'init|reinit|apply' | sed 's/^/  /'

echo
echo "=== 3. 当前模式与 SerDes 状态 ==="
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|Signal|Optical DDM|calibration' | sed 's/^/  /'

echo
echo "=== 4. 光模块型号与波长能力 ==="
zte-ponctl ddm 2>/dev/null | sed 's/^/  /'

echo
echo "=== 5. uci 里 mode 的当前值与可选值 ==="
uci show pon | grep mode | sed 's/^/  /'
echo "  --- 出厂默认 ---"
grep -E "option mode|option i2c_bus" /rom/etc/config/pon | sed 's/^/  /'

echo
echo "=== 6. 历史日志里是否出现过 GPON 模式运行 ==="
dmesg | grep -iE 'mode=[0-9]+|gpon|epon' | head -12 | sed 's/^/  /'

echo
echo "=== 7. 内核模块支持的 PON 类型 ==="
ls /lib/modules/*/ 2>/dev/null | grep -iE 'pon|zx279133' | sed 's/^/  /'
strings /lib/modules/*/npu_pon.ko 2>/dev/null | grep -iE 'xgpon|gpon|epon' | sort -u | head -12 | sed 's/^/  /'
