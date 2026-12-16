#!/bin/sh
# 聚焦 ONU_Data(MIB data sync) 与 MIB upload 阶段
# 假设：ONU 上报 MIB data sync=0，OLT 认为未同步，不进入 MIB upload

echo "=== 1. Daemon 状态里的 MIB / 事务信息 ==="
zte-ponctl status -j 2>/dev/null | tr ',' '\n' | \
  grep -iE 'mib_count|last_transaction|rx_messages|tx_messages|backend_state|channel_available|service_ready' | \
  sed 's/^/  /'

echo
echo "=== 2. 最近 OMCI PDU（完整 32 条）==="
zte-ponctl omci-dump 2>&1 | head -40 | sed 's/^/  /'

echo
echo "=== 3. PON 当前状态 ==="
zte-ponctl status 2>/dev/null | grep -E 'PON Mode|PLOAM|IRQ|Optical DDM|Datapath'

echo
echo "=== 4. MIB data sync 相关寄存器 ==="
cat /sys/kernel/debug/zx279133_pon/hw_regs 2>/dev/null | head -1 | tr ' ' '\n' | \
  grep -iE 'state=|onu_id|mib|sync|latched|omci'

echo
echo "=== 5. 是否有 MIB 重置/同步命令 ==="
zte-ponctl 2>&1 | grep -iE 'mib|reset' | sed 's/^/  /'

echo
echo "=== 6. 观察 30 秒的 OMCI 计数变化 ==="
for i in 1 2 3 4 5 6; do
    sleep 5
    st=$(zte-ponctl status 2>/dev/null)
    m=$(printf '%s' "$st" | grep 'PON Mode' | sed 's/.*-> //' | cut -c1-20)
    om=$(printf '%s' "$st" | grep 'PLOAM / OMCI' | sed 's/.*Cnts *: //')
    printf '  [%02ds] %-22s | %s\n' $((i*5)) "$m" "$om"
done
