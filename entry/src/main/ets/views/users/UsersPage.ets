import { roleText } from '../../common/Formatters';
import { AppStrings, Language, languageOf } from '../../localization/AppStrings';
import { TextId } from '../../localization/TextId';
import { Account, UserRole } from '../../model/User';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { AppIconButton } from '../../components/AppIconButton';
import { EmptyState } from '../../components/EmptyState';

/** 用户管理全屏页。 */
@Component
export struct UsersPage {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageProp('appLanguage') languageCode: string = Language.Chinese;
  @Prop users: Account[] = [];
  @Prop topInset: number = 0;
  @Prop bottomInset: number = 0;
  onBack: () => void = () => {
  };
  onEdit: (accountId: string) => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private language(): Language {
    return languageOf(this.languageCode);
  }

  build() {
    Column() {
      Row({ space: Dimens.GAP_MD }) {
        AppIconButton({
          symbol: $r('sys.symbol.chevron_left'),
          buttonSize: 40,
          iconSize: 20,
          onTap: () => this.onBack()
        })
        Column() {
          Text(AppStrings.text(TextId.UsersTitle, this.language()))
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
          Text(AppStrings.format(TextId.UsersCount, this.language(), this.users.length.toString()))
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textTertiary)
            .margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ top: 8, bottom: Dimens.GAP_LG })

      if (this.users.length === 0) {
        EmptyState({
          message: AppStrings.text(TextId.UsersEmpty, this.language()),
          symbol: $r('sys.symbol.person_2')
        })
      } else {
        List({ space: 10 }) {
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
                    Text(roleText(account.role, this.language()))
                      .fontSize(Dimens.FONT_CAPTION)
                      .fontColor(account.role === UserRole.Admin ? this.scheme().accent : this.scheme().textTertiary)
                      .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                      .borderRadius(Dimens.RADIUS_SMALL)
                      .backgroundColor(account.role === UserRole.Admin ? this.scheme().accentSoft :
                        this.scheme().surfaceMuted)
                  }
                  Text(AppStrings.text(TextId.UsersPasswordHidden, this.language()) + ' · ' +
                    (account.displayName.length > 0 ? account.displayName : roleText(account.role, this.language())))
                    .fontSize(Dimens.FONT_CAPTION)
                    .fontColor(this.scheme().textTertiary)
                    .margin({ top: 4 })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Text(AppStrings.text(TextId.UsersEdit, this.language()))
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
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }

      Text(AppStrings.text(TextId.UsersFooter, this.language()))
        .width('100%')
        .textAlign(TextAlign.Center)
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .margin({ top: Dimens.GAP_MD, bottom: this.bottomInset })
    }
    .width('100%')
    .height('100%')
    .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL, top: this.topInset })
    .alignItems(HorizontalAlign.Start)
    .backgroundColor(this.scheme().pageBackground)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
