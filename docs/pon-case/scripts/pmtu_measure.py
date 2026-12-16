#!/usr/bin/env python3
"""用 IPV6_DONTFRAG 精确测 Path MTU（busybox ping 不支持 -M do）。"""
import socket
import struct
import sys
import time


def icmpv6_echo(payload_len):
    # type=128 (echo request), code=0, checksum 由内核填（raw ICMPv6 socket）
    hdr = struct.pack('!BBHHH', 128, 0, 0, 0, 1)
    return hdr + b'\xaa' * payload_len


def probe(dst, payload_len, timeout=3.0):
    """返回 (ok, errno)。用 IPV6_DONTFRAG 禁止分片。"""
    try:
        s = socket.socket(socket.AF_INET6, socket.SOCK_RAW,
                          socket.getprotobyname('ipv6-icmp'))
    except OSError as e:
        return None, 'socket: %s' % e

    try:
        # 1 = IPV6_DONTFRAG
        s.setsockopt(socket.IPPROTO_IPV6, 62, 1)
    except OSError as e:
        s.close()
        return None, 'DONTFRAG: %s' % e

    try:
        s.settimeout(timeout)
        pkt = icmpv6_echo(payload_len)
        s.sendto(pkt, (dst, 0, 0, 0))
        deadline = time.time() + timeout
        while time.time() < deadline:
            try:
                data, addr = s.recvfrom(4096)
            except socket.timeout:
                break
            # 129 = echo reply
            if data and data[0] == 129:
                s.close()
                return True, None
        s.close()
        return False, 'timeout'
    except OSError as e:
        s.close()
        # EMSGSIZE(90) 表示超过本地 MTU；ENETUNREACH 等
        return False, 'errno %s: %s' % (getattr(e, 'errno', '?'), e)


def find_pmtu(dst, lo=1200, hi=1472):
    """二分找最大可通过的 payload，返回 (payload, path_mtu)。"""
    last_ok = None
    while lo <= hi:
        mid = (lo + hi) // 2
        ok, err = probe(dst, mid)
        if ok is None:
            return None, err
        if ok:
            last_ok = mid
            lo = mid + 1
        else:
            hi = mid - 1
    return last_ok, None


if __name__ == '__main__':
    targets = sys.argv[1:] or ['2606:4700:4700::1111',
                               '2001:4860:4860::8888',
                               '2400:3200::1',
                               '2408:8256:d08e:5921::1']
    print('payload  ->  path MTU (payload + 40 字节 IPv6 头)')
    for t in targets:
        p, err = find_pmtu(t)
        if p is None:
            print('%-30s ERROR %s' % (t, err))
        else:
            print('%-30s payload=%-5d  path MTU=%d' % (t, p, p + 40))
