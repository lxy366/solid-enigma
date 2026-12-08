import { router } from '@kit.ArkUI';
import { GameState, createInitialState, isDead } from '../model/GameData';
import { SaveService } from '../logic/SaveService';
import { BG, BLOOD, BORDER, FAINT, GOLD, MUTED, TEXT } from '../common/Theme';

interface EndingRouteParams {
  state?: GameState;
}

/** 结局页：按死亡/最后选择展示不同结局文本。 */
@Entry
@Component
struct EndingPage {
  @State state: GameState = createInitialState();

  aboutToAppear(): void {
    const params: EndingRouteParams = router.getParams() as EndingRouteParams;
    if (params !== undefined && params !== null && params.state !== undefined) {
      this.state = params.state;
      return;
    }
    const saved: GameState | null = SaveService.loadState();
    if (saved !== null) {
      this.state = saved;
    }
  }

  private lastChoice(): string {
    const history: string[] = this.state.history;
    return history.length === 0 ? '' : history[history.length - 1];
  }

  private endingTitle(): string {
    if (this.state.endingId === 'ending_perfect') {
      return '灯火同归';
    }
    if (this.state.endingId === 'ending_alone') {
      return '独行者';
    }
    if (this.state.endingId === 'ending_sacrifice') {
      return '以身为祭';
    }
    if (this.state.endingId === 'ending_wipe' || isDead(this.state)) {
      return '全军覆没';
    }
    const last: string = this.lastChoice();
    if (last.indexOf('献祭') >= 0) {
      return '以记忆换来的黎明';
    }
    if (last.indexOf('砸碎') >= 0) {
      return '碎裂的祭坛';
    }
    if (last.indexOf('逃出') >= 0) {
      return '背对深渊的人';
    }
    return '黯渊尽头';
  }

  private endingText(): string {
    if (this.state.endingId === 'ending_perfect') {
      return '你把最后一个人拉出裂缝。十字军的盾还在，修女的圣歌还在，强盗的脏话也还在。\n\n' +
        '黎明照在四个人身上。这一次，谁也没有被留在黑暗里。';
    }
    if (this.state.endingId === 'ending_alone') {
      return '你从裂缝里爬出来，黎明刺得眼睛发痛。身后没有脚步声。\n\n' +
        '你活了下来，却再也说不清自己是为了什么才活下来。';
    }
    if (this.state.endingId === 'ending_sacrifice') {
      return '你转过身，把裂缝按回黑暗里。同伴的脚步声越来越远，低语终于安静下来。\n\n' +
        '他们会在每年的这一天点一盏灯。灯下没有名字，只有一小片不肯熄灭的光。';
    }
    if (this.state.endingId === 'ending_wipe' || isDead(this.state)) {
      return '祭坛吞下最后一声呼吸。十字军的盾、修女的祈祷、强盗的咒骂，都沉进同一片黑暗。\n\n' +
        '黯渊又安静了，像从未有人来过。';
    }
    const last: string = this.lastChoice();
    if (last.indexOf('献祭') >= 0) {
      return '你捧着那颗心走出石室。它每跳一下，你就忘掉一个名字——' +
        '先是同伴的，后来是母亲的，最后是你自己的。\n\n黎明确实来了。你站在光里，却不知道是谁在站着。';
    }
    if (last.indexOf('砸碎') >= 0) {
      return '祭坛碎成一地肋骨，低语像退潮一样散去。\n\n' +
        '你活着走了出来，但双手从此再也握不稳任何东西。每到夜里，掌心仍会传来心跳。';
    }
    if (last.indexOf('逃出') >= 0) {
      return '你没有回头。身后的门一层层合拢，把某种东西永远留在了黑暗里。\n\n' +
        '你回到了地面，却总觉得少走了一段路——那段路，正在黯渊里替你继续走着。';
    }
    return '你走出了黯渊。但有一部分仍留在那里，替你听着低语。';
  }

  private survivorText(): string {
    let alive: number = 0;
    for (let i = 0; i < this.state.teammates.length; i++) {
      if (this.state.teammates[i].alive && this.state.teammates[i].hp > 0) {
        alive++;
      }
    }
    if (alive === this.state.teammates.length && this.state.heroAlive) {
      return '全员生还 · 灯火未熄';
    }
    if (alive === 0 && !this.state.heroAlive) {
      return '无人归来 · 黯渊长夜';
    }
    if (this.state.heroAlive) {
      return `主角生还 · 队友 ${alive}/${this.state.teammates.length}`;
    }
    return `主角倒下 · 队友 ${alive}/${this.state.teammates.length}`;
  }

  build() {
    Column() {
      Blank()

      Text('THE END')
        .fontSize(9)
        .fontColor(BLOOD)
        .letterSpacing(5)

      Text(this.endingTitle())
        .fontSize(28)
        .fontWeight(700)
        .fontColor(TEXT)
        .letterSpacing(2)
        .textAlign(TextAlign.Center)
        .margin({ top: 16 })

      Row()
        .width(44)
        .height(1)
        .backgroundColor(BLOOD)
        .margin({ top: 20, bottom: 20 })

      Text(this.endingText())
        .fontSize(13)
        .fontColor(MUTED)
        .lineHeight(24)
        .textAlign(TextAlign.Center)

      Blank()

      Row({ space: 12 }) {
        Column({ space: 3 }) {
          Text('HP')
            .fontSize(9)
            .fontColor(BLOOD)
            .letterSpacing(1)
          Text(`${this.state.hp}`)
            .fontSize(22)
            .fontWeight(700)
            .fontColor(TEXT)
        }
        .layoutWeight(1)

        Column({ space: 3 }) {
          Text('SANITY')
            .fontSize(9)
            .fontColor(GOLD)
            .letterSpacing(1)
          Text(`${this.state.sanity}`)
            .fontSize(22)
            .fontWeight(700)
            .fontColor(TEXT)
        }
        .layoutWeight(1)

        Column({ space: 3 }) {
          Text('STEPS')
            .fontSize(9)
            .fontColor(FAINT)
            .letterSpacing(1)
          Text(`${this.state.history.length}`)
            .fontSize(22)
            .fontWeight(700)
            .fontColor(TEXT)
        }
        .layoutWeight(1)
      }
      .width('100%')
      .padding({ top: 16, bottom: 16 })
      .border({ width: { top: 1, bottom: 1 }, color: BORDER })

      Text(this.survivorText())
        .fontSize(9)
        .fontColor(GOLD)
        .letterSpacing(1)
        .margin({ top: 10 })

      Blank()

      Button('返回首页')
        .type(ButtonType.Normal)
        .width('100%')
        .height(52)
        .fontSize(15)
        .fontColor('#F7EEE6')
        .backgroundColor(BLOOD)
        .borderRadius(3)
        .onClick(() => {
          router.replaceUrl({ url: 'pages/Index' });
        })

      Text('旅程已写入本地存档 · 旧路止于此处')
        .fontSize(9)
        .fontColor(FAINT)
        .margin({ top: 12 })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 32, right: 32, top: 24, bottom: 24 })
    .backgroundColor(BG)
  }
}
