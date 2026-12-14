import { formatDateTime } from '../../common/Formatters';
import { LogFormatter } from '../../common/LogFormatter';
import { AuditLog } from '../../model/AuditLog';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { EmptyState } from '../../components/EmptyState';
import { PageScaffold } from '../../components/PageScaffold';
import { HdsNavigationMenuItemOptions } from '@kit.UIDesignKit';

/** 后台日志全屏页。 */
@Component
export struct LogsPage {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageProp('pageLogsHeaderSpace') headerSpace: number = 116;
  @Prop logs: AuditLog[] = [];
  private readonly listScroller: Scroller = new Scroller();
  onBack: () => void = () => {
  };
  onClear: () => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private clearMenu(): HdsNavigationMenuItemOptions[] {
    const item: HdsNavigationMenuItemOptions = {
      content: {
        icon: ('sys.symbol.trash'),
        action: () => this.onClear()
      }
    };
    return [item];
  }

  @Builder
  headerOverlay() {
    Row() {
      Text('清空')
        .fontSize(Dimens.FONT_SMALL)
        .fontColor(this.scheme().danger)
        .padding({ left: 12, right: 12, top: 7, bottom: 7 })
        .borderRadius(Dimens.RADIUS_MEDIUM)
        .backgroundColor(this.scheme().surface)
        .border({ width: 1, color: this.scheme().border })
        .onClick(() => this.onClear())
    }
    .width('100%')
    .height(56)
    .justifyContent(FlexAlign.End)
    .alignItems(VerticalAlign.Center)
    .padding({ right: Dimens.PAGE_HORIZONTAL })
  }

  build() {
    PageScaffold({
      scrollable: false,
      hasFooter: true,
      headerSpaceKey: 'pageLogsHeaderSpace',
      pageScrollers: [this.listScroller],
      contentTopInset: 0,
      pageTitle: '后台日志',
      pageSubtitle: '共 ' + this.logs.length.toString() + ' 条记录',
      showBack: true,
      onBack: () => this.onBack(),
      hasHeaderOverlay: true,
      headerOverlay: this.headerOverlay.bind(this),
      content: this.pageBody.bind(this),
      footer: this.pageFooter.bind(this)
    })
  }

  /** 日志列表。 */
  @Builder
  pageBody() {
    if (this.logs.length === 0) {
      Column() {
        EmptyState({
          message: '暂无日志记录',
          symbol: $r('sys.symbol.list_bullet')
        })
      }
      .width('100%')
      .layoutWeight(1)
      .padding({
        left: Dimens.PAGE_HORIZONTAL,
        right: Dimens.PAGE_HORIZONTAL,
        top: this.headerSpace + Dimens.HEADER_CONTENT_GAP
      })
    } else {
      Column() {
        List({ space: 10, scroller: this.listScroller }) {
          ListItem() {
            Column()
              .width('100%')
              .height(this.headerSpace + Dimens.HEADER_CONTENT_GAP)
          }
          ForEach(this.logs, (log: AuditLog) => {
            ListItem() {
              Column() {
                Row() {
                  Text(formatDateTime(log.time))
                    .fontSize(Dimens.FONT_CAPTION)
                    .fontColor(this.scheme().textTertiary)
                    .layoutWeight(1)
                  Text(log.actor === 'system' ? '系统' : log.actor)
                    .fontSize(Dimens.FONT_SMALL)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.scheme().textSecondary)
                }
                .width('100%')

                Text(LogFormatter.action(log))
                  .width('100%')
                  .fontSize(Dimens.FONT_BODY)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(LogFormatter.color(log, this.scheme()))
                  .margin({ top: 5 })

                Text(LogFormatter.detail(log))
                  .width('100%')
                  .fontSize(Dimens.FONT_SMALL)
                  .lineHeight(18)
                  .fontColor(this.scheme().textTertiary)
                  .margin({ top: 2 })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
              .padding(Dimens.CARD_PADDING)
              .borderRadius(Dimens.CARD_RADIUS)
              .backgroundColor(this.scheme().surface)
              .border({ width: 1, color: this.scheme().border })
            }
          }, (log: AuditLog) => log.id)
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL })
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .friction(Dimens.SCROLL_FRICTION)
        .flingSpeedLimit(Dimens.FLING_SPEED_LIMIT)
      }
      .width('100%')
      .layoutWeight(1)
    }
  }

  /** 底部说明，容器负责避让手势区。 */
  @Builder
  pageFooter() {
    Text('日志保存在本机应用数据中。')
      .width('100%')
      .textAlign(TextAlign.Center)
      .fontSize(Dimens.FONT_CAPTION)
      .fontColor(this.scheme().textTertiary)
      .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL, top: Dimens.GAP_MD })
  }
}
