import {
  AFFLICTION_DAMAGE_MAX,
  AFFLICTION_DAMAGE_MIN,
  BASE_SANITY,
  Choice,
  DamageEvent,
  ENDING_NODE_ID,
  EngineResult,
  GameItem,
  GameState,
  STRESS_MULTIPLIER,
  StressOutcome,
  StoryNode,
  Teammate,
  VIRTUE_BONUS,
  clampHp,
  clampStat,
  cloneState,
  findItem,
  findTeammate,
  isHeroDead,
  isPartyWiped
} from '../model/GameData';
import { StoryRepository } from '../model/StoryRepository';

export class GameEngine {
  /**
   * 执行一次选择。返回结构同时包含新状态、日志、压力判定和受害者列表。
   * nodes/rng 仅用于测试注入，生产环境省略即可走 StoryRepository + Math.random。
   */
  static choose(
    state: GameState,
    choiceIndex: number,
    nodes?: StoryNode[],
    rng?: () => number
  ): EngineResult {
    const next: GameState = cloneState(state);
    const events: string[] = [];
    const victims: DamageEvent[] = [];

    if (GameEngine.isFinished(state)) {
      return GameEngine.buildResult(state, false, '旅程已经结束', events, 'none', '', victims);
    }
    const node: StoryNode | null = GameEngine.findNode(state.currentNodeId, nodes);
    if (node === null) {
      return GameEngine.buildResult(state, false, '当前节点不存在', events, 'none', '', victims);
    }
    const choices: Choice[] = GameEngine.visibleChoices(state, node, nodes);
    if (choiceIndex < 0 || choiceIndex >= choices.length) {
      return GameEngine.buildResult(state, false, '这个选项不可用', events, 'none', '', victims);
    }
    const choice: Choice = choices[choiceIndex];
    if (choice.requiresKey === true && !state.hasKey) {
      return GameEngine.buildResult(state, false, '缺少钥匙', events, 'none', '', victims);
    }

    next.history.push(`【选择】${node.title}｜${choice.text}`);

    // 1. 主角生命；十字军存活时可替主角挡下致命一击（剧情杀除外）
    if (choice.effect.hp !== undefined) {
      const blocked: boolean = choice.effect.noCrusaderBlock === true
        ? false
        : GameEngine.tryCrusaderBlock(next, choice.effect.hp, events, victims);
      if (!blocked) {
        next.hp = clampStat(next.hp + choice.effect.hp);
        if (next.hp <= 0) {
          next.hp = 0;
          GameEngine.markHeroDown(next, events);
        }
      }
    }

    // 2. 队友群体生命（负数为伤害，正数为治疗）
    if (choice.effect.teamHp !== undefined) {
      GameEngine.applyTeamHp(next, choice.effect.teamHp, events, victims);
    }

    // 3. 特殊事件处决（例如囚禁）
    if (choice.effect.executeId !== undefined && choice.effect.executeId.length > 0) {
      GameEngine.execute(next, choice.effect.executeId, choice.effect.executeReason, events);
    }

    // 4. 理智先按倍率结算
    let sanityLoss: number = 0;
    if (choice.effect.sanity !== undefined) {
      const raw: number = choice.effect.sanity;
      const adjusted: number = raw < 0 ? Math.round(raw * STRESS_MULTIPLIER) : raw;
      next.sanity = clampStat(next.sanity + adjusted);
      if (adjusted < 0) {
        sanityLoss = -adjusted;
      }
    }
    if (choice.effect.hasKey !== undefined) {
      next.hasKey = choice.effect.hasKey;
    }
    if (choice.effect.background !== undefined) {
      next.background = choice.effect.background;
    }
    if (choice.effect.removeItemId !== undefined) {
      GameEngine.removeItem(next, choice.effect.removeItemId, choice.effect.removeItemCount, events);
    }
    if (choice.effect.addItemId !== undefined) {
      GameEngine.addItem(next, choice.effect.addItemId, choice.effect.addItemCount, events);
    }

    // 5. 理智归零判定：20% 美德，80% 疯狂
    let outcome: StressOutcome = 'none';
    let madCharacter: string = '';
    let madnessVictimName: string = '';
    let madnessDamage: number = 0;
    if (sanityLoss > 0 && state.sanity > 0 && next.sanity <= 0 && !isHeroDead(next)) {
      const random: () => number = rng === undefined ? Math.random : rng;
      let roll: number = random();
      if (choice.effect.stressGuarantee === 'virtue') {
        roll = 0;
      } else if (choice.effect.stressGuarantee === 'affliction') {
        roll = 1;
      }
      if (roll < 0.2) {
        outcome = 'virtue';
        next.sanity = clampStat(BASE_SANITY + VIRTUE_BONUS);
        const message: string = `【美德】本次扣除 ${sanityLoss} 点理智，信念将其挡回，理智恢复至 ${next.sanity}。`;
        next.history.push(message);
        events.push(message);
      } else {
        outcome = 'affliction';
        madCharacter = '主角';
        next.sanity = 0;
        const beforeVictims: number = victims.length;
        const victimMessage: string = GameEngine.afflictionAttack(next, random, victims);
        if (victims.length > beforeVictims) {
          const hit: DamageEvent = victims[victims.length - 1];
          madnessVictimName = hit.targetName;
          madnessDamage = hit.amount;
        }
        const message: string = `【疯狂】理智归零，主角失控。${victimMessage}理智随后重置为 ${BASE_SANITY}。`;
        next.history.push(message);
        events.push(message);
        next.sanity = BASE_SANITY;
      }
    }

    // 6. 团灭判定：主角与所有队友都倒下才结束
    if (isPartyWiped(next)) {
      next.currentNodeId = ENDING_NODE_ID;
      next.endingId = 'ending_wipe';
      const wipe: string = '【团灭】主角与所有队友都倒下了，黯渊收下了这支队伍。';
      next.history.push(wipe);
      events.push(wipe);
      const wipeResult: EngineResult = GameEngine.buildResult(
        next, true, '队伍全灭', events, outcome, madCharacter, victims
      );
      wipeResult.madnessVictimName = madnessVictimName;
      wipeResult.madnessDamage = madnessDamage;
      return wipeResult;
    }

    // 7. 结局节点：记录 endingId，不再把玩家送进通用结算文本。
    if (choice.nextNodeId.indexOf('ending') === 0) {
      next.endingId = choice.nextNodeId;
      next.currentNodeId = ENDING_NODE_ID;
      const endingMessage: string = '【结局】你走到了黯渊的尽头。';
      next.history.push(endingMessage);
      events.push(endingMessage);
      const endingResult: EngineResult = GameEngine.buildResult(
        next, true, endingMessage, events, outcome, madCharacter, victims
      );
      endingResult.madnessVictimName = madnessVictimName;
      endingResult.madnessDamage = madnessDamage;
      return endingResult;
    }

    // 8. 普通节点跳转
    if (GameEngine.findNode(choice.nextNodeId, nodes) === null) {
      next.currentNodeId = ENDING_NODE_ID;
      next.endingId = 'ending';
    } else {
      next.currentNodeId = choice.nextNodeId;
    }

    let message: string = `你选择了「${choice.text}」`;
    if (outcome === 'virtue') {
      message += '，并触发了美德';
    } else if (outcome === 'affliction') {
      message += '，并陷入疯狂';
    }
    const result: EngineResult = GameEngine.buildResult(
      next, true, message, events, outcome, madCharacter, victims
    );
    result.madnessVictimName = madnessVictimName;
    result.madnessDamage = madnessDamage;
    return result;
  }

  /**
   * 使用补给：治疗药水可对主角或指定队友使用，镇静剂只能对主角使用。
   */
  static useItem(state: GameState, itemId: string, targetId: string): EngineResult {
    const next: GameState = cloneState(state);
    const events: string[] = [];
    const victims: DamageEvent[] = [];

    if (GameEngine.isFinished(state)) {
      return GameEngine.buildResult(state, false, '旅程已经结束', events, 'none', '', victims);
    }
    const item: GameItem | null = findItem(next, itemId);
    if (item === null || item.count <= 0) {
      return GameEngine.buildResult(state, false, '补给不足', events, 'none', '', victims);
    }

    let targetName: string = '';
    let healedHp: number = 0;
    let healedSanity: number = 0;

    if (item.kind === 'heal') {
      if (targetId === 'hero') {
        if (isHeroDead(next)) {
          return GameEngine.buildResult(state, false, '主角已经倒下，无法使用', events, 'none', '', victims);
        }
        if (next.hp >= 100) {
          return GameEngine.buildResult(state, false, '主角生命已满', events, 'none', '', victims);
        }
        const before: number = next.hp;
        next.hp = clampStat(next.hp + item.healHp);
        healedHp = next.hp - before;
        targetName = '主角';
      } else {
        const teammate: Teammate | null = findTeammate(next, targetId);
        if (teammate === null) {
          return GameEngine.buildResult(state, false, '目标队友不存在', events, 'none', '', victims);
        }
        if (!teammate.alive || teammate.hp <= 0) {
          return GameEngine.buildResult(state, false, `${teammate.name}已经倒下，无法使用`, events, 'none', '', victims);
        }
        if (teammate.hp >= teammate.maxHp) {
          return GameEngine.buildResult(state, false, `${teammate.name}生命已满`, events, 'none', '', victims);
        }
        const before: number = teammate.hp;
        teammate.hp = clampHp(teammate.hp + item.healHp, teammate.maxHp);
        healedHp = teammate.hp - before;
        targetName = teammate.name;
      }
    } else {
      if (targetId !== 'hero') {
        return GameEngine.buildResult(state, false, '镇静剂只能由主角使用', events, 'none', '', victims);
      }
      if (isHeroDead(next)) {
        return GameEngine.buildResult(state, false, '主角已经倒下，无法使用', events, 'none', '', victims);
      }
      if (next.sanity >= 100) {
        return GameEngine.buildResult(state, false, '理智已满', events, 'none', '', victims);
      }
      const before: number = next.sanity;
      next.sanity = clampStat(next.sanity + item.healSanity);
      healedSanity = next.sanity - before;
      targetName = '主角';
    }

    item.count = item.count - 1;
    const message: string = healedHp > 0
      ? `主角对${targetName}使用了${item.name}，回复 ${healedHp} 点生命。`
      : `主角使用了${item.name}，回复 ${healedSanity} 点理智。`;
    next.history.push(`【物品】${message}`);
    events.push(message);

    const result: EngineResult = GameEngine.buildResult(next, true, message, events, 'none', '', victims);
    result.itemUsed = item.name;
    result.itemTarget = targetName;
    result.usedBy = '主角';
    result.healedHp = healedHp;
    result.healedSanity = healedSanity;
    return result;
  }

  /** UI 可先调用它决定选项是否可点。 */
  static canChoose(state: GameState, choiceIndex: number, nodes?: StoryNode[]): boolean {
    if (GameEngine.isFinished(state)) {
      return false;
    }
    const node: StoryNode | null = GameEngine.findNode(state.currentNodeId, nodes);
    if (node === null) {
      return false;
    }
    const choices: Choice[] = GameEngine.visibleChoices(state, node, nodes);
    if (choiceIndex < 0 || choiceIndex >= choices.length) {
      return false;
    }
    return GameEngine.isChoiceAvailable(state, choices[choiceIndex]);
  }

  /** 结局判定：团灭、已抵达结算节点或已有明确结局 id。 */
  static isFinished(state: GameState): boolean {
    return isPartyWiped(state) || state.currentNodeId === ENDING_NODE_ID || state.endingId.length > 0;
  }

  private static findNode(id: string, nodes?: StoryNode[]): StoryNode | null {
    if (nodes === undefined) {
      return StoryRepository.getNode(id);
    }
    for (let i = 0; i < nodes.length; i++) {
      if (nodes[i].id === id) {
        return nodes[i];
      }
    }
    if (id === ENDING_NODE_ID) {
      return StoryRepository.getNode(id);
    }
    return null;
  }

  private static visibleChoices(state: GameState, node: StoryNode, nodes?: StoryNode[]): Choice[] {
    if (nodes === undefined) {
      return StoryRepository.choicesFor(state, node.id);
    }
    const visible: Choice[] = [];
    for (let i = 0; i < node.choices.length; i++) {
      const choice: Choice = node.choices[i];
      if (GameEngine.isChoiceAvailable(state, choice)) {
        visible.push(choice);
      }
    }
    return visible;
  }

  /** 统一的条件过滤：钥匙、身世、指定队友存活、全队存活。 */
  private static isChoiceAvailable(state: GameState, choice: Choice): boolean {
    if (choice.requiresKey === true && !state.hasKey) {
      return false;
    }
    if (choice.requiresBackground !== undefined && state.background !== choice.requiresBackground) {
      return false;
    }
    if (choice.requiresAlive !== undefined) {
      const teammate: Teammate | null = findTeammate(state, choice.requiresAlive);
      if (teammate === null || !teammate.alive || teammate.hp <= 0) {
        return false;
      }
    }
    if (choice.requiresAllAlive === true) {
      if (isHeroDead(state)) {
        return false;
      }
      for (let i = 0; i < state.teammates.length; i++) {
        if (!state.teammates[i].alive || state.teammates[i].hp <= 0) {
          return false;
        }
      }
    }
    return true;
  }

  private static markHeroDown(state: GameState, events: string[]): void {
    if (state.heroAlive) {
      state.heroAlive = false;
      const message: string = '【倒下】主角倒下了，队友必须继续走下去。';
      state.history.push(message);
      events.push(message);
    }
  }

  private static applyTeamHp(
    state: GameState,
    delta: number,
    events: string[],
    victims: DamageEvent[]
  ): void {
    for (let i = 0; i < state.teammates.length; i++) {
      const teammate: Teammate = state.teammates[i];
      if (!teammate.alive) {
        continue;
      }
      const before: number = teammate.hp;
      teammate.hp = clampHp(teammate.hp + delta, teammate.maxHp);
      if (delta < 0) {
        const actual: number = before - teammate.hp;
        if (actual > 0) {
          const killed: boolean = teammate.hp <= 0;
          victims.push({
            targetId: teammate.id,
            targetName: teammate.name,
            amount: actual,
            hpAfter: teammate.hp,
            killed: killed
          });
          if (killed) {
            teammate.alive = false;
            const message: string = `【倒下】${teammate.name}倒下了。`;
            state.history.push(message);
            events.push(message);
          }
        }
      }
    }
  }

  private static execute(
    state: GameState,
    targetId: string,
    reason: string | undefined,
    events: string[]
  ): void {
    const reasonText: string = reason === undefined ? '特殊事件' : reason;
    if (targetId === 'hero') {
      state.hp = 0;
      state.heroAlive = false;
      const message: string = `【处决】主角因${reasonText}倒下。`;
      state.history.push(message);
      events.push(message);
      return;
    }
    const teammate: Teammate | null = findTeammate(state, targetId);
    if (teammate !== null && teammate.alive) {
      teammate.hp = 0;
      teammate.alive = false;
      const message: string = `【处决】${teammate.name}因${reasonText}倒下。`;
      state.history.push(message);
      events.push(message);
    }
  }

  /** 疯狂：随机攻击一名存活队友，返回可读描述。 */
  private static afflictionAttack(
    state: GameState,
    random: () => number,
    victims: DamageEvent[]
  ): string {
    const alive: Teammate[] = [];
    for (let i = 0; i < state.teammates.length; i++) {
      if (state.teammates[i].alive && state.teammates[i].hp > 0) {
        alive.push(state.teammates[i]);
      }
    }
    if (alive.length === 0) {
      return '但身边已经没有能站起来的队友。';
    }
    const pick: number = Math.floor(random() * alive.length);
    const index: number = pick >= alive.length ? alive.length - 1 : pick;
    const victim: Teammate = alive[index];
    const damage: number = AFFLICTION_DAMAGE_MIN +
      Math.floor(random() * (AFFLICTION_DAMAGE_MAX - AFFLICTION_DAMAGE_MIN + 1));
    const before: number = victim.hp;
    victim.hp = clampHp(victim.hp - damage, victim.maxHp);
    const actual: number = before - victim.hp;
    const killed: boolean = victim.hp <= 0;
    if (killed) {
      victim.alive = false;
    }
    victims.push({
      targetId: victim.id,
      targetName: victim.name,
      amount: actual,
      hpAfter: victim.hp,
      killed: killed
    });
    if (killed) {
      return `主角攻击了${victim.name}，造成 ${actual} 点伤害，${victim.name}倒下了。`;
    }
    return `主角攻击了${victim.name}，造成 ${actual} 点伤害（剩余 ${victim.hp}）。`;
  }

  /** 十字军被动：主角即将受到致命伤害时，由存活的十字军替其挡下。 */
  private static tryCrusaderBlock(
    state: GameState,
    damage: number,
    events: string[],
    victims: DamageEvent[]
  ): boolean {
    if (damage >= 0 || state.hp + damage > 0) {
      return false;
    }
    const crusader: Teammate | null = findTeammate(state, 'tm_crusader');
    if (crusader === null || !crusader.alive || crusader.hp <= 0) {
      return false;
    }
    const before: number = crusader.hp;
    crusader.hp = clampHp(crusader.hp - 30, crusader.maxHp);
    const actual: number = before - crusader.hp;
    const killed: boolean = crusader.hp <= 0;
    if (killed) {
      crusader.alive = false;
    }
    state.hp = 1;
    state.heroAlive = true;
    victims.push({
      targetId: crusader.id,
      targetName: crusader.name,
      amount: actual,
      hpAfter: crusader.hp,
      killed: killed
    });
    const tail: string = killed ? '，十字军倒下了' : `（十字军剩余 ${crusader.hp}）`;
    const message: string = `【护卫】十字军以盾挡下致命一击，替主角承受 ${actual} 点伤害${tail}。`;
    state.history.push(message);
    events.push(message);
    return true;
  }

  private static removeItem(
    state: GameState,
    itemId: string,
    countOption: number | undefined,
    events: string[]
  ): void {
    const item: GameItem | null = findItem(state, itemId);
    if (item === null || item.count <= 0) {
      return;
    }
    const count: number = countOption === undefined ? 1 : countOption;
    if (count <= 0) {
      return;
    }
    const lost: number = Math.min(item.count, count);
    item.count = item.count - lost;
    const message: string = `【损失】失去 ${item.name}×${lost}。`;
    state.history.push(message);
    events.push(message);
  }

  private static addItem(
    state: GameState,
    itemId: string,
    countOption: number | undefined,
    events: string[]
  ): void {
    const item: GameItem | null = findItem(state, itemId);
    if (item === null) {
      return;
    }
    const count: number = countOption === undefined ? 1 : countOption;
    if (count <= 0) {
      return;
    }
    item.count = item.count + count;
    const message: string = `【获得】${item.name}×${count}。`;
    state.history.push(message);
    events.push(message);
  }

  private static buildResult(
    state: GameState,
    ok: boolean,
    message: string,
    events: string[],
    outcome: StressOutcome,
    madCharacter: string,
    victims: DamageEvent[]
  ): EngineResult {
    return {
      state: state,
      ok: ok,
      message: message,
      events: events,
      stressOutcome: outcome,
      madCharacter: madCharacter,
      madnessVictimName: '',
      madnessDamage: 0,
      victims: victims,
      itemUsed: '',
      itemTarget: '',
      usedBy: '',
      healedHp: 0,
      healedSanity: 0
    };
  }
}
