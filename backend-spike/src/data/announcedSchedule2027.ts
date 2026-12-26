/**
 * 2027 regular season as announced by KBO on 2026-12-18: 675 of the 720 games, through August 29.
 * Read from https://www.etoday.co.kr/news/view/2662705. The article gives no start times, so none are listed.
 * KBO's own schedule replaces these games once their month is loaded.
 */
export const ANNOUNCED_ON = '20261218'
export const ANNOUNCED_SEASON = '2027'

/** First day, last day, and away-home pairs that play every day in between. */
export const announcedSeries: ReadonlyArray<readonly [start: string, end: string, matchups: string]> = [
  ['03-20', '03-21', '한화-LG, 롯데-SSG, 두산-KT, NC-삼성, 키움-KIA'],
  ['03-23', '03-25', '키움-LG, 두산-SSG, 한화-KT, 롯데-삼성, NC-KIA'],
  ['03-26', '03-28', 'KIA-두산, 삼성-키움, SSG-한화, KT-롯데, LG-NC'],
  ['03-30', '04-01', '삼성-LG, 두산-키움, KIA-SSG, 한화-롯데, KT-NC'],
  ['04-02', '04-04', 'NC-두산, 키움-SSG, LG-KT, 한화-삼성, 롯데-KIA'],
  ['04-06', '04-08', '롯데-LG, NC-키움, SSG-KT, 두산-한화, 삼성-KIA'],
  ['04-09', '04-11', 'KIA-LG, 한화-키움, KT-삼성, 두산-롯데, SSG-NC'],
  ['04-13', '04-15', '삼성-두산, LG-SSG, KIA-KT, NC-한화, 키움-롯데'],
  ['04-16', '04-18', '두산-LG, KT-키움, 삼성-SSG, 한화-KIA, 롯데-NC'],
  ['04-20', '04-22', 'KT-LG, 키움-한화, KIA-삼성, SSG-롯데, 두산-NC'],
  ['04-23', '04-25', '키움-두산, NC-KT, 삼성-한화, SSG-KIA, LG-롯데'],
  ['04-27', '04-29', '한화-두산, 롯데-키움, NC-SSG, LG-삼성, KT-KIA'],
  ['04-30', '05-02', 'SSG-LG, 롯데-KT, KIA-한화, 두산-삼성, 키움-NC'],
  ['05-04', '05-06', 'LG-두산, SSG-키움, KT-한화, 삼성-롯데, KIA-NC'],
  ['05-07', '05-09', 'KT-두산, 한화-SSG, 키움-삼성, LG-KIA, NC-롯데'],
  ['05-11', '05-13', 'NC-LG, 키움-KT, 롯데-한화, SSG-삼성, 두산-KIA'],
  ['05-14', '05-16', '롯데-두산, KIA-키움, KT-SSG, LG-한화, 삼성-NC'],
  ['05-18', '05-20', 'SSG-두산, LG-키움, 삼성-KT, KIA-롯데, 한화-NC'],
  ['05-21', '05-23', 'KT-LG, 키움-한화, SSG-삼성, 두산-KIA, NC-롯데'],
  ['05-25', '05-27', '키움-두산, NC-SSG, 롯데-한화, LG-삼성, KT-KIA'],
  ['05-28', '05-30', '한화-두산, KIA-키움, 삼성-KT, SSG-롯데, LG-NC'],
  ['06-01', '06-03', 'KIA-LG, 한화-키움, SSG-KT, 두산-롯데, 삼성-NC'],
  ['06-04', '06-06', '롯데-LG, 두산-SSG, KT-한화, 키움-삼성, NC-KIA'],
  ['06-08', '06-10', '삼성-두산, NC-키움, LG-SSG, 롯데-KT, 한화-KIA'],
  ['06-11', '06-13', '두산-LG, 롯데-키움, KIA-KT, 삼성-한화, SSG-NC'],
  ['06-15', '06-17', '키움-LG, KIA-SSG, KT-삼성, 한화-롯데, 두산-NC'],
  ['06-18', '06-20', 'KIA-두산, SSG-키움, NC-KT, LG-한화, 삼성-롯데'],
  ['06-22', '06-24', 'NC-LG, 한화-SSG, 키움-KT, 두산-삼성, 롯데-KIA'],
  ['06-25', '06-27', 'LG-두산, KT-SSG, 삼성-KIA, 키움-롯데, 한화-NC'],
  ['06-29', '07-01', 'SSG-두산, 삼성-키움, KIA-한화, LG-롯데, KT-NC'],
  ['07-08', '07-11', '한화-LG, 롯데-SSG, 두산-KT, NC-삼성, 키움-KIA'],
  ['07-13', '07-15', '롯데-두산, LG-KT, 한화-삼성, SSG-KIA, 키움-NC'],
  ['07-16', '07-18', '삼성-LG, 두산-키움, SSG-한화, KT-롯데, KIA-NC'],
  ['07-20', '07-22', 'KT-두산, LG-키움, 삼성-SSG, NC-한화, KIA-롯데'],
  ['07-23', '07-25', 'NC-두산, 키움-SSG, 한화-KT, 롯데-삼성, LG-KIA'],
  ['07-27', '07-29', 'SSG-LG, KT-키움, 두산-한화, KIA-삼성, 롯데-NC'],
  ['07-30', '08-01', '삼성-두산, 한화-키움, KIA-SSG, KT-롯데, LG-NC'],
  ['08-03', '08-05', '두산-LG, 키움-SSG, 삼성-KT, 롯데-한화, NC-KIA'],
  ['08-06', '08-08', '한화-LG, SSG-KT, KIA-삼성, 두산-롯데, 키움-NC'],
  ['08-10', '08-12', 'KT-두산, 롯데-키움, SSG-한화, NC-삼성, LG-KIA'],
  ['08-13', '08-15', '롯데-LG, 두산-키움, NC-SSG, KIA-KT, 삼성-한화'],
  ['08-17', '08-19', 'KIA-두산, LG-KT, 키움-삼성, SSG-롯데, 한화-NC'],
  ['08-20', '08-22', 'SSG-두산, KT-키움, LG-삼성, 한화-KIA, 롯데-NC'],
  ['08-24', '08-26', '키움-LG, 삼성-SSG, NC-KT, 두산-한화, KIA-롯데'],
  ['08-27', '08-29', 'NC-두산, LG-SSG, KT-한화, 키움-KIA, 삼성-롯데']
]

export const homeVenues: Readonly<Record<string, string>> = {
  LG: '잠실',
  두산: '잠실',
  키움: '고척',
  SSG: '문학',
  KT: '수원',
  한화: '대전',
  삼성: '대구',
  롯데: '사직',
  KIA: '광주',
  NC: '창원'
}
