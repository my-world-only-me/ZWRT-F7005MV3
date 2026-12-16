#!/usr/bin/env python3
"""连接原厂光猫 FTP，列出可用文件。"""
import ftplib
import socket
import sys

HOST = '192.168.1.1'
USER = 'main'
PASS = 'main'

# 面板显示端口为 "1"，可能是渲染截断（21），两个都试
CANDIDATS = [21, 1, 2121, 8021]


def try_port(port):
    print('=' * 60)
    print('尝试 %s:%d' % (HOST, port))
    print('=' * 60)
    try:
        s = socket.create_connection((HOST, port), timeout=6)
        s.close()
        print('  端口可连接')
    except Exception as e:
        print('  端口不可达: %s' % e)
        return None

    ftp = ftplib.FTP()
    ftp.connect(HOST, port, timeout=10)
    print('  已连接，banner: %r' % (ftp.getwelcome() or ''))
    ftp.login(USER, PASS)
    print('  登录成功')
    return ftp


def walk(ftp, path='/', depth=0, max_depth=3, seen=None):
    if seen is None:
        seen = set()
    indent = '  ' * (depth + 1)
    try:
        ftp.cwd(path)
    except Exception as e:
        print('%s[无法进入 %s: %s]' % (indent, path, e))
        return

    lines = []
    try:
        ftp.retrlines('LIST', lines.append)
    except Exception as e:
        print('%s[LIST 失败: %s]' % (indent, e))
        return

    for line in lines:
        parts = line.split(None, 8)
        if len(parts) < 9:
            print('%s%s' % (indent, line))
            continue
        perm, size, name = parts[0], parts[4], parts[8]
        full = path.rstrip('/') + '/' + name
        is_dir = perm.startswith('d')
        marker = 'DIR ' if is_dir else '    '
        if is_dir:
            print('%s%s%s/' % (indent, marker, name))
            if depth + 1 < max_depth and full not in seen:
                seen.add(full)
                walk(ftp, full, depth + 1, max_depth, seen)
        else:
            try:
                sz = int(size)
            except ValueError:
                sz = 0
            human = ('%.1f KB' % (sz / 1024.0)) if sz >= 1024 else ('%d B' % sz)
            print('%s%s%-42s %10s' % (indent, marker, name, human))


def main():
    for port in CANDIDATS:
        ftp = try_port(port)
        if not ftp:
            continue
        print()
        print('--- 根目录树 ---')
        walk(ftp)
        print()
        print('--- 当前目录 ---')
        try:
            print('  PWD =', ftp.pwd())
        except Exception:
            pass
        ftp.quit()
        return 0
    print()
    print('所有端口都没能建立 FTP 会话')
    return 1


if __name__ == '__main__':
    sys.exit(main())
