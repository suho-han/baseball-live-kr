import { chronologicalLines } from './liveTextPage.js'

function isAtBatResultLine(line: string): boolean {
  if (/\(으\)로 (?:교체|수비위치 변경)$/.test(line)) {
    return false
  }

  if (/^(?:승리투수|패전투수|무승부투수|세이브(?:투수)?|홀드(?:투수)?)\s*:/.test(line)) {
    return false
  }

  if (/^[0-9]+(?:루)?주자\s/.test(line)) {
    return false
  }

  if (/^[0-9]+번타자\s/.test(line)) {
    return false
  }

  if (/^[0-9]+회[초말]\s/.test(line)) {
    return false
  }

  if (/^(?:ball|strike|out)$/i.test(line)) {
    return false
  }

  if (/^[0-9]-[0-9]\s+[0-9]out$/i.test(line)) {
    return false
  }

  return /^[가-힣A-Za-z][가-힣A-Za-z0-9 .·-]{0,24}\s*:\s*\S/.test(line)
}

export function parsePreviousAtBatResult(html: string): string | null {
  return chronologicalLines(html).reverse().find(isAtBatResultLine) ?? null
}
