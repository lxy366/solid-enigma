import { promptAction, router } from '@kit.ArkUI';
import { createInitialState, GameState } from '../model/GameData';
import { GameEngine } from '../logic/GameEngine';
import { SaveService } from '../logic/SaveService';
import { BG, BLOOD, BLOOD_DIM, BORDER, FAINT, MUTED, TEXT } from '../common/Theme';

/** 首页：新游戏 / 继续游戏入口。 */
@Entry
@Component
struct Index {
  @State hasSave: boolean = false;
  @State finishedSave: boolean = false;
  @State previewHp: number = 100;
  @State previewSanity: number = 100;

  onPageShow(): void {
    const saved: GameState | null = SaveService.loadState();
    this.hasSave = saved !== null && !GameEngine.isFinished(saved);
    this.finishedSave = saved !== null && GameEngine.isFinished(saved);
    if (saved !== null) {
      this.previewHp = saved.hp;
      this.previewSanity = saved.sanity;
    }
  }

  private startNew(): void {
    const state: GameState = createInitialState();
    SaveService.saveState(state);
    router.pushUrl({ url: 'pages/GamePage', params: { state: state } });
  }

  private continueGame(): void {
    const saved: GameState | null = SaveService.loadState();
    if (saved === null) {
      promptAction.showToast({ message: '没有找到旧日的足迹' });
      this.hasSave = false;
      return;
    }
    router.pushUrl({ url: 'pages/GamePage', params: { state: saved } });
  }

  build() {
    Column() {
      Blank()

      Text('A DARK TEXT ADVENTURE')
        .fontSize(9)
        .fontColor(BLOOD)
        .letterSpacing(4)
        .fontWeight(500)

      Text('黯渊行者')
        .fontSize(46)
        .fontWeight(700)
        .fontColor(TEXT)
        .letterSpacing(8)
        .margin({ top: 16 })

      Row()
        .width(52)
        .height(2)
        .backgroundColor(BLOOD)
        .margin({ top: 20, bottom: 18 })

      Text('在低语与血肉之间做出选择，\n用生命和理智换一条通往深渊尽头的路。')
        .fontSize(13)
        .fontColor(MUTED)
        .lineHeight(23)
        .textAlign(TextAlign.Center)

      Blank()

      Button('直面深渊')
        .type(ButtonType.Normal)
        .width('100%')
        .height(54)
        .fontSize(16)
        .fontWeight(600)
        .fontColor('#F7EEE6')
        .backgroundColor(BLOOD)
        .borderRadius(3)
        .onClick(() => this.startNew())

      Button('重走旧路')
        .type(ButtonType.Normal)
        .width('100%')
        .height(54)
        .fontSize(15)
        .fontColor(this.hasSave ? TEXT : FAINT)
        .backgroundColor(Color.Transparent)
        .border({ width: 1, color: this.hasSave ? BLOOD_DIM : BORDER })
        .borderRadius(3)
        .margin({ top: 12 })
        .enabled(this.hasSave)
        .onClick(() => this.continueGame())

      Text(this.finishedSave ? '旧路已抵达尽头' : (this.hasSave ? '旧日的足迹仍在' : '尚无旧路可走'))
        .fontSize(10)
        .fontColor(FAINT)
        .margin({ top: 14 })

      Blank()

      Text(this.hasSave ? `HP ${this.previewHp} · SANITY ${this.previewSanity} · 本地存档` : '本地存档 · 自动保存')
        .fontSize(9)
        .fontColor(FAINT)
        .letterSpacing(1)
    }
    .width('100%')
    .height('100%')
    .padding({ left: 36, right: 36, top: 24, bottom: 24 })
    .backgroundColor(BG)
  }
}
