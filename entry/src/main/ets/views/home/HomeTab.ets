import { AppStrings } from '../../localization/AppStrings';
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
            placeholder: AppStrings.text(TextId.Search),
            onValueChange: (value: string) => this.onQueryChange(value)
          })
          Text(AppStrings.text(TextId.Cancel))
            .fontSize(Dimens.FONT_SMALL)
            .fontColor(this.scheme().accent)
            .onClick(() => this.onCloseSearch())
        }
        .width('100%')
        .margin({ bottom: Dimens.GAP_MD })
      }

      Row({ space: 18 }) {
        FilterChip({
          label: AppStrings.text(TextId.HomeFilterAll),
          count: this.nests.length,
          active: this.filter === HomeFilter.All,
          onTap: () => this.filter = HomeFilter.All
        })
        FilterChip({
          label: AppStrings.text(TextId.HomeFilterOnline),
          count: countByStatus(this.nests, NestStatus.Online),
          active: this.filter === HomeFilter.Online,
          onTap: () => this.filter = HomeFilter.Online
        })
        FilterChip({
          label: AppStrings.text(TextId.HomeFilterAlarm),
          count: countByStatus(this.nests, NestStatus.Alarm),
          active: this.filter === HomeFilter.Alarm,
          onTap: () => this.filter = HomeFilter.Alarm
        })
        FilterChip({
          label: AppStrings.text(TextId.HomeFilterCharging),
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
          label: AppStrings.text(TextId.MetricTotal)
        })
        MetricTile({
          symbol: $r('sys.symbol.checkmark_circle'),
          value: this.summary().online.toString(),
          label: AppStrings.text(TextId.MetricOnline),
          accent: this.scheme().statusOnline
        })
        MetricTile({
          symbol: $r('sys.symbol.exclamationmark_triangle'),
          value: this.summary().alarm.toString(),
          label: AppStrings.text(TextId.MetricAlarm),
          accent: this.scheme().statusAlarm
        })
        MetricTile({
          symbol: $r('sys.symbol.bolt'),
          value: this.summary().charging.toString(),
          label: AppStrings.text(TextId.MetricCharging),
          accent: this.scheme().statusCharging
        })
      }
      .width('100%')
      .margin({ top: Dimens.GAP_MD })

      Row({ space: Dimens.GAP_SM }) {
        MetricTile({
          symbol: $r('sys.symbol.wifi_slash'),
          value: this.summary().offline.toString(),
          label: AppStrings.text(TextId.MetricOffline),
          accent: this.scheme().statusOffline
        })
        MetricTile({
          symbol: $r('sys.symbol.thermometer'),
          value: this.summary().averageTemperature,
          label: AppStrings.text(TextId.MetricAverageTemperature)
        })
        MetricTile({
          symbol: $r('sys.symbol.drop'),
          value: this.summary().averageHumidity,
          label: AppStrings.text(TextId.MetricAverageHumidity)
        })
        MetricTile({
          symbol: $r('sys.symbol.bell'),
          value: this.summary().pendingAlerts.toString(),
          label: AppStrings.text(TextId.MetricPendingAlerts),
          accent: this.scheme().statusAlarm
        })
      }
      .width('100%')
      .margin({ top: Dimens.GAP_SM })

      Row({ space: Dimens.GAP_MD }) {
        QuickActionButton({
          symbol: $r('sys.symbol.checkmark_circle'),
          label: AppStrings.text(TextId.ActionSelfCheck),
          primary: true,
          onTap: () => this.onSelfCheck()
        })
        QuickActionButton({
          symbol: $r('sys.symbol.arrow_clockwise'),
          label: AppStrings.text(TextId.ActionRefresh),
          onTap: () => this.onRefresh()
        })
      }
      .width('100%')
      .margin({ top: Dimens.GAP_LG })

      SectionHeader({
        title: AppStrings.text(this.searchMode ? TextId.SectionSearchResults : TextId.SectionNests),
        countText: AppStrings.format(TextId.NestsCount, this.visibleNests().length.toString()),
        actionLabel: this.canManage ? AppStrings.text(TextId.Add) : '',
        onAction: () => this.onAdd()
      })

      if (this.visibleNests().length === 0) {
        EmptyState({
          message: AppStrings.text(this.searchMode ? TextId.HomeEmptySearch : TextId.HomeEmpty),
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

      Text(AppStrings.text(this.selectMode ? TextId.HomeFooterSelect : TextId.HomeFooterHint))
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
