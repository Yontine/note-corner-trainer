# Note Corner Trainer · 角落识谱

一个轻量的 Windows 无边框识谱悬浮窗。放在屏幕角落，利用零碎时间练习单音符识读。

![悬浮窗预览](docs/preview.png)

## 启动

下载完整目录，双击 **`start.bat`** 即可。

- Windows 10 / 11，使用系统自带的 Windows PowerShell 5.1 和 .NET Framework WPF。
- 无需安装 Node.js、Python、浏览器外壳或 .NET SDK；运行时完全离线。
- 保持 `start.bat`、`start.ps1` 和 `scores.json` 位于同一目录。
- 默认置顶，每 **4 秒**换题；再次启动不会重复创建悬浮窗。

## 操作

| 操作 | 功能 |
| --- | --- |
| 左键拖动 | 移动悬浮窗，松开后保存位置 |
| 单击 | 显示 / 隐藏当前音符的唱名 |
| 空格 | 立即换一题 |
| Enter | 显示 / 隐藏唱名 |
| 右键 | 打开设置菜单 |
| 右键 → 退出 | 关闭悬浮窗 |

右键菜单可以设置：

- **窗口置顶**：随时开启或取消。
- **自动换题**：开启或暂停；关闭自动模式后可用空格换题。
- **换题间隔**：2、4、6、10 或 15 秒。
- **窗口大小**：小 **96×88**、标准 **112×104**、大 **144×128**，单位为逻辑像素，随 Windows 显示缩放适配。
- **始终显示唱名**：默认关闭，适合先认读、再点击核对答案。

打开右键菜单期间暂停换题，关闭菜单后按原来的自动模式恢复。

## 当前练习内容

- 使用**高音谱表音位**，范围为 **C4～C6**，包含 15 个自然音。
- 为节省空间，省略谱号，只显示短五线谱和一个音符。
- 包含全音符、二分音符、四分音符、八分音符，共 60 个矢量谱面。
- 答案使用固定唱名：**C=do、D=re、E=mi、F=fa、G=sol、A=la、B=si**。
- 跨八度使用相同唱名；当前阶段先练自然音，不加入升降号。
- 换题时避免连续出现同一音高。

## 上传 GitHub

以本目录为仓库根目录提交源码、`scores.json`、文档和许可文件即可。个人设置 `settings.json` 和日志均已列入 `.gitignore`；通过网页上传时，请手动排除这些本地运行数据。

## 设置保存

窗口位置、大小、置顶状态、换题间隔和答案显示模式保存在本目录的 `settings.json`。

这个文件已加入 `.gitignore`，上传 GitHub 时不会携带个人窗口位置。退出后删除 `settings.json`，下次启动即可恢复默认设置。

## 实现

Windows PowerShell 负责启动及事件处理，WPF 原生窗口负责显示、拖动、右键菜单和定时换题。谱面来自预生成的矢量路径，载入后缓存为冻结的绘图资源，换题时只替换图片引用。

运行时不启动浏览器，也不需要联网或安装第三方运行库。

```text
note-corner-trainer/
├── start.bat               # 双击启动
├── start.ps1               # 原生悬浮窗与菜单逻辑
├── scores.json             # 60 个离线矢量谱面
├── README.md
├── THIRD_PARTY_NOTICES.md
├── licenses/               # 谱面来源的第三方许可
├── docs/preview.png
└── .gitignore
```

## 开发检查

在本目录运行：

```powershell
# 校验所有离线矢量资源
powershell -NoProfile -STA -ExecutionPolicy Bypass -File .\start.ps1 -ValidateOnly

# 检查换题、唱名、置顶、间隔、大小、退出；不改动个人设置
powershell -NoProfile -STA -ExecutionPolicy Bypass -File .\start.ps1 -SelfTest
```

## 谱面来源

矢量谱面使用 VexFlow 4.2.3 生成，符头等图形来自 Bravura。来源和许可见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
