import type { PlayHalf } from '../models/playLog.js'

export type InningHalf = { readonly inning: number, readonly half: PlayHalf }

export type BoxScoreSlot = {
  readonly battingOrder: number
  /** 1-9 are fielding positions, D is the designated hitter, H is a pinch hitter not yet in the field. */
  readonly position: string
  readonly name: string
  readonly atBats: number | null
  readonly hits: number | null
}

export type StatTable = { readonly columns: string[], readonly rows: string[][] }

const INNING_HEADER = /^([0-9]+)회([초말])\s+\S.*\s공격$/

function decodeHtmlEntities(value: string): string {
  return value
    .replace(/&nbsp;/g, ' ')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
}

function textLines(html: string): string[] {
  return decodeHtmlEntities(html.replace(/<br\s*\/?>/gi, '\n').replace(/<[^>]*>/g, ''))
    .split(/\n+/)
    .map((line) => line.replace(/\s+/g, ' ').trim())
    .filter((line) => line.length > 0)
}

export function parseInningHeader(line: string): InningHalf | null {
  const match = INNING_HEADER.exec(line)
  return match ? { inning: Number(match[1]), half: match[2] === '초' ? 'top' : 'bottom' } : null
}

function inningOrder(value: InningHalf): number {
  return value.inning * 2 + (value.half === 'bottom' ? 1 : 0)
}

/** The page has one `numCont` block per inning, in ascending order. Everything outside them is not live text. */
function inningBlocks(html: string): string[] {
  const parts = html.split(/<div[^>]*\sid="numCont[0-9]+"[^>]*>/)
  return parts.length > 1 ? parts.slice(1).map((part) => part.split('</div>')[0] ?? '') : [html]
}

/**
 * Returns live text lines oldest first.
 * Inside a block KBO puts the newest line first, so an inning header follows the plays it covers.
 */
export function chronologicalLines(html: string): string[] {
  const sections: Array<{ order: number, lines: string[] }> = []
  const loose: string[] = []

  for (const block of inningBlocks(html)) {
    let newestFirst: string[] = []
    for (const line of textLines(block)) {
      newestFirst.push(line)
      const header = parseInningHeader(line)
      if (header) {
        sections.push({ order: inningOrder(header), lines: newestFirst.reverse() })
        newestFirst = []
      }
    }
    loose.push(...newestFirst)
  }

  if (sections.length === 0) {
    return loose
  }

  return sections.sort((lhs, rhs) => lhs.order - rhs.order).flatMap((section) => section.lines)
}

/** Half-inning of the newest section on the page. */
export function newestHalf(html: string): InningHalf | null {
  return chronologicalLines(html).map(parseInningHeader).filter((header) => header !== null).at(-1) ?? null
}

function tableWithCaption(html: string, caption: string): string | null {
  const table = html.split(/<table\b/).find((part) => (
    /<caption>([^<]*)<\/caption>/.exec(part)?.[1]?.trim() === caption
  ))
  return table?.split('</table>')[0] ?? null
}

export function parseBoxScorePitcher(html: string, teamName: string): string | null {
  const table = tableWithCaption(html, `${teamName} 투수`) ?? ''
  const name = /<th scope="row">\s*P\s*<\/th>\s*<td[^>]*>([^<]+)<\/td>/.exec(table)?.[1]
  return name === undefined ? null : decodeHtmlEntities(name).trim()
}

/** Current batting order of one team from the page's box score, or null when it is missing or incomplete. */
export function parseBoxScoreSlots(html: string, teamName: string): BoxScoreSlot[] | null {
  const table = tableWithCaption(html, `${teamName} 타자`)
  if (!table) {
    return null
  }

  const rows = table.matchAll(
    // Order, position, name, then at-bats, runs, hits, and runs batted in.
    /<th scope="row">\s*([1-9])\s*<\/th>\s*<td[^>]*>\s*([^<\s]+)\s*<\/td>\s*<td[^>]*>([^<]+)<\/td>(?:\s*<td[^>]*>\s*(\d+)\s*<\/td>\s*<td[^>]*>\s*\d+\s*<\/td>\s*<td[^>]*>\s*(\d+)\s*<\/td>)?/g
  )
  const slots = [...rows].map((row) => ({
    battingOrder: Number(row[1]),
    position: row[2] ?? '',
    name: decodeHtmlEntities(row[3] ?? '').trim(),
    atBats: row[4] === undefined ? null : Number(row[4]),
    hits: row[5] === undefined ? null : Number(row[5])
  }))

  return slots.length === 9 && new Set(slots.map((slot) => slot.battingOrder)).size === 9 ? slots : null
}

/**
 * The full batting or pitching tables, which list everyone who has played. KBO gives them unreliable captions,
 * so they are found by their columns. The away team comes first.
 */
export function parseStatTables(html: string, kind: '타자' | '투수'): StatTable[] {
  const cells = (row: string, tag: 'th' | 'td') => (
    [...row.matchAll(new RegExp(`<${tag}\\b[^>]*>([^<]*)</${tag}>`, 'g'))]
      .map((cell) => decodeHtmlEntities(cell[1] ?? '').trim())
  )

  return html.split(/<table\b/).slice(1).flatMap((part) => {
    const [head = '', body = ''] = (part.split('</table>')[0] ?? '').split('</thead>')
    const columns = cells(head, 'th')
    if (columns[0] !== kind || !columns.includes('희타')) {
      return []
    }
    const rows = body.split(/<tr\b/).map((row) => cells(row, 'td')).filter((row) => row.length === columns.length)
    return [{ columns, rows }]
  })
}
