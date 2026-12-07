import { AppStrings, Language } from '../localization/AppStrings';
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
   * @param language 语言
   * @returns 标题
   */
  static action(log: AuditLog, language: Language): string {
    if (log.kind === LogKind.LoginFailed) {
      return AppStrings.text(TextId.LogActionLoginFailed, language);
    }
    if (log.kind === LogKind.LoginSucceeded) {
      return AppStrings.text(TextId.LogActionLoginSucceeded, language);
    }
    if (log.kind === LogKind.Registered) {
      return AppStrings.text(TextId.LogActionRegistered, language);
    }
    if (log.kind === LogKind.AccountUpdated) {
      return AppStrings.text(TextId.LogActionAccountUpdated, language);
    }
    if (log.kind === LogKind.SignedOut) {
      return AppStrings.text(TextId.LogActionSignedOut, language);
    }
    if (log.kind === LogKind.LogsCleared) {
      return AppStrings.text(TextId.LogActionLogsCleared, language);
    }
    if (log.kind === LogKind.NestAdded) {
      return AppStrings.text(TextId.LogActionNestAdded, language);
    }
    if (log.kind === LogKind.NestDeleted) {
      return AppStrings.text(TextId.LogActionNestDeleted, language);
    }
    if (log.kind === LogKind.AlertsDeleted) {
      return AppStrings.text(TextId.LogActionAlertsDeleted, language);
    }
    if (log.kind === LogKind.AlertRead) {
      return AppStrings.text(TextId.LogActionAlertRead, language);
    }
    if (log.kind === LogKind.AlertHandled) {
      return AppStrings.text(TextId.LogActionAlertHandled, language);
    }
    if (log.kind === LogKind.AlertsAllRead) {
      return AppStrings.text(TextId.LogActionAlertsAllRead, language);
    }
    if (log.kind === LogKind.SelfCheck) {
      return AppStrings.text(TextId.LogActionSelfCheck, language);
    }
    if (log.kind === LogKind.CommandExecuted) {
      return AppStrings.text(TextId.LogActionCommandExecuted, language);
    }
    return AppStrings.text(TextId.LogActionSystemStarted, language);
  }

  /**
   * 日志详情。
   *
   * @param log 日志
   * @param language 语言
   * @returns 详情
   */
  static detail(log: AuditLog, language: Language): string {
    if (log.kind === LogKind.LoginFailed) {
      if (log.secondArgument === 'notFound') {
        return AppStrings.format(TextId.LogDetailLoginNotFound, language, log.firstArgument);
      }
      if (log.secondArgument === 'locked') {
        return AppStrings.format(TextId.LogDetailLoginLocked, language, log.firstArgument);
      }
      return AppStrings.format(TextId.LogDetailLoginWrongPassword, language, log.firstArgument);
    }
    if (log.kind === LogKind.LoginSucceeded) {
      return AppStrings.format(TextId.LogDetailLoginSucceeded, language, log.firstArgument,
        roleText(roleOf(log.secondArgument), language));
    }
    if (log.kind === LogKind.Registered) {
      return AppStrings.format(TextId.LogDetailRegistered, language, log.firstArgument);
    }
    if (log.kind === LogKind.AccountUpdated) {
      return AppStrings.format(TextId.LogDetailAccountUpdated, language, log.firstArgument,
        LogFormatter.changes(log.secondArgument, language));
    }
    if (log.kind === LogKind.SignedOut) {
      return AppStrings.format(TextId.LogDetailSignedOut, language, log.firstArgument);
    }
    if (log.kind === LogKind.LogsCleared) {
      return AppStrings.text(TextId.LogDetailLogsCleared, language);
    }
    if (log.kind === LogKind.NestAdded) {
      return AppStrings.format(TextId.LogDetailNestAdded, language, log.firstArgument, log.secondArgument);
    }
    if (log.kind === LogKind.NestDeleted) {
      return AppStrings.format(TextId.LogDetailNestDeleted, language, log.firstArgument);
    }
    if (log.kind === LogKind.AlertsDeleted) {
      return AppStrings.format(TextId.LogDetailAlertsDeleted, language, log.firstArgument);
    }
    if (log.kind === LogKind.AlertRead) {
      return AppStrings.format(TextId.LogDetailAlertRead, language, log.firstArgument,
        alertTypeText(alertTypeOf(log.secondArgument), language));
    }
    if (log.kind === LogKind.AlertHandled) {
      return AppStrings.format(TextId.LogDetailAlertHandled, language, log.firstArgument,
        alertTypeText(alertTypeOf(log.secondArgument), language));
    }
    if (log.kind === LogKind.AlertsAllRead) {
      return AppStrings.format(TextId.LogDetailAlertsAllRead, language, log.firstArgument);
    }
    if (log.kind === LogKind.SelfCheck) {
      return AppStrings.format(TextId.LogDetailSelfCheck, language, log.firstArgument, log.secondArgument);
    }
    if (log.kind === LogKind.CommandExecuted) {
      return AppStrings.format(TextId.LogDetailCommandExecuted, language, log.firstArgument,
        commandText(log.secondArgument, language));
    }
    return AppStrings.text(TextId.LogDetailSystemStarted, language);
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

  private static changes(raw: string, language: Language): string {
    if (raw === 'username') {
      return AppStrings.text(TextId.LogChangeUsername, language);
    }
    if (raw === 'password') {
      return AppStrings.text(TextId.LogChangePassword, language);
    }
    if (raw === 'username,password') {
      return AppStrings.text(TextId.LogChangeUsername, language) + ' / ' +
        AppStrings.text(TextId.LogChangePassword, language);
    }
    return AppStrings.text(TextId.LogChangeNone, language);
  }
}
