import { AppStrings } from '../localization/AppStrings';
import { TextId } from '../localization/TextId';
import { AuditLog, LogKind } from '../model/AuditLog';
import { alertTypeOf } from '../model/Alert';
import { roleOf } from '../model/User';
import { ColorScheme } from '../theme/AppTheme';
import { alertTypeText, commandText, roleText } from './Formatters';

/** 审计日志的本地化展示。 */
export class LogFormatter {
  /**
   * 日志标题。
   *
   * @param log 日志
   * @returns 标题
   */
  static action(log: AuditLog): string {
    if (log.kind === LogKind.LoginFailed) {
      return AppStrings.text(TextId.LogActionLoginFailed);
    }
    if (log.kind === LogKind.LoginSucceeded) {
      return AppStrings.text(TextId.LogActionLoginSucceeded);
    }
    if (log.kind === LogKind.Registered) {
      return AppStrings.text(TextId.LogActionRegistered);
    }
    if (log.kind === LogKind.AccountUpdated) {
      return AppStrings.text(TextId.LogActionAccountUpdated);
    }
    if (log.kind === LogKind.SignedOut) {
      return AppStrings.text(TextId.LogActionSignedOut);
    }
    if (log.kind === LogKind.LogsCleared) {
      return AppStrings.text(TextId.LogActionLogsCleared);
    }
    if (log.kind === LogKind.NestAdded) {
      return AppStrings.text(TextId.LogActionNestAdded);
    }
    if (log.kind === LogKind.NestDeleted) {
      return AppStrings.text(TextId.LogActionNestDeleted);
    }
    if (log.kind === LogKind.AlertsDeleted) {
      return AppStrings.text(TextId.LogActionAlertsDeleted);
    }
    if (log.kind === LogKind.AlertRead) {
      return AppStrings.text(TextId.LogActionAlertRead);
    }
    if (log.kind === LogKind.AlertHandled) {
      return AppStrings.text(TextId.LogActionAlertHandled);
    }
    if (log.kind === LogKind.AlertsAllRead) {
      return AppStrings.text(TextId.LogActionAlertsAllRead);
    }
    if (log.kind === LogKind.SelfCheck) {
      return AppStrings.text(TextId.LogActionSelfCheck);
    }
    if (log.kind === LogKind.CommandExecuted) {
      return AppStrings.text(TextId.LogActionCommandExecuted);
    }
    return AppStrings.text(TextId.LogActionSystemStarted);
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
        return AppStrings.format(TextId.LogDetailLoginNotFound, log.firstArgument);
      }
      if (log.secondArgument === 'locked') {
        return AppStrings.format(TextId.LogDetailLoginLocked, log.firstArgument);
      }
      return AppStrings.format(TextId.LogDetailLoginWrongPassword, log.firstArgument);
    }
    if (log.kind === LogKind.LoginSucceeded) {
      return AppStrings.format(TextId.LogDetailLoginSucceeded, log.firstArgument,
        roleText(roleOf(log.secondArgument)));
    }
    if (log.kind === LogKind.Registered) {
      return AppStrings.format(TextId.LogDetailRegistered, log.firstArgument);
    }
    if (log.kind === LogKind.AccountUpdated) {
      return AppStrings.format(TextId.LogDetailAccountUpdated, log.firstArgument,
        LogFormatter.changes(log.secondArgument));
    }
    if (log.kind === LogKind.SignedOut) {
      return AppStrings.format(TextId.LogDetailSignedOut, log.firstArgument);
    }
    if (log.kind === LogKind.LogsCleared) {
      return AppStrings.text(TextId.LogDetailLogsCleared);
    }
    if (log.kind === LogKind.NestAdded) {
      return AppStrings.format(TextId.LogDetailNestAdded, log.firstArgument, log.secondArgument);
    }
    if (log.kind === LogKind.NestDeleted) {
      return AppStrings.format(TextId.LogDetailNestDeleted, log.firstArgument);
    }
    if (log.kind === LogKind.AlertsDeleted) {
      return AppStrings.format(TextId.LogDetailAlertsDeleted, log.firstArgument);
    }
    if (log.kind === LogKind.AlertRead) {
      return AppStrings.format(TextId.LogDetailAlertRead, log.firstArgument,
        alertTypeText(alertTypeOf(log.secondArgument)));
    }
    if (log.kind === LogKind.AlertHandled) {
      return AppStrings.format(TextId.LogDetailAlertHandled, log.firstArgument,
        alertTypeText(alertTypeOf(log.secondArgument)));
    }
    if (log.kind === LogKind.AlertsAllRead) {
      return AppStrings.format(TextId.LogDetailAlertsAllRead, log.firstArgument);
    }
    if (log.kind === LogKind.SelfCheck) {
      return AppStrings.format(TextId.LogDetailSelfCheck, log.firstArgument, log.secondArgument);
    }
    if (log.kind === LogKind.CommandExecuted) {
      return AppStrings.format(TextId.LogDetailCommandExecuted, log.firstArgument,
        commandText(log.secondArgument));
    }
    return AppStrings.text(TextId.LogDetailSystemStarted);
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
      log.kind === LogKind.CommandExecuted || log.kind === LogKind.SelfCheck) {
      return scheme.success;
    }
    if (log.kind === LogKind.AlertRead || log.kind === LogKind.AlertHandled) {
      return scheme.warning;
    }
    return scheme.accent;
  }

  private static changes(raw: string): string {
    if (raw === 'username') {
      return AppStrings.text(TextId.LogChangeUsername);
    }
    if (raw === 'password') {
      return AppStrings.text(TextId.LogChangePassword);
    }
    if (raw === 'username,password') {
      return AppStrings.text(TextId.LogChangeUsername) + ' / ' +
        AppStrings.text(TextId.LogChangePassword);
    }
    return AppStrings.text(TextId.LogChangeNone);
  }
}
