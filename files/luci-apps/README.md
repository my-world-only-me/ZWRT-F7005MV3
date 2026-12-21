# 本仓库自定义的 LuCI 前端包

这里放置我们从上游 fork 下来、允许本地修改的 LuCI 前端包源码。

## 为什么放这里

构建流程 `Fetch third-party packages` 步骤的规则是：

1. 若本目录（`files/luci-apps/<包名>/`）**存在** → 用本仓库的版本覆盖进 `ZWRT/package/zthird/`
2. 若**不存在** → 从上游 `0x5826/openwrt-packages-extras` 拉取

这样做的好处：

- **可自定义**：直接改这里的文件，构建时生效，不需要动上游仓库
- **可回退**：删掉某个包目录就自动回到上游版本
- **可审计**：修改记录在 git 里，diff 一目了然

## 当前纳管的包

| 目录 | 对应上游 | 构建状态 |
|---|---|---|
| `luci-app-modem-manager-next/` | `0x5826/openwrt-packages-extras/luci-app-modem-manager-next` | **已启用** |
| `luci-app-linkback/` | `0x5826/openwrt-packages-extras/luci-app-linkback` | 已移除，源码保留 |
| `luci-app-cloudflared-next/` | `0x5826/openwrt-packages-extras/luci-app-cloudflared-next` | 已移除，源码保留 |

> 「已移除，源码保留」表示该包不进固件，但源码留在仓库里方便随时启用或参考。
> 对应功能包（`linkback`、`cloudflared-next`）也一并移除，同样不再拉取。

### 如何重新启用已移除的包

需要改两处（都在 `.github/workflows/build-f7005mv3-full.yml`）：

**1. `Fetch third-party packages` 步骤的循环**

```bash
for p in luci-app-modem-manager-next; do
```

改成：

```bash
for p in luci-app-modem-manager-next luci-app-linkback; do
```

同时更新紧随其后的 `for d in ...` 那个 Makefile 改写循环。
功能包（若有）也要加进循环，它们从 `src-extras` 拉。

**2. `.config` 段与两处校验清单**

```bash
CONFIG_PACKAGE_luci-app-linkback=y   # .config 段
```

并同步补进 `for sym in ...` 校验清单、`defconfig` 重试块、以及镜像 manifest
校验清单（三处必须齐，否则 `tools/check_config_sync.py` 会报不一致）。


## 修改注意事项

### 1. `Makefile` 的 `include` 路径

上游包写的是：

```makefile
include $(TOPDIR)/feeds/luci/luci.mk
```

这个写法在 `package/zthird/` 下**是可用的**（绝对路径），不要改成相对路径。
如果哪天上游改回了 `include ../../luci.mk`，构建脚本会自动改写它。

### 2. `LUCI_DEPENDS` 与版本号

- `PKG_VERSION` / `PKG_RELEASE` 建议每次改动都递增，否则 ccache 可能复用旧产物
- 本仓库没有 `.git` 的包，`luci.mk` 的 `findrev` 会失败，i18n 包版本号会变成 `-0`。
  这不影响功能（lmo 内容正常），介意的话可以在 Makefile 里显式设 `PKG_PO_VERSION`。

### 3. 翻译（`po/`）

改界面文案时记得同步 `po/zh_Hans/*.po`，否则新加的字符串不会翻译。

**改完必须让浏览器重新拉取翻译表**，因为 LuCI 会缓存：

```javascript
// 浏览器控制台强制刷新翻译（cache-busting）
fetch('/cgi-bin/luci/admin/translations/zh_cn?v=' + Date.now())
    .then(r => r.text())
    .then(t => { eval(t); location.reload(); });
```

或者直接 Ctrl+Shift+R 硬刷新。`max-age` 是 3600 秒（带 `?v=` 时 86400 秒）。

### 4. 菜单标题

`root/usr/share/luci/menu.d/*.json` 里的 `title` 是**硬编码字符串**，不走翻译。
要中文化就改这里的值；想让它走翻译则要配 `title` 与 po 里的 msgid 一致。

## 同步上游更新

```sh
# 从上游拉最新版本覆盖（谨慎：会丢弃本地改动）
git clone --depth 1 https://github.com/0x5826/openwrt-packages-extras /tmp/extras
for p in luci-app-linkback luci-app-cloudflared-next luci-app-modem-manager-next; do
    rsync -a --delete "/tmp/extras/$p/" "files/luci-apps/$p/"
done
```

改完用 `git diff` 审一遍再提交。
