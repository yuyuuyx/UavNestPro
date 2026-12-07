import { AppStrings, Language, languageOf } from '../../localization/AppStrings';
import { TextId } from '../../localization/TextId';
import { AlertRecord, AlertState } from '../../model/Alert';
import { Nest } from '../../model/Nest';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode } from '../../theme/AppTheme';
import { AlertCard } from '../../components/AlertCard';
import { EmptyState } from '../../components/EmptyState';
import { FilterChip } from '../../components/FilterChip';

/** 告警筛选。 */
enum AlertFilter {
  All = 0,
  Pending = 1,
  Done = 2
}

/** 告警中心：状态筛选、展开详情、标记已读与处理完成。 */
@Component
export struct AlertsTab {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageProp('appLanguage') languageCode: string = Language.Chinese;
  @Prop alerts: AlertRecord[] = [];
  @Prop nests: Nest[] = [];
  @Prop selectMode: boolean = false;
  @Prop selectedIds: string[] = [];
  onToggleSelect: (alertId: string) => void = () => {
  };
  onLongPress: (alertId: string) => void = () => {
  };
  onRead: (alertId: string) => void = () => {
  };
  onResolve: (alertId: string) => void = () => {
  };

  @State private filter: AlertFilter = AlertFilter.All;
  @State private expandedId: string = '';

  private language(): Language {
    return languageOf(this.languageCode);
  }

  private countOf(state: AlertState): number {
    let count: number = 0;
    for (const alert of this.alerts) {
      if (alert.state === state) {
        count += 1;
      }
    }
    return count;
  }

  private visibleAlerts(): AlertRecord[] {
    const result: AlertRecord[] = [];
    for (const alert of this.alerts) {
      if (this.filter === AlertFilter.All) {
        result.push(alert);
      } else if (this.filter === AlertFilter.Pending && alert.state === AlertState.Pending) {
        result.push(alert);
      } else if (this.filter === AlertFilter.Done && alert.state === AlertState.Done) {
        result.push(alert);
      }
    }
    return result;
  }

  private nestNameOf(nestId: string): string {
    for (const nest of this.nests) {
      if (nest.id === nestId) {
        return nest.name;
      }
    }
    return nestId;
  }

  private nestDeviceOf(nestId: string): string {
    for (const nest of this.nests) {
      if (nest.id === nestId) {
        return nest.deviceId;
      }
    }
    return '--';
  }

  private isSelected(alertId: string): boolean {
    return this.selectedIds.includes(alertId);
  }

  build() {
    Column() {
      Row({ space: 18 }) {
        FilterChip({
          label: AppStrings.text(TextId.AlertsFilterAll, this.language()),
          count: this.alerts.length,
          active: this.filter === AlertFilter.All,
          onTap: () => this.filter = AlertFilter.All
        })
        FilterChip({
          label: AppStrings.text(TextId.AlertsFilterPending, this.language()),
          count: this.countOf(AlertState.Pending),
          active: this.filter === AlertFilter.Pending,
          onTap: () => this.filter = AlertFilter.Pending
        })
        FilterChip({
          label: AppStrings.text(TextId.AlertsFilterDone, this.language()),
          count: this.countOf(AlertState.Done),
          active: this.filter === AlertFilter.Done,
          onTap: () => this.filter = AlertFilter.Done
        })
      }
      .width('100%')
      .margin({ bottom: Dimens.GAP_MD })

      if (this.visibleAlerts().length === 0) {
        EmptyState({
          message: AppStrings.text(TextId.AlertsEmpty, this.language()),
          symbol: $r('sys.symbol.bell')
        })
      } else {
        Column({ space: 10 }) {
          ForEach(this.visibleAlerts(), (alert: AlertRecord) => {
            AlertCard({
              alert: alert,
              nestName: this.nestNameOf(alert.nestId),
              nestDeviceId: this.nestDeviceOf(alert.nestId),
              selectMode: this.selectMode,
              selected: this.isSelected(alert.id),
              expanded: this.expandedId === alert.id,
              onToggleSelect: () => this.onToggleSelect(alert.id),
              onToggleExpand: () => {
                this.expandedId = this.expandedId === alert.id ? '' : alert.id;
              },
              onRead: () => this.onRead(alert.id),
              onResolve: () => this.onResolve(alert.id),
              onLongPress: () => this.onLongPress(alert.id)
            })
          }, (alert: AlertRecord) => alert.id + '_' + alert.state.toString() + '_' + alert.read.toString() +
            (this.isSelected(alert.id) ? '_selected' : ''))
        }
        .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
