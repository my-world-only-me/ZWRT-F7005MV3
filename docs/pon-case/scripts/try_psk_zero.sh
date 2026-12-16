#!/bin/sh
# enh_sec_psk 合法值实测只有三种：'sn_sn' | 'zero' | 32位hex
# 当前 sn_sn 下 OLT 反复 Set EnhancedSecurityControl 且 24 秒才推进一次，
# 试 'zero'（CTC 规范下部分 OLT 用全零密钥）。

set -u

probe() {
    local psk="$1" label="$2"
    echo "=============================================="
    echo "  测试: $label  (enh_sec_psk='$psk')"
    echo "=============================================="
    uci set pon.main.enh_sec_psk="$psk"
    uci set pon.main.enh_sec_mode='auto'
    uci set pon.main.disable_enhanced_security='0'
    uci commit pon
    zte-ponctl apply --reinit >/dev/null 2>&1
    sleep 10

    local i=0 o5=0 mic=0 gem=0
    while [ $i -lt 8 ]; do
        i=$((i+1)); sleep 5
        st=$(zte-ponctl status 2>/dev/null)
        m=$(printf '%s' "$st" | grep 'PON Mode' | sed 's/.*-> //' | cut -c1-12)
        c=$(printf '%s' "$st" | grep 'PLOAM / OMCI' | sed 's/.*Cnts *: //')
        printf '  [%02ds] %-14s %s\n' $((i*5)) "$m" "$c"
        case "$m" in *O5*) o5=$((o5+1)) ;; esac
        case "$c" in *mic_ok=1*) mic=$((mic+1)) ;; esac
        g=$(printf '%s' "$c" | sed -n 's/.*ugem_tx=\([0-9]*\).*/\1/p')
        [ -n "$g" ] && [ "$g" -gt 0 ] 2>/dev/null && gem=$((gem+g))
    done
    echo "  → O5=$o5/8  mic_ok=$mic/8  ugem_tx累计=$gem"
    echo
    if [ "$o5" -ge 6 ] && [ "$mic" -ge 3 ]; then
        echo "  ★★★ 成功：O5 稳定 + MIC 正常"
        echo "  --- datapath ---"
        zte-ponctl datapath 2>/dev/null | head -c 500; echo
        return 0
    fi
    return 1
}

echo "########## 当前 ##########"
uci show pon | grep -E 'enh_sec' | sed 's/^/  /'
echo

probe 'zero'  '全零密钥'   && exit 0
probe 'sn_sn' 'SN 派生（基线）' && exit 0

echo "########## 均未达标，保持 sn_sn ##########"
uci set pon.main.enh_sec_psk='sn_sn'
uci commit pon
zte-ponctl apply --reinit >/dev/null 2>&1
sleep 5
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|PLOAM' | sed 's/^/  /'
