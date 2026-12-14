# 青阈｜智能温室规则编排与仿真

《移动应用开发基础》主题三。青阈是基于 ArkTS 和 ArkUI 的本地温室控制台。用户可以应用模拟环境，手动切换排风扇、雾化器和补光灯，或者通过自定义规则自动控制设备。

## 使用

1. 在「温室」应用预设环境，或调整温度、湿度和光照。三种默认规则分别对应高温、干燥和低光。
2. 在「规则」添加或编辑条件和动作，可单独启停规则。列表靠前的规则在同一设备上优先。
3. 在「记录」检查命中条件和实测读数。记录会说明设备已切换、已处于目标状态或因优先级跳过。
4. 关闭应用进程后重新打开，环境、设备、规则和最近 20 条日志由 Preferences 恢复。

## 开发与运行

- DevEco Studio 5.0.13.240，HarmonyOS 5.0.5 SDK（API 17）。
- 在 DevEco Studio 中打开本目录，同步工程后选择 HarmonyOS 手机模拟器，运行 `entry`。真机调试使用自己的调试签名。
- 可用 DevEco Studio 自带的 Hvigor 执行 `assembleHap --no-daemon`。本地签名由安装目标的调试配置决定。

## 需求和测试

- [软件需求说明书](docs/requirements.md)
- [Mock 测试结果](docs/mock-test.log)
- 用 Node.js 24 执行 `node --disable-warning=ExperimentalWarning --test tests/scene-engine.test.mjs`。测试直接调用工程中的 ArkTS 领域代码。

## 模拟器运行

| 温室面板 | 规则表单 | 联动记录 |
| --- | --- | --- |
| <img src="docs/screenshots/dashboard.png" alt="高温触发排风扇开启" width="190"> | <img src="docs/screenshots/editor.png" alt="设置温度阈值和目标设备" width="190"> | <img src="docs/screenshots/logs.png" alt="记录高温排风及冲突跳过原因" width="190"> |

[查看模拟器操作录屏](docs/demo.mp4) · [操作及重启验证记录](docs/simulator-test.md)
