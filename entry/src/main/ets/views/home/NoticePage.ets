/**
 * 警方提示海报全屏查看页。
 *
 * 从首页 Banner 的「了解更多」进入，整张海报等比完整展示，点击左上角关闭。
 */
@Component
export struct NoticePage {
  @StorageProp('safeAreaTop') safeTop: number = 0;
  onClose: () => void = () => {
  };

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Image($r('app.media.anti_fraud_notice'))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Contain)
        .onClick(() => this.onClose())

      Row() {
        Stack({ alignContent: Alignment.Center }) {
          SymbolGlyph($r('sys.symbol.xmark'))
            .fontSize(18)
            .fontColor([Color.White])
        }
        .width(40)
        .height(40)
        .borderRadius(20)
        .backgroundColor('rgba(0, 0, 0, 0.42)')
        .border({ width: 1, color: 'rgba(255, 255, 255, 0.38)' })
        .onClick(() => this.onClose())
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: this.safeTop + 8 })
      .justifyContent(FlexAlign.Start)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#1B3A7D')
  }
}