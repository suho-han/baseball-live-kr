const HANGUL_START = 0xac00
const HANGUL_END = 0xd7a3
const FINAL_CONSONANTS = 28

/** Latin team names (LG, KT, NC, SSG, KIA) are all read with a final vowel. */
function endsWithConsonant(word: string): boolean {
  const code = word.trim().charCodeAt(word.trim().length - 1)
  return code >= HANGUL_START && code <= HANGUL_END && (code - HANGUL_START) % FINAL_CONSONANTS !== 0
}

export function withTopic(word: string): string {
  return `${word}${endsWithConsonant(word) ? '은' : '는'}`
}

export function withSubject(word: string): string {
  return `${word}${endsWithConsonant(word) ? '이' : '가'}`
}

export function withAnd(word: string): string {
  return `${word}${endsWithConsonant(word) ? '과' : '와'}`
}
