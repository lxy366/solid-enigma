/**
 * 《黯渊行者》核心数据模型。
 * 纯数据定义与无副作用工具函数，不依赖 UI。
 */

/** 选项对状态的影响；缺省字段表示不变。 */
export interface ChoiceEffect {
  hp?: number;
  sanity?: number;
  hasKey?: boolean;
  /** 对全部存活队友的群体生命变化，可为负。 */
  teamHp?: number;
  /** 特殊事件直接处决的角色：'hero' 或队友 id（如囚禁）。 */
  executeId?: string;
  executeReason?: string;
  /** 设置主角身世：noble（没落贵族）/ scholar（疯狂学者）。 */
  background?: string;
  /** 从物品栏移除指定补给。 */
  removeItemId?: string;
  removeItemCount?: number;
  /** 向物品栏加入指定补给（仅限已有物品 id）。 */
  addItemId?: string;
  addItemCount?: number;
  /** 自我献祭等剧情杀：跳过十字军的致命伤害格挡。 */
  noCrusaderBlock?: boolean;
  /** 剧情锚点：强制本次压力判定为 'virtue' 或 'affliction'，用于稳定演示两条分支。 */
  stressGuarantee?: string;
}

/** 一个剧情选项。 */
export interface Choice {
  text: string;
  nextNodeId: string;
  effect: ChoiceEffect;
  /** 为 true 时，只有持有钥匙才允许选择。 */
  requiresKey?: boolean;
  /** 只有该身世可选。 */
  requiresBackground?: string;
  /** 只有该队友存活才可选。 */
  requiresAlive?: string;
  /** 只有主角与全部队友存活才可选。 */
  requiresAllAlive?: boolean;
}

/** 一个剧情节点。 */
export interface StoryNode {
  id: string;
  title: string;
  text: string;
  choices: Choice[];
}

/** 队友：十字军、修女、强盗等。 */
export interface Teammate {
  id: string;
  name: string;
  role: string;
  hp: number;
  maxHp: number;
  alive: boolean;
}

/** 消耗品：治疗药水、镇静剂。 */
export interface GameItem {
  id: string;
  name: string;
  /** 'heal' 回血；'calm' 回理智。 */
  kind: string;
  count: number;
  healHp: number;
  healSanity: number;
}

/** 完整游戏状态，可直接 JSON 序列化后持久化。 */
export interface GameState {
  currentNodeId: string;
  hp: number;
  sanity: number;
  hasKey: boolean;
  heroAlive: boolean;
  background: string;
  endingId: string;
  teammates: Teammate[];
  items: GameItem[];
  history: string[];
}

/** 理智归零时的判定结果。 */
export type StressOutcome = 'none' | 'virtue' | 'affliction';

/** 一次掉血的明确记录，供 UI 显示“谁掉了多少”。 */
export interface DamageEvent {
  targetId: string;
  targetName: string;
  amount: number;
  hpAfter: number;
  killed: boolean;
}

/** 引擎统一返回值：状态 + 可读日志 + 结构化事件。 */
export interface EngineResult {
  state: GameState;
  ok: boolean;
  message: string;
  events: string[];
  stressOutcome: StressOutcome;
  /** 触发疯狂的角色名；未触发时为空串。 */
  madCharacter: string;
  /** 疯狂攻击的队友名与伤害；未攻击时为空串/0。 */
  madnessVictimName: string;
  madnessDamage: number;
  victims: DamageEvent[];
  /** 本次使用的物品名；未使用时为 empty。 */
  itemUsed: string;
  itemTarget: string;
  usedBy: string;
  healedHp: number;
  healedSanity: number;
}

export const START_NODE_ID: string = 'camp';
export const ENDING_NODE_ID: string = 'ending';
export const ENDING_PERFECT: string = 'ending_perfect';
export const ENDING_ALONE: string = 'ending_alone';
export const ENDING_SACRIFICE: string = 'ending_sacrifice';
export const ENDING_WIPE: string = 'ending_wipe';
export const MAX_STAT: number = 100;
export const MIN_STAT: number = 0;

/** 理智归零后的基础重置值。 */
export const BASE_SANITY: number = 50;
/** 美德额外回复量。 */
export const VIRTUE_BONUS: number = 15;
/** 剧情理智扣除的放大倍率。 */
export const STRESS_MULTIPLIER: number = 1.5;
export const AFFLICTION_DAMAGE_MIN: number = 10;
export const AFFLICTION_DAMAGE_MAX: number = 20;

export function clampStat(value: number): number {
  if (value < MIN_STAT) {
    return MIN_STAT;
  }
  if (value > MAX_STAT) {
    return MAX_STAT;
  }
  return value;
}

/** 按角色自己的上限夹取生命。 */
export function clampHp(value: number, maxHp: number): number {
  if (value < 0) {
    return 0;
  }
  if (value > maxHp) {
    return maxHp;
  }
  return value;
}

export function createDefaultTeammates(): Teammate[] {
  return [
    { id: 'tm_crusader', name: '十字军', role: '十字军', hp: 60, maxHp: 60, alive: true },
    { id: 'tm_sister', name: '修女', role: '修女', hp: 50, maxHp: 50, alive: true },
    { id: 'tm_bandit', name: '强盗', role: '强盗', hp: 55, maxHp: 55, alive: true }
  ];
}

export function createDefaultItems(): GameItem[] {
  return [
    { id: 'item_potion', name: '治疗药水', kind: 'heal', count: 2, healHp: 30, healSanity: 0 },
    { id: 'item_sedative', name: '镇静剂', kind: 'calm', count: 1, healHp: 0, healSanity: 25 }
  ];
}

/** 创建一局新游戏。 */
export function createInitialState(): GameState {
  return {
    currentNodeId: START_NODE_ID,
    hp: MAX_STAT,
    sanity: MAX_STAT,
    hasKey: false,
    heroAlive: true,
    background: '',
    endingId: '',
    teammates: createDefaultTeammates(),
    items: createDefaultItems(),
    history: []
  };
}

/** 深拷贝，保证引擎不修改调用方传入的状态。 */
export function cloneState(state: GameState): GameState {
  const teammates: Teammate[] = [];
  for (let i = 0; i < state.teammates.length; i++) {
    const t: Teammate = state.teammates[i];
    teammates.push({
      id: t.id,
      name: t.name,
      role: t.role,
      hp: t.hp,
      maxHp: t.maxHp,
      alive: t.alive
    });
  }
  const items: GameItem[] = [];
  for (let i = 0; i < state.items.length; i++) {
    const item: GameItem = state.items[i];
    items.push({
      id: item.id,
      name: item.name,
      kind: item.kind,
      count: item.count,
      healHp: item.healHp,
      healSanity: item.healSanity
    });
  }
  return {
    currentNodeId: state.currentNodeId,
    hp: state.hp,
    sanity: state.sanity,
    hasKey: state.hasKey,
    heroAlive: state.heroAlive,
    background: state.background,
    endingId: state.endingId,
    teammates: teammates,
    items: items,
    history: state.history.slice()
  };
}

/** 主角是否还能行动。 */
export function isHeroDead(state: GameState): boolean {
  return state.heroAlive === false || state.hp <= 0;
}

/** 主角与所有队友都倒下，才算彻底失败。 */
export function isPartyWiped(state: GameState): boolean {
  if (!isHeroDead(state)) {
    return false;
  }
  for (let i = 0; i < state.teammates.length; i++) {
    const t: Teammate = state.teammates[i];
    if (t.alive && t.hp > 0) {
      return false;
    }
  }
  return true;
}

/** 兼容旧调用：现在 isDead 表示“团灭”。 */
export function isDead(state: GameState): boolean {
  return isPartyWiped(state);
}

export function findTeammate(state: GameState, id: string): Teammate | null {
  for (let i = 0; i < state.teammates.length; i++) {
    if (state.teammates[i].id === id) {
      return state.teammates[i];
    }
  }
  return null;
}

export function findItem(state: GameState, id: string): GameItem | null {
  for (let i = 0; i < state.items.length; i++) {
    if (state.items[i].id === id) {
      return state.items[i];
    }
  }
  return null;
}

export function backgroundLabel(id: string): string {
  if (id === 'noble') {
    return '没落贵族';
  }
  if (id === 'scholar') {
    return '疯狂学者';
  }
  return '身份未明';
}
