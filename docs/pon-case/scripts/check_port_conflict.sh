#!/bin/sh
# 排查 4533 / 2283 端口占用

echo "=== 1. 谁在监听 4533 / 2283 ==="
netstat -tlnp 2>/dev/null | grep -E ':(4533|2283) ' || echo "(netstat 无结果)"

echo
echo "=== 2. lumend 在监听什么 ==="
netstat -tlnp 2>/dev/null | grep lumend

echo
echo "=== 3. 所有监听端口 ==="
netstat -tlnp 2>/dev/null | grep LISTEN | sort -k4

echo
echo "=== 4. lumen 日志中的错误 ==="
tail -40 /var/run/lumen/lumen.log 2>/dev/null

echo
echo "=== 5. lumen 状态 ==="
/usr/libexec/lumen/lumen-ctl status 2>/dev/null | head -20

echo
echo "=== 6. 哪些进程存在 ==="
ps w | grep -E 'lumend|uhttpd' | grep -v grep
