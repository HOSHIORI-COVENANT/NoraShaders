# NoraShaders 26.4-v1.5.2-beta.2

[![License: CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC_BY--NC--SA_4.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc-sa/4.0/)

NoraShaders 是由 **Hoshiori Covenant** 发布的幻想风格着色器包。

NoraShaders is a fantasy-themed shader pack published by **Hoshiori Covenant**.

## 安装与使用 / Installation

**中文**

1. 下载发布版 ZIP 压缩包。若自行打包，请确保 `shaders/` 文件夹位于压缩包根目录。
2. 将 ZIP 压缩包放入 `.minecraft/shaderpacks/` 目录。
3. 在游戏内的 Iris 光影设置中选择并启用 `NoraShaders`。

**English**

1. Download the release ZIP or create a ZIP with the `shaders/` folder at the top level.
2. Place the ZIP in `.minecraft/shaderpacks/`.
3. Open the Iris shader pack settings in Minecraft, select `NoraShaders`, and enable it.

## 更新日志 / Changelog

<!-- 新版本排在最前。每个版本共用一个标题，先写中文日志，再紧跟对应的英文日志。 -->

### v1.5.2-beta.2

**末地水体光照修复**

1. 修复了末地露天水面在原版天空光为零时缺少天空散射和天体高光的问题。
2. 关闭天体光照后，水底不再出现焦散光斑。

**Water lighting fixes in the End**

1. Fixed an issue that caused exposed water in the End to lose sky scattering and celestial highlights when vanilla skylight was zero.
2. Turning off celestial lighting now also removes caustic patterns from the blocks beneath the water.

### v1.5.2-beta.1

**高清材质包兼容性**

1. 在支持粒子 ID 的 Iris 版本（如 1.12.5）中，雨天的雨滴和入水水花按粒子类型绘制。使用 Faithful 64x 时，水珠大小不再受贴图分辨率影响。
2. 在此模式下，钓鱼波纹保留材质包的外观。Iris 1.12.4 继续使用原版贴图颜色识别水花。

**HD resource pack compatibility**

1. On Iris versions with particle ID support, including 1.12.5, raindrops and water-entry splashes are drawn by particle type during rain. Droplets keep their size when using Faithful 64x.
2. In this mode, fishing ripples retain the resource pack's appearance. Iris 1.12.4 still identifies splashes by the vanilla sprite colors.

### v1.5.1-beta.1

**问题修复**

1. 修复了 Vulkan 渲染下，天空噪声采样接缝错误导致的渲染问题。

**Bug fixes**

1. Fixed visible seams in the sky caused by inconsistent noise sampling when using Vulkan.

### v1.5.0-beta.1

**Minecraft 26.4 适配**

1. 为冰晶添加微弱的蓝色光和环境光照效果。
2. 为脆冰、雕纹浮冰和浮冰砖及其变体添加冰面反射。

**Minecraft 26.4 support**

1. Added a faint blue glow and ambient lighting effects to ice crystals.
2. Added ice reflections to brittle ice, chiseled packed ice, and packed ice bricks and their variants.

### v1.4.0-beta.1

**新增预设**

1. 在 Iris 光影设置的「飘雪」菜单中新增预设方案。
2. 调整了手动调整雪粒子效果设置。

**New preset**

1. Added a preset option to the Snow menu in Iris shader settings.
2. Adjusted the manual snow particle effect settings.

### v1.3.0-beta.1

**天气改进**

1. 新增手动调整雪粒子效果设置。

**Weather improvements**

1. Added manual settings to adjust snow particle effects.

### v1.2.1-alpha.1

**问题修复**

1. 修复了第一人称视角下玩家阴影显示异常的问题。

**Bug fixes**

1. Fixed an issue that caused the player's shadow to render incorrectly in first-person view.

### v1.2.0-alpha.1

**新增效果**

1. 为灯笼的灯面添加了发光效果。

**New effects**

1. Added a glow to lantern panes.

### v1.1.0-alpha.1

**照明改进**

1. 提高了末地烛的亮度。
2. 改进了蜡烛点燃后的发光效果。

**Lighting improvements**

1. Increased the brightness of end rods.
2. Improved the glow of lit candles.

## 授权许可 / License

- **项目原创内容**：采用 [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/) 许可协议，完整条款见 [LICENSE](./LICENSE)。
  - 允许在非商业前提下分发与修改（包括纳入免费、非商业性质的整合包或客户端），分享时请保留署名 `NoraShaders (Hoshiori Covenant)`、版权与许可声明，注明所做修改，并遵守相同方式共享（ShareAlike）条款。
  - 禁止对光影包、源码或其修改版进行任何商业性质的分发或使用。
- **影像创作的额外许可**：允许使用 NoraShaders 渲染游戏画面制作、发布和商业化截图、视频、直播、评测及展示内容（含广告、平台分成、订阅、打赏与赞助），且创作者无需因此将影像作品按 CC BY-NC-SA 4.0 授权。
- **第三方声明**：包含或参考的第三方代码、公开实现与算法出处详见 [THIRD_PARTY_NOTICES.txt](./THIRD_PARTY_NOTICES.txt)。
- **免责说明**：本项目与 Mojang、Microsoft、Iris 及其他第三方项目无从属或官方合作关系。

> See [LICENSE](./LICENSE) for the English license summary, permissions for rendered media, and the CC BY-NC-SA 4.0 terms. See [THIRD_PARTY_NOTICES.txt](./THIRD_PARTY_NOTICES.txt) for third-party licenses and credits.
