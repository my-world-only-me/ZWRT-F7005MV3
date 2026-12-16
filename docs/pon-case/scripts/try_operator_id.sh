#!/bin/sh
# 试不同 operator_id，逐一看 loid_auth 是否变绿

set -u
try_one() {
    local op="$1"
    echo "=============================================="
    echo "  尝试 operator_id='$op'"
    echo "=============================================="
    uci set pon.main.operator_id="$op"
    uci commit pon
    zte-ponctl apply --reinit >/dev/null 2>&1
    sleep 8

    echo "--- 状态 ---"
    zte-ponctl status 2>/dev/null | grep -E 'PON Mode|Active SN|PLOAM / OMCI|IRQ / Recoveries' | sed 's/^/  /'

    echo "--- dmesg 里的 loid_auth ---"
    dmesg | grep 'Deactivate_ONU-ID' | tail -2 | sed 's/^/  /'

    echo "--- 当前 dmesg 是否出现 O5 停留 ---"
    dmesg | grep -c 'Ranging.*state -> O5' 2>/dev/null | sed 's/^/  O5 次数: /'
    echo
    sleep 3
}

echo "########## 当前基线（CUCC）##########"
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|IRQ / Recoveries'
dmesg | grep 'Deactivate_ONU-ID' | tail -1
echo

# 依次尝试：留空 -> CTC -> CUCC
try_one ""
try_one "CTC"

echo "########## 恢复为 CUCC ##########"
uci set pon.main.operator_id='CUCC'
uci commit pon
zte-ponctl apply --reinit >/dev/null 2>&1
sleep 5
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|IRQ / Recoveries'
