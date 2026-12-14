import { DeviceLink, LinkConfig } from '../../link/DeviceLink';
import { MqttLogEntry } from '../../link/MqttLog';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../../theme/AppTheme';
import { Dimens } from '../../theme/Dimens';
import { AppButton, ButtonKind } from '../../components/AppButton';
import { AppIconButton } from '../../components/AppIconButton';
import { AppTextField } from '../../components/AppTextField';
import { PageScaffold } from '../../components/PageScaffold';

/**
 * 设备接入设置页。
 *
 * 填写 EMQX 地址、端口、鉴权与设备 ID 后即可连接开发板；配置持久化，下次启动自动连接。
 */
@Component
export struct LinkSettingsPage {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop config: LinkConfig = new LinkConfig();
  /** 当前连接状态文案。 */
  @Prop stateText: string = '未连接';
  /** 最近一次失败原因。 */
  @Prop lastError: string = '';
  /** MQTT 实时日志，最新的在前。 */
  @Prop mqttLogs: MqttLogEntry[] = [];

  onBack: () => void = () => {
  };

  onConnect: (config: LinkConfig) => void = () => {
  };

  onDisconnect: () => void = () => {
  };

  /** 发送一条模拟属性上报，用于自测链路。 */
  onTest: () => void = () => {
  };

  @State private host: string = '';
  @State private port: string = '1883';
  @State private username: string = '';
  @State private password: string = '';
  @State private deviceId: string = '';
  @State private autoConnect: boolean = true;
  @State private hint: string = '';

  aboutToAppear(): void {
    this.host = this.config.host;
    this.port = this.config.port.toString();
    this.username = this.config.username;
    this.password = this.config.password;
    this.deviceId = this.config.deviceId;
    this.autoConnect = this.config.autoConnect;
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private buildConfig(): LinkConfig | null {
    const host: string = this.host.trim();
    const deviceId: string = this.deviceId.trim();
    const portValue: number = Number.parseInt(this.port.trim(), 10);
    if (host.length === 0) {
      this.hint = '请填写 EMQX 地址，例如 192.168.1.20 或 broker.example.com';
      return null;
    }
    if (Number.isNaN(portValue) || portValue <= 0 || portValue > 65535) {
      this.hint = '端口需为 1—65535，MQTT 默认 1883';
      return null;
    }
    if (deviceId.length === 0) {
      this.hint = '请填写设备 ID，用于拼接主题 ' + DeviceLink.TOPIC_ROOT + '/{deviceId}/...';
      return null;
    }
    this.hint = '';
    const config: LinkConfig = new LinkConfig();
    config.host = host;
    config.port = portValue;
    config.username = this.username.trim();
    config.password = this.password;
    config.deviceId = deviceId;
    config.autoConnect = this.autoConnect;
    return config;
  }

  private submit(): void {
    const config: LinkConfig | null = this.buildConfig();
    if (config === null) {
      return;
    }
    this.onConnect(config);
  }

  private stateColor(): string {
    const text: string = this.stateText;
    if (text.indexOf('已连接') >= 0) {
      return this.scheme().success;
    }
    if (text.indexOf('失败') >= 0) {
      return this.scheme().danger;
    }
    return this.scheme().textTertiary;
  }

  private timeText(time: number): string {
    const date: Date = new Date(time);
    return ('0' + date.getHours().toString()).slice(-2) + ':' +
      ('0' + date.getMinutes().toString()).slice(-2) + ':' +
      ('0' + date.getSeconds().toString()).slice(-2);
  }

  private logColor(tag: string): string {
    if (tag === '接收') {
      return this.scheme().accent;
    }
    if (tag === '连接') {
      return this.scheme().success;
    }
    if (tag === '失败') {
      return this.scheme().danger;
    }
    if (tag === '断开') {
      return this.scheme().warning;
    }
    return this.scheme().statGreenAccent;
  }

  build() {
    PageScaffold({
      contentBottomSpace: 24,
      pageTitle: '设备接入',
      pageSubtitle: '连接开发板 · MQTT 物模型',
      showBack: true,
      onBack: () => this.onBack(),
      content: this.pageContent.bind(this)
    })
  }

  /** 标题栏：返回与页面标题。 */
  @Builder
  pageHeader() {
    Row({ space: Dimens.GAP_MD }) {
        AppIconButton({
          symbol: $r('sys.symbol.chevron_left'),
          buttonSize: 40,
          iconSize: 20,
          onTap: () => this.onBack()
        })
        Column({ space: 3 }) {
          Text('设备接入')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
          Text('连接开发板 · MQTT 物模型')
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textTertiary)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({
        left: Dimens.PAGE_HORIZONTAL,
        right: Dimens.PAGE_HORIZONTAL,
        top: 8,
        bottom: 10
      })
  }

  /** 页面内容：连接状态、配置表单与主题说明。 */
  @Builder
  pageContent() {
    Column() {
      Row({ space: Dimens.GAP_SM }) {
        Row()
          .width(8)
          .height(8)
          .borderRadius(4)
          .backgroundColor(this.stateColor())
        Text(this.stateText)
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.stateColor())
          .layoutWeight(1)
      }
      .width('100%')
      .padding(Dimens.GAP_MD)
      .borderRadius(Dimens.RADIUS_MEDIUM)
      .backgroundColor(this.scheme().surfaceMuted)
      .margin({ bottom: Dimens.GAP_LG })

      Column({ space: Dimens.GAP_MD }) {
        AppTextField({
          label: '服务器地址',
          value: this.host,
          placeholder: '192.168.1.20 或 broker.example.com',
          maxLength: 64,
          onValueChange: (value: string) => {
            this.host = value;
          }
        })
        AppTextField({
          label: '端口',
          value: this.port,
          placeholder: '1883',
          maxLength: 5,
          onValueChange: (value: string) => {
            this.port = value;
          }
        })
        AppTextField({
          label: '设备 ID',
          value: this.deviceId,
          placeholder: '与固件一致，例如 nest01',
          maxLength: 32,
          onValueChange: (value: string) => {
            this.deviceId = value;
          }
        })
        AppTextField({
          label: '用户名（可留空）',
          value: this.username,
          placeholder: 'EMQX 用户名',
          maxLength: 32,
          onValueChange: (value: string) => {
            this.username = value;
          }
        })
        AppTextField({
          label: '密码（可留空）',
          value: this.password,
          placeholder: 'EMQX 密码',
          password: true,
          maxLength: 64,
          onValueChange: (value: string) => {
            this.password = value;
          }
        })

        Row() {
          Column({ space: 2 }) {
            Text('启动时自动连接')
              .fontSize(Dimens.FONT_BODY)
              .fontColor(this.scheme().textPrimary)
            Text('断开后按 1→2→4…30 秒退避重连')
              .fontSize(Dimens.FONT_CAPTION)
              .fontColor(this.scheme().textTertiary)
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Toggle({ type: ToggleType.Switch, isOn: this.autoConnect })
            .selectedColor(this.scheme().accent)
            .onChange((isOn: boolean) => {
              this.autoConnect = isOn;
            })
        }
        .width('100%')
        .padding({ top: 4 })

        if (this.hint.length > 0) {
          Text(this.hint)
            .width('100%')
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().danger)
        }
      }
      .width('100%')
      .margin({ bottom: Dimens.GAP_LG })

      Row({ space: Dimens.GAP_SM }) {
        Row() {
          AppButton({
            label: '保存并连接',
            kind: ButtonKind.Primary,
            onTap: () => this.submit()
          })
        }
        .layoutWeight(1)

        Row() {
          AppButton({
            label: '断开',
            kind: ButtonKind.Secondary,
            onTap: () => this.onDisconnect()
          })
        }
        .layoutWeight(1)
      }
      .width('100%')

      if (this.lastError.length > 0) {
        Text('最近错误：' + this.lastError)
          .width('100%')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().danger)
          .margin({ top: Dimens.GAP_SM })
      }

      Row() {
        AppButton({
          label: '发送测试上报',
          kind: ButtonKind.Ghost,
          compact: true,
          onTap: () => this.onTest()
        })
      }
      .width('100%')
      .margin({ top: Dimens.GAP_SM })

      Column({ space: 8 }) {
        Row() {
          Text('实时日志')
            .fontSize(Dimens.FONT_SMALL)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.scheme().textSecondary)
          Blank()
          Text(this.mqttLogs.length.toString() + ' 条')
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textTertiary)
        }
        .width('100%')

        if (this.mqttLogs.length === 0) {
          Text('连接后显示 MQTT 连接与收发日志')
            .width('100%')
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textTertiary)
            .padding({ top: 6, bottom: 6 })
        } else {
          ForEach(this.mqttLogs.slice(0, 8), (entry: MqttLogEntry, index: number) => {
            Row({ space: 8 }) {
              Text(this.timeText(entry.time))
                .fontSize(Dimens.FONT_CAPTION)
                .fontColor(this.scheme().textTertiary)
              Text(entry.tag)
                .fontSize(Dimens.FONT_CAPTION)
                .fontColor(this.logColor(entry.tag))
                .width(30)
              Column({ space: 2 }) {
                Text(entry.topic)
                  .width('100%')
                  .fontSize(Dimens.FONT_CAPTION)
                  .fontColor(this.scheme().textPrimary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                if (entry.detail.length > 0) {
                  Text(entry.detail)
                    .width('100%')
                    .fontSize(Dimens.FONT_CAPTION)
                    .fontColor(this.scheme().textTertiary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)
            .padding({ top: 3, bottom: 3 })
          }, (entry: MqttLogEntry, index: number) => entry.time.toString() + entry.tag + index.toString())
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(Dimens.GAP_MD)
      .borderRadius(Dimens.RADIUS_MEDIUM)
      .backgroundColor(this.scheme().surfaceMuted)
      .margin({ top: Dimens.GAP_MD })

      Column({ space: 6 }) {
        Text('主题约定')
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().textSecondary)
        Text('上行 ' + DeviceLink.TOPIC_ROOT + '/' + (this.deviceId.length > 0 ? this.deviceId : '{deviceId}') + '/properties/report')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
        Text('上行 ' + DeviceLink.TOPIC_ROOT + '/' + (this.deviceId.length > 0 ? this.deviceId : '{deviceId}') + '/event/report')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
        Text('下行 ' + DeviceLink.TOPIC_ROOT + '/' + (this.deviceId.length > 0 ? this.deviceId : '{deviceId}') + '/cmd')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(Dimens.GAP_MD)
      .borderRadius(Dimens.RADIUS_MEDIUM)
      .backgroundColor(this.scheme().surfaceMuted)
      .margin({ top: Dimens.GAP_LG })
    }
    .width('100%')
    .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL })
  }
}
