# Note Corner Trainer · 角落识谱

一个轻量的 Windows 无边框识谱悬浮窗。放在屏幕角落，利用零碎时间练习单音符识读。

![高低音谱号谱面示例](docs/preview.png)

图中为谱面示例；实际悬浮窗每次只显示一个音符。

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
- **练习谱号**：高音谱号（默认）、低音谱号，或两种混合出题。

打开右键菜单期间暂停换题，关闭菜单后按原来的自动模式恢复。

## 当前练习内容

- **高音谱号**：C4～C6，15 个自然音；**低音谱号**：C2～C4，15 个自然音。
- 短五线谱显示对应谱号与一个音符（全音符、二分、四分、八分）。
- 共 **120** 个离线矢量谱面（两种谱号各 60 个）。
- 答案使用固定唱名：**C=do、D=re、E=mi、F=fa、G=sol、A=la、B=si**。
- 跨八度使用相同唱名；当前阶段先练自然音，不加入升降号。
- 从当前谱号的完整题库中**独立、等概率随机抽取**，使用系统随机数源，不使用固定轮换序列。
- 真随机允许连续重复；不同八度也可能显示相同的 do/re/mi 唱名。

## 上传 GitHub

以本目录为仓库根目录，在 IDEA 中提交源码、`scores.json`、文档和许可文件即可。`settings.json`、`node_modules/`、`.idea/`、`*.iml`、日志和生成临时文件均已忽略，不应提交；通过网页上传时也请手动排除。

## 设置保存

窗口位置、大小、置顶状态、练习谱号、换题间隔和答案显示模式保存在本目录的 `settings.json`。

这个文件已加入 `.gitignore`，上传 GitHub 时不会携带个人窗口位置。退出后删除 `settings.json`，下次启动即可恢复默认设置。

## 实现

Windows PowerShell 负责启动及事件处理，WPF 原生窗口负责显示、拖动、右键菜单和定时换题。谱面来自预生成的矢量路径，载入后缓存为冻结的绘图资源，换题时只替换图片引用。

运行时不启动浏览器，也不需要联网或安装第三方运行库。

```text
note-corner-trainer/
├── start.bat               # 双击启动
├── start.ps1               # 原生悬浮窗与菜单逻辑
├── scores.json             # 120 个离线矢量谱面（含高低音谱号）
├── package.json            # 仅用于开发时生成资源和运行检查
├── scripts/
│   ├── generate-scores.mjs # 用 VexFlow 生成高低音谱面
│   ├── normalize-scores.ps1 # 统一视口及留白
│   └── validate-scores.ps1 # 简短的布局与功能检查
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

## 重新生成谱面（开发用途）

普通使用不需要 Node.js。修改谱面资源时，在 Windows 上安装 Node.js 18 或更新版本后运行：

```powershell
npm install
npm run generate
npm test
```

生成过程先用 VexFlow 绘制高低音谱面，再用 WPF 计算实际矢量边界，为所有音高和时值建立统一的、以五线谱为中心的视口，避免谱号切换偏移与加线裁切。测试会检查居中、间距、裁切和运行功能，通常几秒完成。生成过程先写临时文件，全部成功后才替换 `scores.json`，失败时保留原资源。

## 谱面来源

矢量谱面使用 VexFlow 4.2.3 生成，符头等图形来自 Bravura。来源和许可见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
