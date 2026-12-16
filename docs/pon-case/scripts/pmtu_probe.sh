#!/bin/sh
# 在设备上测 IPv6 path MTU：从 LAN 侧和 WAN 源地址分别发送不同大小的 ICMPv6
TGT6=${1:-2606:4700:4700::1111}

echo "target: $TGT6"
echo "--- pppoe-wan 地址 ---"
ip -6 addr show pppoe-wan scope global | grep inet6
WANIP=$(ip -6 addr show pppoe-wan scope global | sed -n 's/.*inet6 \([0-9a-f:]*\)\/.*/\1/p' | head -1)
echo "WAN src = $WANIP"
echo

echo "--- 不指定源地址 ---"
for sz in 1200 1300 1352 1372 1400 1412 1420 1432 1440 1444 1452 1460 1472; do
    if ping -6 -c 1 -W 2 -s $sz "$TGT6" >/dev/null 2>&1; then R=OK; else R=TIMEOUT; fi
    echo "payload=$sz -> $R"
done
echo

echo "--- 绑定 WAN 源地址 ---"
if [ -n "$WANIP" ]; then
    for sz in 1400 1432 1440 1452 1472; do
        if ping -6 -c 1 -W 2 -s $sz -I "$WANIP" "$TGT6" >/dev/null 2>&1; then R=OK; else R=TIMEOUT; fi
        echo "src-bound payload=$sz -> $R"
    done
else
    echo "(未取到 WAN IPv6 地址)"
fi
echo

echo "--- 各接口 MTU ---"
for i in pon pon.41 pppoe-wan br-lan; do
    printf '%-14s' "$i"
    ip link show "$i" 2>/dev/null | sed -n 's/.*mtu \([0-9]*\).*/mtu \1/p'
done
echo

echo "--- PMTU 缓存 ---"
ip -6 route show cache 2>/dev/null | head -10 || echo "(无缓存)"
echo

echo "--- MSS clamp 规则 ---"
nft list ruleset 2>/dev/null | grep -i maxseg | head -6
