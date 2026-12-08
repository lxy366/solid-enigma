import { StoryNode } from './GameData';

/**
 * 仅用于验收「队友 / 压力 / 补给」机制的 3 个测试节点。
 * 不接入正式剧情，也不修改 StoryRepository。
 */
export const TEST_NODES: StoryNode[] = [
  {
    id: 'test_camp',
    title: '测试·废弃营地',
    text: '测试营地。十字军、修女、强盗围坐在将熄的火堆旁，低语从四面涌来。',
    choices: [
      {
        text: '让全队承受低语（全队 -15 HP，主角理智 -70）',
        nextNodeId: 'test_ruins',
        effect: { teamHp: -15, sanity: -70 }
      },
      {
        text: '处决被囚的强盗（特殊囚禁）',
        nextNodeId: 'test_ruins',
        effect: { executeId: 'tm_bandit', executeReason: '囚禁' }
      }
    ]
  },
  {
    id: 'test_ruins',
    title: '测试·低语回廊',
    text: '测试回廊。墙缝里伸出无数只手，队伍的呼吸越来越浅。',
    choices: [
      {
        text: '继续深入（主角理智 -70）',
        nextNodeId: 'test_altar',
        effect: { sanity: -70 }
      },
      {
        text: '以血肉撞门（主角 -120 HP）',
        nextNodeId: 'test_altar',
        effect: { hp: -120 }
      }
    ]
  },
  {
    id: 'test_altar',
    title: '测试·血肉祭坛',
    text: '测试祭坛。心脏在肋骨间跳动，等待着最后一份祭品。',
    choices: [
      {
        text: '献祭全队（全队 -100 HP）',
        nextNodeId: 'ending',
        effect: { hp: -100, teamHp: -100 }
      },
      {
        text: '撤退（无效果）',
        nextNodeId: 'ending',
        effect: {}
      }
    ]
  }
];
