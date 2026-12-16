#!/bin/sh
# 用 reinit（强制复位）而不是 init

echo "=== 复位前 ==="
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|PLOAM|ONU-ID'

echo
echo "=== 停 zte-pond（避免它抢控制）==="
/etc/init.d/zte-pond stop 2>&1
sleep 2
ps w | grep '[z]te-pond' || echo "  (已停止)"

echo
echo "=== 强制 reinit ==="
zte-ponctl reinit xgpon 2>&1
echo "rc=$?"
sleep 4

echo
echo "=== 复位后状态 ==="
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|ONU-ID|PLOAM|Signal'

echo
echo "=== 启动 zte-pond ==="
/etc/init.d/zte-pond start 2>&1
sleep 6

echo
echo "=== 观察 4 次 ==="
i=0
while [ $i -lt 4 ]; do
    i=$((i+1))
    sleep 5
    echo "--- 第 $((i*5)) 秒 ---"
    zte-ponctl status 2>/dev/null | grep -E 'PON Mode|ONU-ID|PLOAM|OMCI Cnts|auth=' | sed 's/^/  /'
done

echo
echo "=== zte-pond 最新日志 ==="
logread 2>/dev/null | grep -i zte-pond | tail -10
