import preferences from '@ohos.data.preferences';
import { common } from '@kit.AbilityKit';
import {
  GameItem,
  GameState,
  START_NODE_ID,
  Teammate,
  clampHp,
  clampStat,
  createDefaultItems,
  createDefaultTeammates
} from '../model/GameData';

const STORE_NAME: string = 'mist_lantern_save';
const STATE_KEY: string = 'game_state';

/**
 * 持久化服务：把 GameState 以 JSON 写入 Preferences。
 * 使用前需在 Ability 中调用 SaveService.init(this.context)。
 * 兼容阶段 2 的旧存档：缺少队友/物品字段时自动补齐。
 */
export class SaveService {
  private static store: preferences.Preferences | null = null;

  static init(context: common.Context): boolean {
    try {
      SaveService.store = preferences.getPreferencesSync(context, { name: STORE_NAME });
      return true;
    } catch (err) {
      SaveService.store = null;
      return false;
    }
  }

  static isReady(): boolean {
    return SaveService.store !== null;
  }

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

  static loadState(): GameState | null {
    if (SaveService.store === null) {
      return null;
    }
    try {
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
      if (Number.isNaN(data.hp) || Number.isNaN(data.sanity)) {
        return null;
      }
      return SaveService.normalize(data);
    } catch (err) {
      return null;
    }
  }

  static clearState(): boolean {
    if (SaveService.store === null) {
      return false;
    }
    try {
      SaveService.store.deleteSync(STATE_KEY);
      SaveService.store.flush();
      return true;
    } catch (err) {
      return false;
    }
  }

  /** 补齐新字段、夹取数值，并修复已死角色的 alive 标记。 */
  private static normalize(data: GameState): GameState {
    const teammates: Teammate[] = [];
    if (Array.isArray(data.teammates)) {
      for (let i = 0; i < data.teammates.length; i++) {
        const raw: Teammate = data.teammates[i];
        const maxHp: number = typeof raw.maxHp === 'number' && raw.maxHp > 0 ? raw.maxHp : 50;
        const hp: number = typeof raw.hp === 'number' ? clampHp(raw.hp, maxHp) : maxHp;
        teammates.push({
          id: typeof raw.id === 'string' ? raw.id : `tm_${i}`,
          name: typeof raw.name === 'string' ? raw.name : `队友${i + 1}`,
          role: typeof raw.role === 'string' ? raw.role : '队友',
          hp: hp,
          maxHp: maxHp,
          alive: raw.alive !== false && hp > 0
        });
      }
    } else {
      const defaults: Teammate[] = createDefaultTeammates();
      for (let i = 0; i < defaults.length; i++) {
        teammates.push(defaults[i]);
      }
    }

    const items: GameItem[] = [];
    if (Array.isArray(data.items)) {
      for (let i = 0; i < data.items.length; i++) {
        const raw: GameItem = data.items[i];
        items.push({
          id: typeof raw.id === 'string' ? raw.id : `item_${i}`,
          name: typeof raw.name === 'string' ? raw.name : '补给',
          kind: typeof raw.kind === 'string' ? raw.kind : 'heal',
          count: typeof raw.count === 'number' && raw.count > 0 ? Math.floor(raw.count) : 0,
          healHp: typeof raw.healHp === 'number' && raw.healHp > 0 ? raw.healHp : 0,
          healSanity: typeof raw.healSanity === 'number' && raw.healSanity > 0 ? raw.healSanity : 0
        });
      }
    } else {
      const defaults: GameItem[] = createDefaultItems();
      for (let i = 0; i < defaults.length; i++) {
        items.push(defaults[i]);
      }
    }

    const hp: number = clampStat(data.hp);
    const history: string[] = [];
    if (Array.isArray(data.history)) {
      for (let i = 0; i < data.history.length; i++) {
        if (typeof data.history[i] === 'string') {
          history.push(data.history[i]);
        }
      }
    }

    return {
      currentNodeId: data.currentNodeId.length > 0 ? data.currentNodeId : START_NODE_ID,
      hp: hp,
      sanity: clampStat(data.sanity),
      hasKey: data.hasKey === true,
      heroAlive: data.heroAlive !== false && hp > 0,
      background: typeof data.background === 'string' ? data.background : '',
      endingId: typeof data.endingId === 'string'
        ? data.endingId
        : (data.currentNodeId === 'ending' ? 'ending' : ''),
      teammates: teammates,
      items: items,
      history: history
    };
  }
}
