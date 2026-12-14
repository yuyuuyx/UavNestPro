import { roleText } from '../../common/Formatters';
import { Account, UserRole } from '../../model/User';
import { AppRepository } from '../../data/AppRepository';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { EmptyState } from '../../components/EmptyState';
import { PageScaffold } from '../../components/PageScaffold';

/** 角色与权限全屏页。 */
@Component
export struct UsersPage {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageProp('pageUsersHeaderSpace') headerSpace: number = 116;
  @Prop users: Account[] = [];
  @Prop currentUsername: string = '';
  private readonly listScroller: Scroller = new Scroller();
  onBack: () => void = () => {
  };
  onEdit: (accountId: string) => void = () => {
  };
  onRoleChanged: () => void = () => {
  };
  onToast: (message: string) => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private roleColor(role: UserRole): string {
    if (role === UserRole.Admin) {
      return this.scheme().accent;
    }
    if (role === UserRole.Operator) {
      return this.scheme().success;
    }
    return this.scheme().textSecondary;
  }

  private roleSoft(role: UserRole): string {
    if (role === UserRole.Admin) {
      return this.scheme().accentSoft;
    }
    if (role === UserRole.Operator) {
      return this.scheme().successSoft;
    }
    return this.scheme().surfaceMuted;
  }

  private changeRole(account: Account, role: UserRole): void {
    if (account.role === role) {
      return;
    }
    if (AppRepository.getInstance().updateAccountRole(account.id, role).isSuccess()) {
      this.onRoleChanged();
      this.onToast('已将 ' + account.username + ' 设为' + roleText(role));
    } else {
      this.onToast('角色修改失败，请确认管理员权限');
    }
  }

  build() {
    PageScaffold({
      scrollable: false,
      hasFooter: true,
      headerSpaceKey: 'pageUsersHeaderSpace',
      pageScrollers: [this.listScroller],
      contentTopInset: 0,
      pageTitle: '角色与权限',
      pageSubtitle: '共 ' + this.users.length.toString() + ' 个账号',
      showBack: true,
      onBack: () => this.onBack(),
      content: this.pageBody.bind(this)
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
          ForEach(this.users, (account: Account) => {
            ListItem() {
              Column({ space: 10 }) {
                Row({ space: Dimens.GAP_MD }) {
                  Stack({ alignContent: Alignment.Center }) {
                    if (account.avatarUri.length > 0) {
                      Image(account.avatarUri)
                        .width(40)
                        .height(40)
                        .objectFit(ImageFit.Cover)
                    } else {
                      Text(account.username.length > 0 ? account.username.substring(0, 1).toUpperCase() : '--')
                        .fontSize(16)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(Color.White)
                    }
                  }
                  .width(40)
                  .height(40)
                  .borderRadius(20)
                  .clip(true)
                  .backgroundColor(this.roleColor(account.role))

                  Column() {
                    Row({ space: 6 }) {
                      Text(account.username)
                        .fontSize(Dimens.FONT_BODY)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(this.scheme().textPrimary)
                      Text(roleText(account.role))
                        .fontSize(Dimens.FONT_CAPTION)
                        .fontColor(this.roleColor(account.role))
                        .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                        .borderRadius(Dimens.RADIUS_SMALL)
                        .backgroundColor(this.roleSoft(account.role))
                    }
                    Text(account.displayName.length > 0 ? account.displayName : '未设置昵称')
                      .fontSize(Dimens.FONT_CAPTION)
                      .fontColor(this.scheme().textTertiary)
                      .margin({ top: 4 })
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  Text('资料')
                    .fontSize(Dimens.FONT_CAPTION)
                    .fontColor(this.scheme().accent)
                    .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                    .borderRadius(Dimens.RADIUS_SMALL)
                    .backgroundColor(this.scheme().accentSoft)
                    .onClick(() => this.onEdit(account.id))
                }
                .width('100%')

                if (account.username === this.currentUsername) {
                  Text('当前登录账号，不能修改自己的角色')
                    .width('100%')
                    .fontSize(10)
                    .fontColor(this.scheme().textTertiary)
                    .padding({ left: 4 })
                } else {
                  Row({ space: 7 }) {
                    Text('角色')
                      .fontSize(11)
                      .fontColor(this.scheme().textTertiary)
                    this.roleChip(account, UserRole.Visitor)
                    this.roleChip(account, UserRole.Operator)
                    this.roleChip(account, UserRole.Admin)
                  }
                  .width('100%')
                  .padding({ left: 4 })
                  .alignItems(VerticalAlign.Center)
                }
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
        .friction(Dimens.SCROLL_FRICTION)
        .flingSpeedLimit(Dimens.FLING_SPEED_LIMIT)
      }
      .width('100%')
      .layoutWeight(1)
    }
  }

  @Builder
  private roleChip(account: Account, role: UserRole) {
    Text(roleText(role))
      .fontSize(11)
      .fontColor(account.role === role ? this.roleColor(role) : this.scheme().textSecondary)
      .padding({ left: 12, right: 12, top: 5, bottom: 5 })
      .borderRadius(Dimens.RADIUS_PILL)
      .backgroundColor(account.role === role ? this.roleSoft(role) : this.scheme().surfaceMuted)
      .border({ width: 1, color: account.role === role ? this.roleColor(role) : this.scheme().border })
      .onClick(() => this.changeRole(account, role))
  }

  }