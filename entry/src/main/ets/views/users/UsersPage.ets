import { roleText } from '../../common/Formatters';
import { Account, UserRole } from '../../model/User';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { EmptyState } from '../../components/EmptyState';
import { PageScaffold } from '../../components/PageScaffold';

/** 用户管理全屏页。 */
@Component
export struct UsersPage {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageProp('pageUsersHeaderSpace') headerSpace: number = 116;
  @Prop users: Account[] = [];
  private readonly listScroller: Scroller = new Scroller();
  onBack: () => void = () => {
  };
  onEdit: (accountId: string) => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  build() {
    PageScaffold({
      scrollable: false,
      hasFooter: true,
      headerSpaceKey: 'pageUsersHeaderSpace',
      pageScrollers: [this.listScroller],
      contentTopInset: 0,
      pageTitle: '用户管理',
      pageSubtitle: '共 ' + this.users.length.toString() + ' 个账号',
      showBack: true,
      onBack: () => this.onBack(),
      content: this.pageBody.bind(this),
      footer: this.pageFooter.bind(this)
    })
  }

  /** 账号列表。 */
  @Builder
  pageBody() {
    if (this.users.length === 0) {
      Column() {
        EmptyState({
          message: '暂无账号',
          symbol: $r('sys.symbol.person_2')
        })
      }
      .width('100%')
      .layoutWeight(1)
      .padding({
        left: Dimens.PAGE_HORIZONTAL,
        right: Dimens.PAGE_HORIZONTAL,
        top: this.headerSpace + Dimens.GAP_MD
      })
    } else {
      Column() {
        List({ space: 10, scroller: this.listScroller }) {
        ListItem() {
          Column()
            .width('100%')
            .height(this.headerSpace + Dimens.GAP_SM)
        }
        ForEach(this.users, (account: Account) => {
          ListItem() {
            Row({ space: Dimens.GAP_MD }) {
              Text(account.username.length > 0 ? account.username.substring(0, 1).toUpperCase() : '--')
                .width(40)
                .height(40)
                .textAlign(TextAlign.Center)
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .borderRadius(20)
                .backgroundColor(this.scheme().accent)

              Column() {
                Row({ space: 6 }) {
                  Text(account.username)
                    .fontSize(Dimens.FONT_BODY)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.scheme().textPrimary)
                  Text(roleText(account.role))
                    .fontSize(Dimens.FONT_CAPTION)
                    .fontColor(account.role === UserRole.Admin ? this.scheme().accent : this.scheme().textTertiary)
                    .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                    .borderRadius(Dimens.RADIUS_SMALL)
                    .backgroundColor(account.role === UserRole.Admin ? this.scheme().accentSoft :
                      this.scheme().surfaceMuted)
                }
                Text('密码已隐藏 · ' +
                  (account.displayName.length > 0 ? account.displayName : roleText(account.role)))
                  .fontSize(Dimens.FONT_CAPTION)
                  .fontColor(this.scheme().textTertiary)
                  .margin({ top: 4 })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Text('修改')
                .fontSize(Dimens.FONT_CAPTION)
                .fontColor(this.scheme().accent)
                .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                .borderRadius(Dimens.RADIUS_SMALL)
                .backgroundColor(this.scheme().accentSoft)
                .onClick(() => this.onEdit(account.id))
            }
            .width('100%')
            .padding(Dimens.GAP_MD)
            .borderRadius(Dimens.CARD_RADIUS)
            .backgroundColor(this.scheme().surface)
            .border({ width: 1, color: this.scheme().border })
          }
        }, (account: Account) => account.id + '_' + account.username + '_' + account.role)
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL })
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      }
      .width('100%')
      .layoutWeight(1)
    }
  }

  /** 底部说明，容器负责避让手势区。 */
  @Builder
  pageFooter() {
    Text('演示数据仅保存在本机；正式项目应使用服务端鉴权与密码哈希。')
      .width('100%')
      .textAlign(TextAlign.Center)
      .fontSize(Dimens.FONT_CAPTION)
      .fontColor(this.scheme().textTertiary)
      .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL, top: Dimens.GAP_MD })
  }
}
