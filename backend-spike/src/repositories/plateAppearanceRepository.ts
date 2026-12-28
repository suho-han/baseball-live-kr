import type { DatabaseSync } from 'node:sqlite'

import { getDatabase } from '../db/database.js'
import type { LiveTextGame, PlateAppearance } from '../mappers/plateAppearanceMapper.js'
import type { MatchupPlateAppearance, MatchupRecord } from '../models/normalizedGame.js'

const RECENT_SHOWN = 5

export interface PlateAppearanceGame {
  gameId: string
  date: string
  awayTeamId: string
  homeTeamId: string
}

/**
 * Replaces each half-inning on the page, so importing the same page again or a corrected one never
 * counts a plate appearance twice. Half-innings missing from the page keep what was stored before.
 */
export function savePlateAppearances(
  game: PlateAppearanceGame,
  page: LiveTextGame,
  source: string,
  db: DatabaseSync = getDatabase()
): void {
  const season = Number(game.date.slice(0, 4))
  const now = new Date().toISOString()
  const deleteHalf = db.prepare('delete from plate_appearances where game_id = ? and inning = ? and half = ?')
  const insert = db.prepare(`
    insert into plate_appearances (
      source, game_id, game_date, season, inning, half, sequence, batting_team_id, pitching_team_id,
      batter_name, pitcher_name, outcome, result_text, updated_at
    )
    values (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `)

  db.exec('begin')
  try {
    for (const { inning, half } of page.halves) {
      deleteHalf.run(game.gameId, inning, half)
    }
    for (const item of page.appearances) {
      const [batting, pitching] = item.half === 'top'
        ? [game.awayTeamId, game.homeTeamId]
        : [game.homeTeamId, game.awayTeamId]
      insert.run(
        source, game.gameId, game.date, season, item.inning, item.half, item.sequence, batting, pitching,
        item.batter, item.pitcher, item.outcome, item.text, now
      )
    }
    db.exec('commit')
  } catch (error) {
    db.exec('rollback')
    throw error
  }
}

export interface MatchupPlayer {
  name: string
  teamId: string
  playerId: string | null
}

/**
 * The live text has names but no player ids. A row belongs to a player when the name matches and the
 * team is the player's current one or one the stored rosters list for the id. It is left out when the
 * rosters show a teammate of the same name that season.
 */
function playerCondition(role: 'batter' | 'pitcher'): string {
  const team = role === 'batter' ? 'batting_team_id' : 'pitching_team_id'
  return `
    pa.${role}_name = :${role}Name
    and (
      pa.${team} = :${role}Team
      or pa.${team} in (select team_id from player_team_seasons where player_id = :${role}Id)
    )
    and (
      select count(distinct p.id) from players p
      join player_team_seasons t on t.player_id = p.id
      where p.name = pa.${role}_name and t.team_id = pa.${team} and t.season = pa.season
        and (:${role}Id is null or p.id <> :${role}Id)
    ) <= (case when :${role}Id is null then 1 else 0 end)
  `
}

export function getMatchupRecord(
  batter: MatchupPlayer,
  pitcher: MatchupPlayer,
  throughDate: string,
  db: DatabaseSync = getDatabase()
): MatchupRecord | null {
  const rows = db.prepare(`
    select pa.game_id as gameId, pa.game_date as date, pa.inning, pa.half, pa.outcome, pa.result_text as text
    from plate_appearances pa
    where ${playerCondition('batter')} and ${playerCondition('pitcher')}
      and pa.game_date <= :throughDate and pa.outcome <> 'unknown'
    order by pa.game_date desc, pa.game_id desc, pa.inning desc, pa.sequence desc
  `).all({
    batterName: batter.name,
    batterTeam: batter.teamId,
    batterId: batter.playerId,
    pitcherName: pitcher.name,
    pitcherTeam: pitcher.teamId,
    pitcherId: pitcher.playerId,
    throughDate
  }) as unknown as Array<MatchupPlateAppearance & { gameId: string, outcome: PlateAppearance['outcome'] }>
  const newest = rows[0]
  const oldest = rows.at(-1)
  if (!newest || !oldest) {
    return null
  }

  const total = (...outcomes: Array<PlateAppearance['outcome']>) => rows.filter((row) => outcomes.includes(row.outcome)).length
  const hits = total('single', 'double', 'triple', 'homeRun')
  const atBats = hits + total('strikeout', 'out')
  return {
    plateAppearances: rows.length,
    atBats,
    hits,
    doubles: total('double'),
    triples: total('triple'),
    homeRuns: total('homeRun'),
    walks: total('walk'),
    hitByPitch: total('hitByPitch'),
    strikeouts: total('strikeout'),
    avg: atBats === 0 ? null : Math.round((hits / atBats) * 1000) / 1000,
    games: new Set(rows.map((row) => row.gameId)).size,
    from: oldest.date,
    to: newest.date,
    recent: rows.slice(0, RECENT_SHOWN).map(({ date, inning, half, text }) => ({ date, inning, half, text }))
  }
}
