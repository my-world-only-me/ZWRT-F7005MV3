#!/usr/bin/env python3
"""深入浏览原厂光猫 FTP 的 fs_update 目录。"""
import ftplib
import sys

HOST = '192.168.1.1'
PORT = 21
USER = 'main'
PASS = 'main'

ftp = ftplib.FTP()
ftp.connect(HOST, PORT, timeout=15)
ftp.login(USER, PASS)
ftp.set_pasv(True)
print('登录成功，PWD =', ftp.pwd())
print()

seen = set()


def walk(path, depth=0, max_depth=4):
    indent = '  ' * (depth + 1)
    if depth > max_depth or path in seen:
        return
    seen.add(path)
    try:
        ftp.cwd(path)
    except Exception as e:
        print('%s[进入失败 %s: %s]' % (indent, path, e))
        return

    lines = []
    try:
        ftp.retrlines('LIST', lines.append)
    except Exception as e:
        print('%s[LIST 失败: %s]' % (indent, e))
        return

    if not lines:
        print('%s(空目录)' % indent)
        return

    for line in lines:
        p = line.split(None, 8)
        if len(p) < 9:
            print('%s%s' % (indent, line))
            continue
        perm, size, name = p[0], p[4], p[8]
        is_dir = perm.startswith('d')
        if is_dir:
            print('%s%s/' % (indent, name))
            walk(path.rstrip('/') + '/' + name, depth + 1, max_depth)
        else:
            try:
                sz = int(size)
            except ValueError:
                sz = 0
            human = ('%.1f MB' % (sz / 1048576.0)) if sz >= 1048576 \
                else ('%.1f KB' % (sz / 1024.0) if sz >= 1024 else '%d B' % sz)
            print('%s%-46s %12s' % (indent, name, human))


print('=' * 62)
print('fs_update 目录树')
print('=' * 62)
walk('/mnt/fs_update')

print()
print('=' * 62)
print('其它可能路径探测')
print('=' * 62)
for probe in ('/', '/mnt', '/tmp', '/var', '/etc', '/proc', '/flash', '/data', '/firmware'):
    try:
        ftp.cwd(probe)
        names = []
        ftp.retrlines('NLST', names.append)
        print('  %-12s 可访问，%d 项: %s' % (probe, len(names), ', '.join(names[:8])))
    except Exception as e:
        print('  %-12s 不可访问 (%s)' % (probe, str(e)[:40]))

ftp.quit()
