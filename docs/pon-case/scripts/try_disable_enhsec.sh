#!/bin/sh
# 针对 mic_ok=0：下行 OMCI MIC 校验通过，但上行 MIC 从未成功。
# 怀疑华为 OLT 的增强安全（AES/MIC）与 ONU 的 PSK 派生方式不匹配。
# 试关闭增强安全。

set -u

show() {
    zte-ponctl status 2>/dev/null | grep -E 'PON Mode|PLOAM / OMCI|IRQ / Recoveries' | sed 's/^/    /'
}

echo "################ 当前（enh_sec=auto, PSK=sn_sn）################"
uci show pon | grep -E 'enh_sec|psk|disable_enh' | sed 's/^/  /'
show
echo "  --- mic 状态 ---"
cat /sys/kernel/debug/zx279133_pon/hw_regs 2>/dev/null | head -1 | tr ' ' '\n' | grep -iE 'mic|latched|state='

echo
echo "################ 关闭增强安全 ################"
uci set pon.main.disable_enhanced_security='1'
uci set pon.main.enh_sec_mode='off'
uci commit pon
uci show pon | grep -E 'enh_sec|disable_enh' | sed 's/^/  /'

echo
echo "################ 应用 ################"
zte-ponctl apply --reinit 2>&1 | sed 's/^/  /'
sleep 12

echo
echo "################ 应用后 ################"
zte-ponctl status 2>/dev/null | head -12 | sed 's/^/  /'

echo
echo "################ 观察 70 秒 ################"
i=0; O5=0; OMCI=0
while [ $i -lt 14 ]; do
    i=$((i+1)); sleep 5
    st=$(zte-ponctl status 2>/dev/null)
    m=$(printf '%s' "$st" | grep 'PON Mode' | sed 's/.*-> //' | cut -c1-30)
    om=$(printf '%s' "$st" | grep 'PLOAM / OMCI' | sed 's/.*Cnts *: //')
    printf '[%02ds] %-32s | %s\n' $((i*5)) "$m" "$om"
    case "$m" in *O5*) O5=$((O5+1)) ;; esac
    case "$om" in *"OMCI rx=0 "*) ;; *) OMCI=$((OMCI+1)) ;; esac
done

echo
echo "################ 结果 ################"
echo "  O5 采样  : $O5 / 14"
echo "  OMCI 活跃: $OMCI / 14"
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|Signal|PLOAM|Optical DDM|Datapath'
echo
echo "  --- mic / latched ---"
cat /sys/kernel/debug/zx279133_pon/hw_regs 2>/dev/null | head -1 | tr ' ' '\n' | grep -iE 'mic|latched|state=|onu_id'
echo
echo "  --- 最近日志 ---"
dmesg | grep -i 'ZTE PON' | tail -8 | sed 's/^/  /'

echo
if [ "$OMCI" -ge 3 ]; then
    echo "  ★ OMCI 有交互了！说明增强安全是障碍"
else
    echo "  ✗ 仍无 OMCI 交互"
    echo "  → 恢复原配置"
    uci set pon.main.disable_enhanced_security='0'
    uci set pon.main.enh_sec_mode='auto'
    uci commit pon
    zte-ponctl apply --reinit >/dev/null 2>&1
    echo "  已恢复"
fi
