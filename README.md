# 《黯渊行者》

一款暗黑地牢风格的文字冒险应用：在低语与血肉之间做出选择，用生命、理智与同伴的信任，换一条通往深渊尽头的路。

- 平台：HarmonyOS（ArkTS / ArkUI，Stage 模型，API 17）
- 工程：DevEco Studio 5.0.13，HarmonyOS SDK 5.0.5
- 包名：`com.example.mistlantern`
- 当前状态：核心玩法、剧情、UI、持久化均已完成，可编译运行

## 功能

- **15 个剧情节点**：10 个主线场景 + 5 个结局节点，主线无环，所有选项都有明确去向。
- **双身世**：开局选择「没落贵族」或「疯狂学者」，后续多个节点会解锁专属选项。
- **三人小队**：十字军、修女、强盗各有独立血量与存活状态；修女可安抚回理智，强盗会贪财触发陷阱，十字军会在致命伤时替主角挡下攻击。
- **压力与判定**：理智扣除带 1.5 倍压力系数；理智归零时 20% 触发【美德】、80% 触发【疯狂】。疯狂会攻击随机存活队友，并以弹窗明确提示。
- **物品与目标选择**：治疗药水可对主角或任一队友使用，镇静剂用于主角；使用后数量、血条与存档立即更新。
- **四种主要结局**：独自逃生、灯火同归（全队完美）、以身为祭、全军覆没；旧版结局节点保留兼容。
- **自动存档**：使用 Preferences 保存完整快照（进度、HP、理智、身世、队友、物品、历史），关闭应用后重新打开可继续。
- **即时状态刷新**：HP / 理智 / 队友血条 / 物品数量在每次选择或使用物品后立刻更新；阵亡队友会灰显并标注“已阵亡”。

## 运行截图

| 首页 | 剧情与选项 |
| --- | --- |
| ![首页](docs/screenshots/01-home.jpeg) | ![剧情](docs/screenshots/02-gate.jpeg) |

| 疯狂判定 | 美德判定 |
| --- | --- |
| ![疯狂](docs/screenshots/03-affliction.jpeg) | ![美德](docs/screenshots/04-virtue.jpeg) |

| 队友阵亡 | 结局 |
| --- | --- |
| ![阵亡](docs/screenshots/05-fallen.jpeg) | ![结局](docs/screenshots/06-ending.jpeg) |

## 项目演示

运行录屏已上传百度网盘：

- 文件名：`Emulator 2026-12-08 20-17-57.mp4`
- 链接：https://pan.baidu.com/s/12igMMQDsT7bHePfRJhnh4g?pwd=xnse
- 提取码：`xnse`

## 开发环境

- DevEco Studio 5.0.13（Build `DS-233.14475.28.36.5013240`）
- HarmonyOS SDK 5.0.5（API 17）
- hvigor / ohpm 使用 DevEco Studio 自带版本
- 模拟器：Huawei Phone（HarmonyOS 5.0.5，1260 × 2720）

## 运行方式

1. 用 DevEco Studio 打开项目根目录。
2. 等待 Sync 完成；如提示签名，使用 DevEco 的自动签名或已有调试证书。
3. 选择模拟器或真机，运行 `entry` 模块。
4. 首次启动进入首页，点击「直面深渊」开始；有存档时「重走旧路」可继续。

命令行构建（Windows）：

```powershell
$env:DEVECO_SDK_HOME='D:\Program Files\Huawei\DevEco Studio\sdk'
$env:JAVA_HOME='D:\Program Files\Huawei\DevEco Studio\jbr'
& 'D:\Program Files\Huawei\DevEco Studio\tools\node\node.exe' `
  'D:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.js' `
  --mode module -p module=entry@default -p product=default `
  -p requiredDeviceType=phone assembleHap --no-daemon
```

产物：`entry/build/default/outputs/default/entry-default-unsigned.hap`。

## 目录结构

```text
entry/src/main/ets/
├── common/Theme.ets               # 暗黑主题色
├── entryability/EntryAbility.ets  # 启动入口，初始化 SaveService
├── logic/
│   ├── GameEngine.ets             # 选项结算、压力判定、队友/物品逻辑
│   └── SaveService.ets            # Preferences 存档 / 读档 / 旧档兼容
├── model/
│   ├── GameData.ets               # 数据模型、常量、初始状态
│   ├── StoryRepository.ets        # 15 个剧情节点与条件过滤
│   └── TestStory.ets              # 引擎测试用剧情
└── pages/
    ├── Index.ets                  # 首页 / 继续游戏
    ├── GamePage.ets               # 剧情、队伍、物品、压力弹窗
    └── EndingPage.ets             # 结局展示
```

## 稳定测试路径

- **必定美德**：新游戏 → 选「疯狂学者」→ 荆棘之门选「让修女向旧神祈祷」→ 低语回廊选「让十字军举盾开路」→ 血肉祭坛选「握住修女的手，一起直视心脏」。该选项理智扣除 120，必定归零并触发美德，理智恢复至 65。
- **必定疯狂**：新游戏 → 选「没落贵族」→ 荆棘之门选「以家族真名命令门扉」→ 低语回廊选「用锈钥打开铁门」→ 血肉祭坛选「贵族割破手掌」→ 殉葬坑选「绕开」→ 断魂桥选「贵族报出家族真名」→ 无光礼拜堂选「从侧门悄悄离开」→ 圣物库任选 → 骸骨王座选「坐上骸骨王座」。该选项必定触发疯狂，并随机攻击一名存活队友。
- **完美结局**：保持三人存活抵达终幕，选「带全队从裂隙撤离」。
- **独自逃生**：终幕选「独自跃入裂缝」。
- **自我献祭 / 全军覆没**：终幕选「留下断后」或「引爆祭坛」。

## 测试

逻辑层使用独立 TypeScript 镜像测试，覆盖：

- 15 个节点 id 唯一、`nextNodeId` 全部存在、剧情无环；
- 双身世、钥匙、指定队友、全队存活的条件过滤；
- 美德 65 / 疯狂 50、疯狂随机攻击、十字军格挡、强盗扣药水；
- 四种主要结局可达与结算字段。

当前结果：**50 passed / 0 failed**。构建：`BUILD SUCCESSFUL`。
