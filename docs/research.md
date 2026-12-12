# 方向调研与选择

## 调研结论

本项目放弃此前未发布的笔记草稿，重新选择「星潮」：全中文、可触摸的宇宙引力艺术沙盒。用户拖动引力核心，实时改变大规模星尘的轨道与尾迹；可切换场景、调节物理参数、保存本机作品，并用中文让 Apple 智能生成新场景参数。

## 外部依据

- Apple 2026 设计大奖将“出色互动”授予 Moonlitt，特别提到简单直观的操作与 Liquid Glass 集成；这支持以直接操纵而非复杂表单承载天文主题。
  https://www.apple.com.cn/newsroom/2026/06/apple-reveals-winners-of-the-2026-apple-design-awards/
- 同一奖项将“视觉图像”授予 Tide Guide，肯定全屏动态图表、海洋与天空配色、Liquid Glass；这支持全屏实时画面配合少量悬浮控件的方向。
  同上。
- Apple 将 Metal 定义为面向高级 3D 图形与 GPU 并行计算的官方框架，并支持在模拟器中创建和测试 Metal App，适合星尘模拟和自定义着色器。
  https://developer.apple.com/cn/documentation/metal
- Apple 的 Metal 4 资料说明其面向高要求游戏与专业 App，可组合计算与渲染；本项目首版采用兼容性更广的 MetalKit、计算管线和自定义片元着色，不依赖只有新设备才有的高级特性。
  https://developer.apple.com/videos/play/wwdc2025/205/
- Foundation Models 在 iOS 26 起提供系统语言模型，可在本机生成结构化内容；运行前必须检查设备可用性。
  https://developer.apple.com/documentation/foundationmodels

## 候选比较

- 笔记/记账：成熟模板过多，难以满足本轮视觉与技术上限，排除。
- 传统星图：资料、定位和星表是主要复杂度，容易变成已有产品的缩小版，排除。
- 音频可视化：依赖麦克风与实体声音环境，云端截图和自动验收不充分，排除。
- 引力艺术沙盒：GPU 并行模拟、轨道物理、辉光与色彩、直接触摸、AI 参数生成能形成统一核心；核心可离线运行并可重复截图，选定。

## 质量边界

“顶级”作为设计与迭代目标，不以主观口号代替验收。必须实际编译、运行测试、读取主要页面截图，并对照目标画面完成三轮视觉迭代。模拟器结果不能证明真机帧率或 Apple 智能可用。
