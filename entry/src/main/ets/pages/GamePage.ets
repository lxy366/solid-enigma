import { promptAction, router } from '@kit.ArkUI';
import {
  Choice,
  EngineResult,
  GameState,
  StoryNode,
  Teammate,
  backgroundLabel,
  createInitialState,
  findItem
} from '../model/GameData';
import { StoryRepository } from '../model/StoryRepository';
import { GameEngine } from '../logic/GameEngine';
import { SaveService } from '../logic/SaveService';
import { BG, BLOOD, BLOOD_DIM, BORDER, BUTTON_BG, FAINT, GOLD, MUTED, PANEL, TEXT } from '../common/Theme';

const DISABLED_TEXT: string = '#AAAAAA';
const DISABLED_BG: string = '#0D0A10';
const LIFE: string = '#7FB77E';
const DEAD_BAR: string = '#3A3438';

interface GameRouteParams {
  state?: GameState;
}

/** 剧情页：渲染节点、队友面板、物品栏，并把 EngineResult.state 写回 @State。 */
@Entry
@Component
struct GamePage {
  @State state: GameState = createInitialState();

  aboutToAppear(): void {
    let loaded: GameState | null = null;
    const params: GameRouteParams = router.getParams() as GameRouteParams;
    if (params !== undefined && params !== null && params.state !== undefined) {
      loaded = params.state;
    } else {
      loaded = SaveService.loadState();
    }
    if (loaded === null) {
      loaded = createInitialState();
      SaveService.saveState(loaded);
    }
    this.state = loaded;

    if (GameEngine.isFinished(this.state)) {
      router.replaceUrl({ url: 'pages/EndingPage', params: { state: this.state } });
    }
  }

  private currentNode(): StoryNode | null {
    return StoryRepository.getNode(this.state.currentNodeId);
  }

  private nodeTitle(): string {
    const node: StoryNode | null = this.currentNode();
    return node === null ? '虚无' : node.title;
  }

  private nodeText(): string {
    const node: StoryNode | null = this.currentNode();
    return node === null ? '这条路已经塌陷，连低语都不愿经过。' : node.text;
  }

  private rawChoices(): Choice[] {
    const node: StoryNode | null = this.currentNode();
    return node === null ? [] : node.choices;
  }

  /** 把界面上的原始选项映射到 choicesFor 过滤后的下标；-1 表示不可选。 */
  private filteredIndex(choice: Choice): number {
    const visible: Choice[] = StoryRepository.choicesFor(this.state, this.state.currentNodeId);
    for (let i = 0; i < visible.length; i++) {
      if (visible[i].text === choice.text) {
        return i;
      }
    }
    return -1;
  }

  private isChoiceEnabled(choice: Choice): boolean {
    const index: number = this.filteredIndex(choice);
    return index >= 0 && GameEngine.canChoose(this.state, index);
  }

  private teammateAlive(id: string): boolean {
    for (let i = 0; i < this.state.teammates.length; i++) {
      const teammate: Teammate = this.state.teammates[i];
      if (teammate.id === id) {
        return teammate.alive && teammate.hp > 0;
      }
    }
    return false;
  }

  private disabledReason(choice: Choice): string {
    if (choice.requiresKey === true && !this.state.hasKey) {
      return '需要锈钥';
    }
    if (choice.requiresBackground !== undefined && this.state.background !== choice.requiresBackground) {
      return `需要${backgroundLabel(choice.requiresBackground)}身世`;
    }
    if (choice.requiresAlive !== undefined && !this.teammateAlive(choice.requiresAlive)) {
      return '队友已阵亡';
    }
    if (choice.requiresAllAlive === true) {
      return '队伍不完整';
    }
    return '条件不足';
  }

  private pick(choice: Choice): void {
    const index: number = this.filteredIndex(choice);
    if (index < 0) {
      return;
    }
    const result: EngineResult = GameEngine.choose(this.state, index);
    if (!result.ok) {
      promptAction.showToast({ message: result.message });
      return;
    }
    // 关键修复：用引擎返回的新 state 整体替换，HP / 理智 / 队友血条才会立即刷新。
    this.state = result.state;
    SaveService.saveState(result.state);

    if (result.stressOutcome !== 'none') {
      this.showStressDialog(result);
      return;
    }
    this.reportVictims(result);
    if (GameEngine.isFinished(result.state)) {
      this.goEnding();
    }
  }

  private reportVictims(result: EngineResult): void {
    for (let i = 0; i < result.victims.length; i++) {
      if (result.victims[i].killed) {
        promptAction.showToast({ message: `${result.victims[i].targetName}倒下了` });
        return;
      }
    }
    if (!result.state.heroAlive) {
      promptAction.showToast({ message: '主角倒下了，队伍仍在前进' });
    }
  }

  private showStressDialog(result: EngineResult): void {
    const virtue: boolean = result.stressOutcome === 'virtue';
    let message: string = '';
    if (virtue) {
      message = `理智归零，但你在低语里抓住了自己的名字。理智恢复至 ${result.state.sanity}。`;
    } else {
      if (result.madnessVictimName.length > 0) {
        message = `主角陷入疯狂，攻击了${result.madnessVictimName}，造成 ${result.madnessDamage} 点伤害。` +
          `理智重置为 ${result.state.sanity}。`;
      } else {
        message = `主角陷入疯狂，但身边已经没有能站起来的队友。理智重置为 ${result.state.sanity}。`;
      }
    }
    AlertDialog.show({
      title: virtue ? '【美德】' : '【疯狂】',
      message: message,
      confirm: {
        value: '继续',
        action: () => {
          if (GameEngine.isFinished(this.state)) {
            this.goEnding();
          }
        }
      }
    });
  }

  private goEnding(): void {
    router.replaceUrl({ url: 'pages/EndingPage', params: { state: this.state } });
  }

  private leave(): void {
    SaveService.saveState(this.state);
    router.back();
  }

  private itemCount(id: string): number {
    const item = findItem(this.state, id);
    return item === null ? 0 : item.count;
  }

  private aliveCount(): number {
    let count: number = 0;
    for (let i = 0; i < this.state.teammates.length; i++) {
      if (this.state.teammates[i].alive && this.state.teammates[i].hp > 0) {
        count++;
      }
    }
    return count;
  }

  private applyItem(itemId: string, targetId: string): void {
    const result: EngineResult = GameEngine.useItem(this.state, itemId, targetId);
    if (!result.ok) {
      promptAction.showToast({ message: result.message });
      return;
    }
    this.state = result.state;
    SaveService.saveState(result.state);
    promptAction.showToast({ message: result.message });
  }

  private showPotionDialog(): void {
    AlertDialog.show({
      title: '治疗药水',
      message: `剩余 ${this.itemCount('item_potion')} 瓶，选择回复目标`,
      buttons: [
        { value: '主角', action: () => this.applyItem('item_potion', 'hero') },
        { value: '十字军', action: () => this.applyItem('item_potion', 'tm_crusader') },
        { value: '修女', action: () => this.applyItem('item_potion', 'tm_sister') },
        { value: '强盗', action: () => this.applyItem('item_potion', 'tm_bandit') },
        { value: '取消', action: () => {} }
      ]
    });
  }

  @Builder
  choiceButton(choice: Choice, index: number) {
    Button() {
      Row({ space: 9 }) {
        Text(`${index + 1}`)
          .fontSize(10)
          .fontColor(this.isChoiceEnabled(choice) ? BLOOD : DISABLED_TEXT)
          .width(14)
        Text(choice.text)
          .fontSize(12.5)
          .fontColor(this.isChoiceEnabled(choice) ? TEXT : DISABLED_TEXT)
          .layoutWeight(1)
          .textAlign(TextAlign.Start)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (!this.isChoiceEnabled(choice)) {
          Text(this.disabledReason(choice))
            .fontSize(8)
            .fontColor('#8A837E')
            .maxLines(1)
        }
      }
      .width('100%')
      .padding({ left: 13, right: 12 })
    }
    .type(ButtonType.Normal)
    .width('100%')
    .height(54)
    .backgroundColor(this.isChoiceEnabled(choice) ? BUTTON_BG : DISABLED_BG)
    .border({ width: 1, color: this.isChoiceEnabled(choice) ? BLOOD_DIM : '#302A31' })
    .borderRadius(3)
    .enabled(this.isChoiceEnabled(choice))
    .onClick(() => this.pick(choice))
  }

  build() {
    Column() {
      Row() {
        Text('‹ 返回')
          .fontSize(12)
          .fontColor(MUTED)
          .padding({ top: 6, bottom: 6, right: 12 })
          .onClick(() => this.leave())
        Blank()
        Column({ space: 2 }) {
          Text(`第 ${this.state.history.length + 1} 幕`)
            .fontSize(9)
            .fontColor(FAINT)
            .letterSpacing(1)
          Text(backgroundLabel(this.state.background))
            .fontSize(9)
            .fontColor(GOLD)
            .letterSpacing(1)
        }
        .alignItems(HorizontalAlign.End)
      }
      .width('100%')
      .padding({ top: 8 })

      Row({ space: 18 }) {
        Column({ space: 5 }) {
          Row() {
            Text('HP')
              .fontSize(9)
              .fontColor(BLOOD)
              .letterSpacing(2)
              .fontWeight(600)
            Blank()
            Text(`${this.state.hp}`)
              .fontSize(18)
              .fontWeight(700)
              .fontColor(TEXT)
          }
          .width('100%')
          Progress({ value: this.state.hp, total: 100, type: ProgressType.Linear })
            .width('100%')
            .height(3)
            .color(BLOOD)
            .backgroundColor('#241A1D')
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Column({ space: 5 }) {
          Row() {
            Text('SANITY')
              .fontSize(9)
              .fontColor(GOLD)
              .letterSpacing(2)
              .fontWeight(600)
            Blank()
            Text(`${this.state.sanity}`)
              .fontSize(18)
              .fontWeight(700)
              .fontColor(TEXT)
          }
          .width('100%')
          Progress({ value: this.state.sanity, total: 100, type: ProgressType.Linear })
            .width('100%')
            .height(3)
            .color(GOLD)
            .backgroundColor('#241A1D')
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .margin({ top: 8 })

      Column({ space: 6 }) {
        Row() {
          Text('队伍')
            .fontSize(9)
            .fontColor(FAINT)
            .letterSpacing(2)
          Blank()
          Text(`${this.aliveCount()} / ${this.state.teammates.length} 存活`)
            .fontSize(8)
            .fontColor(this.aliveCount() === this.state.teammates.length ? LIFE : MUTED)
        }
        .width('100%')

        Row({ space: 6 }) {
          ForEach(this.state.teammates, (teammate: Teammate) => {
            Column({ space: 4 }) {
              Row() {
                Text(teammate.name)
                  .fontSize(10)
                  .fontColor(teammate.alive ? TEXT : DISABLED_TEXT)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Blank()
                Text(teammate.alive ? `${teammate.hp}` : '✕')
                  .fontSize(9)
                  .fontColor(teammate.alive ? LIFE : DISABLED_TEXT)
              }
              .width('100%')

              Progress({
                value: teammate.alive ? teammate.hp : 0,
                total: teammate.maxHp,
                type: ProgressType.Linear
              })
                .width('100%')
                .height(3)
                .color(teammate.alive ? LIFE : DEAD_BAR)
                .backgroundColor('#241F26')

              Text(teammate.alive ? '存活' : '已阵亡')
                .fontSize(8)
                .fontColor(teammate.alive ? MUTED : DISABLED_TEXT)
            }
            .layoutWeight(1)
            .padding({ left: 7, right: 7, top: 6, bottom: 6 })
            .backgroundColor(PANEL)
            .border({ width: 1, color: teammate.alive ? BORDER : '#2A2428' })
            .borderRadius(2)
            .opacity(teammate.alive ? 1 : 0.55)
          }, (teammate: Teammate) => `${teammate.id}_${teammate.hp}_${teammate.alive ? 1 : 0}`)
        }
        .width('100%')
      }
      .width('100%')
      .margin({ top: 10 })
      .padding({ left: 8, right: 8, top: 7, bottom: 7 })
      .backgroundColor('#0E0B12')
      .border({ width: 1, color: BORDER })
      .borderRadius(3)

      Row() {
        Text(this.nodeTitle())
          .fontSize(22)
          .fontWeight(700)
          .fontColor(TEXT)
          .letterSpacing(2)
          .layoutWeight(1)
        Text(this.state.hasKey ? '● 锈钥' : '○ 无钥')
          .fontSize(9)
          .fontColor(this.state.hasKey ? GOLD : FAINT)
      }
      .width('100%')
      .margin({ top: 14 })

      Scroll() {
        Text(this.nodeText())
          .fontSize(13.5)
          .fontColor('#CFC6BC')
          .lineHeight(24)
          .width('100%')
          .textAlign(TextAlign.Start)
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
      .margin({ top: 10 })

      Row({ space: 8 }) {
        Row({ space: 5 }) {
          Text('治疗药水')
            .fontSize(9)
            .fontColor(MUTED)
          Text(`×${this.itemCount('item_potion')}`)
            .fontSize(11)
            .fontWeight(600)
            .fontColor(this.itemCount('item_potion') > 0 ? GOLD : FAINT)
          Blank()
          Button('使用')
            .type(ButtonType.Normal)
            .height(22)
            .width(50)
            .padding(0)
            .fontSize(9)
            .fontColor(this.itemCount('item_potion') > 0 ? TEXT : DISABLED_TEXT)
            .backgroundColor(BUTTON_BG)
            .border({ width: 1, color: this.itemCount('item_potion') > 0 ? BORDER : '#2A2428' })
            .borderRadius(2)
            .enabled(this.itemCount('item_potion') > 0)
            .onClick(() => this.showPotionDialog())
        }
        .layoutWeight(1)
        .height(34)
        .padding({ left: 8, right: 6 })
        .backgroundColor(PANEL)
        .border({ width: 1, color: BORDER })
        .borderRadius(2)

        Row({ space: 5 }) {
          Text('镇静剂')
            .fontSize(9)
            .fontColor(MUTED)
          Text(`×${this.itemCount('item_sedative')}`)
            .fontSize(11)
            .fontWeight(600)
            .fontColor(this.itemCount('item_sedative') > 0 ? GOLD : FAINT)
          Blank()
          Button('使用')
            .type(ButtonType.Normal)
            .height(22)
            .width(50)
            .padding(0)
            .fontSize(9)
            .fontColor(this.itemCount('item_sedative') > 0 ? TEXT : DISABLED_TEXT)
            .backgroundColor(BUTTON_BG)
            .border({ width: 1, color: this.itemCount('item_sedative') > 0 ? BORDER : '#2A2428' })
            .borderRadius(2)
            .enabled(this.itemCount('item_sedative') > 0)
            .onClick(() => this.applyItem('item_sedative', 'hero'))
        }
        .layoutWeight(1)
        .height(34)
        .padding({ left: 8, right: 6 })
        .backgroundColor(PANEL)
        .border({ width: 1, color: BORDER })
        .borderRadius(2)
      }
      .width('100%')
      .margin({ top: 6 })

      Column({ space: 8 }) {
        Row() {
          Text('选择你的路')
            .fontSize(9)
            .fontColor(FAINT)
            .letterSpacing(2)
          Blank()
          Text('灰显 = 条件不足')
            .fontSize(8)
            .fontColor(FAINT)
        }
        .width('100%')
        .margin({ bottom: 2 })

        ForEach(this.rawChoices(), (choice: Choice, index: number) => {
          this.choiceButton(choice, index)
        }, (choice: Choice) => choice.text)
      }
      .width('100%')
      .padding({ top: 8, bottom: 10 })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 20, right: 20 })
    .backgroundColor(BG)
  }
}
