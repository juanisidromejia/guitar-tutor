export type AdventureAssetKey =
  | 'skeleton' | 'ghost-flute' | 'dragon' | 'musical-spirit'
  | 'health-potion' | 'music-shield' | 'golden-key' | 'clue-scroll'
  | 'treasure-chest' | 'emerald' | 'gold-coins' | 'heart'
  | 'mana-potion' | 'bronze-chest' | 'silver-chest' | 'gold-star'

const positions: Record<AdventureAssetKey, [number, number]> = {
  'skeleton':[0,0], 'ghost-flute':[1,0], 'dragon':[2,0], 'musical-spirit':[3,0],
  'health-potion':[0,1], 'music-shield':[1,1], 'golden-key':[2,1], 'clue-scroll':[3,1],
  'treasure-chest':[0,2], 'emerald':[1,2], 'gold-coins':[2,2], 'heart':[3,2],
  'mana-potion':[0,3], 'bronze-chest':[1,3], 'silver-chest':[2,3], 'gold-star':[3,3],
}

export function adventureAssetStyle(key: AdventureAssetKey, size = 56): Record<string, string> {
  const [column, row] = positions[key]
  return {
    display: 'inline-block',
    width: `${size}px`,
    height: `${size}px`,
    flexShrink: '0',
    backgroundImage: "url('/assets/adventure/adventure-sprites.png')",
    backgroundRepeat: 'no-repeat',
    backgroundSize: `${size * 4}px ${size * 4}px`,
    backgroundPosition: `-${column * size}px -${row * size}px`,
    imageRendering: 'pixelated',
  }
}

export function adventureEnemyAsset(type: string): AdventureAssetKey {
  if (type === 'skeleton') return 'skeleton'
  if (type === 'dragon') return 'dragon'
  if (type === 'specter') return 'ghost-flute'
  return 'musical-spirit'
}

export function adventureAssetForItem(itemKey: string): AdventureAssetKey {
  const map: Record<string, AdventureAssetKey> = {
    health_potion: 'health-potion', mana_potion: 'mana-potion', shield: 'music-shield',
    golden_key: 'golden-key', clue_scroll: 'clue-scroll', treasure_chest: 'treasure-chest',
    room_treasure: 'treasure-chest', emerald: 'emerald', gold_coins: 'gold-coins',
    heart: 'heart', gold_star: 'gold-star', bronze_chest: 'bronze-chest', silver_chest: 'silver-chest',
  }
  return map[itemKey] ?? 'treasure-chest'
}

export function adventurePodiumAsset(rank: number): AdventureAssetKey {
  if (rank === 1) return 'treasure-chest'
  if (rank === 2) return 'silver-chest'
  return 'bronze-chest'
}
