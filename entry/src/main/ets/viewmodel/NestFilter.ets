import { Nest, NestStatus } from '../model/Nest';

/** 首页状态筛选。 */
export enum HomeFilter {
  All = 0,
  Online = 1,
  Alarm = 2,
  Charging = 3,
  Offline = 4
}

/**
 * 按状态与关键字筛选机巢。
 *
 * @param nests 机巢列表
 * @param filter 状态筛选
 * @param query 关键字（名称 / 编号 / 地址）
 * @returns 筛选结果
 */
export function filterNests(nests: Nest[], filter: HomeFilter, query: string): Nest[] {
  const keyword: string = query.trim().toLowerCase();
  const result: Nest[] = [];
  for (const nest of nests) {
    if (!matchesStatus(nest, filter)) {
      continue;
    }
    if (keyword.length > 0 && !matchesQuery(nest, keyword)) {
      continue;
    }
    result.push(nest);
  }
  return result;
}

/**
 * 统计某状态机巢数量。
 *
 * @param nests 机巢列表
 * @param status 状态
 * @returns 数量
 */
export function countByStatus(nests: Nest[], status: NestStatus): number {
  let count: number = 0;
  for (const nest of nests) {
    if (nest.status === status) {
      count += 1;
    }
  }
  return count;
}

function matchesStatus(nest: Nest, filter: HomeFilter): boolean {
  if (filter === HomeFilter.All) {
    return true;
  }
  if (filter === HomeFilter.Online) {
    return nest.status === NestStatus.Online;
  }
  if (filter === HomeFilter.Alarm) {
    return nest.status === NestStatus.Alarm;
  }
  if (filter === HomeFilter.Offline) {
    return nest.status === NestStatus.Offline;
  }
  return nest.status === NestStatus.Charging;
}

function matchesQuery(nest: Nest, keyword: string): boolean {
  return nest.name.toLowerCase().includes(keyword) ||
    nest.deviceId.toLowerCase().includes(keyword) ||
    nest.address.toLowerCase().includes(keyword);
}
