#!/bin/sh
# OMCI ring 显示：
#   [16-17] CTC_LOIDAuth 0x4000 = "7694814172"  (LOID)
#   [18-19] CTC_LOIDAuth 0x2000 = 空             (LOID Password)
# 而原厂 backupsettings.conf 里 LogicalPassword = "00"（非空）
# 华为 OLT 可能要求 LOID 密码非空。试填 "00"。

set -u

probe() {
    local pw="$1" label="$2"
    echo "=============================================="
    echo "  测试: $label  (loid_password='$pw')"
    echo "=============================================="
    if [ -z "$pw" ]; then
        uci -q delete pon.main.loid_password
    else
        uci set pon.main.loid_password="$pw"
    fi
    uci commit pon
    zte-ponctl apply --reinit >/dev/null 2>&1
    sleep 10

    local i=0 o5=0 srv=0
    while [ $i -lt 10 ]; do
        i=$((i+1)); sleep 4
        st=$(zte-ponctl status 2>/dev/null)
        m=$(printf '%s' "$st" | grep 'PON Mode' | sed 's/.*-> //' | cut -c1-12)
        dp=$(printf '%s' "$st" | grep 'Datapath' | sed -n 's/.*service_ready=\([0-9]*\).*/\1/p')
        pp=$(printf '%s' "$st" | grep -c 'pon(up' || true)
        printf '  [%02ds] %-12s service_ready=%s  pon_up=%s\n' $((i*4)) "$m" "${dp:-?}" "$pp"
        case "$m" in *O5*) o5=$((o5+1)) ;; esac
        [ "${dp:-0}" = "1" ] && srv=$((srv+1))
    done
    echo "  → O5=$o5/10  service_ready=1 x$srv"
    echo
    if [ "$srv" -ge 3 ]; then
        echo "  ★★★ 成功：OLT 开始下发业务配置"
        zte-ponctl datapath 2>/dev/null | head -c 600; echo
        ubus call network.interface.wan status 2>/dev/null | tr ',' '\n' | grep -E '"up"|"address"' | head -3
        return 0
    fi
    return 1
}

echo "########## 当前 ##########"
uci show pon | grep -E 'loid' | sed 's/^/  /'
echo

probe '00'  'LOID 密码 = "00"（对齐原厂）'  && exit 0
probe ''    'LOID 密码为空（基线）'          && exit 0

echo "########## 均未达标 ##########"
echo "保持空密码"
uci -q delete pon.main.loid_password
uci commit pon
zte-ponctl apply --reinit >/dev/null 2>&1
sleep 5
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|PLOAM' | sed 's/^/  /'
