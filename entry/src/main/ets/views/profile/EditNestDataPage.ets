import {
  ChargingState,
  LidState,
  LocalNestEdit,
  Nest,
  NestStatus,
  WorkMode
} from '../../model/Nest';
import { Dimens } from '../../theme/Dimens';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../../theme/AppTheme';
import { PageScaffold } from '../../components/PageScaffold';

/**
 * 修改本地演示机巢数据。
 *
 * 01 与开发板（MQTT）相连，数据必须从开发板获取，因此不在可编辑列表中；
 * 其余本地机巢可手动修改环境读数、安防开关量、倾角、充电状态、运行模式、
 * 舱盖与在线状态，保存后首页、地图、告警与详情同步刷新。
 */
@Component
export struct EditNestDataPage {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop nests: Nest[] = [];
  onBack: () => void = () => {
  };
  onSave: (edit: LocalNestEdit) => void = () => {
  };

  @State private selectedId: string = '';
  @State private temperature: string = '';
  @State private humidity: string = '';
  @State private illuminance: string = '';
  @State private smoke: string = '';
  @State private battery: string = '';
  @State private tilt: string = '';
  @State private waterLeak: boolean = false;
  @State private doorMagnet: boolean = false;
  @State private pir: boolean = false;
  @State private online: boolean = true;
  @State private charging: ChargingState = ChargingState.Idle;
  @State private mode: WorkMode = WorkMode.Auto;
  @State private lid: LidState = LidState.Closed;
  @State private error: string = '';
  @State private savedHint: string = '';

  aboutToAppear(): void {
    const local: Nest[] = this.localNests();
    if (local.length > 0) {
      this.selectNest(local[0]);
    }
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  /** 01 与开发板相连，不参与本地数据编辑。 */
  private localNests(): Nest[] {
    const result: Nest[] = [];
    for (const nest of this.nests) {
      if (nest.id !== 'n1') {
        result.push(nest);
      }
    }
    return result;
  }

  private selectNest(nest: Nest): void {
    this.selectedId = nest.id;
    this.temperature = nest.temperature === null ? '' : nest.temperature.toString();
    this.humidity = nest.humidity === null ? '' : nest.humidity.toString();
    this.illuminance = nest.illuminance === null ? '' : nest.illuminance.toString();
    this.smoke = nest.smoke === null ? '' : nest.smoke.toString();
    this.battery = nest.battery === null ? '' : nest.battery.toString();
    // 本地演示机巢默认没有倾角读数，按水平 0° 预填
    this.tilt = nest.tiltX === null ? '0' : nest.tiltX.toString();
    this.waterLeak = nest.waterLeak === true;
    this.doorMagnet = nest.doorMagnet === true;
    this.pir = nest.pir === true;
    this.online = nest.status !== NestStatus.Offline;
    this.charging = nest.charging;
    this.mode = nest.mode;
    this.lid = nest.lid;
    this.error = '';
    this.savedHint = '';
  }

  private parse(text: string, label: string, min: number, max: number): number | null {
    const raw: string = text.trim();
    if (raw.length === 0) {
      this.error = label + '不能为空';
      return null;
    }
    const value: number = Number.parseFloat(raw);
    if (Number.isNaN(value) || value < min || value > max) {
      this.error = label + '需在 ' + min.toString() + ' — ' + max.toString() + ' 之间';
      return null;
    }
    return value;
  }

  private save(): void {
    if (this.selectedId.length === 0) {
      return;
    }
    this.error = '';
    this.savedHint = '';
    const temperature: number | null = this.parse(this.temperature, '温度', -40, 85);
    if (temperature === null) {
      return;
    }
    const humidity: number | null = this.parse(this.humidity, '湿度', 0, 100);
    if (humidity === null) {
      return;
    }
    const illuminance: number | null = this.parse(this.illuminance, '光照', 0, 200000);
    if (illuminance === null) {
      return;
    }
    const smoke: number | null = this.parse(this.smoke, '烟雾浓度', 0, 1000);
    if (smoke === null) {
      return;
    }
    const battery: number | null = this.parse(this.battery, '电量', 0, 100);
    if (battery === null) {
      return;
    }
    const tilt: number | null = this.parse(this.tilt, '倾角', -180, 180);
    if (tilt === null) {
      return;
    }

    const edit: LocalNestEdit = new LocalNestEdit();
    edit.nestId = this.selectedId;
    edit.temperature = temperature;
    edit.humidity = humidity;
    edit.illuminance = illuminance;
    edit.smoke = smoke;
    edit.battery = battery;
    edit.tilt = tilt;
    edit.waterLeak = this.waterLeak;
    edit.doorMagnet = this.doorMagnet;
    edit.pir = this.pir;
    edit.online = this.online;
    edit.charging = this.charging;
    edit.mode = this.mode;
    edit.lid = this.lid;
    this.onSave(edit);
    this.savedHint = '已保存，首页、地图、告警与详情数据已同步';
  }

  @Builder
  private sectionTitle(title: string) {
    Text(title)
      .width('100%')
      .fontSize(Dimens.FONT_SMALL)
      .fontWeight(FontWeight.Medium)
      .fontColor(this.scheme().textSecondary)
  }

  @Builder
  private nestChip(nest: Nest) {
    Text(nest.name)
      .fontSize(12)
      .fontColor(this.selectedId === nest.id ? this.scheme().accent : this.scheme().textSecondary)
      .maxLines(1)
      .padding({ left: 12, right: 12, top: 8, bottom: 8 })
      .borderRadius(Dimens.RADIUS_PILL)
      .backgroundColor(this.selectedId === nest.id ? this.scheme().accentSoft : this.scheme().surface)
      .border({
        width: 1,
        color: this.selectedId === nest.id ? this.scheme().accentSoft : this.scheme().border
      })
      .onClick(() => this.selectNest(nest))
  }

  @Builder
  private pageContent() {
    Column({ space: Dimens.GAP_MD }) {
      this.sectionTitle('选择机巢')

      Scroll() {
        Row({ space: 8 }) {
          ForEach(this.localNests(), (nest: Nest) => {
            this.nestChip(nest)
          }, (nest: Nest) => nest.id)
        }
      }
      .width('100%')
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)

      if (this.localNests().length === 0) {
        Text('暂无可编辑的本地机巢')
          .width('100%')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
          .textAlign(TextAlign.Center)
          .padding({ top: 20, bottom: 20 })
      } else {
        this.sectionTitle('环境读数')
        Column() {
          NumberField({ label: '温度', unit: '℃', value: $temperature })
          this.divider()
          NumberField({ label: '湿度', unit: '%RH', value: $humidity })
          this.divider()
          NumberField({ label: '光照', unit: 'lx', value: $illuminance })
          this.divider()
          NumberField({ label: '烟雾浓度', unit: '', value: $smoke })
          this.divider()
          NumberField({ label: '电量', unit: '%', value: $battery })
          this.divider()
          NumberField({ label: '倾角', unit: '°', value: $tilt })
        }
        .width('100%')
        .padding({ left: Dimens.GAP_MD, right: Dimens.GAP_MD })
        .borderRadius(Dimens.CARD_RADIUS)
        .backgroundColor(this.scheme().surface)
        .border({ width: 1, color: this.scheme().border })

        this.sectionTitle('安防状态')
        Column() {
          SwitchField({
            label: '水浸状态',
            hint: '开启表示检测到水浸，使能开启时触发告警',
            value: this.waterLeak,
            onToggle: (value: boolean) => this.waterLeak = value
          })
          this.divider()
          SwitchField({
            label: '门磁状态',
            hint: '开启表示门磁处于打开状态',
            value: this.doorMagnet,
            onToggle: (value: boolean) => this.doorMagnet = value
          })
          this.divider()
          SwitchField({
            label: '人体红外',
            hint: '开启表示检测到有人，触发人体入侵告警',
            value: this.pir,
            onToggle: (value: boolean) => this.pir = value
          })
        }
        .width('100%')
        .padding({ left: Dimens.GAP_MD, right: Dimens.GAP_MD })
        .borderRadius(Dimens.CARD_RADIUS)
        .backgroundColor(this.scheme().surface)
        .border({ width: 1, color: this.scheme().border })

        this.sectionTitle('运行状态')
        Column() {
          SwitchField({
            label: '在线状态',
            hint: '关闭后只保存本地快照，不参与新增告警判定',
            value: this.online,
            onToggle: (value: boolean) => this.online = value
          })
          this.divider()
          SwitchField({
            label: '充电中',
            hint: '开启后机巢状态显示为充电中',
            value: this.charging === ChargingState.Charging,
            onToggle: (value: boolean) => this.charging = value ? ChargingState.Charging : ChargingState.Idle
          })
          this.divider()
          ChoiceField({
            label: '运行模式',
            hint: 'AUTO 自动 / MANUAL 手动',
            options: ['AUTO', 'MANUAL'],
            selected: this.mode === WorkMode.Manual ? 'MANUAL' : 'AUTO',
            onSelect: (value: string) => this.mode = value === 'MANUAL' ? WorkMode.Manual : WorkMode.Auto
          })
          this.divider()
          ChoiceField({
            label: '舱盖',
            hint: '开舱 / 关舱状态',
            options: ['关闭', '开启'],
            selected: this.lid === LidState.Open ? '开启' : '关闭',
            onSelect: (value: string) => this.lid = value === '开启' ? LidState.Open : LidState.Closed
          })
        }
        .width('100%')
        .padding({ left: Dimens.GAP_MD, right: Dimens.GAP_MD })
        .borderRadius(Dimens.CARD_RADIUS)
        .backgroundColor(this.scheme().surface)
        .border({ width: 1, color: this.scheme().border })

        if (this.error.length > 0) {
          Text(this.error)
            .width('100%')
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().danger)
        }

        if (this.savedHint.length > 0) {
          Text(this.savedHint)
            .width('100%')
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().success)
        }

        Row() {
          Text('保存数据')
            .fontSize(Dimens.FONT_BODY)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.scheme().onAccent)
        }
        .width('100%')
        .height(46)
        .justifyContent(FlexAlign.Center)
        .borderRadius(Dimens.RADIUS_MEDIUM)
        .backgroundColor(this.scheme().accent)
        .onClick(() => this.save())
      }
    }
    .width('100%')
    .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL, top: Dimens.GAP_MD })
  }

  @Builder
  private divider() {
    Divider()
      .strokeWidth(1)
      .color(this.scheme().divider)
  }

  build() {
    PageScaffold({
      pageTitle: '修改机巢数据',
      pageSubtitle: '',
      showBack: true,
      onBack: () => this.onBack(),
      contentBottomSpace: 24,
      content: this.pageContent.bind(this)
    })
  }
}

/** 数值输入行：双向绑定，切换机巢时输入框会同步刷新。 */
@Component
struct NumberField {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop label: string = '';
  @Prop unit: string = '';
  @Link value: string;

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  build() {
    Row({ space: Dimens.GAP_MD }) {
      Column({ space: 2 }) {
        Text(this.label)
          .fontSize(14)
          .fontColor(this.scheme().textPrimary)
        Text(this.unit.length > 0 ? this.unit : ' ')
          .fontSize(10)
          .fontColor(this.scheme().textTertiary)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      TextInput({ text: $$this.value, placeholder: '--' })
        .width(140)
        .height(40)
        .fontSize(15)
        .textAlign(TextAlign.End)
        .fontColor(this.scheme().textPrimary)
        .placeholderColor(this.scheme().textDisabled)
        .backgroundColor(this.scheme().surfaceMuted)
        .borderRadius(10)
        .padding({ left: 10, right: 10 })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: 10, bottom: 10 })
  }
}

/** 开关行：父组件持有状态，切换后回写。 */
@Component
struct SwitchField {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop label: string = '';
  @Prop hint: string = '';
  @Prop value: boolean = false;
  onToggle: (value: boolean) => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  build() {
    Row({ space: Dimens.GAP_MD }) {
      Column({ space: 2 }) {
        Text(this.label)
          .fontSize(14)
          .fontColor(this.scheme().textPrimary)
        Text(this.hint)
          .fontSize(10)
          .fontColor(this.scheme().textTertiary)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Toggle({ type: ToggleType.Switch, isOn: this.value })
        .selectedColor(this.scheme().accent)
        .onChange((isOn: boolean) => this.onToggle(isOn))
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: 10, bottom: 10 })
  }
}

/** 二选一或枚举选择行：左侧说明，右侧胶囊选项。 */
@Component
struct ChoiceField {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop label: string = '';
  @Prop hint: string = '';
  @Prop options: string[] = [];
  @Prop selected: string = '';
  onSelect: (value: string) => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  build() {
    Row({ space: Dimens.GAP_MD }) {
      Column({ space: 2 }) {
        Text(this.label)
          .fontSize(14)
          .fontColor(this.scheme().textPrimary)
        Text(this.hint)
          .fontSize(10)
          .fontColor(this.scheme().textTertiary)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Row({ space: 6 }) {
        ForEach(this.options, (option: string) => {
          Text(option)
            .fontSize(12)
            .fontColor(this.selected === option ? this.scheme().accent : this.scheme().textSecondary)
            .padding({ left: 12, right: 12, top: 7, bottom: 7 })
            .borderRadius(Dimens.RADIUS_PILL)
            .backgroundColor(this.selected === option ? this.scheme().accentSoft : this.scheme().surfaceMuted)
            .border({ width: 1, color: this.selected === option ? this.scheme().accentSoft : this.scheme().border })
            .onClick(() => this.onSelect(option))
        }, (option: string) => option + (this.selected === option ? '_selected' : ''))
      }
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: 8, bottom: 8 })
  }
}