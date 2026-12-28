import { basename } from 'node:path'

import { chronologicalLines, parseInningHeader } from '../mappers/liveTextPage.js'
import { parsePlateAppearances } from '../mappers/plateAppearanceMapper.js'
import { mapTeamNameToId } from '../mappers/teamIdMapper.js'
import type { LiveTextGame } from '../mappers/plateAppearanceMapper.js'
import type { PlateAppearanceGame } from '../repositories/plateAppearanceRepository.js'

export const SAVED_PAGE_SOURCE = 'kbo-saved-page'

const GAME_ID = /(?<![0-9])(20[0-9]{6})([A-Z]{2})([A-Z]{2})[0-9](?![0-9])/

/** A page that cannot be imported, with a reason the person who saved it can act on. */
export class SavedPageError extends Error {}

export interface SavedLiveTextPage {
  game: PlateAppearanceGame
  page: LiveTextGame
}

export function decodeSavedPage(bytes: Uint8Array): string {
  try {
    return new TextDecoder('utf-8', { fatal: true }).decode(bytes)
  } catch {
    return new TextDecoder('euc-kr').decode(bytes)
  }
}

/** Chrome writes the address of a saved page in a comment at the top. */
function savedAddress(html: string): string {
  return (/<!--\s*saved from url=\([0-9]+\)(\S+)/.exec(html)?.[1] ?? '').replace(/&amp;/g, '&')
}

/** The page's own script names the game it loads: `var gameId = "20260616HHNC0"`. */
function scriptValue(html: string, name: 'gameId' | 'seriesId'): string {
  return new RegExp(`\\bvar ${name}\\s*=\\s*["']([0-9A-Z]+)["']`).exec(html)?.[1] ?? ''
}

function findGameId(html: string, fileName: string, given: string | undefined): string {
  if (given !== undefined) {
    if (GAME_ID.exec(given)?.[0] !== given) {
      throw new SavedPageError(`경기 ID 형식이 아니에요: ${given} (예: 20260616HHNC0)`)
    }
    return given
  }

  const named = GAME_ID.exec(savedAddress(html))?.[0]
    ?? GAME_ID.exec(scriptValue(html, 'gameId'))?.[0]
    ?? GAME_ID.exec(basename(fileName))?.[0]
  if (named) {
    return named
  }

  // Links to other games can be on the page too, so an id inside it counts only when it is the only one.
  const mentioned = new Set([...html.matchAll(/gameId=([0-9A-Z]+)/g)].flatMap((match) => GAME_ID.exec(match[1] ?? '')?.[0] ?? []))
  const [only] = mentioned
  if (mentioned.size !== 1 || !only) {
    throw new SavedPageError('어느 경기인지 알 수 없어요. 파일 이름에 경기 ID를 넣어 주세요 (예: 20260616HHNC0.html)')
  }
  return only
}

/** Names the page uses for the teams, read from its inning headers. */
function battingTeamNames(html: string): { away: string, home: string } {
  const name = (half: 'top' | 'bottom') => {
    const line = chronologicalLines(html).find((candidate) => parseInningHeader(candidate)?.half === half)
    return /^[0-9]+회[초말]\s+(\S.*)\s공격$/.exec(line ?? '')?.[1] ?? ''
  }
  return { away: name('top'), home: name('bottom') }
}

/** Reads one live text page a person saved from the browser. Throws `SavedPageError` when it is not usable. */
export function readSavedLiveTextPage(html: string, fileName: string, givenGameId?: string): SavedLiveTextPage {
  if (!/\sid="numCont[0-9]+"/.test(html)) {
    throw new SavedPageError('문자중계 내용이 없어요. 문자중계가 화면에 다 나온 뒤 "웹페이지, 전체"로 저장해 주세요')
  }

  const gameId = findGameId(html, fileName, givenGameId)
  const [, date = '', awayTeamId = '', homeTeamId = ''] = GAME_ID.exec(gameId) ?? []
  const series = /[?&]seriesId=([0-9]+)/.exec(savedAddress(html))?.[1] ?? (scriptValue(html, 'seriesId') || undefined)
  if (series !== undefined && series !== '0') {
    throw new SavedPageError('정규시즌 경기가 아니라서 상대 전적에 넣지 않아요')
  }

  const teamNames = battingTeamNames(html)
  const [awayFound, homeFound] = [mapTeamNameToId(teamNames.away), mapTeamNameToId(teamNames.home)]
  if ((awayFound && awayFound !== awayTeamId) || (homeFound && homeFound !== homeTeamId)) {
    throw new SavedPageError(`경기 ID ${gameId}와 페이지의 팀(${teamNames.away} 대 ${teamNames.home})이 달라요`)
  }

  const page = parsePlateAppearances(html, teamNames)
  if (page.appearances.length === 0) {
    throw new SavedPageError('타석 결과를 하나도 찾지 못했어요')
  }
  return { game: { gameId, date, awayTeamId, homeTeamId }, page }
}
