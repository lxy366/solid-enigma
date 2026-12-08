# 《黯渊行者》期末大作业报告

> 课程：移动应用开发基础  
> 作品名称：黯渊行者  
> 选题：主题一 · 交互式剧情探索与多分支决策系统  
> 学生：刘星宇（20240313205，24物联2班）  
> GitHub：lxy366  
> 仓库：<https://github.com/lxy366/solid-enigma>

---

## 1. 项目概述

### 1.1 项目基本信息

| 项目 | 内容 |
| --- | --- |
| 作品名称 | 黯渊行者（MistLantern） |
| 指定主题 | 主题一：交互式剧情探索与多分支决策系统 |
| 姓名（学号） | 刘星宇（20240313205） |
| 班级 | 24物联2班 |
| GitHub 账号 | lxy366 |
| GitHub 仓库 | <https://github.com/lxy366/solid-enigma> |
| 小组成员 | 刘星宇（独立完成，无其他成员） |
| 开发环境 | DevEco Studio 5.0.13、HarmonyOS SDK 5.0.5（API 17）、ArkTS / ArkUI、Stage 模型、Windows 11 |
| 运行设备 | Huawei Phone 模拟器，HarmonyOS 5.0.5，1260 × 2720 |

### 1.2 项目简介

《黯渊行者》是一款暗黑地牢风格的文字冒险应用。玩家带领十字军、修女、强盗三人小队，从废弃营地出发，穿过荆棘之门、低语回廊、血肉祭坛、殉葬坑、断魂桥、无光礼拜堂、圣物库与骸骨王座，最终在深渊边缘做出抉择。

应用的核心不是“点按钮看文本”，而是让每一次选择都进入同一套状态机：生命、理智、身世、钥匙、队友存活状态、物品数量和历史记录共同决定后续可走的路线。例如：

- 选择“没落贵族”或“疯狂学者”身世，会在多个节点解锁专属选项；
- 修女存活时可以用圣歌安抚队伍，强盗存活时可能因贪财触发陷阱，十字军会在主角受到致命伤时替其挡下攻击；
- 理智扣除带 1.5 倍压力系数，理智归零时进入【美德】或【疯狂】判定；
- 队友会受伤、阵亡，物品会被消耗或补充，最终结局由队伍状态决定。

项目使用 HarmonyOS 的 Preferences 保存完整游戏快照，关闭应用后重新打开可以继续上次进度；界面使用 ArkUI 声明式布局与 `@State` 状态管理，所有页面均为真实可交互页面，不是静态展示。

### 1.3 需求完成情况

| 作业要求 | 完成情况 |
| --- | --- |
| 使用 ArkTS / ArkUI 完成可运行应用 | 已完成，Stage 模型，API 17，可编译安装 |
| 具有实际交互与业务逻辑 | 剧情选择、条件判断、压力判定、队友/物品系统、结局结算 |
| 核心业务数据持久化 | Preferences 保存完整 `GameState`，重启恢复 |
| 页面导航 | 首页 → 剧情页 → 结局页，`router.pushUrl/replaceUrl/back` |
| 自定义组件与状态管理 | `@Entry`、`@Component`、`@State`、`@Builder`、`ForEach` |
| 面向对象设计 | `GameEngine`、`StoryRepository`、`SaveService` 职责分离 |
| 需求设计、README、GitHub | README、本报告、真实 Git 提交记录 |
| 录屏与运行截图 | 运行截图见第 5、6 章；录屏在最终交付时补充 |

---

## 2. 系统架构

### 2.1 整体架构

项目采用“表现层—业务逻辑层—数据层”的三层结构。上层只通过明确的接口调用下层，剧情数据与规则引擎不依赖 UI，便于单元测试和后续扩展。

```mermaid
flowchart TB
  subgraph UI["表现层（ArkUI · 刘星宇）"]
    A["Index 首页（刘星宇）"]
    B["GamePage 剧情页（刘星宇）"]
    C["EndingPage 结局页（刘星宇）"]
  end
  subgraph LOGIC["业务逻辑层（纯 ArkTS · 刘星宇）"]
    D["GameEngine 规则引擎（刘星宇）"]
    E["SaveService 存档服务（刘星宇）"]
  end
  subgraph DATA["数据层（刘星宇）"]
    F["GameData 数据模型（刘星宇）"]
    G["StoryRepository 剧情仓库（刘星宇）"]
    H[("Preferences 本地存储")]
  end
  A --> E
  B --> D
  B --> E
  C --> E
  D --> F
  D --> G
  E --> H
```

> 说明：本项目为个人独立完成，图中所有模块均由刘星宇设计与实现，不存在其他成员分工。

架构设计的三个关键点：

1. **规则与界面分离**：`GameEngine` 只接收 `GameState` 和选项下标，返回新的 `EngineResult`，不直接操作 UI。这样同一套规则既能在应用中运行，也能在独立 TypeScript 测试中运行。
2. **剧情数据与规则分离**：`StoryRepository` 只负责“有哪些节点、每个节点有哪些选项、选项有什么效果”，不包含判定算法；新增剧情不需要改引擎。
3. **状态快照可序列化**：`GameState` 只包含字符串、数字、布尔和数组，可直接 `JSON.stringify` 后写入 Preferences，读档时再做字段归一化。

### 2.2 模块划分

| 模块 | 主要职责 | 输入 | 输出 | 负责人 |
| --- | --- | --- | --- | --- |
| Index 首页 | 展示标题、存档状态；开始新游戏或继续 | 存档快照 | 路由到 GamePage | 刘星宇 |
| GamePage 剧情页 | 渲染节点、HP/理智、队友、物品、选项；处理弹窗 | `GameState`、用户点击 | 更新后的 `GameState` | 刘星宇 |
| EndingPage 结局页 | 按 `endingId` 展示结局文案与统计 | `GameState` | 返回首页 | 刘星宇 |
| GameEngine | 选项结算、压力判定、格挡、物品、结局判定 | `GameState`、选项下标 | `EngineResult` | 刘星宇 |
| StoryRepository | 15 个节点与条件过滤 | `GameState`、`nodeId` | `StoryNode` / `Choice[]` | 刘星宇 |
| GameData | 数据结构、常量、初始状态、工具函数 | — | 类型与初始值 | 刘星宇 |
| SaveService | Preferences 初始化、存/读/清档、旧档兼容 | `GameState` | `boolean` / `GameState \| null` | 刘星宇 |
| 资源与配置 | 图标、启动页、路由表、应用名 | — | 可运行工程 | 刘星宇 |

### 2.3 本人职责

本人独立完成全部模块，具体包括：

- 数据模型与剧情仓库：`entry/src/main/ets/model/GameData.ets`、`StoryRepository.ets`、`TestStory.ets`；
- 规则引擎与存档：`entry/src/main/ets/logic/GameEngine.ets`、`SaveService.ets`；
- 三个页面与主题：`entry/src/main/ets/pages/Index.ets`、`GamePage.ets`、`EndingPage.ets`、`common/Theme.ets`；
- 应用入口、路由、图标、应用名与 README；
- 独立 TypeScript 测试镜像与 50 条测试用例。

---

## 3. 模块设计

### 3.1 剧情与状态流转

主线为一条无环路径，所有分支最终进入某个结局：

```text
camp（序章·废弃营地）
  → gate（第一幕·荆棘之门）
  → corridor（第二幕·低语回廊）
  → altar（第三幕·血肉祭坛）
  → crypt（第四幕·殉葬坑）
  → bridge（第五幕·断魂桥）
  → chapel（第六幕·无光礼拜堂）
  → reliquary（第七幕·圣物库）
  → throne（第八幕·骸骨王座）
  → abyss（终幕·深渊边缘）
      ├─ ending_alone（独自逃生）
      ├─ ending_perfect（灯火同归）
      ├─ ending_sacrifice（以身为祭）
      └─ ending_wipe（全军覆没）
```

理智归零后的判定状态：

```text
none ──(理智 > 0)──> none
none ──(理智归零, roll < 0.2)──> virtue（理智 65）
none ──(理智归零, roll ≥ 0.2)──> affliction（理智 50，攻击随机队友）
```

### 3.2 核心数据结构

| 结构 | 关键字段 | 类型 | 业务含义 | 存储方式 |
| --- | --- | --- | --- | --- |
| `GameState` | `currentNodeId` | `string` | 当前剧情节点 | JSON 快照 |
| | `hp` / `sanity` | `number` | 主角生命 / 理智，0–100 | JSON 快照 |
| | `hasKey` | `boolean` | 是否持有锈钥 | JSON 快照 |
| | `heroAlive` | `boolean` | 主角是否存活 | JSON 快照 |
| | `background` | `string` | `noble` / `scholar` / 空 | JSON 快照 |
| | `endingId` | `string` | 具体结局 id | JSON 快照 |
| | `teammates` | `Teammate[]` | 三名队友的血量与存活 | JSON 快照 |
| | `items` | `GameItem[]` | 药水、镇静剂数量 | JSON 快照 |
| | `history` | `string[]` | 选择与事件日志 | JSON 快照 |
| `Teammate` | `id/name/role` | `string` | 队友标识、名称、职业 | 随 GameState |
| | `hp/maxHp` | `number` | 当前/最大生命 | 随 GameState |
| | `alive` | `boolean` | 是否存活 | 随 GameState |
| `GameItem` | `id/name/kind` | `string` | 物品标识、名称、类型 | 随 GameState |
| | `count` | `number` | 剩余数量 | 随 GameState |
| | `healHp/healSanity` | `number` | 使用后的回复量 | 随 GameState |
| `StoryNode` | `id/title/text` | `string` | 节点标识、标题、正文 | 代码常量 |
| | `choices` | `Choice[]` | 该节点的选项 | 代码常量 |
| `Choice` | `text/nextNodeId` | `string` | 选项文案、目标节点 | 代码常量 |
| | `effect` | `ChoiceEffect` | 对状态的影响 | 代码常量 |
| | `requiresKey/Background/Alive/AllAlive` | `boolean/string` | 四类显示条件 | 代码常量 |
| `EngineResult` | `state` | `GameState` | 结算后的新状态 | 运行时 |
| | `ok/message` | `boolean/string` | 是否成功、可读消息 | 运行时 |
| | `stressOutcome` | `StressOutcome` | `none/virtue/affliction` | 运行时 |
| | `victims` | `DamageEvent[]` | 谁掉了多少血、是否死亡 | 运行时 |

### 3.3 核心接口

| 接口 | 签名 | 输入 | 返回值 | 异常/边界处理 |
| --- | --- | --- | --- | --- |
| 取节点 | `StoryRepository.getNode(id: string): StoryNode \| null` | 节点 id | 节点或 `null` | id 不存在返回 `null` |
| 取可选项 | `StoryRepository.choicesFor(state: GameState, nodeId: string): Choice[]` | 当前状态、节点 id | 满足条件的选项 | 节点不存在返回空数组；按钥匙/身世/队友/全队过滤 |
| 执行选择 | `GameEngine.choose(state, choiceIndex, nodes?, rng?): EngineResult` | 状态、选项下标、可选测试剧情/随机源 | 新状态 + 事件 | 已结束、节点缺失、下标越界、缺钥匙均返回 `ok=false` |
| 使用物品 | `GameEngine.useItem(state, itemId, targetId): EngineResult` | 状态、物品 id、目标 id | 新状态 + 回复量 | 无物品、目标不合法、满血/满理智不消耗 |
| 是否结束 | `GameEngine.isFinished(state): boolean` | 状态 | 是否团灭/到结局 | 主角或队友全灭、`endingId` 非空 |
| 初始化存档 | `SaveService.init(context: common.Context): boolean` | Ability 上下文 | 是否成功 | Preferences 获取失败返回 `false` |
| 保存 | `SaveService.saveState(state): boolean` | 完整状态 | 是否成功 | `putSync` + `flush`，异常返回 `false` |
| 读取 | `SaveService.loadState(): GameState \| null` | — | 状态或 `null` | 空档、JSON 损坏、字段缺失、NaN 均返回 `null` 或归一化 |
| 清档 | `SaveService.clearState(): boolean` | — | 是否成功 | 删除键并 `flush` |

### 3.4 持久化设计

存档使用 HarmonyOS Preferences，键名固定：

- Preferences 文件名：`mist_lantern_save`
- 键：`game_state`
- 值：`JSON.stringify(GameState)`

读档时执行 `normalize()`：

- 缺 `teammates/items` 的旧档补默认队伍与物品；
- `hp/sanity` 夹取到 0–100；
- 队友 `hp` 按各自 `maxHp` 夹取，`alive` 与 `hp > 0` 对齐；
- 缺 `background/endingId` 的旧档补空串；旧版 `currentNodeId === 'ending'` 回填 `endingId = 'ending'`；
- 任何解析异常都返回 `null`，由首页当作“无存档”处理，不让脏数据进入 UI。

---

## 4. 代码实现与贡献

### 4.1 条件过滤：所有分支共用一套判定

`StoryRepository.choicesFor()` 是“多分支”的核心。它不把条件判断散落在页面里，而是统一过滤：

```ts
// entry/src/main/ets/model/StoryRepository.ets
static choicesFor(state: GameState, nodeId: string): Choice[] {
  const node: StoryNode | null = StoryRepository.getNode(nodeId);
  if (node === null) {
    return [];
  }
  const visible: Choice[] = [];
  for (let i = 0; i < node.choices.length; i++) {
    const choice: Choice = node.choices[i];
    if (choice.requiresKey === true && !state.hasKey) {
      continue;
    }
    if (choice.requiresBackground !== undefined &&
        state.background !== choice.requiresBackground) {
      continue;
    }
    if (choice.requiresAlive !== undefined) {
      const teammate = findTeammate(state, choice.requiresAlive);
      if (teammate === null || !teammate.alive || teammate.hp <= 0) {
        continue;
      }
    }
    if (choice.requiresAllAlive === true) {
      // 主角与所有队友都存活才保留；任一倒下则过滤
      // 具体循环见源码 371–385 行
    }
    visible.push(choice);
  }
  return visible;
}
```

设计要点：

- 页面只负责把 `choicesFor` 返回的选项渲染出来，并用 `filteredIndex` 把“可见选项下标”映射回原始选项，避免下标错位；
- 不满足条件的选项仍以灰显方式展示，并给出“需要锈钥 / 需要某身世 / 队友已阵亡 / 队伍不完整”的原因，玩家能理解为什么不能点；
- 新增剧情时只需在 `StoryRepository` 里声明 `requires*` 字段，不需要改引擎或页面。

### 4.2 压力判定与队友联动

`GameEngine.choose()` 按固定顺序结算：主角生命（含十字军格挡）→ 队友群体生命 → 特殊处决 → 理智（1.5 倍）→ 压力判定 → 团灭/结局判定 → 普通跳转。

```ts
// entry/src/main/ets/logic/GameEngine.ets
if (sanityLoss > 0 && state.sanity > 0 && next.sanity <= 0 && !isHeroDead(next)) {
  const random = rng === undefined ? Math.random : rng;
  let roll = random();
  if (choice.effect.stressGuarantee === 'virtue') {
    roll = 0;
  } else if (choice.effect.stressGuarantee === 'affliction') {
    roll = 1;
  }
  if (roll < 0.2) {
    outcome = 'virtue';
    next.sanity = clampStat(BASE_SANITY + VIRTUE_BONUS); // 65
  } else {
    outcome = 'affliction';
    next.sanity = 0;
    GameEngine.afflictionAttack(next, random, victims);   // 随机队友 10–20 伤害
    next.sanity = BASE_SANITY;                            // 50
  }
}
```

十字军格挡的判定在生命结算之前：

```ts
const blocked = choice.effect.noCrusaderBlock === true
  ? false
  : GameEngine.tryCrusaderBlock(next, choice.effect.hp, events, victims);
if (!blocked) {
  next.hp = clampStat(next.hp + choice.effect.hp);
  if (next.hp <= 0) {
    next.hp = 0;
    GameEngine.markHeroDown(next, events);
  }
}
```

`tryCrusaderBlock()` 只在“主角本次将被打到 0 以下、十字军仍存活、且不是剧情杀”时触发：十字军承受 30 点伤害，主角保留 1 HP，并写入一条 `【护卫】` 事件。这样“十字军抵挡致命伤害”不是文案，而是可测试的规则。

### 4.3 存档与恢复

```ts
// entry/src/main/ets/logic/SaveService.ets
static saveState(state: GameState): boolean {
  if (SaveService.store === null) {
    return false;
  }
  try {
    SaveService.store.putSync(STATE_KEY, JSON.stringify(state));
    SaveService.store.flush();
    return true;
  } catch (err) {
    return false;
  }
}
```

读取时先做类型校验，再 `normalize()`：

```ts
const raw: string = SaveService.store.getSync(STATE_KEY, '') as string;
if (raw.length === 0) {
  return null;
}
const data: GameState = JSON.parse(raw) as GameState;
if (data === null || data === undefined) {
  return null;
}
if (typeof data.currentNodeId !== 'string' || data.currentNodeId.length === 0) {
  return null;
}
if (typeof data.hp !== 'number' || typeof data.sanity !== 'number') {
  return null;
}
return SaveService.normalize(data);
```

### 4.4 UI 状态刷新

项目初期曾出现“点击选项后文本变了，但 HP/理智/队友血条不动”的问题。根因不是引擎，而是 UI 使用了按值传参的 `@Builder statBar/teammateCard/itemChip`：构建函数拿到的是快照，状态变化不会重新计算。

修复方式：

1. 用 `EngineResult.state` 整体替换 `@State`；
2. 把 HP/SANITY、物品栏、队友卡直接内联到 `build()` 中，让它们参与 `@State` 的依赖收集；
3. 给队友 `ForEach` 的 key 加入 `hp/alive`，确保血条变化时组件被重新创建。

```ts
// entry/src/main/ets/pages/GamePage.ets
const result: EngineResult = GameEngine.choose(this.state, index);
this.state = result.state;                 // 整体替换，触发刷新
SaveService.saveState(result.state);       // 先落盘，再弹窗/跳转
if (result.stressOutcome !== 'none') {
  this.showStressDialog(result);
  return;
}
if (GameEngine.isFinished(result.state)) {
  this.goEnding();
}
```

### 4.5 Git 提交记录

仓库地址：<https://github.com/lxy366/solid-enigma>，提交账号：`lxy366`。

| 短哈希 | 提交说明 | 主要变更 |
| --- | --- | --- |
| `d33ba2b` | `init: 初始化工程与README` | 初始化 HarmonyOS Stage 工程、应用配置、基础资源 |
| `8679254` | `feat: 完成全部核心玩法、UI、剧情与持久化` | 23 个文件，+2417/−18：数据模型、15 节点剧情、规则引擎、存档、三个页面、图标、README、截图 |

`8679254` 是本项目的主要开发提交，包含：

- `GameData.ets`、`StoryRepository.ets`、`TestStory.ets`；
- `GameEngine.ets`、`SaveService.ets`；
- `Index.ets`、`GamePage.ets`、`EndingPage.ets`、`Theme.ets`；
- `EntryAbility.ets`、`main_pages.json`、应用名字符串、图标；
- `README.md`、`docs/screenshots/`。

> 说明：以上为仓库中真实存在的提交，不是示例占位；本报告与测试输出将作为文档补充提交归档。

---

## 5. 模块测试

### 5.1 测试策略

采用三层验证：

1. **纯逻辑测试**：把 `model/` 与 `logic/` 镜像到独立 TypeScript 工程，用 Node.js 运行，避免 ArkUI 环境干扰；
2. **ArkTS 编译验证**：用 DevEco Studio 的 hvigor 执行 `assembleHap`，确认类型、装饰器、资源引用均可编译；
3. **模拟器手工验证**：安装 HAP，实际点击选项、使用物品、触发美德/疯狂、重启应用，截图留证。

测试命令（本地）：

```powershell
node D:\Huawei\mist_phase4_test\out\test.js
```

最近一次结果：

```text
50 passed / 0 failed
```

完整输出见 [`docs/test-output.txt`](docs/test-output.txt)。

### 5.2 典型测试用例

| 类别 | 用例 | Mock 输入 / 前置条件 | 预期结果 | 实际结果 |
| --- | --- | --- | --- | --- |
| 正常 | 初始状态 | `createInitialState()` | HP 100、理智 100、3 名队友、药水 2、镇静剂 1 | 通过 |
| 正常 | 贵族身世拿钥匙 | 营地选没落贵族 → 荆棘之门选“以家族真名命令门扉” | `hasKey=true`，理智 95，进入低语回廊 | 通过 |
| 正常 | 完美结局 | 全队存活抵达终幕，选“带全队从裂隙撤离” | `endingId=ending_perfect`，`isFinished=true` | 通过 |
| 边界 | 理智恰好归零（美德） | 祭坛选“握住修女的手”，理智 90，扣 120 | 理智归零，触发美德，恢复至 65 | 通过 |
| 边界 | 理智恰好归零（疯狂） | 王座选“坐上骸骨王座”，理智 25，扣 135 | 触发疯狂，理智 50，随机队友掉 10–20 | 通过 |
| 边界 | 物品数量 1→0 | 强盗贪财，药水 1 瓶 | 药水变 0，全队 −10 HP，事件日志记录 | 通过 |
| 异常 | 无钥匙开门 | 低语回廊，`hasKey=false` | 开门选项被过滤，只显示墙缝/十字军选项 | 通过 |
| 异常 | 修女阵亡 | `tm_sister.alive=false` | 修女相关的祈祷/圣歌/握手选项全部过滤 | 通过 |
| 异常 | 十字军阵亡后致命伤 | 十字军 `alive=false`，主角受致命伤害 | 不再格挡，主角 HP=0，`heroAlive=false` | 通过 |
| 异常 | 队友阵亡时完美结局 | 任一队友 `alive=false`，到达终幕 | “带全队撤离”被过滤，无法进入完美结局 | 通过 |

### 5.3 测试结果与截图

**（1）条件过滤：灰显选项与“需要某身世”提示**

![荆棘之门的条件选项](docs/screenshots/02-gate.jpeg)

图中第 4 项“以家族真名命令门扉”因当前是“疯狂学者”而灰显，并标注“需要没落贵族身世”；这不是静态文案，而是 `choicesFor()` 根据 `requiresBackground` 实时过滤后，由页面保留原始选项并置灰展示。

**（2）疯狂判定：理智归零 + 队友掉血 + 弹窗**

![疯狂判定与队友掉血](docs/screenshots/03-affliction.jpeg)

图中理智归零后触发【疯狂】，弹窗明确显示攻击目标（十字军）与伤害（10 点），同时顶部十字军血条从 60 变为 50。该结果由 `afflictionAttack()` 写入 `victims`，再由 `GamePage` 的 `showStressDialog()` 展示。

**（3）美德判定：理智恢复至 65**

![美德判定](docs/screenshots/04-virtue.jpeg)

图中触发【美德】，理智从 0 恢复至 65；顶部 SANITY 与进度条同步刷新，证明 `@State` 整体替换生效。

**（4）队友阵亡：灰显与“已阵亡”**

![队友阵亡](docs/screenshots/05-fallen.jpeg)

十字军卡片的血条消失、整卡灰显并显示“已阵亡”，队伍统计从 3/3 变为 2/3；对应需要十字军的选项被过滤或置灰。

### 5.4 发现的问题与修复

| 问题 | 现象 | 原因 | 修复 |
| --- | --- | --- | --- |
| 状态不刷新 | 选项文本变了，HP/理智/队友血条不变 | `@Builder` 按值传参，未参与 `@State` 依赖 | 用 `result.state` 整体替换；关键状态块内联到 `build()`；ForEach key 加入 hp/alive |
| 灰显选项看不清 | 灰字在黑底上几乎不可读 | 透明度 + 低对比色 | 文字改 `#AAAAAA`，背景改深色，边框 `#302A31`，去掉整体 opacity |
| 物品按钮变省略号 | “使用”显示成 `...` | Button 默认 padding 挤压 2 个字 | `width(50).padding(0)` |
| 桌面名称仍旧 | 安装后仍显示“label” | Launcher 缓存旧标签 | 卸载后重新安装，标签与图标更新为“黯渊行者” |

---

## 6. 运行与总结

### 6.1 运行效果

**首页**：标题、副标题、两个主按钮与本地存档状态。无存档时“重走旧路”置灰；有存档时显示上次 HP/理智。

![首页](docs/screenshots/01-home.jpeg)

**剧情页**：顶部为 HP/SANITY 与队伍面板，中部为节点正文，底部为物品栏与选项。选项会显示条件、消耗与后果，例如“理智 −80，生命 −5”。

![剧情页](docs/screenshots/02-gate.jpeg)

**结局页**：按 `endingId` 展示不同结局标题、正文、最终 HP/理智/步数，以及“返回首页”。

![完美结局](docs/screenshots/06-ending.jpeg)

### 6.2 数据恢复测试

测试步骤：

1. 从首页开始，推进到殉葬坑，此时 HP 80、理智 50；
2. 使用 `hdc shell aa force-stop com.example.mistlantern` 强制停止应用；
3. 重新启动应用；
4. 首页读取存档，显示 HP 80、理智 50，“重走旧路”可点击。

![重启后的存档恢复](docs/screenshots/07-resume.jpeg)

结果：进度、HP、理智、队友状态均恢复，说明 `SaveService` 的 `putSync + flush` 与 `loadState + normalize` 链路有效。点击“重走旧路”可直接回到殉葬坑，不需要重新开始。

### 6.3 个人总结

本次大作业我独立完成了从需求拆解、数据建模、规则引擎、UI 到持久化的完整链路，主要收获有四点：

1. **先把规则做成纯函数，再接 UI**。`GameEngine` 不依赖 ArkUI，才能在 Node.js 里快速跑 50 条测试；如果一开始就把判定写在页面里，后期很难覆盖边界情况。
2. **状态管理要“整体替换”而不是“改字段”**。`this.state = result.state` 配合不可变克隆，让 HP、理智、队友血条、物品数量一次性刷新，也避免了旧状态被意外修改。
3. **持久化要考虑旧档和脏数据**。`normalize()` 对缺字段、NaN、越界值做兜底，应用升级后旧存档仍可读。
4. **可测试性依赖可注入**。`choose(state, index, nodes?, rng?)` 允许测试注入固定剧情和固定随机数，才能稳定验证美德/疯狂两条分支。

### 6.4 不足与改进

- 目前只有逻辑层自动化测试，UI 仍以手工点击和截图验证为主；后续可以补 ArkUI 组件测试或 UI 自动化脚本。
- 剧情目前是单线推进 + 条件分支，还没有真正的“多结局前置任务链”；可以增加跨节点的伏笔与回溯。
- 美术资源以纯色、文字和简单图标为主，后续可加入立绘、音效与环境音。
- Git 历史目前集中在一次核心提交，后续应按“数据层 / 引擎 / UI / 文档”拆分提交，便于评审逐块查看。

---

**附录：关键源码路径**

| 内容 | 路径 |
| --- | --- |
| 数据模型 | `entry/src/main/ets/model/GameData.ets` |
| 剧情仓库 | `entry/src/main/ets/model/StoryRepository.ets` |
| 规则引擎 | `entry/src/main/ets/logic/GameEngine.ets` |
| 存档服务 | `entry/src/main/ets/logic/SaveService.ets` |
| 首页 | `entry/src/main/ets/pages/Index.ets` |
| 剧情页 | `entry/src/main/ets/pages/GamePage.ets` |
| 结局页 | `entry/src/main/ets/pages/EndingPage.ets` |
| 主题 | `entry/src/main/ets/common/Theme.ets` |
| 测试输出 | `docs/test-output.txt` |
| 运行截图 | `docs/screenshots/` |
