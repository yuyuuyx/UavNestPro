import { Nest } from '../model/Nest';

/** 地图标记位置。 */
export class MapMarker {
  nest: Nest = new Nest();
  leftPercent: number = 50;
  topPercent: number = 50;
}

/**
 * 将机巢经纬度归一化为示意地图上的百分比坐标。
 *
 * @param nests 机巢列表
 * @returns 标记列表
 */
export function projectNests(nests: Nest[]): MapMarker[] {
  const markers: MapMarker[] = [];
  if (nests.length === 0) {
    return markers;
  }
  let minLongitude: number = nests[0].longitude;
  let maxLongitude: number = nests[0].longitude;
  let minLatitude: number = nests[0].latitude;
  let maxLatitude: number = nests[0].latitude;
  for (const nest of nests) {
    minLongitude = Math.min(minLongitude, nest.longitude);
    maxLongitude = Math.max(maxLongitude, nest.longitude);
    minLatitude = Math.min(minLatitude, nest.latitude);
    maxLatitude = Math.max(maxLatitude, nest.latitude);
  }
  const longitudeSpan: number = maxLongitude - minLongitude === 0 ? 1 : maxLongitude - minLongitude;
  const latitudeSpan: number = maxLatitude - minLatitude === 0 ? 1 : maxLatitude - minLatitude;
  for (const nest of nests) {
    const marker: MapMarker = new MapMarker();
    marker.nest = nest;
    marker.leftPercent = 24 + ((nest.longitude - minLongitude) / longitudeSpan) * 48;
    // 顶部避开标题栏与筛选轨道，底部预留附近机巢卡的空间
    marker.topPercent = 18 + ((maxLatitude - nest.latitude) / latitudeSpan) * 50;
    markers.push(marker);
  }
  return markers;
}
