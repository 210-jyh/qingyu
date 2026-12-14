# HarmonyOS 模拟器验证

DevEco Studio 5.0.13.240 的 Hvigor 构建成功。测试包安装到 Huawei Phone 模拟器（HarmonyOS 5.0.5，API 17）。

| 操作 | 实际结果 | 证据 |
| --- | --- | --- |
| 从初始温度 26 °C 点击「午后高温」 | 温度变为 34 °C，排风扇显示运行中 | [温室](screenshots/dashboard.png) |
| 新建规则 CoolDown，温度 ≥ 30 °C 时关闭排风扇 | 规则以第 4 优先级保存 | [表单](screenshots/editor.png)、[规则列表](screenshots/rules.png) |
| 再次应用「午后高温」 | 日志记录设备状态已达，CoolDown 因高温排风规则先处理而跳过 | [记录](screenshots/logs.png) |
| 执行 `aa force-stop com.qingyu.greenhouse`，通过 `pidof` 确认进程结束后重开 | 恢复 34 °C、风扇运行中、CoolDown 规则和冲突记录 | [恢复面板](screenshots/restored.png)、[恢复规则](screenshots/restored-rules.png)、[恢复日志](screenshots/restored-logs.png) |

[完整操作录屏](demo.mp4)

