import { describe, expect, it } from 'vitest'

import { parseBattedBall } from '../src/mappers/battedBallMapper.js'
import { parseKboPlays } from '../src/mappers/playLogMapper.js'

// RECORDED wording was seen in KBO live text. ASSUMED wording has not been seen yet.
const RECORDED = [
  ['우익수 앞 1루타', 'right', 'single'],
  ['좌전 안타', 'left', 'single'],
  ['좌익수 플라이 아웃', 'left', 'flyBall'],
  ['투수 땅볼 아웃', 'pitcher', 'groundBall'],
  ['1루수 땅볼 아웃', 'first', 'groundBall'],
  ['2루수 땅볼 아웃', 'second', 'groundBall'],
  ['3루수 땅볼 아웃', 'third', 'groundBall'],
  ['유격수 땅볼 실책으로 출루', 'short', 'groundBall'],
  ['좌중간 2루타', 'leftCenter', 'double'],
  ['우중간 3루타', 'rightCenter', 'triple'],
  ['우익수 뒤 홈런', 'right', 'homeRun'],
  ['2루수 왼쪽 내야안타', 'second', 'infieldHit'],
  ['유격수 라인드라이브 아웃', 'short', 'lineDrive'],
  ['중견수 희생플라이 아웃', 'center', 'flyBall']
] as const

const ASSUMED = [
  ['중견수 직선타 아웃', 'center', 'lineDrive'],
  ['좌중월 홈런', 'leftCenter', 'homeRun']
] as const

describe('parseBattedBall', () => {
  it.each([...RECORDED, ...ASSUMED])('%s', (text, zone, kind) => {
    expect(parseBattedBall(text, null)).toEqual({
      contact: 'batted',
      battedBall: { zone, kind, isBunt: false, isFoul: false, isDoublePlay: false, distanceMeters: null }
    })
  })

  it('marks bunts, foul flies, and double plays without inventing a kind', () => {
    expect(parseBattedBall('포수 희생번트 아웃', null).battedBall).toMatchObject({ zone: 'catcher', kind: null, isBunt: true })
    expect(parseBattedBall('3루수 번트안타', null).battedBall).toMatchObject({ zone: 'third', kind: 'single', isBunt: true })
    expect(parseBattedBall('1루수 파울플라이 아웃', null).battedBall).toMatchObject({ zone: 'first', kind: 'flyBall', isFoul: true })
    expect(parseBattedBall('유격수 병살타 아웃', null).battedBall).toMatchObject({ zone: 'short', kind: null, isDoublePlay: true })
  })

  it('leaves the zone empty when the sentence has none, even if the fielding detail names a fielder', () => {
    expect(parseBattedBall('땅볼 아웃', '3루수->1루수 송구아웃').battedBall).toMatchObject({ zone: null, kind: 'groundBall' })
    expect(parseBattedBall('실책으로 출루', null).battedBall).toMatchObject({ zone: null, kind: null })
  })

  it('separates at-bats without contact from sentences it cannot read', () => {
    for (const text of ['삼진 아웃', '쓰리번트 삼진 아웃', '스트라이크 낫아웃 출루', '포수 스트라이크 낫 아웃', '볼넷', '고의4구', '몸에 맞는 볼']) {
      expect(parseBattedBall(text, null)).toEqual({ contact: 'none', battedBall: null })
    }
    expect(parseBattedBall('비디오 판독', null)).toEqual({ contact: null, battedBall: null })
  })

  it('reads a stated home run distance and never one for other hits', () => {
    expect(parseBattedBall('좌익수 뒤 홈런', '홈런거리:125M').battedBall?.distanceMeters).toBe(125)
    expect(parseBattedBall('좌익수 뒤 홈런', null).battedBall?.distanceMeters).toBeNull()
    expect(parseBattedBall('좌중간 2루타', '거리 110m').battedBall?.distanceMeters).toBeNull()
  })

  it('is attached to parsed at-bats', () => {
    const plays = parseKboPlays('노시환 : 좌중간 홈런 (홈런거리:120M)<br />투수 박시후 : 투수 서진용 (으)로 교체<br />')
    expect(plays[0]).toMatchObject({ kind: 'substitution', contact: null, battedBall: null })
    expect(plays[1]).toMatchObject({
      isScoring: true, contact: 'batted', battedBall: { zone: 'leftCenter', kind: 'homeRun', distanceMeters: 120 }
    })
  })
})
