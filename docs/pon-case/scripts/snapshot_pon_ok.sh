#!/bin/sh
# 采集当前（正常）环境快照，用于与故障时对比

echo "########## A. 固件与时间 ##########"
cat /etc/openwrt_release | grep -E 'RELEASE|REVISION'
uname -r
echo -n "uptime: "; cat /proc/uptime | awk '{printf "%.0f 秒\n", $1}'

echo
echo "########## B. PON 状态 ##########"
zte-ponctl status 2>/dev/null | head -14

echo
echo "########## C. 光功率与温度 ##########"
zte-ponctl ddm 2>/dev/null | grep -E 'temp_c|tx_power_dbm|rx_power_dbm|tx_bias|calib_status|calib_source|apd_lut_head'

echo
echo "########## D. MIB（关键：tcont/gem/mapper 是否有内容）##########"
zte-ponctl status -j 2>/dev/null | tr ',' '\n' | \
  grep -iE 'mib_count|tcont_count|gem_port_count|gem_iwtp_count|vlan_rule_count|service_ready|enh_sec_state|msk_active'

echo
echo "########## E. 业务流 ##########"
zte-ponctl datapath 2>/dev/null | head -c 900
echo

echo
echo "########## F. WAN 与连通性 ##########"
ubus call network.interface.wan status 2>/dev/null | tr ',' '\n' | grep -E '"up"|ipv4-address|"address"|proto' | head -6
echo -n "ping 223.5.5.5: "
ping -c 2 -W 3 223.5.5.5 >/dev/null 2>&1 && echo OK || echo FAIL
echo -n "DNS 解析: "
getent ahostsv4 baidu.com 2>/dev/null | head -1 | awk '{print $1}' || echo FAIL

echo
echo "########## G. PON 配置 ##########"
uci show pon | sed 's/^/  /'

echo
echo "########## H. 硬件寄存器关键行 ##########"
cat /sys/kernel/debug/zx279133_pon/hw_regs 2>/dev/null | head -1 | tr ' ' '\n' | \
  grep -iE 'state=|onu_id|latched_tx|mic|deact|tx_mode'

echo
echo "########## I. T-CONT 注册 ##########"
cat /sys/kernel/debug/zx279133_pon/hw_regs 2>/dev/null | grep 'tcont_reg' | head -8

echo
echo "########## J. Deactivate 计数 ##########"
dmesg | grep -c 'Deactivate_ONU-ID' 2>/dev/null | sed 's/^/  历史掉线次数: /'
dmesg | grep 'Deactivate_ONU-ID' | tail -2
