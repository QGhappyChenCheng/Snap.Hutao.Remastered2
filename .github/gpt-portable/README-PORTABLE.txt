Snap Hutao Remastered GPTRefrash 0.2.6.261226
Windows x64 便携版

首次使用
将完整包解压到有写入权限的独立目录，从根目录启动 Snap.Hutao.Portable.exe。
个人数据位于 Snap.Hutao.Data。升级、迁移或回退前请退出程序并备份此目录。
如从 GPT 归档版 0.2.0 迁移，请使用新目录和完整包，保留原目录作为备份。

帧率设置
前台目标默认 120 FPS，前后台可设置范围均为 10–240 FPS。
后台限帧默认关闭，启用时缺省目标为 10 FPS。滑块和输入框使用相同范围。
已有有效帧率和明确保存的开关会保留。过高或过低的目标会按边界处理。
新配置和新预设默认关闭自定义视野（FOV）和禁用角色虚化，功能总开关仍默认关闭。
如仅需要帧率功能，请检查原有预设，确保其他旧版功能均已关闭。
仅使用帧率功能时不会加载 FullTrust.exe、Snap.ContentDelivery 或 UnlockerIsland_*.dll。
这不代表游戏官方支持第三方工具，亦无法保证账号安全。请遵守游戏使用条款。
窗口模式、分辨率、显示器和 HDR 可用现有启动选项或系统设置调整。

升级
根目录的 Update-Portable.cmd 和启动器均从以下仓库检查更新。
https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/latest
本版更新脚本会验证下载包的 SHA-256。缺少校验值或校验失败时停止安装。
增量包沿用本地离线图像和元数据。首次安装或缺少离线资源时请用完整包。

旧版组件迁移
恢复在本机常用胡桃目录查找已有组件。更新时保留个人数据和现有有效文件，
只补齐符合要求的本地文件，校验复制结果并更新本地 SHA-256 清单。
0.2.5 的旧更新器没有同步步骤，因此升级后的首次启动也会检查是否需要补做。
已是最新版时，重新运行本版 Update-Portable.cmd 也会进行同步。仅检查版本不会改动文件。
同步不需要启动旧程序，也不会从旧仓库下载组件。请只保留来自可信来源的本地安装。
没有本地有效副本时不会凭空补齐组件，也不保证旧组件与新游戏版本兼容。
本程序未进行代码签名。下载后可使用发布页 SHA256SUMS.txt 核对文件。
登录、游戏和实时数据仍需要网络。离线资源为 7.3 快照。

开源许可
程序许可证见 LICENSE.txt。
独立帧率组件沿用 34736384/genshin-fps-unlock v3.6.1（MIT）。
https://github.com/34736384/genshin-fps-unlock/releases/tag/v3.6.1
原许可证随包附于 App\FpsUnlocker\LICENSE-genshin-fps-unlock.txt。
