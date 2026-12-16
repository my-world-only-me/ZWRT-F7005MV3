#!/bin/sh
# 确认设备上的 zte-pon-tools 版本是否包含 d428ef8 的修复（PKG_RELEASE 12 -> 13）

echo "=== 1. zte-pon-tools 包版本 ==="
apk list -I 2>/dev/null | grep -i 'pon' | sed 's/^/  /'
opkg list-installed 2>/dev/null | grep -i pon | sed 's/^/  /'

echo
echo "=== 2. 二进制里是否含修复特征 ==="
for bin in /usr/sbin/zte-ponctl /usr/sbin/zte-pond /usr/libexec/zte-pon/*; do
    [ -f "$bin" ] || continue
    echo "  --- $bin"
    strings "$bin" 2>/dev/null | grep -iE 'gn28l97_luts_match|apd_head|luts_match|retry' | head -5 | sed 's/^/      /'
done

echo
echo "=== 3. 校准状态文件 ==="
ls -la /tmp/run/zte-pon-calib.state 2>/dev/null
cat /tmp/run/zte-pon-calib.state 2>/dev/null | sed 's/^/  /'

echo
echo "=== 4. 当前校准详情 ==="
zte-ponctl ddm 2>/dev/null | sed 's/^/  /'

echo
echo "=== 5. zte-pon-tools 版本号 ==="
apk info -v zte-pon-tools 2>/dev/null | sed 's/^/  /'
cat /usr/lib/opkg/info/zte-pon-tools.control 2>/dev/null | grep -i version | sed 's/^/  /'

echo
echo "=== 6. 固件构建时间 ==="
cat /etc/openwrt_release | grep -E 'REVISION|VERSION' | sed 's/^/  /'
uname -v
