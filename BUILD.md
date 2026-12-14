# 从源码构建

本项目使用 Godot 4.5.1 标准版、GDScript 和 Forward+。目标是 Windows x64，界面使用 Windows 中文系统字体。运行已打包的游戏不需要安装开发工具。

1. 安装 Godot 4.5.1 并在编辑器中安装同版本导出模板。安装 Python 3.10 或更高版本。
2. 在源码根目录运行 `python restore_assets.py`。脚本只访问 assets.json 列出的 Poly Haven 文件，逐项检查 SHA-256。内容和散列匹配的文件会直接复用。
3. 在 Godot 中导入 project.godot，等待美术资源首次导入完毕。按 F5 运行。
4. 选择项目菜单中的导出，使用 Windows Desktop 预设，创建输出目录后导出 AshenPass.exe。分发时将生成的 .exe 和 .pck 放在一起，附上引擎声明和美术资源来源。

也可以在安装好导出模板后执行以下 PowerShell 命令，将第一行改为本机的 Godot 控制台程序路径。

```powershell
$Godot = "Godot_v4.5.1-stable_win64_console.exe"
python restore_assets.py
New-Item -ItemType Directory -Force ../AshenPass-Win64
& $Godot --headless --path . --import
& $Godot --headless --path . --export-release "Windows Desktop" "../AshenPass-Win64/AshenPass.exe"
```

## 自动检查

在输出目录用 `./AshenPass.exe --audio-driver Dummy -- --tour` 运行脚本化场景检查。它会自动退出，生成独立的 playtest 存档，不读取正常游戏进度。若想保存各检查点画面，可以将环境变量 ASHEN_TEST_PATH 设为已创建的临时目录。检查使用位置跳转和模拟伤害，不用于证明实战难度或长时间稳定性。

## 版本档案

本机保留 Git 标签和每版源码压缩包，首个可玩版本另有完整离线版压缩包。远端 main 按版本提交，源码与本机标签的 Git 文件树一致。外部素材由 assets.json 和 restore_assets.py 锁定，玩家存档、引擎二进制、个人文件及用户参考图不进入 GitHub。
