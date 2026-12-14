import { AuditLog, LogKind } from '../model/AuditLog';
import { alertTypeOf } from '../model/Alert';
import { roleOf } from '../model/User';
import { ColorScheme } from '../theme/AppTheme';
import { alertTypeText, commandText, roleText } from './Formatters';

/** 审计日志的展示文案。 */
export class LogFormatter {
  /**
   * 日志标题。
   *
   * @param log 日志
   * @returns 标题
   */
  static action(log: AuditLog): string {
    if (log.kind === LogKind.LoginFailed) {
      return '登录失败';
    }
    if (log.kind === LogKind.LoginSucceeded) {
      return '登录成功';
    }
    if (log.kind === LogKind.Registered) {
      return '用户注册';
    }
    if (log.kind === LogKind.AccountUpdated) {
      return '账号修改';
    }
    if (log.kind === LogKind.SignedOut) {
      return '退出登录';
    }
    if (log.kind === LogKind.LogsCleared) {
      return '日志清空';
    }
    if (log.kind === LogKind.NestAdded) {
      return '添加机巢';
    }
    if (log.kind === LogKind.NestDeleted) {
      return '删除机巢';
    }
    if (log.kind === LogKind.AlertsDeleted) {
      return '删除告警';
    }
    if (log.kind === LogKind.AlertRead) {
      return '告警已读';
    }
    if (log.kind === LogKind.AlertHandled) {
      return '告警处理';
    }
    if (log.kind === LogKind.AlertsAllRead) {
      return '全部已读';
    }
    if (log.kind === LogKind.SelfCheck) {
      return '一键自检';
    }
    if (log.kind === LogKind.CommandExecuted) {
      return '远程控制';
    }
    if (log.kind === LogKind.MqttConnected) {
      return 'MQTT 已连接';
    }
    if (log.kind === LogKind.MqttDisconnected) {
      return 'MQTT 已断开';
    }
    if (log.kind === LogKind.MqttMessage) {
      return 'MQTT 消息';
    }
    return '系统启动';
  }

  /**
   * 日志详情。
   *
   * @param log 日志
   * @returns 详情
   */
  static detail(log: AuditLog): string {
    if (log.kind === LogKind.LoginFailed) {
      if (log.secondArgument === 'notFound') {
        return '账号 ' + log.firstArgument + ' 不存在';
      }
      if (log.secondArgument === 'locked') {
        return '账号 ' + log.firstArgument + ' 因多次失败被临时锁定';
      }
      return '账号 ' + log.firstArgument + ' 密码错误';
    }
    if (log.kind === LogKind.LoginSucceeded) {
      return log.firstArgument + ' 登录成功（' + roleText(roleOf(log.secondArgument)) + '）';
    }
    if (log.kind === LogKind.Registered) {
      return '新用户 ' + log.firstArgument + ' 注册成功';
    }
    if (log.kind === LogKind.AccountUpdated) {
      return '账号 ' + log.firstArgument + ' 已更新（' + LogFormatter.changes(log.secondArgument) + '）';
    }
    if (log.kind === LogKind.SignedOut) {
      return '用户 ' + log.firstArgument + ' 主动退出登录';
    }
    if (log.kind === LogKind.LogsCleared) {
      return '管理员清空了历史日志';
    }
    if (log.kind === LogKind.NestAdded) {
      return '新增机巢 ' + log.firstArgument + '（' + log.secondArgument + '）';
    }
    if (log.kind === LogKind.NestDeleted) {
      return '删除 ' + log.firstArgument + ' 个机巢';
    }
    if (log.kind === LogKind.AlertsDeleted) {
      return '删除 ' + log.firstArgument + ' 条告警';
    }
    if (log.kind === LogKind.AlertRead) {
      return log.firstArgument + ' · ' + alertTypeText(alertTypeOf(log.secondArgument)) + ' 标记已读';
    }
    if (log.kind === LogKind.AlertHandled) {
      return log.firstArgument + ' · ' + alertTypeText(alertTypeOf(log.secondArgument)) + ' 处理完成';
    }
    if (log.kind === LogKind.AlertsAllRead) {
      return '全部告警标记已读（' + log.firstArgument + ' 条）';
    }
    if (log.kind === LogKind.SelfCheck) {
      return '巡检 ' + log.firstArgument + ' 台设备，发现 ' + log.secondArgument + ' 台告警';
    }
    if (log.kind === LogKind.CommandExecuted) {
      return log.firstArgument + ' 执行 ' + commandText(log.secondArgument) + ' 成功';
    }
    if (log.kind === LogKind.MqttConnected) {
      return '已连接 ' + log.firstArgument;
    }
    if (log.kind === LogKind.MqttDisconnected) {
      return '连接断开：' + log.firstArgument;
    }
    if (log.kind === LogKind.MqttMessage) {
      return log.firstArgument + ' · ' + log.secondArgument;
    }
    return '后台日志已就绪';
  }

  /**
   * 日志类型对应的强调色。
   *
   * @param log 日志
   * @param scheme 色板
   * @returns 颜色值
   */
  static color(log: AuditLog, scheme: ColorScheme): string {
    if (log.kind === LogKind.LoginFailed) {
      return scheme.danger;
    }
    if (log.kind === LogKind.LoginSucceeded || log.kind === LogKind.Registered ||
      log.kind === LogKind.CommandExecuted || log.kind === LogKind.SelfCheck ||
      log.kind === LogKind.MqttConnected) {
      return scheme.success;
    }
    if (log.kind === LogKind.MqttMessage) {
      return scheme.accent;
    }
    if (log.kind === LogKind.MqttDisconnected) {
      return scheme.warning;
    }
    if (log.kind === LogKind.AlertRead || log.kind === LogKind.AlertHandled) {
      return scheme.warning;
    }
    return scheme.accent;
  }

  private static changes(raw: string): string {
    if (raw === 'username') {
      return '用户名';
    }
    if (raw === 'password') {
      return '密码';
    }
    if (raw === 'username,password') {
      return '用户名 / 密码';
    }
    return '信息未变化';
  }
}