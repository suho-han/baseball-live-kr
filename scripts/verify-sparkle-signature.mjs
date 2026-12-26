// Checks that installed apps will accept an update: the DMG must match the
// signature in appcast.xml under the public key built into the app.
//
//   node scripts/verify-sparkle-signature.mjs <dmg> <appcast.xml> [Info.plist]
import { createPublicKey, verify } from 'node:crypto'
import { readFileSync } from 'node:fs'

const [dmgPath, appcastPath, plistPath = 'BaseballLiveKRApp/macOS/Info.plist'] = process.argv.slice(2)
if (!dmgPath || !appcastPath) {
  console.error('Usage: node scripts/verify-sparkle-signature.mjs <dmg> <appcast.xml> [Info.plist]')
  process.exit(2)
}

const publicKey = readFileSync(plistPath, 'utf8').match(/<key>SUPublicEDKey<\/key>\s*<string>([^<]+)</)?.[1]
const appcast = readFileSync(appcastPath, 'utf8')
const signature = appcast.match(/sparkle:edSignature="([^"]+)"/)?.[1]
const length = Number(appcast.match(/ length="(\d+)"/)?.[1])
const dmg = readFileSync(dmgPath)

if (!publicKey || !signature || length !== dmg.length) {
  console.error('The appcast is missing its signature, or its length does not match the DMG.')
  process.exit(1)
}

// DER header that turns a raw 32-byte Ed25519 key into the format Node reads.
const derHeader = Buffer.from('302a300506032b6570032100', 'hex')
const key = createPublicKey({
  key: Buffer.concat([derHeader, Buffer.from(publicKey, 'base64')]),
  format: 'der',
  type: 'spki'
})

if (!verify(null, dmg, key, Buffer.from(signature, 'base64'))) {
  console.error('The DMG was signed with a key that installed apps do not trust.')
  process.exit(1)
}

console.log('Sparkle signature matches the public key in the app.')
