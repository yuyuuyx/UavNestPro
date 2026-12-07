/** 机巢远程指令。 */
export enum NestCommand {
  OpenLid = 'openLid',
  CloseLid = 'closeLid',
  StartCharging = 'startCharging',
  StopCharging = 'stopCharging',
  EmergencyStop = 'emergencyStop'
}

/**
 * 字符串还原为指令。
 *
 * @param raw 原始字符串
 * @returns 指令
 */
export function nestCommandOf(raw: string): NestCommand {
  if (raw === NestCommand.CloseLid) {
    return NestCommand.CloseLid;
  }
  if (raw === NestCommand.StartCharging) {
    return NestCommand.StartCharging;
  }
  if (raw === NestCommand.StopCharging) {
    return NestCommand.StopCharging;
  }
  if (raw === NestCommand.EmergencyStop) {
    return NestCommand.EmergencyStop;
  }
  return NestCommand.OpenLid;
}
