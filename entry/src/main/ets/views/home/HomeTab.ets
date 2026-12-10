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

  /**
   * 读数指纹。
   *
   * ForEach 只按 key 判定是否需要重建，设备时钟不可信时 updatedAt 可能不变，
   * 因此把实时读数拼进 key，保证数值变化一定能刷新卡片。
   *
   * @param nest 机巢
   * @returns 指纹字符串
   */
  private readingKey(nest: Nest): string {
    const numberText: (value: number | null) => string = (value: number | null): string =>
    value === null ? '-' : value.toFixed(1);
    return numberText(nest.temperature) + ',' + numberText(nest.humidity) + ',' +
      numberText(nest.illuminance) + ',' + numberText(nest.smoke) + ',' + numberText(nest.tiltX) + ',' +
      (nest.waterLeak === null ? '-' : (nest.waterLeak ? '1' : '0')) + ',' +
      (nest.pir === null ? '-' : (nest.pir ? '1' : '0')) + ',' +
      (nest.doorMagnet === null ? '-' : (nest.doorMagnet ? '1' : '0'));
  }

  build() {
    Column() {
      if (this.searchMode) {
        Row({ space: Dimens.GAP_SM }) {
          SearchField({
            value: this.query,
            placeholder: '搜索',
            onValueChange: (value: string) => this.onQueryChange(value)
          })
          Text('取消')
            .fontSize(Dimens.FONT_SMALL)
            .fontColor(this.scheme().accent)
            .onClick(() => this.onCloseSearch())
        }
        .width('100%')
        .margin({ bottom: Dimens.GAP_MD })
      }

      Row({ space: 18 }) {
        FilterChip({
          label: '全部',
          count: this.nests.length,
          active: this.filter === HomeFilter.All,
          onTap: () => this.filter = HomeFilter.All
        })
        FilterChip({
          label: '在线',
          count: countByStatus(this.nests, NestStatus.Online),
          active: this.filter === HomeFilter.Online,
          onTap: () => this.filter = HomeFilter.Online
        })
        FilterChip({
          label: '告警',
          count: countByStatus(this.nests, NestStatus.Alarm),
          active: this.filter === HomeFilter.Alarm,
          onTap: () => this.filter = HomeFilter.Alarm
        })
        FilterChip({
          label: '充电中',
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
          label: '机巢总数'
        })
        MetricTile({
          symbol: $r('sys.symbol.checkmark_circle'),
          value: this.summary().online.toString(),
          label: '在线运行',
          accent: this.scheme().statusOnline
        })
        MetricTile({
          symbol: $r('sys.symbol.exclamationmark_triangle'),
          value: this.summary().alarm.toString(),
          label: '告警设备',
          accent: this.scheme().statusAlarm
        })
        MetricTile({
          symbol: $r('sys.symbol.bolt'),
          value: this.summary().charging.toString(),
          label: '充电中',
          accent: this.scheme().statusCharging
        })
      }
      .width('100%')
      .margin({ top: Dimens.GAP_MD })

      Row({ space: Dimens.GAP_SM }) {
        MetricTile({
          symbol: $r('sys.symbol.wifi_slash'),
          value: this.summary().offline.toString(),
          label: '离线设备',
          accent: this.scheme().statusOffline
        })
        MetricTile({
          symbol: $r('sys.symbol.thermometer'),
          value: this.summary().averageTemperature,
          label: '平均温度'
        })
        MetricTile({
          symbol: $r('sys.symbol.drop'),
          value: this.summary().averageHumidity,
          label: '平均湿度'
        })
        MetricTile({
          symbol: $r('sys.symbol.bell'),
          value: this.summary().pendingAlerts.toString(),
          label: '未处理告警',
          accent: this.scheme().statusAlarm
        })
      }
      .width('100%')
      .margin({ top: Dimens.GAP_SM })

      Row({ space: Dimens.GAP_MD }) {
        QuickActionButton({
          symbol: $r('sys.symbol.checkmark_circle'),
          label: '一键自检',
          primary: true,
          onTap: () => this.onSelfCheck()
        })
        QuickActionButton({
          symbol: $r('sys.symbol.arrow_clockwise'),
          label: '刷新状态',
          onTap: () => this.onRefresh()
        })
      }
      .width('100%')
      .margin({ top: Dimens.GAP_LG })

      SectionHeader({
        title: this.searchMode ? '搜索结果' : '机巢',
        countText: '共 ' + this.visibleNests().length.toString() + ' 台',
        actionLabel: this.canManage ? '添加' : '',
        onAction: () => this.onAdd()
      })

      if (this.visibleNests().length === 0) {
        EmptyState({
          message: this.searchMode ? '没有找到匹配的机巢' : '暂无符合条件的机巢',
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
            // 读数参与 key：设备时钟不可信时 updatedAt 不变，靠读数变化触发卡片重建
            '_' + this.readingKey(nest) + '_' +
            (this.isSelected(nest.id) ? '_selected' : ''))
        }
        .width('100%')
      }

      Text(this.selectMode ? '点击卡片选择，右上角垃圾桶删除' : '长按卡片可删除 · 点击查看详情')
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
