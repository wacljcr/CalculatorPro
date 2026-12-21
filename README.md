# CalculatorPro

iPhone 计算器增强 tweak：

- **工程计算**：右滑 `DisplayView` 展开函数面板（sin/cos/tan/asin/acos/atan/ln/log/√/x²/x³/1/x/eˣ/10ˣ/|x|/π/e），作用于当前显示值后写回 `CalculatorModel`，可继续四则运算链式组合
- **历史记录**：自动记录每次 `=` 的结果与表达式，最近 200 条持久化；顶部「历史」按钮打开
- **左滑备注**：历史行左滑可写备注 / 删除 / 复制
- **长按复制**：长按历史记录行复制「表达式 = 结果」；长按显示区复制当前值

## 构建

```
# GitHub Actions（macOS runner，FAT arm64+arm64e）
gh workflow run build.yml
```

产物：`CalculatorPro_<ver>_iphoneos-arm64e.deb`

## 安装

Sileo / 文件系统安装 deb，重启计算器进程即生效。依赖 `mobilesubstrate`、`ellekit`。

## 文件

| 文件 | 作用 |
|---|---|
| `Sources/TweakCore.m` | 值访问 / 表达式聚合 / 持久化 |
| `Sources/TweakHistory.m` | 历史列表 UI（左滑 + 长按） |
| `Sources/TweakUI.m` | 函数面板、长按复制、历史入口 |
| `Sources/TweakHook.m` | 入口：`buttonPressed:` 重定向 |
| `Scripts/makedeb.py` | 手写 ar 头的 deb 打包（避开 macOS `ar` 的 `#1/20` 长名） |

## 红线

- 不 hook `becomeFirstResponder` / `resignFirstResponder` / `canBecomeFirstResponder`（SpringBoard 黑屏）
- 不修改计算器 App 自身二进制
- 不读取 UDID / token 等隐私信息

## 踩坑

- macOS `/usr/bin/ar` 对 `debian-binary`（12 字符）会写成 GNU 长名间接表 `#1/20`，导致 deb 无法被 dpkg 识别。改用 `Scripts/makedeb.py` 手工拼 ar 容器（`!<arch>\n` 魔数 + 60 字节头）。
