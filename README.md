# Reanimation Inc. — 绷带升级按钮修复

**Blue Bandage / Hemostasis Upgrade Button Fix**

这是一个非官方社区修复，不隶属于 Nuclear Games，也不包含任何游戏本体文件。

本修复针对 Steam 构建 4350587（Unity 2018.3.0f2）。相关中文汉化补丁见：https://github.com/Aporiaing/reanimation-inc-zh-cn 。该汉化补丁针对同一构建 4350587 制作，修改的是 `resources.assets`；本修复修改的是 `level0`。

它修复 Steam 构建 4350587 中一个很影响后期流程的 UI 问题：点击左下角蓝色绷带图标时，实际弹出的却是橙色“课程”页面，导致止血升级入口几乎无法使用。

## 问题原因

游戏使用 Unity 2018.3.0f2。左下角蓝色 `BloodStop` 按钮的脚本和点击事件本身没有问题。

左上角金色齿轮 `Course` 按钮的 `Image` 启用了 `PreserveAspect`，所以画面上它只显示成一个小圆。然而它的 `RectTransform` 尺寸是 `50.9 × 853.5`，射线检测会按整个竖长矩形计算，而不是按图片中可见的圆形计算。缩放后，这个点击矩形约为 `96.6 × 1618.9`，完全覆盖了蓝色绷带按钮约 `67 × 71` 的点击矩形。金色齿轮在 UI 层级中又位于蓝色按钮之后，因此 Unity 把点击交给了金色齿轮。

## 致所有玩家

以游戏开发者的态度来看，我不认为这款游戏值 5 USD。如果可以，我希望每一位找到该补丁的玩家都给它一个差评。一个极其简单的按钮触发区域覆盖问题，却作为会严重影响后期正常游玩的恶性 bug 持续存在；游戏评测和社区中一直有玩家反馈，而开发者从未回应。Dmitrii Lomakin 根本没有考虑 PC 玩家。

## 修复内容

修复只改一个 Unity 场景资源：

| 项目 | 值 |
| --- | --- |
| 文件 | `Reanimation inc_Data/level0` |
| 对象 | `RectTransform`，`path_id = 5561` |
| 路径 | `3DModel/Canvas/Course` |
| 字段 | `m_SizeDelta.y` |
| 文件偏移 | `1025112` / `0x000FA458` |
| 原值 | `853.5f`（`00 60 55 44`） |
| 新值 | `50.9f`（`9A 99 4B 42`） |

修改后，齿轮按钮的点击区域与它可见的圆形一致。原本 `PreserveAspect` 已经让画面圆形受宽度 `50.9` 限制，所以图形的外观、大小和位置都不变。

整个修复只改变 `level0` 中的 **4 个字节**。不修改 `Assembly-CSharp.dll`、中文汉化补丁使用的 `resources.assets`、可执行文件或游戏存档。脚本不联网、不需要管理员权限，也不会附带或下载游戏内容。

## 快速使用

先完全退出游戏，然后任选一种方式。

### 方式一：双击脚本

1. 获取本仓库到本机。直接下载 ZIP 时请先完整解压。
2. 双击 `Apply-Fix.cmd`。
3. 看到 `Finished successfully.` 后即可从 Steam 正常启动游戏。

- `Check-Status.cmd`：查看游戏文件是否已修复。
- `Restore-Fix.cmd`：恢复原始游戏文件。

### 方式二：命令行

在本仓库目录打开 PowerShell：

```powershell
# 查看状态
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Reanimation-BleedButtonFix.ps1 -Action Status

# 安装修复
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Reanimation-BleedButtonFix.ps1 -Action Apply

# 恢复原版
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Reanimation-BleedButtonFix.ps1 -Action Restore
```

脚本通常会通过 Steam 的安装信息和游戏库配置自动找到游戏。如果自动查找失败，请指定游戏根目录：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Reanimation-BleedButtonFix.ps1 `
  -Action Apply -GameDir "D:\SteamLibrary\steamapps\common\Reanimation Inc"
```

也可以直接指定场景文件：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Reanimation-BleedButtonFix.ps1 `
  -Action Apply -LevelFile "D:\SteamLibrary\steamapps\common\Reanimation Inc\Reanimation inc_Data\level0"
```

## 适用范围与安全校验

当前修复针对已知的 Steam 构建 4350587（Unity 2018.3.0f2）原始场景布局。脚本只接受下列两个完整文件指纹：

| 状态 | `level0` SHA-256 |
| --- | --- |
| 原始文件 | `77e1b9cc0092e7b6b54a7d9df0e38ee7c440a6bc40f2e99c2799a6355f4dd37c` |
| 修复文件 | `07a93e4b677a93e4ef2dc2d3ee9597d70338a88a01e0bfeb1fb65cb8fe0aa21b` |

脚本的行为：

| 文件状态 | `Apply` | `Restore` |
| --- | --- | --- |
| 已知原始文件 | 写入修复并核对 SHA-256 | 提示无需恢复 |
| 已知修复文件 | 提示已经安装，不重复写入 | 恢复原文件并核对 SHA-256 |
| 未知文件 | 停止，不写入任何字节 | 停止，不写入任何字节 |

如果游戏更新、使用其他版本，或 `level0` 被其他模组改动，脚本会报告 `State: Unknown` 并停止。这样可以避免把针对旧版布局的偏移误写到新版文件中。

## 验证结果

在原版和修补版上使用同一存档、同一分辨率进行了实机验证：

- 修补前点击蓝色圆心，弹出橙色“课程 2”页面，确认点击被金色齿轮截获。
- 修补后点击蓝色圆心，正常打开蓝顶“止血”升级页。
- 修补后点击金色齿轮，仍正常打开橙色“课程”页。
- 车库内按钮的可见大小、位置和布局没有变化。
- 二进制对比确认 `level0` 只有偏移 `1025112–1025115` 的 4 个字节变化，文件长度不变。

## 常见问题

### 页面能打开了，为什么还是不能购买第二级？

这是游戏原本的价格条件。`BloodStop.Price2 = 500`、`Price3 = 1500`。新存档初始 `Blood = 1`，也就是已经拥有第一级；只有金钱达到 500$ 才能买第二级。例如存档只有 224$ 时不能购买属于正常逻辑。本修复只解决按钮被遮挡，不修改价格、金钱或升级数据。

### Steam 验证文件或更新游戏后失效了怎么办？

Steam 可能重写 `level0`。退出游戏后重新运行 `Apply-Fix.cmd` 即可。如果新版文件指纹未被脚本识别，脚本会安全停止；此时需要重新分析新版布局。

### 中文汉化补丁有冲突吗？

修复已在一个使用中文汉化补丁的安装上验证。上文提到的中文汉化补丁针对同一构建 4350587 制作，修改的是 `resources.assets`，本修复修改的是 `level0`，两者互不覆盖。其他汉化或模组如果改写了 `level0`，SHA-256 校验会识别出来。

### 如何确认脚本做了什么？

主脚本是不依赖第三方模块的纯文本 PowerShell。它只读取并改写 `level0` 的 4 个字节，并在写入前后核对完整 SHA-256。没有原始游戏文件被包含在本仓库中。

---

## English

### What this fixes

This is an unofficial patch for Steam build 4350587 of *Reanimation Inc.* (Unity 2018.3.0f2). Clicking the blue bandage icon incorrectly opens the orange course window because the gold gear button has an oversized rectangular hitbox that completely covers the blue button. The hitbox is much taller than the visible circular icon because its `Image` uses `PreserveAspect`.

The patch changes only `m_SizeDelta.y` on `RectTransform path_id=5561` (`3DModel/Canvas/Course`) in `Reanimation inc_Data/level0`:

```text
file offset: 1025112 (0x000FA458), 4 bytes
before:     00 60 55 44  (853.5f)
after:      9A 99 4B 42  (50.9f)
```

The visible icon is unchanged. Only its oversized clickable rectangle is corrected. No executable, DLL, localization asset, save data, or game content is included or modified.

### A Note to All Players

From a game-development standpoint, I do not believe this game is worth $5 USD. If you can, I hope every player who finds this patch leaves a negative review. A trivially simple hitbox-overlap bug has persisted as a severe late-game progression issue; players have repeatedly reported it in reviews and community discussions, yet the developer has never responded. Dmitrii Lomakin did not consider PC players at all.

### Usage

Exit the game completely, extract the repository if you downloaded a ZIP, then double-click:

- `Apply-Fix.cmd` — install the fix.
- `Check-Status.cmd` — show whether the target file matches the original or patched release.
- `Restore-Fix.cmd` — restore the original file.

Or use Windows PowerShell:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Reanimation-BleedButtonFix.ps1 -Action Status
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Reanimation-BleedButtonFix.ps1 -Action Apply
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Reanimation-BleedButtonFix.ps1 -Action Restore
```

The script locates Steam installations automatically. For a custom location, pass `-GameDir "D:\SteamLibrary\steamapps\common\Reanimation Inc"` or `-LevelFile "<path to level0>"`.

Known file hashes:

| State | `level0` SHA-256 |
| --- | --- |
| Original | `77e1b9cc0092e7b6b54a7d9df0e38ee7c440a6bc40f2e99c2799a6355f4dd37c` |
| Patched | `07a93e4b677a93e4ef2dc2d3ee9597d70338a88a01e0bfeb1fb65cb8fe0aa21b` |

The script refuses unknown versions, is idempotent, requires no administrator rights or third-party modules, and verifies the complete SHA-256 after writing. Steam updates or “Verify integrity of game files” may restore `level0`; run `Apply-Fix.cmd` again after the game is closed.

The patch affects interaction only. Upgrade prices remain unchanged: level 2 costs 500$ and level 3 costs 1500$. A fresh game already owns level 1, so the second level cannot be purchased until the player has at least 500$.

The Chinese localization patch mentioned at the top targets the same build 4350587 and modifies `resources.assets`; this fix modifies `level0`. They do not overwrite each other. If another localization or mod rewrites `level0`, the SHA-256 check will detect it.

Verified in-game on an installation using a Chinese localization patch: the blue icon now opens the blue hemostasis upgrade panel, while the gold gear still opens the orange course panel. No save-game values were changed by the fix.