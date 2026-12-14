/**
 * 审计日志类型。
 *
 * 日志只保存类型与参数，标题和详情在展示层翻译，历史日志也能正确显示。
 */
export enum LogKind {
  SystemStarted = 'systemStarted',
  LoginFailed = 'loginFailed',
  LoginSucceeded = 'loginSucceeded',
  Registered = 'registered',
  AccountUpdated = 'accountUpdated',
  SignedOut = 'signedOut',
  LogsCleared = 'logsCleared',
  NestAdded = 'nestAdded',
  NestDeleted = 'nestDeleted',
  AlertsDeleted = 'alertsDeleted',
  AlertRead = 'alertRead',
  AlertHandled = 'alertHandled',
  AlertsAllRead = 'alertsAllRead',
  SelfCheck = 'selfCheck',
  CommandExecuted = 'commandExecuted',
  MqttConnected = 'mqttConnected',
  MqttDisconnected = 'mqttDisconnected',
  MqttMessage = 'mqttMessage'
}

/** 审计日志记录。 */
export class AuditLog {
  id: string = '';
  time: number = 0;
  actor: string = '';
  kind: LogKind = LogKind.SystemStarted;
  /** 通用参数一。 */
  firstArgument: string = '';
  /** 通用参数二。 */
  secondArgument: string = '';
  /** 通用参数三。 */
  thirdArgument: string = '';

  /**
   * 复制日志。
   *
   * @returns 新日志对象
   */
  clone(): AuditLog {
    const copy: AuditLog = new AuditLog();
    copy.id = this.id;
    copy.time = this.time;
    copy.actor = this.actor;
    copy.kind = this.kind;
    copy.firstArgument = this.firstArgument;
    copy.secondArgument = this.secondArgument;
    copy.thirdArgument = this.thirdArgument;
    return copy;
  }
}

/** 日志持久化结构。 */
export interface AuditLogDto {
  id?: string;
  time?: number;
  actor?: string;
  kind?: string;
  firstArgument?: string;
  secondArgument?: string;
  thirdArgument?: string;
}

/**
 * 字符串还原为日志类型。
 *
 * @param raw 原始字符串
 * @returns 日志类型
 */
export function logKindOf(raw: string | undefined): LogKind {
  if (raw === LogKind.LoginFailed) {
    return LogKind.LoginFailed;
  }
  if (raw === LogKind.LoginSucceeded) {
    return LogKind.LoginSucceeded;
  }
  if (raw === LogKind.Registered) {
    return LogKind.Registered;
  }
  if (raw === LogKind.AccountUpdated) {
    return LogKind.AccountUpdated;
  }
  if (raw === LogKind.SignedOut) {
    return LogKind.SignedOut;
  }
  if (raw === LogKind.LogsCleared) {
    return LogKind.LogsCleared;
  }
  if (raw === LogKind.NestAdded) {
    return LogKind.NestAdded;
  }
  if (raw === LogKind.NestDeleted) {
    return LogKind.NestDeleted;
  }
  if (raw === LogKind.AlertsDeleted) {
    return LogKind.AlertsDeleted;
  }
  if (raw === LogKind.AlertRead) {
    return LogKind.AlertRead;
  }
  if (raw === LogKind.AlertHandled) {
    return LogKind.AlertHandled;
  }
  if (raw === LogKind.AlertsAllRead) {
    return LogKind.AlertsAllRead;
  }
  if (raw === LogKind.SelfCheck) {
    return LogKind.SelfCheck;
  }
  if (raw === LogKind.CommandExecuted) {
    return LogKind.CommandExecuted;
  }
  if (raw === LogKind.MqttConnected) {
    return LogKind.MqttConnected;
  }
  if (raw === LogKind.MqttDisconnected) {
    return LogKind.MqttDisconnected;
  }
  if (raw === LogKind.MqttMessage) {
    return LogKind.MqttMessage;
  }
  return LogKind.SystemStarted;
}

/**
 * DTO 转日志。
 *
 * @param dto 持久化结构
 * @returns 日志对象
 */
export function auditLogFromDto(dto: AuditLogDto): AuditLog {
  const log: AuditLog = new AuditLog();
  log.id = dto.id === undefined ? '' : dto.id;
  log.time = dto.time === undefined ? 0 : dto.time;
  log.actor = dto.actor === undefined ? '' : dto.actor;
  log.kind = logKindOf(dto.kind);
  log.firstArgument = dto.firstArgument === undefined ? '' : dto.firstArgument;
  log.secondArgument = dto.secondArgument === undefined ? '' : dto.secondArgument;
  log.thirdArgument = dto.thirdArgument === undefined ? '' : dto.thirdArgument;
  return log;
}

/**
 * 日志转 DTO。
 *
 * @param log 日志
 * @returns 持久化结构
 */
export function auditLogToDto(log: AuditLog): AuditLogDto {
  const dto: AuditLogDto = {
    id: log.id,
    time: log.time,
    actor: log.actor,
    kind: log.kind,
    firstArgument: log.firstArgument,
    secondArgument: log.secondArgument,
    thirdArgument: log.thirdArgument
  };
  return dto;
}
