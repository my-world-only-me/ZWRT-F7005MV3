#!/bin/sh
# 试不同 omci_tx_mode / omci_ik_mode

set -u
show() {
    zte-ponctl status 2>/dev/null | grep -E 'PON Mode|PLOAM / OMCI|IRQ / Recoveries' | sed 's/^/    /'
    dmesg | grep 'Deactivate_ONU-ID' | tail -1 | sed 's/^/    /'
}

try_mode() {
    local tx="$1" ik="$2"
    echo "=============================================="
    echo "  omci_tx_mode='$tx'  omci_ik_mode='$ik'"
    echo "=============================================="
    uci set pon.main.omci_tx_mode="$tx"
    uci set pon.main.omci_ik_mode="$ik"
    uci commit pon
    zte-ponctl apply --reinit >/dev/null 2>&1
    sleep 10
    show
    echo "    --- 观察 15 秒内是否稳定 O5 ---"
    local j=0
    while [ $j -lt 3 ]; do
        j=$((j+1))
        sleep 5
        printf '    [%2ds] ' $((j*5))
        zte-ponctl status 2>/dev/null | grep -E 'PON Mode' | sed 's/.*xgpon -> //'
    done
    echo
}

echo "########## 先看支持哪些 tx_mode ##########"
strings /usr/sbin/zte-pond /usr/sbin/zte-ponctl 2>/dev/null | grep -iE 'omci_tx_mode|dual_auto|idm_native|latched' | sort -u | head -10
echo

echo "########## 基线 ##########"
show
echo

# dual_auto -> 其它可能值
try_mode 0 1
try_mode 1 1
try_mode 5 0

echo "########## 恢复 5/1 ##########"
uci set pon.main.omci_tx_mode='5'
uci set pon.main.omci_ik_mode='1'
uci commit pon
zte-ponctl apply --reinit >/dev/null 2>&1
sleep 5
show
