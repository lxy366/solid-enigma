import { Choice, GameState, StoryNode, findTeammate, isHeroDead } from './GameData';

/**
 * 剧情仓库：10 个主线节点 + 5 个结局节点。
 * 主线是一条无环的线性路径，所有分支最终都能抵达某个结局。
 * 身世选项（没落贵族 / 疯狂学者）与队友存活状态会实时过滤可选项。
 */
const NODES: StoryNode[] = [
  {
    id: 'camp',
    title: '序章 · 废弃营地',
    text: '雨停在废弃营地。焦黑的帐篷只剩半截，铁链在风里轻响，像有人在很远的地方数着拍子。' +
      '你记得自己是谁：一个姓氏已经褪色的贵族，或一个把理性献祭给低语的学者。' +
      '回廊深处，有什么东西正用你的名字呼吸。',
    choices: [
      {
        text: '以没落贵族的身份起身（背景：没落贵族，理智 -10）',
        nextNodeId: 'gate',
        effect: { background: 'noble', sanity: -10 }
      },
      {
        text: '以疯狂学者的身份追寻低语（背景：疯狂学者，理智 -10）',
        nextNodeId: 'gate',
        effect: { background: 'scholar', sanity: -10 }
      }
    ]
  },
  {
    id: 'gate',
    title: '第一幕 · 荆棘之门',
    text: '荆棘缠住一扇铁门，门后就是低语回廊。锈迹下的符文一明一灭，像一双没合上的眼睛。' +
      '修女把手按在胸口，十字军的盾牌轻轻磕在石地上。',
    choices: [
      {
        text: '硬闯铁门（理智 -80，生命 -5）',
        nextNodeId: 'corridor',
        effect: { sanity: -80, hp: -5 }
      },
      {
        text: '让修女向旧神祈祷（修女存活；理智 +15）',
        nextNodeId: 'corridor',
        effect: { sanity: 15 },
        requiresAlive: 'tm_sister'
      },
      {
        text: '用学者的眼睛辨认符文（背景：疯狂学者；理智 -20，获得锈钥）',
        nextNodeId: 'corridor',
        effect: { sanity: -20, hasKey: true },
        requiresBackground: 'scholar'
      },
      {
        text: '以家族真名命令门扉（背景：没落贵族；理智 -5，获得锈钥）',
        nextNodeId: 'corridor',
        effect: { sanity: -5, hasKey: true },
        requiresBackground: 'noble'
      }
    ]
  },
  {
    id: 'corridor',
    title: '第二幕 · 低语回廊',
    text: '墙壁像肺一样缓慢起伏。一扇锈蚀铁门嵌在尽头，门后有什么东西在呼吸；' +
      '墙缝里渗出冷风，窄得只够侧身挤过。低语正从两条路同时传来。',
    choices: [
      {
        text: '用锈钥打开铁门（消耗锈钥，理智 -20）',
        nextNodeId: 'altar',
        effect: { hasKey: false, sanity: -20 },
        requiresKey: true
      },
      {
        text: '从墙缝挤过去（生命 -10，理智 -45）',
        nextNodeId: 'altar',
        effect: { hp: -10, sanity: -45 }
      },
      {
        text: '让十字军举盾开路（十字军存活；理智 -10）',
        nextNodeId: 'altar',
        effect: { sanity: -10 },
        requiresAlive: 'tm_crusader'
      }
    ]
  },
  {
    id: 'altar',
    title: '第三幕 · 血肉祭坛',
    text: '祭坛由纠缠的肋骨垒成，中央那颗心脏仍在跳动。每一次收缩，你都觉得少了一段记忆。' +
      '石台上刻着一行字：想要出去，就拿自己来换。',
    choices: [
      {
        text: '直视那颗心脏（理智 -80，生命 -10）',
        nextNodeId: 'crypt',
        effect: { sanity: -80, hp: -10 }
      },
      {
        text: '让修女唱圣歌（修女存活；理智 +20，生命 +10）',
        nextNodeId: 'crypt',
        effect: { sanity: 20, hp: 10 },
        requiresAlive: 'tm_sister'
      },
      {
        text: '握住修女的手，一起直视心脏（修女存活；理智 -80，必定触发美德）',
        nextNodeId: 'crypt',
        effect: { sanity: -80, stressGuarantee: 'virtue' },
        requiresAlive: 'tm_sister'
      },
      {
        text: '学者献祭一段记忆（背景：疯狂学者；理智 -30，生命 +15）',
        nextNodeId: 'crypt',
        effect: { sanity: -30, hp: 15 },
        requiresBackground: 'scholar'
      },
      {
        text: '贵族割破手掌，以血换路（背景：没落贵族；生命 -15，理智 +10）',
        nextNodeId: 'crypt',
        effect: { hp: -15, sanity: 10 },
        requiresBackground: 'noble'
      }
    ]
  },
  {
    id: 'crypt',
    title: '第四幕 · 殉葬坑',
    text: '殉葬坑里堆满铜器与指骨。强盗的手已经伸向一具戴满戒指的尸骨，' +
      '十字军皱眉，修女却盯着坑底某样正在发光的东西。',
    choices: [
      {
        text: '让强盗搜刮陪葬品（强盗存活；全队 -10 HP，失去 1 瓶治疗药水）',
        nextNodeId: 'bridge',
        effect: { teamHp: -10, removeItemId: 'item_potion', removeItemCount: 1 },
        requiresAlive: 'tm_bandit'
      },
      {
        text: '绕开陪葬坑（理智 -15）',
        nextNodeId: 'bridge',
        effect: { sanity: -15 }
      },
      {
        text: '让十字军搬开石板（十字军存活；生命 -5）',
        nextNodeId: 'bridge',
        effect: { hp: -5 },
        requiresAlive: 'tm_crusader'
      }
    ]
  },
  {
    id: 'bridge',
    title: '第五幕 · 断魂桥',
    text: '断魂桥横在裂谷上。桥下不是水，是无数向上伸出的手。' +
      '对岸的礼拜堂只剩一个黑色的轮廓，而桥身正在一寸寸变薄。',
    choices: [
      {
        text: '跳向对岸（理智 -80，生命 -20）',
        nextNodeId: 'chapel',
        effect: { sanity: -80, hp: -20 }
      },
      {
        text: '让修女为大家祝福（修女存活；理智 +15）',
        nextNodeId: 'chapel',
        effect: { sanity: 15 },
        requiresAlive: 'tm_sister'
      },
      {
        text: '贵族报出家族真名（背景：没落贵族；理智 -25，全队 +5 HP）',
        nextNodeId: 'chapel',
        effect: { sanity: -25, teamHp: 5 },
        requiresBackground: 'noble'
      },
      {
        text: '学者计算桥的共振（背景：疯狂学者；理智 -15）',
        nextNodeId: 'chapel',
        effect: { sanity: -15 },
        requiresBackground: 'scholar'
      }
    ]
  },
  {
    id: 'chapel',
    title: '第六幕 · 无光礼拜堂',
    text: '无光礼拜堂里，一尊石像举剑立在门前。剑锋正对着你的眉心。' +
      '十字军把盾牌横在你身前，修女开始低声念诵。',
    choices: [
      {
        text: '直面石像的斩击（生命 -120）',
        nextNodeId: 'reliquary',
        effect: { hp: -120 }
      },
      {
        text: '让十字军砸碎石像（十字军存活；全队 -20 HP）',
        nextNodeId: 'reliquary',
        effect: { teamHp: -20 },
        requiresAlive: 'tm_crusader'
      },
      {
        text: '从侧门悄悄离开（理智 -20）',
        nextNodeId: 'reliquary',
        effect: { sanity: -20 }
      }
    ]
  },
  {
    id: 'reliquary',
    title: '第七幕 · 圣物库',
    text: '圣物库里，金杯盛着不肯干涸的酒，圣物箱的锁孔里塞着半截指骨。' +
      '修女在胸前画了一个旧神的符号，强盗的眼睛已经亮了。',
    choices: [
      {
        text: '饮下圣杯中的残酒（生命 +30，理智 -20）',
        nextNodeId: 'throne',
        effect: { hp: 30, sanity: -20 }
      },
      {
        text: '让强盗撬开圣物箱（强盗存活；获得 1 瓶治疗药水，理智 -10）',
        nextNodeId: 'throne',
        effect: { addItemId: 'item_potion', addItemCount: 1, sanity: -10 },
        requiresAlive: 'tm_bandit'
      },
      {
        text: '让修女净化圣物（修女存活；理智 +20）',
        nextNodeId: 'throne',
        effect: { sanity: 20 },
        requiresAlive: 'tm_sister'
      },
      {
        text: '空手离开（无效果）',
        nextNodeId: 'throne',
        effect: {}
      }
    ]
  },
  {
    id: 'throne',
    title: '第八幕 · 骸骨王座',
    text: '骸骨王座由无数人的脊梁拼成。每一根骨头都在低声报出一个姓氏，' +
      '其中有一个，和你的一模一样。',
    choices: [
      {
        text: '坐上骸骨王座（理智 -90，生命 -10，必定触发疯狂）',
        nextNodeId: 'abyss',
        effect: { sanity: -90, hp: -10, stressGuarantee: 'affliction' }
      },
      {
        text: '让修女净化王座（修女存活；理智 +10）',
        nextNodeId: 'abyss',
        effect: { sanity: 10 },
        requiresAlive: 'tm_sister'
      },
      {
        text: '学者读取王座铭文（背景：疯狂学者；理智 -30，获得锈钥）',
        nextNodeId: 'abyss',
        effect: { sanity: -30, hasKey: true },
        requiresBackground: 'scholar'
      },
      {
        text: '贵族拒绝坐下，命令队伍绕行（背景：没落贵族；理智 -5）',
        nextNodeId: 'abyss',
        effect: { sanity: -5 },
        requiresBackground: 'noble'
      }
    ]
  },
  {
    id: 'abyss',
    title: '终幕 · 深渊边缘',
    text: '裂缝横在脚下，对岸是久违的黎明。身后是同伴的呼吸，' +
      '而深渊正在用你母亲的声音叫你回头。',
    choices: [
      {
        text: '独自跃入裂缝（结局：独自逃生）',
        nextNodeId: 'ending_alone',
        effect: {}
      },
      {
        text: '带全队从裂隙撤离（需要主角与全队存活；结局：完美通关）',
        nextNodeId: 'ending_perfect',
        effect: {},
        requiresAllAlive: true
      },
      {
        text: '留下断后，让队友离开（结局：自我献祭）',
        nextNodeId: 'ending_sacrifice',
        effect: { hp: -100, noCrusaderBlock: true }
      },
      {
        text: '引爆祭坛，与黯渊同归于尽（结局：全军覆没）',
        nextNodeId: 'ending_wipe',
        effect: { hp: -100, teamHp: -100, noCrusaderBlock: true }
      }
    ]
  },
  {
    id: 'ending_alone',
    title: '结局 · 独行者',
    text: '你从裂缝里爬出来，黎明刺得眼睛发痛。身后没有脚步声。\n\n' +
      '你活了下来，却再也说不清自己是为了什么才活下来。',
    choices: []
  },
  {
    id: 'ending_perfect',
    title: '结局 · 灯火同归',
    text: '你把最后一个人拉出裂缝，十字军的盾、修女的圣歌、强盗的脏话都还在。\n\n' +
      '黎明照在四个人身上。这一次，谁也没有被留在黑暗里。',
    choices: []
  },
  {
    id: 'ending_sacrifice',
    title: '结局 · 以身为祭',
    text: '你转过身，把裂缝按回黑暗里。同伴的脚步声越来越远，低语终于安静下来。\n\n' +
      '他们会在每年的这一天点一盏灯。灯下没有名字，只有一小片不肯熄灭的光。',
    choices: []
  },
  {
    id: 'ending_wipe',
    title: '结局 · 全军覆没',
    text: '祭坛吞下最后一声呼吸。十字军的盾、修女的祈祷、强盗的咒骂，都沉进同一片黑暗。\n\n' +
      '黯渊又安静了，像从未有人来过。',
    choices: []
  },
  {
    id: 'ending',
    title: '结局 · 黯渊尽头',
    text: '低语停了。你站在没有出口的石室里，掌心多了一枚仍在搏动的钥匙。' +
      '黯渊记住了你的名字，而你不确定自己还记不记得它。',
    choices: []
  }
];

export class StoryRepository {
  /** 按 id 取节点；不存在时返回 null。 */
  static getNode(id: string): StoryNode | null {
    for (let i = 0; i < NODES.length; i++) {
      if (NODES[i].id === id) {
        return NODES[i];
      }
    }
    return null;
  }

  static getStartNode(): StoryNode {
    return NODES[0];
  }

  static allNodes(): StoryNode[] {
    return NODES.slice();
  }

  /**
   * 返回当前状态在指定节点下真正可选的选项。
   * 统一处理钥匙、身世、指定队友存活、全队存活四类条件。
   */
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
      if (choice.requiresBackground !== undefined && state.background !== choice.requiresBackground) {
        continue;
      }
      if (choice.requiresAlive !== undefined) {
        const teammate = findTeammate(state, choice.requiresAlive);
        if (teammate === null || !teammate.alive || teammate.hp <= 0) {
          continue;
        }
      }
      if (choice.requiresAllAlive === true) {
        if (isHeroDead(state)) {
          continue;
        }
        let allAlive: boolean = true;
        for (let j = 0; j < state.teammates.length; j++) {
          if (!state.teammates[j].alive || state.teammates[j].hp <= 0) {
            allAlive = false;
            break;
          }
        }
        if (!allAlive) {
          continue;
        }
      }
      visible.push(choice);
    }
    return visible;
  }
}
