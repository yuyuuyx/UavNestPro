import { AlertLevel, AlertRecord, AlertState } from '../../model/Alert';
import { Nest } from '../../model/Nest';
import { alertTypeText } from '../../common/Formatters';
import { AlertScope, todayStartTime } from '../../viewmodel/AlertStats';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../../theme/AppTheme';
import { AppMaterial } from '../../common/AppMaterial';
import { Dimens } from '../../theme/Dimens';
import { NestAlertCard } from '../../components/NestAlertCard';
import { EmptyState } from '../../components/EmptyState';
import { FilterChip } from '../../components/FilterChip';
import { PageScaffold } from '../../components/PageScaffold';
import { SearchField } from '../../components/SearchField';

/** 处理状态筛选。 */
enum StatusFilter {
  All = 0,
  Pending = 1,
  Done = 2
}

/** 告警等级筛选。 */
enum LevelFilter {
  All = 0,
  Critical = 1,
  Warning = 2,
  Info = 3
}

/**
 * 告警记录页。
 *
 * 从告警概览的四张统计卡或「告警记录」入口进入，独立展示记录列表、
 * 状态 / 等级筛选、搜索、详情展开与处理操作。
 */
@Component
export struct AlertRecordsPage {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop alerts: AlertRecord[] = [];
  @Prop nests: Nest[] = [];
  /** 进入时预设的筛选范围。 */
  @Prop initialScope: AlertScope = AlertScope.All;
  /** 是否允许删除（管理员）。 */
  @Prop canManage: boolean = false;

  onBack: () => void = () => {
  };
  onRead: (alertId: string) => void = () => {
  };
  onResolve: (alertId: string) => void = () => {
  };
  onMarkAllRead: () => void = () => {
  };
  onDeleteAlerts: (alertIds: string[]) => void = () => {
  };
  onToast: (message: string) => void = () => {
  };
  /** 打开对应的机巢详情页。 */
  onOpenNest: (nestId: string) => void = () => {
  };

  @State private statusFilter: StatusFilter = StatusFilter.All;
  @State private levelFilter: LevelFilter = LevelFilter.All;
  @State private todayOnly: boolean = false;
  @State private query: string = '';
  @State private selectMode: boolean = false;
  @State private selectedIds: string[] = [];

  aboutToAppear(): void {
    this.todayOnly = this.initialScope === AlertScope.Today;
    if (this.initialScope === AlertScope.Pending) {
      this.statusFilter = StatusFilter.Pending;
    } else if (this.initialScope === AlertScope.Done) {
      this.statusFilter = StatusFilter.Done;
    } else {
      this.statusFilter = StatusFilter.All;
    }
    this.levelFilter = this.initialScope === AlertScope.Critical ? LevelFilter.Critical : LevelFilter.All;
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private nestNameOf(nestId: string): string {
    for (const nest of this.nests) {
      if (nest.id === nestId) {
        return nest.name;
      }
    }
    return nestId;
  }

  private searchText(alert: AlertRecord): string {
    return (this.nestNameOf(alert.nestId) + ' ' + alertTypeText(alert.type) + ' ' +
      alert.value.toString() + alert.unit).toLowerCase();
  }

  /**
   * 应用今日、等级与搜索条件后的基础集合（不含处理状态）。
   *
   * @returns 基础告警列表
   */
  private baseAlerts(): AlertRecord[] {
    const result: AlertRecord[] = [];
    const start: number = todayStartTime();
    const keyword: string = this.query.trim().toLowerCase();
    for (const alert of this.alerts) {
      if (this.todayOnly && alert.time < start) {
        continue;
      }
      if (!this.matchesLevel(alert)) {
        continue;
      }
      if (keyword.length > 0 && this.searchText(alert).indexOf(keyword) < 0) {
        continue;
      }
      result.push(alert);
    }
    return result;
  }

  private matchesLevel(alert: AlertRecord): boolean {
    if (this.levelFilter === LevelFilter.All) {
      return true;
    }
    if (this.levelFilter === LevelFilter.Critical) {
      return alert.level === AlertLevel.Critical;
    }
    if (this.levelFilter === LevelFilter.Warning) {
      return alert.level === AlertLevel.Warning;
    }
    return alert.level === AlertLevel.Info;
  }

  private matchesStatus(alert: AlertRecord): boolean {
    if (this.statusFilter === StatusFilter.All) {
      return true;
    }
    if (this.statusFilter === StatusFilter.Pending) {
      return alert.state === AlertState.Pending;
    }
    return alert.state === AlertState.Done;
  }

  private visibleAlerts(): AlertRecord[] {
    const result: AlertRecord[] = [];
    for (const alert of this.baseAlerts()) {
      if (this.matchesStatus(alert)) {
        result.push(alert);
      }
    }
    return result;
  }

  private statusCount(status: StatusFilter): number {
    if (status === StatusFilter.All) {
      return this.baseAlerts().length;
    }
    let count: number = 0;
    for (const alert of this.baseAlerts()) {
      if (status === StatusFilter.Pending && alert.state === AlertState.Pending) {
        count += 1;
      } else if (status === StatusFilter.Done && alert.state === AlertState.Done) {
        count += 1;
      }
    }
    return count;
  }

  private isSelected(alertId: string): boolean {
    return this.selectedIds.includes(alertId);
  }

  private toggleSelect(alertId: string): void {
    if (this.isSelected(alertId)) {
      this.selectedIds = this.selectedIds.filter((id: string) => id !== alertId);
    } else {
      this.selectedIds = this.selectedIds.concat([alertId]);
    }
  }

  private enterSelect(): void {
    this.selectMode = true;
    this.selectedIds = [];
  }

  private exitSelect(): void {
    this.selectMode = false;
    this.selectedIds = [];
  }

  private changeStatus(status: StatusFilter): void {
    this.statusFilter = status;
    this.exitSelect();
  }

  private confirmDeleteSelected(): void {
    if (this.selectedIds.length === 0) {
      this.onToast('请先选择要删除的告警');
      return;
    }
    const ids: string[] = this.selectedIds;
    const count: string = ids.length.toString();
    this.getUIContext().showAlertDialog({
      title: '删除告警',
      systemMaterial: AppMaterial.dialog(),
      message: '确定删除选中的 ' + count + ' 条告警吗？删除后不可恢复。',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '删除',
        fontColor: this.scheme().danger,
        action: () => {
          this.onDeleteAlerts(ids);
          this.exitSelect();
        }
      }
    });
  }

  @Builder
  private levelChip(label: string, level: LevelFilter) {
    Text(label)
      .fontSize(Dimens.FONT_SMALL)
      .fontColor(this.levelFilter === level ? this.scheme().accent : this.scheme().textSecondary)
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .borderRadius(Dimens.RADIUS_PILL)
      .backgroundColor(this.levelFilter === level ? this.scheme().accentSoft : this.scheme().surface)
      .border({
        width: 1,
        color: this.levelFilter === level ? this.scheme().accentSoft : this.scheme().border
      })
      .onClick(() => {
        this.levelFilter = level;
        this.exitSelect();
      })
  }

  @Builder
  private todayChip() {
    if (this.todayOnly) {
      Row({ space: 5 }) {
        Text('今日')
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().accent)
        SymbolGlyph($r('sys.symbol.xmark'))
          .fontSize(10)
          .fontColor([this.scheme().accent])
      }
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .borderRadius(Dimens.RADIUS_PILL)
      .backgroundColor(this.scheme().accentSoft)
      .onClick(() => this.todayOnly = false)
    }
  }

  @Builder
  private actionBar() {
    Row({ space: 10 }) {
      Text('共 ' + this.visibleAlerts().length.toString() + ' 条')
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
      Blank()

      if (this.selectMode) {
        Text('取消')
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().textSecondary)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .borderRadius(Dimens.RADIUS_PILL)
          .backgroundColor(this.scheme().surface)
          .border({ width: 1, color: this.scheme().border })
          .onClick(() => this.exitSelect())
        Text('删除' + (this.selectedIds.length > 0 ? ' ' + this.selectedIds.length.toString() : ''))
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().danger)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .borderRadius(Dimens.RADIUS_PILL)
          .backgroundColor(this.scheme().dangerSoft)
          .onClick(() => this.confirmDeleteSelected())
      } else {
        Text('全部已读')
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().accent)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .borderRadius(Dimens.RADIUS_PILL)
          .backgroundColor(this.scheme().accentSoft)
          .onClick(() => this.onMarkAllRead())
        if (this.canManage) {
          Text('多选')
            .fontSize(Dimens.FONT_SMALL)
            .fontColor(this.scheme().textSecondary)
            .padding({ left: 12, right: 12, top: 6, bottom: 6 })
            .borderRadius(Dimens.RADIUS_PILL)
            .backgroundColor(this.scheme().surface)
            .border({ width: 1, color: this.scheme().border })
            .onClick(() => this.enterSelect())
        }
      }
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  private cardAction(label: string, primary: boolean, action: () => void) {
    Text(label)
      .fontSize(Dimens.FONT_CAPTION)
      .fontWeight(FontWeight.Medium)
      .fontColor(primary ? this.scheme().onAccent : this.scheme().accent)
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .borderRadius(Dimens.RADIUS_PILL)
      .backgroundColor(primary ? this.scheme().accent : this.scheme().accentSoft)
      .onClick(action)
  }

  @Builder
  private recordCard(alert: AlertRecord) {
    Column({ space: 8 }) {
      Row({ space: 10 }) {
        if (this.selectMode) {
          Stack({ alignContent: Alignment.Center }) {
            if (this.isSelected(alert.id)) {
              SymbolGlyph($r('sys.symbol.checkmark'))
                .fontSize(11)
                .fontColor([Color.White])
            }
          }
          .width(22)
          .height(22)
          .borderRadius(11)
          .margin({ top: 14 })
          .backgroundColor(this.isSelected(alert.id) ? this.scheme().accent : Color.Transparent)
          .border({
            width: 1.5,
            color: this.isSelected(alert.id) ? this.scheme().accent : this.scheme().textDisabled
          })
        }

        Column() {
          NestAlertCard({
            alert: alert,
            nestName: this.nestNameOf(alert.nestId)
          })
        }
        .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
      .onClick(() => {
        if (this.selectMode) {
          this.toggleSelect(alert.id);
        } else {
          this.onOpenNest(alert.nestId);
        }
      })

      if (!this.selectMode && (!alert.read || alert.state === AlertState.Pending)) {
        Row({ space: 8 }) {
          if (!alert.read) {
            this.cardAction('标记已读', false, () => this.onRead(alert.id))
          }
          if (alert.state === AlertState.Pending) {
            this.cardAction('处理完成', true, () => this.onResolve(alert.id))
          }
        }
        .width('100%')
        .padding({ left: 4, right: 4 })
        .alignItems(VerticalAlign.Center)
      }
    }
    .width('100%')
  }

  @Builder
  private alertList() {
    if (this.visibleAlerts().length === 0) {
      EmptyState({
        message: '没有符合条件的告警记录',
        symbol: $r('sys.symbol.bell')
      })
    } else {
      Column({ space: 12 }) {
        ForEach(this.visibleAlerts(), (alert: AlertRecord) => {
          this.recordCard(alert)
        }, (alert: AlertRecord) => alert.id + '_' + alert.state.toString() + '_' + alert.read.toString() + '_' +
          alert.value.toString() + '_' + alert.threshold.toString() + '_' + alert.unit + '_' + alert.level +
          (this.isSelected(alert.id) ? '_selected' : ''))
      }
      .width('100%')
    }
  }

  @Builder
  private pageContent() {
    Column({ space: 12 }) {
      SearchField({
        value: this.query,
        placeholder: '搜索机巢名称或告警内容…',
        onValueChange: (value: string) => {
          this.query = value;
          this.exitSelect();
        }
      })

      Row({ space: 16 }) {
        FilterChip({
          label: '全部',
          count: this.statusCount(StatusFilter.All),
          active: this.statusFilter === StatusFilter.All,
          onTap: () => this.changeStatus(StatusFilter.All)
        })
        FilterChip({
          label: '待处理',
          count: this.statusCount(StatusFilter.Pending),
          active: this.statusFilter === StatusFilter.Pending,
          onTap: () => this.changeStatus(StatusFilter.Pending)
        })
        FilterChip({
          label: '已处理',
          count: this.statusCount(StatusFilter.Done),
          active: this.statusFilter === StatusFilter.Done,
          onTap: () => this.changeStatus(StatusFilter.Done)
        })
      }
      .width('100%')
      .justifyContent(FlexAlign.Start)

      Row({ space: 6 }) {
        this.levelChip('全部等级', LevelFilter.All)
        this.levelChip('严重', LevelFilter.Critical)
        this.levelChip('警告', LevelFilter.Warning)
        this.levelChip('提示', LevelFilter.Info)
        this.todayChip()
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      this.actionBar()
      this.alertList()
    }
    .width('100%')
    .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL, top: Dimens.GAP_MD })
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    PageScaffold({
      pageTitle: '告警记录',
      pageSubtitle: this.visibleAlerts().length.toString() + ' 条 · 共 ' + this.alerts.length.toString() + ' 条',
      showBack: true,
      onBack: () => this.onBack(),
      contentBottomSpace: 24,
      content: this.pageContent.bind(this)
    })
  }
}