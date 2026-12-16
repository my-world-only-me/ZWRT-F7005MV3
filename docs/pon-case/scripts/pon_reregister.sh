#!/bin/sh
# PON 重注册测试：只触发重连，不改配置

echo "=== 0. 重连前状态 ==="
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|ONU-ID|PLOAM|OMCI|auth='

echo
echo "=== 1. 触发 reinit (xgpon) ==="
zte-ponctl init xgpon 2>&1
sleep 3

echo
echo "=== 2. 触发 reregister ==="
zte-ponctl reregister 2>&1

echo
echo "=== 3. 观察 20 秒 ==="
i=0
while [ $i -lt 4 ]; do
    sleep 5
    i=$((i+1))
    echo "--- 第 $((i*5)) 秒 ---"
    zte-ponctl status 2>/dev/null | grep -E 'PON Mode|ONU-ID|PLOAM|OMCI|auth=' | sed 's/^/  /'
done

echo
echo "=== 4. 最终状态 ==="
zte-ponctl status 2>/dev/null | head -12

echo
echo "=== 5. zte-pond 日志（最近 15 条）==="
logread 2>/dev/null | grep -i zte-pond | tail -15
