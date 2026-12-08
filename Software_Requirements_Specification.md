# 《黯渊行者》软件需求说明书

## 1. 项目概述

| 项目 | 内容 |
| --- | --- |
| 作品名称 | 黯渊行者（MistLantern） |
| 指定主题 | 主题一：交互式剧情探索与多分支决策系统 |
| 开发平台 | HarmonyOS 5.0.5（API 17），ArkTS / ArkUI，Stage 模型 |
| 开发工具 | DevEco Studio 5.0.13 |
| 项目定位 | 暗黑地牢风格的文字冒险应用，选择会影响生命、理智、队友、物品与结局 |
| 完成方式 | 刘星宇独立完成，无其他小组成员 |

应用以“剧情节点 + 条件选项 + 状态机 + 本地存档”为核心：玩家带领十字军、修女、强盗组成的小队，从废弃营地出发，经过荆棘之门、低语回廊、血肉祭坛、殉葬坑、断魂桥、无光礼拜堂、圣物库、骸骨王座，最终在深渊边缘做出结局选择。

## 2. 功能需求

### 2.1 功能模块划分

| 模块 | 功能说明 |
| --- | --- |
| 首页与存档 | 展示标题、存档状态；开始新游戏或继续旧路；读取上次 HP / 理智 |
| 剧情与选择 | 渲染当前节点标题、正文、可选选项；条件不满足的选项灰显并给出原因 |
| 压力判定 | 理智扣除按 1.5 倍结算；归零时 20% 美德、80% 疯狂；弹窗提示结果 |
| 队友系统 | 十字军、修女、强盗独立血量与存活状态；修女安抚、强盗贪财、十字军挡致命伤 |
| 物品系统 | 治疗药水对主角或队友使用，镇静剂对主角使用；数量与血条即时刷新 |
| 结局系统 | 独自逃生、灯火同归、以身为祭、全军覆没四类主要结局，另有旧版兼容结局 |
| 数据持久化 | 每次选择或使用物品后保存完整快照；重启后恢复进度、队伍、物品与历史 |
| 模块自检 | 独立 TypeScript 测试镜像，覆盖剧情结构、条件过滤、压力判定、格挡、物品与结局 |

### 2.2 主要用户流程

1. 启动应用，`EntryAbility.onCreate` 初始化 `SaveService`。
2. 首页读取存档：无存档时“重走旧路”置灰；有存档时显示上次 HP / 理智。
3. 进入剧情页，页面调用 `StoryRepository.choicesFor()` 获取当前可用选项。
4. 玩家点击可用选项，`GameEngine.choose()` 完成条件校验、生命/理智结算、队友与物品处理、压力判定、结局判定。
5. 页面用返回的 `EngineResult.state` 整体替换 `@State`，刷新 HP、理智、队友血条、物品数量。
6. 每次结算后调用 `SaveService.saveState()` 写入 Preferences；进入结局页后仍可返回首页重开或继续。

## 3. 整体架构

### 3.1 三层架构

```mermaid
flowchart TB
  UI["表现层 ArkUI<br/>Index 首页 / GamePage 剧情页 / EndingPage 结局页"]
  LOGIC["业务逻辑层 纯 ArkTS<br/>GameEngine 规则引擎 / SaveService 存档服务"]
  DATA["数据层<br/>GameData 数据模型 / StoryRepository 剧情仓库 / Preferences 本地存储"]
  UI -->|"GameState + 选项下标"| LOGIC
  LOGIC -->|"EngineResult"| UI
  LOGIC -->|"读取节点 / 过滤选项"| DATA
  LOGIC -->|"JSON 快照"| DATA
```

- **表现层**：只负责渲染与交互，不直接改游戏规则，不直接读写 Preferences。
- **业务逻辑层**：`GameEngine` 是无 UI 依赖的纯逻辑；`SaveService` 封装 Preferences 的初始化、保存、读取、清理与旧档归一化。
- **数据层**：`GameData` 定义类型、常量与工具函数；`StoryRepository` 维护 15 个节点及条件过滤；Preferences 保存 JSON 快照。

### 3.2 模块职责与依赖

| 模块 | 主要职责 | 依赖 |
| --- | --- | --- |
| Index | 首页、存档预览、新游戏/继续 | SaveService、Theme |
| GamePage | 剧情渲染、选项、队伍面板、物品栏、压力弹窗 | GameEngine、StoryRepository、SaveService |
| EndingPage | 按 endingId 展示结局与统计 | GameData、Theme |
| GameEngine | 选项结算、压力判定、十字军格挡、物品使用、结局判定 | GameData、StoryRepository |
| StoryRepository | 节点查询、按钥匙/身世/队友/全队条件过滤选项 | GameData |
| GameData | 数据结构、常量、初始状态、克隆与数值工具 | 无 |
| SaveService | Preferences 初始化、保存、读取、清理、旧档兼容 | GameData、Preferences |
| EntryAbility | 应用入口、初始化存档服务、加载首页 | SaveService、Index |

## 4. 成员分工

本项目为个人独立完成，无其他小组成员。

| 成员 | 分工 |
| --- | --- |
| 刘星宇（20240313205，24物联2班） | 需求分析、架构设计、数据模型、剧情仓库、规则引擎、存档服务、三个页面、测试、README、报告与演示 |

## 5. 模块接口

### 5.1 剧情仓库 `StoryRepository`

| 方法 | 输入 | 输出 | 异常/边界 |
| --- | --- | --- | --- |
| `getNode(id: string)` | 节点 id | `StoryNode \| null` | id 不存在返回 `null` |
| `getStartNode()` | 无 | `StoryNode` | 返回首个节点 `camp` |
| `allNodes()` | 无 | `StoryNode[]` | 返回节点数组副本 |
| `choicesFor(state, nodeId)` | `GameState`、节点 id | `Choice[]` | 节点不存在返回空数组；按钥匙、身世、指定队友存活、全队存活过滤 |

### 5.2 规则引擎 `GameEngine`

| 方法 | 输入 | 输出 | 异常/边界 |
| --- | --- | --- | --- |
| `choose(state, choiceIndex, nodes?, rng?)` | 当前状态、选项下标；`nodes/rng` 仅测试注入 | `EngineResult` | 已结束、节点缺失、下标越界、缺钥匙返回 `ok=false`，原状态不变 |
| `useItem(state, itemId, targetId)` | 状态、物品 id、目标 id | `EngineResult` | 无物品、目标非法、满血/满理智不消耗 |
| `canChoose(state, choiceIndex, nodes?)` | 状态、下标 | `boolean` | 越界或条件不满足返回 `false` |
| `isFinished(state)` | 状态 | `boolean` | 主角/队友全灭、到达结局或 `endingId` 非空时为 `true` |

### 5.3 存档服务 `SaveService`

| 方法 | 输入 | 输出 | 异常/边界 |
| --- | --- | --- | --- |
| `init(context: common.Context)` | Ability 上下文 | `boolean` | Preferences 获取失败返回 `false` |
| `isReady()` | 无 | `boolean` | 未初始化返回 `false` |
| `saveState(state)` | 完整 `GameState` | `boolean` | `putSync + flush` 异常返回 `false` |
| `loadState()` | 无 | `GameState \| null` | 空档、JSON 损坏、关键字段缺失或 NaN 返回 `null` |
| `clearState()` | 无 | `boolean` | 删除键并 flush，异常返回 `false` |

## 6. 数据结构

| 结构 | 关键字段 | 说明 |
| --- | --- | --- |
| `GameState` | `currentNodeId`、`hp`、`sanity`、`hasKey`、`heroAlive`、`background`、`endingId`、`teammates`、`items`、`history` | 完整游戏快照，可直接 JSON 序列化 |
| `Teammate` | `id`、`name`、`role`、`hp`、`maxHp`、`alive` | 队友身份、血量与存活状态 |
| `GameItem` | `id`、`name`、`kind`、`count`、`healHp`、`healSanity` | `kind` 为 `heal` / `calm`，对应药水与镇静剂 |
| `StoryNode` | `id`、`title`、`text`、`choices` | 一个剧情节点及其选项 |
| `Choice` | `text`、`nextNodeId`、`effect`、`requiresKey`、`requiresBackground`、`requiresAlive`、`requiresAllAlive` | 选项文案、去向、效果与四类显示条件 |
| `ChoiceEffect` | `hp`、`sanity`、`hasKey`、`teamHp`、`executeId`、`background`、物品增删、`noCrusaderBlock`、`stressGuarantee` | 选项对状态的增量影响，缺省字段表示不变 |
| `EngineResult` | `state`、`ok`、`message`、`events`、`stressOutcome`、`victims`、物品使用字段 | 一次结算的统一返回值，供 UI 刷新与弹窗 |

状态规则：HP / 理智限制在 0–100；理智扣除先乘 1.5；理智归零后进入美德（`BASE_SANITY + VIRTUE_BONUS = 65`）或疯狂（重置 50，并随机攻击一名存活队友 10–20 点）；队友 HP 归零标记 `alive=false`；主角与全部队友均倒下时触发团灭结局。

## 7. 数据存储方式

- 存储介质：HarmonyOS `@kit.ArkData` 的 Preferences。
- 文件名：`mist_lantern_save`；键名：`game_state`；值为 `JSON.stringify(GameState)`。
- 写入时机：每次有效选择后、每次使用物品后；`putSync` 后 `flush`。
- 读取时机：应用启动后首页调用 `loadState()`，进入游戏页时使用路由参数或存档。
- 旧档兼容：`normalize()` 补齐 `teammates/items/background/endingId`，夹取 HP/理智，校正队友 `alive` 与 HP 的一致性；无法解析时返回 `null`，由首页按“无存档”处理。
- 可靠性：所有 Preferences 调用均有 `try/catch`，失败不阻断游戏，页面会提示存档不可用。

## 8. 非功能需求与约束

- 离线运行：不依赖网络与第三方服务，所有剧情与规则内置。
- 可测试性：`GameEngine.choose()` 支持注入固定剧情与随机源，便于在 Node.js 中复现边界。
- 兼容性：面向 API 17 / HarmonyOS 5.0.5，手机竖屏 1260 × 2720。
- 可维护性：剧情与规则分离；新增剧情只需在 `StoryRepository` 增加节点与 `requires*` 字段，不改引擎与页面。
- 验收基线：`assembleHap` 构建成功；逻辑测试 50 passed / 0 failed；模拟器可安装运行，重启后存档恢复。

## 9. 验收与测试摘要

| 测试类别 | 覆盖内容 | 结果 |
| --- | --- | --- |
| 正常 | 初始状态、身世拿钥匙、完美结局 | 通过 |
| 边界 | 理智恰好归零（美德/疯狂）、物品 1→0 | 通过 |
| 异常 | 无钥匙开门、指定队友阵亡、十字军阵亡、全队不完整 | 通过 |
| 结构 | 15 节点 id 唯一、nextNodeId 全部存在、剧情无环 | 通过 |
| 构建 | `hvigorw assembleHap` | BUILD SUCCESSFUL |

测试输出：`docs/test-output.txt`；运行截图：`docs/screenshots/`。
