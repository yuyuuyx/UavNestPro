/**
 * 机巢实拍照片映射。
 *
 * 1—6 号为阎良 / 临潼周边的机巢实拍，7—11 号为西安旅游景点主题机巢，
 * 所有卡片（地图、设备列表、详情页）共用同一套照片，保证同一机巢展示一致。
 *
 * @param nestId 机巢 ID
 * @returns 照片资源
 */
export function nestPhoto(nestId: string): Resource {
  if (nestId === 'n2') {
    return $r('app.media.nest_photo_2');
  }
  if (nestId === 'n3') {
    return $r('app.media.nest_photo_3');
  }
  if (nestId === 'n4') {
    return $r('app.media.nest_photo_4');
  }
  if (nestId === 'n5') {
    return $r('app.media.nest_photo_5');
  }
  if (nestId === 'n6') {
    return $r('app.media.nest_photo_6');
  }
  if (nestId === 'n7') {
    return $r('app.media.nest_tour_terracotta');
  }
  if (nestId === 'n8') {
    return $r('app.media.nest_tour_pagoda');
  }
  if (nestId === 'n9') {
    return $r('app.media.nest_tour_citywall');
  }
  if (nestId === 'n10') {
    return $r('app.media.nest_tour_belltower');
  }
  if (nestId === 'n11') {
    return $r('app.media.nest_tour_datang');
  }
  return $r('app.media.nest_photo_1');
}