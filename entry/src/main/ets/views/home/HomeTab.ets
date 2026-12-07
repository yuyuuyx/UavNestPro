import { AppStrings, Language, languageOf } from '../../localization/AppStrings';
import { TextId } from '../../localization/TextId';
import { AlertRecord } from '../../model/Alert';
import { Nest, NestStatus } from '../../model/Nest';
import { HomeSummary } from '../../viewmodel/HomeSummary';
import { countByStatus, filterNests, HomeFilter } from '../../viewmodel/NestFilter';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { EmptyState } from '../../components/EmptyState';
import { FilterChip } from '../../components/FilterChip';
import { MetricTile } from '../../components/MetricTile';
import { NestCard } from '../../components/NestCard';
import { QuickActionButton } from '../../components/QuickActionButton';
import { SearchField } from '../../components/SearchField';
import { SectionHeader } from '../../components/SectionHeader';

/** 首页：概览指标、状态筛选与机巢列表。 */
@Component
export struct HomeTab {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageProp('appLanguage') languageCode: string = Language.Chinese;
  @Prop nests: Nest[] = [];
  @Prop alerts: AlertRecord[] = [];
  @Prop selectMode: boolean = false;
  @Prop selectedIds: string[] = [];
  @Prop searchMode: boolean = false;
  @Prop query: string = '';
  @Prop canManage: boolean = false;

  onQueryChange: (value: string) => void = () => {
  };
  onCloseSearch: () => void = () => {
  };
  onAdd: () => void = () => {
  };
  onOpen: (nestId: string) => void = () => {
  };
  onToggleSelect: (nestId: string) => void = () => {
  };
  onLongPress: (nestId: string) => void = () => {
  };
  onSelfCheck: () => void = () => {
  };
  onRefresh: () => void = () => {
  };

  @State private filter: HomeFilter = HomeFilter.All;

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private language(): Language {
    return languageOf(this.languageCode);
  }

  private summary(): HomeSummary {
    return HomeSummary.from(this.nests, this.alerts);
  }

  private visibleNests(): Nest[] {
    return filterNests(this.nests, this.filter, this.query);
  }

  private isSelected(nestId: string): boolean {
    return this.selectedIds.includes(nestId);
  }

  build() {
    Column() {
      if (this.searchMode) {
        Row({ space: Dimens.GAP_SM }) {
          SearchField({
            value: this.query,
            placeholder: AppStrings.text(TextId.Search, this.language()),
            onValueChange: (value: string) => this.onQueryChange(value)
          })
          Text(AppStrings.text(TextId.Cancel, this.language()))
            .fontSize(Dimens.FONT_SMALL)
            .fontColor(this.scheme().accent)
            .onClick(() => this.onCloseSearch())
        }
        .width('100%')
        .margin({ bottom: Dimens.GAP_MD })
      }

      Row({ space: 18 }) {
        FilterChip({
          label: AppStrings.text(TextId.HomeFilterAll, this.language()),
          count: this.nests.length,
          active: this.filter === HomeFilter.All,
          onTap: () => this.filter = HomeFilter.All
        })
        FilterChip({
          label: AppStrings.text(TextId.HomeFilterOnline, this.language()),
          count: countByStatus(this.nests, NestStatus.Online),
          active: this.filter === HomeFilter.Online,
          onTap: () => this.filter = HomeFilter.Online
        })
        FilterChip({
          label: AppStrings.text(TextId.HomeFilterAlarm, this.language()),
          count: countByStatus(this.nests, NestStatus.Alarm),
          active: this.filter === HomeFilter.Alarm,
          onTap: () => this.filter = HomeFilter.Alarm
        })
        FilterChip({
          label: AppStrings.text(TextId.HomeFilterCharging, this.language()),
          count: countByStatus(this.nests, NestStatus.Charging),
          active: this.filter === HomeFilter.Charging,
          onTap: () => this.filter = HomeFilter.Charging
        })
      }
      .width('100%')

      Row({ space: Dimens.GAP_SM }) {
        MetricTile({
          symbol: $r('sys.symbol.house'),
          value: this.summary().total.toString(),
          label: AppStrings.text(TextId.MetricTotal, this.language())
        })
        MetricTile({
          symbol: $r('sys.symbol.checkmark_circle'),
          value: this.summary().online.toString(),
          label: AppStrings.text(TextId.MetricOnline, this.language()),
          accent: this.scheme().statusOnline
        })
        MetricTile({
          symbol: $r('sys.symbol.exclamationmark_triangle'),
          value: this.summary().alarm.toString(),
          label: AppStrings.text(TextId.MetricAlarm, this.language()),
          accent: this.scheme().statusAlarm
        })
        MetricTile({
          symbol: $r('sys.symbol.bolt'),
          value: this.summary().charging.toString(),
          label: AppStrings.text(TextId.MetricCharging, this.language()),
          accent: this.scheme().statusCharging
        })
      }
      .width('100%')
      .margin({ top: Dimens.GAP_MD })

      Row({ space: Dimens.GAP_SM }) {
        MetricTile({
          symbol: $r('sys.symbol.wifi_slash'),
          value: this.summary().offline.toString(),
          label: AppStrings.text(TextId.MetricOffline, this.language()),
          accent: this.scheme().statusOffline
        })
        MetricTile({
          symbol: $r('sys.symbol.thermometer'),
          value: this.summary().averageTemperature,
          label: AppStrings.text(TextId.MetricAverageTemperature, this.language())
        })
        MetricTile({
          symbol: $r('sys.symbol.drop'),
          value: this.summary().averageHumidity,
          label: AppStrings.text(TextId.MetricAverageHumidity, this.language())
        })
        MetricTile({
          symbol: $r('sys.symbol.bell'),
          value: this.summary().pendingAlerts.toString(),
          label: AppStrings.text(TextId.MetricPendingAlerts, this.language()),
          accent: this.scheme().statusAlarm
        })
      }
      .width('100%')
      .margin({ top: Dimens.GAP_SM })

      Row({ space: Dimens.GAP_MD }) {
        QuickActionButton({
          symbol: $r('sys.symbol.checkmark_circle'),
          label: AppStrings.text(TextId.ActionSelfCheck, this.language()),
          primary: true,
          onTap: () => this.onSelfCheck()
        })
        QuickActionButton({
          symbol: $r('sys.symbol.arrow_clockwise'),
          label: AppStrings.text(TextId.ActionRefresh, this.language()),
          onTap: () => this.onRefresh()
        })
      }
      .width('100%')
      .margin({ top: Dimens.GAP_LG })

      SectionHeader({
        title: AppStrings.text(this.searchMode ? TextId.SectionSearchResults : TextId.SectionNests, this.language()),
        countText: AppStrings.format(TextId.NestsCount, this.language(), this.visibleNests().length.toString()),
        actionLabel: this.canManage ? AppStrings.text(TextId.Add, this.language()) : '',
        onAction: () => this.onAdd()
      })

      if (this.visibleNests().length === 0) {
        EmptyState({
          message: AppStrings.text(this.searchMode ? TextId.HomeEmptySearch : TextId.HomeEmpty, this.language()),
          symbol: $r('sys.symbol.house')
        })
      } else {
        Column({ space: 10 }) {
          ForEach(this.visibleNests(), (nest: Nest) => {
            NestCard({
              nest: nest,
              selectMode: this.selectMode,
              selected: this.isSelected(nest.id),
              onOpen: () => this.onOpen(nest.id),
              onToggleSelect: () => this.onToggleSelect(nest.id),
              onLongPress: () => this.onLongPress(nest.id)
            })
          }, (nest: Nest) => nest.id + '_' + nest.status.toString() + '_' + nest.updatedAt.toString() + '_' +
            nest.lid.toString() + '_' + nest.charging.toString() + '_' + nest.mode.toString() +
            (this.isSelected(nest.id) ? '_selected' : ''))
        }
        .width('100%')
      }

      Text(AppStrings.text(this.selectMode ? TextId.HomeFooterSelect : TextId.HomeFooterHint, this.language()))
        .width('100%')
        .textAlign(TextAlign.Center)
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .margin({ top: Dimens.GAP_LG })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
