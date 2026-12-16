#!/usr/bin/env python3
"""Cross-check that the workflows verify every symbol they enable.

Every `CONFIG_* =y` written into the generated `.config` should also appear in
the `for sym in ...` gate that aborts the build when Kconfig silently drops it.
A symbol that is enabled but never checked fails the build *silently*: the
image still gets produced, just without that package.

This was written after `CONFIG_PACKAGE_ucode-mod-socket` slipped through the
gate in both workflows.

Usage:  python3 tools/check_config_sync.py
Exit:   0 = in sync, 1 = mismatch found
"""
import os
import re
import sys

BASE = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                    '..', '.github', 'workflows')

# symbols that legitimately never appear in the `for sym` list
NOT_REQUIRED = {
    'CONFIG_TARGET_zte',          # parent of the subtarget below
    'CONFIG_TARGET_zte_zx279133', # parent of the device below
    'CONFIG_DEVEL',               # build helper, checked indirectly via USE_LLVM_BUILD
    'CONFIG_KERNEL_DEBUG_INFO',   # BTF depends on it; BTF itself is verified
    'CONFIG_KERNEL_BPF_EVENTS',   # not a hard gate
    'CONFIG_KERNEL_DEBUG_INFO_REDUCED',  # appears only as "# ... is not set"
}


def heredoc_body(lines, opener):
    """Return the lines between `opener` and the next line that is exactly EOF."""
    out, inside = [], False
    for line in lines:
        if not inside:
            if opener in line:
                inside = True
            continue
        if line.strip() == 'EOF':
            break
        out.append(line)
    return out


def for_sym_list(lines):
    """Return symbols declared in the first `for sym in \\ ... do` block."""
    syms, inside = [], False
    for line in lines:
        if not inside:
            if re.search(r'for sym in \\?\s*$', line):
                inside = True
            continue
        if re.search(r'^\s*do\s*$', line):
            break
        s = line.strip().rstrip('\\').strip()
        if s:
            syms.append(s)
    return syms


fail = 0

# 自动发现所有带 .config heredoc 的工作流，避免硬编码文件名
# （main/plus 分支已移除，硬编码会让脚本直接崩）
targets = []
for fname in sorted(os.listdir(BASE)):
    if not fname.endswith('.yml'):
        continue
    txt = open(os.path.join(BASE, fname), encoding='utf-8').read()
    if 'cat > .config <<EOF' in txt:
        targets.append(fname)

if not targets:
    print('!! 未找到任何含 .config heredoc 的工作流')
    sys.exit(1)

for fname in targets:
    path = os.path.join(BASE, fname)
    lines = open(path, encoding='utf-8').read().splitlines()
    print('== %s' % fname)

    cfg = heredoc_body(lines, 'cat > .config <<EOF')
    enabled = set()
    for line in cfg:
        hit = re.match(r'^\s*(CONFIG_[A-Za-z0-9_-]+)=y\s*$', line)
        if hit:
            enabled.add(hit.group(1))

    verified = set(for_sym_list(lines))
    retry = set()
    for line in heredoc_body(lines, 'cat >> .config <<EOF'):
        hit = re.match(r'^\s*(CONFIG_[A-Za-z0-9_-]+)=y\s*$', line)
        if hit:
            retry.add(hit.group(1))

    gated = {s for s in enabled if s not in NOT_REQUIRED}
    print('   .config  : %d symbols (=y), %d gated' % (len(enabled), len(gated)))
    print('   verified : %d symbols' % len(verified))

    unchecked = sorted(s for s in gated
                       if s not in verified and 'DEVICE_' not in s)
    if unchecked:
        print('   !! enabled but NOT verified:')
        for s in unchecked:
            print('        - %s' % s)
        fail = 1
    else:
        print('   ok  every gated symbol is verified')

    missing_retry = sorted(s for s in gated
                           if s.startswith('CONFIG_PACKAGE_') and s not in retry)
    if missing_retry:
        print('   !! package symbol missing from retry block:')
        for s in missing_retry:
            print('        - %s' % s)
        fail = 1
    else:
        print('   ok  retry block covers every package symbol')

sys.exit(fail)
