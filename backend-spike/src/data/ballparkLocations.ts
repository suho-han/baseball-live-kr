export interface BallparkLocation {
  /** Same key as the ballpark drawing config (`ballparks/<key>.json`). */
  readonly key: string
  /** Stadium names as the KBO source writes them (`S_NM`). */
  readonly venues: readonly string[]
  readonly latitude: number
  readonly longitude: number
  /** A closed dome shows no sky, so its weather is never fetched. */
  readonly dome?: true
  /** Page the coordinates were read from on 2026-12-25. */
  readonly source: string
}

export const ballparkLocations: readonly BallparkLocation[] = [
  {
    // 2027년부터 "잠실"은 주경기장이다. 기존 야구장과 약 400m 거리라 2026년 경기에도 이 좌표를 쓴다.
    key: 'jamsilmain',
    venues: ['잠실'],
    latitude: 37.515861,
    longitude: 127.072806,
    source: 'https://en.wikipedia.org/wiki/Seoul_Olympic_Stadium'
  },
  {
    key: 'gocheok',
    venues: ['고척'],
    latitude: 37.498222,
    longitude: 126.86725,
    dome: true,
    source: 'https://en.wikipedia.org/wiki/Gocheok_Sky_Dome'
  },
  {
    key: 'incheon',
    venues: ['문학'],
    latitude: 37.436778,
    longitude: 126.693306,
    source: 'https://en.wikipedia.org/wiki/Incheon_SSG_Landers_Field'
  },
  {
    key: 'suwon',
    venues: ['수원'],
    latitude: 37.299778,
    longitude: 127.009667,
    source: 'https://dbpedia.org/page/Suwon_Baseball_Stadium'
  },
  {
    key: 'daejeon',
    venues: ['대전'],
    latitude: 36.31625,
    longitude: 127.431444,
    source: 'https://en.wikipedia.org/wiki/Daejeon_Hanwha_Life_Ballpark'
  },
  {
    key: 'gwangju',
    venues: ['광주'],
    latitude: 35.168139,
    longitude: 126.889111,
    source: 'https://en.wikipedia.org/wiki/Gwangju-Kia_Champions_Field'
  },
  {
    key: 'daegu',
    venues: ['대구'],
    latitude: 35.840917,
    longitude: 128.681611,
    source: 'https://en.wikipedia.org/wiki/Daegu_Samsung_Lions_Park'
  },
  {
    key: 'changwon',
    venues: ['창원'],
    latitude: 35.222444,
    longitude: 128.581833,
    source: 'https://en.wikipedia.org/wiki/Changwon_NC_Park'
  },
  {
    key: 'sajik',
    venues: ['사직'],
    latitude: 35.194028,
    longitude: 129.061611,
    source: 'https://en.wikipedia.org/wiki/Sajik_Baseball_Stadium'
  },
  {
    key: 'pohang',
    venues: ['포항'],
    latitude: 36.007778,
    longitude: 129.359444,
    source: 'https://en.wikipedia.org/wiki/Pohang_Baseball_Stadium'
  },
  {
    key: 'ulsan',
    venues: ['울산'],
    latitude: 35.53195,
    longitude: 129.26615,
    source: 'https://en.wikipedia.org/wiki/Ulsan_Munsu_Baseball_Stadium'
  },
  {
    key: 'cheongju',
    venues: ['청주'],
    latitude: 36.63861,
    longitude: 127.47,
    source: 'https://en.wikipedia.org/wiki/Cheongju_Baseball_Stadium'
  }
]

const locationsByVenue = new Map(
  ballparkLocations.flatMap((location) => location.venues.map((venue) => [venue, location] as const))
)

export function findBallparkLocation(venue: string | null): BallparkLocation | null {
  return venue === null ? null : locationsByVenue.get(venue.trim()) ?? null
}
