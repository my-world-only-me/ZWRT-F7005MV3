#!/bin/sh
echo "=== 当前生效凭据 ==="
echo -n "SN     : "; zte-ponctl sn
echo -n "MAC    : "; zte-ponctl mac
echo -n "LOID   : "; zte-ponctl loid
echo -n "LOIDPW : "; zte-ponctl loid-password
echo -n "REGID  : "; zte-ponctl regid

echo
echo "=== uci 配置 ==="
uci show pon

echo
echo "=== PLOAM 细节 ==="
zte-ponctl status -j 2>/dev/null | tr ',' '\n' | grep -iE 'last_ploam|ploam_rx|ploam_tx|backend_state|channel_available'

echo
echo "=== 上游突发配置寄存器（发送相关）==="
zte-ponctl diag-snap 2>/dev/null >/dev/null
echo "burst/alloc 相关："
zte-ponctl status 2>/dev/null | grep -iE 'alloc|burst|tcont'
