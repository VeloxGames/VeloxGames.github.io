/* Velox Gambling — Comprehensive English i18n Dictionary & Dynamic Pattern Rules */
(() => {
  if (typeof I18N_EXACT !== 'object' || !Array.isArray(I18N_PHRASES)) return

  Object.assign(I18N_EXACT, {
    // Auth & Modals
    'Nur Fake-Geld • Nur zum Spaß • NextGen Web Casino': 'Fake Money Only • Just for Fun • NextGen Web Casino',
    'Bereit. Bitte einloggen.': 'Ready. Please log in.',
    'Bereit. Bitte neuen Account erstellen.': 'Ready. Create your new account.',
    'E-Mail-Adresse': 'Email Address',
    'Konto löschen': 'Delete Account',
    'Dein kostenloser täglicher Login-Dreh!': 'Your free daily login spin!',
    '🎡 Jetzt drehen!': '🎡 Spin Now!',
    'Später': 'Later',
    'Wird deinem Konto gutgeschrieben...': 'Crediting to your account...',
    'Wartungsarbeiten / Anti-Glitch Schutz aktiv.': 'Maintenance / Anti-Glitch protection active.',
    'Alle Spiele & Transaktionen sind vorübergehend pausiert. Bitte kurz warten!': 'All games & transactions are temporarily paused. Please wait!',

    // Lobby & Live Widgets
    '🎰 Lade aktuelle Gewinne...': '🎰 Loading latest wins...',
    '⏳ Lade Turnier-Top-3...': '⏳ Loading Tournament Top 3...',
    '🏆 Noch keine aktuellen Gewinne — starte jetzt eine Runde!': '🏆 No recent wins yet — start a round!',
    'Knacke den gesamten Server-Jackpot mit 5× 🏆!': 'Crack the entire server jackpot with 5× 🏆!',
    '11 Kisten Öffnen': 'Open 11 Cases',
    'Von Starter (500 FC) bis Omega-Kiste (1 Mio. FC)!': 'From Starter (500 FC) to Omega Case (1M FC)!',
    '⚡ Stündlicher Mini-Drop': '⚡ Hourly Mini-Drop',
    'Alle 60 Min. Event-Drop abholen (5% Mega-Chance)!': 'Claim every 60 min (5% Mega Drop chance)!',
    'Keine Spiele für diesen Filter gefunden.': 'No games found for this filter.',
    '🎮 Öffnen': '🎮 Open',

    // Slots & Slot Menu
    '14 Automaten + Custom Slots – jeder mit eigenem Jackpot-Pot': '14 Slots + Custom Slots — each with its own Jackpot Pot',
    '📊 Alle Slot-Chancen ansehen': '📊 View All Slot Odds',
    '← Alle Slots': '← All Slots',
    '🎰 Alle Slot-Maschinen': '🎰 All Slot Machines',
    '⚖️ Mindesteinsatz (skaliert):': '⚖️ Min Bet (scales):',
    '⚖️ Dynamischer Mindesteinsatz:': '⚖️ Dynamic Min Bet:',
    '🔥 HOT POT AKTIV (2× TICKET-POWER!)': '🔥 HOT POT ACTIVE (2× TICKET POWER!)',
    '🔥 HOT POT AKTIV — 2× TICKET-POWER!': '🔥 HOT POT ACTIVE — 2× TICKET POWER!',
    'Gleiche Symbole zählen, egal auf welcher Walze.': 'Matching symbols count on any reel.',
    '🏆 Letzte Global-Pot-Gewinner': '🏆 Latest Global Pot Winners',
    'Lade Historie...': 'Loading history...',
    'ECHTER GLOBAL POT': 'REAL GLOBAL POT',
    '3 Walzen': '3 Reels',
    '4 Walzen': '4 Reels',
    '5 Walzen': '5 Reels',
    '6 Walzen': '6 Reels',
    'Sofortlos': 'Scratch Card',
    'Global Pot Jagd': 'Global Pot Hunt',
    'Classic 777': 'Classic 777',
    'Fruit Party': 'Fruit Party',
    'Volcano': 'Volcano',
    'Mega Titan': 'Mega Titan',
    'Mega Tresor 777': 'Mega Vault 777',
    'Rubbellos': 'Scratch Card',
    'Cyber Neon 2099': 'Cyber Neon 2099',
    'Piraten-Schatz': 'Pirate Treasure',
    'Pharao Gold': 'Pharaoh Gold',
    'Galaxie-Jackpot': 'Galaxy Jackpot',
    'Milliardär-Club': 'Billionaire Club',
    'Wall Street Empire': 'Wall Street Empire',
    'Imperator 50M': 'Emperor 50M',
    'Gewinne den ECHTEN Global Pot! Mindesteinsatz steigt mit der Pot-Höhe. Extrem seltene 0,02% (1:5.000) Chance auf 5× 🏆!': 'Win the REAL Global Pot! Min bet scales with the pot size. Ultra-rare 0.02% (1:5,000) chance for 5× 🏆!',
    'Paar 0,40× · Drilling 14× · 🍀🍀🍀 = EIGENER JACKPOT': 'Pair 0.40× · Triple 14× · 🍀🍀🍀 = OWN JACKPOT',
    'Klassiker mit eigenem Jackpot! 3× 🍀 gewinnt den vollen Classic-Pot.': 'Classic 3-reel slot with its own jackpot! 3× 🍀 wins the full Classic Pot.',
    'Bunt & dynamisch. 5× 🍓 schüttet den Fruit-Party-Jackpot aus!': 'Colorful & fast-paced. 5× 🍓 pays out the Fruit Party Jackpot!',
    '2: 0,20× · 3: 1,20× · 4: 6× · 5: 25× · 🍓×5 = EIGENER JACKPOT': '2: 0.20× · 3: 1.20× · 4: 6× · 5: 25× · 🍓×5 = OWN JACKPOT',
    'Glühende Gewinne. 5× ⚡ löst den explosiven Volcano-Jackpot aus!': 'Blazing wins! 5× ⚡ triggers the explosive Volcano Jackpot!',
    '3: 2,00× · 4: 18× · 5: 150× · ⚡×5 = EIGENER JACKPOT': '3: 2.00× · 4: 18× · 5: 150× · ⚡×5 = OWN JACKPOT',
    'Epische Gewinne. 5× 🎰 schüttet den gigantischen Titan-Jackpot aus!': 'Epic payouts! 5× 🎰 drops the massive Titan Jackpot!',
    '3: 3,00× · 4: 35× · 5: 400× · 🎰×5 = EIGENER JACKPOT': '3: 3.00× · 4: 35× · 5: 400× · 🎰×5 = OWN JACKPOT',
    'Der Tresor-Automat! 3× 💰 knacken den Mega-Tresor-Jackpot!': 'The Vault machine! 3× 💰 cracks the Mega Vault Jackpot!',
    'Paar 0,45× · Drilling 12× · 💰💰💰 = TRESOR JACKPOT': 'Pair 0.45× · Triple 12× · 💰💰💰 = VAULT JACKPOT',
    'Rubbel 6 Felder frei. 6× 🎁 knackt den Los-Jackpot!': 'Scratch 6 fields. 6× 🎁 wins the Scratch Jackpot!',
    '3: 1,10× · 4: 5× · 5: 22× · 6: 150× · 🎁×6 = EIGENER JACKPOT': '3: 1.10× · 4: 5× · 5: 22× · 6: 150× · 🎁×6 = OWN JACKPOT',
    'Futuristischer 4-Walzen-Slot! 4× 👑 gewinnt den Cyber-Pot.': 'Futuristic 4-reel slot! 4× 👑 wins the Cyber Pot.',
    'Paar 0,35× · Drilling 3× · 4: 20× · 👑×4 = EIGENER JACKPOT': 'Pair 0.35× · Triple 3× · 4: 20× · 👑×4 = OWN JACKPOT',
    'Plündere die Karibik! 5× 💎 holt den Piraten-Jackpot.': 'Loot the Caribbean! 5× 💎 wins the Pirate Jackpot.',
    '2: 0,25× · 3: 1,50× · 4: 9× · 5: 60× · 💎×5 = EIGENER JACKPOT': '2: 0.25× · 3: 1.50× · 4: 9× · 5: 60× · 💎×5 = OWN JACKPOT',
    'Gold der Pharaonen! 3× 👑 knackt den Pyramiden-Pot.': 'Gold of the Pharaohs! 3× 👑 cracks the Pyramid Pot.',
    'Paar 0,45× · Drilling 16× · 👑×3 = EIGENER JACKPOT': 'Pair 0.45× · Triple 16× · 👑×3 = OWN JACKPOT',
    'Kosmische Multiplikatoren bis 200× + Galaxie-Jackpot!': 'Cosmic multipliers up to 200× + Galaxy Jackpot!',
    '2: 0,30× · 3: 2,20× · 4: 18× · 5: 200× · 🌌×5 = EIGENER JACKPOT': '2: 0.30× · 3: 2.20× · 4: 18× · 5: 200× · 🌌×5 = OWN JACKPOT',
    'VIP High-Roller Automat! 3× 👑 holt den 5.000.000 FC Pot!': 'VIP High-Roller slot! 3× 👑 takes the 5,000,000 FC Pot!',
    'Paar 0,45× · Drilling 18× · 👑×3 = 5.000.000+ FC JACKPOT': 'Pair 0.45× · Triple 18× · 👑×3 = 5,000,000+ FC JACKPOT',
    'Für echte Börsen-Haie! 5× 🏆 räumt 15.000.000 FC ab!': 'For real market sharks! 5× 🏆 wins 15,000,000 FC!',
    '2: 0,30× · 3: 2,50× · 4: 25× · 5: 300× · 🏆×5 = 15 MIO POT': '2: 0.30× · 3: 2.50× · 4: 25× · 5: 300× · 🏆×5 = 15M POT',
    'DER REICHEN-SLOT! Bis zu 500× + 50.000.000 FC Mega-Jackpot!': 'THE HIGH-ROLLER SLOT! Up to 500× + 50,000,000 FC Mega Jackpot!',
    '2: 0,35× · 3: 3,00× · 4: 35× · 5: 500× · 💰×5 = 50 MIO POT': '2: 0.35× · 3: 3.00× · 4: 35× · 5: 500× · 💰×5 = 50M POT',

    // Cases
    '📦 Mystery-Kisten (11 Kisten · identische Drop-Chancen, steigender Gold-Jackpot)': '📦 Mystery Cases (11 Cases · identical drop odds, scaling Gold Jackpot)',
    'Alte Socke (Niete)': 'Old Sock (Duds)',
    'Starter-Kiste': 'Starter Case',
    'Bronze-Kiste': 'Bronze Case',
    'Silber-Kiste': 'Silver Case',
    'Gold-Kiste': 'Gold Case',
    'Platin-Kiste': 'Platinum Case',
    'Diamant-Kiste': 'Diamond Case',
    'Cyber-Kiste': 'Cyber Case',
    'Titan-Kiste': 'Titan Case',
    'Royale-Kiste': 'Royale Case',
    'Galaxie-Kiste': 'Galaxy Case',
    'Omega-Kiste': 'Omega Case',

    // Core Games (Limbo, Penalty, Crash, Mines, Blackjack, Towers, Plinko, War, Keno, HiLo, etc.)
    'Beliebter Krypto-Hit • Schieße bis zu 10.000×': 'Popular Crypto Hit • Shoot up to 10,000×',
    'Ziel-Multiplikator (z.B. 2.00× oder 50.00×)': 'Target Multiplier (e.g. 2.00× or 50.00×)',
    'Rakete starten': 'Launch Rocket',
    'Wähle eine Ecke zum Schießen! Trifft der Ball am Torwart vorbei:': 'Pick a corner to shoot! Beat the keeper for:',
    '1,85× Auszahlung': '1.85× Payout',
    '↖ Oben Links': '↖ Top Left',
    '↗ Oben Rechts': '↗ Top Right',
    '↙ Unten Links': '↙ Bottom Left',
    '⬆ Mitte': '⬆ Center',
    '↘ Unten Rechts': '↘ Bottom Right',
    'Höhere Karte gewinnt 2,0× • Gleichstand = WAR (3,0× Auszahlung)!': 'Higher card wins 2.0× • Tie = WAR (3.0× payout)!',
    'Wähle deinen Gewinner': 'Pick your winner',
    'Drücke rechtzeitig auf Cashout – sonst crasht die Rakete und dein Einsatz ist weg!': 'Hit Cashout in time — or the rocket crashes and your bet is gone!',
    'Minen': 'Mines',
    'Neue Runde': 'New Round',
    'Ball fallen lassen': 'Drop Ball',
    'Wähle 5 Zahlen • 2 Treffer 1,5× • 3 → 4× • 4 → 15× • 5 → 80×': 'Pick 5 numbers • 2 hits 1.5× • 3 → 4× • 4 → 15× • 5 → 80×',
    'Ziehen': 'Draw',
    '8 Ebenen – je höher, desto mehr Multiplikator': '8 levels — the higher you climb, the bigger the multiplier',
    '🔄 Neue Karte': '🔄 New Card',
    'Start': 'Start',
    'Setzen': 'Place Bet',
    'Einsatz zurück': 'Bet returned',
    'Tür 1': 'Door 1',
    'Tür 2': 'Door 2',
    'Tür 3': 'Door 3',
    '3 Drähte · 2,75×': '3 Wires · 2.75×',
    'Bomben-Entschärfer': 'Bomb Defuser',
    'Glücksrad': 'Lucky Wheel',
    'Schatztüren': 'Treasure Doors',
    'Krypto-Hebel': 'Crypto Leverage',
    'Treffer-Chance': 'Hit Chance',
    'Gewinn (≥1×)': 'Win (≥1×)',
    'Paar-Multiplikator': 'Pair Multiplier',
    '🏆 Jackpot-Chance': '🏆 Jackpot Chance',
    '🔴 Hält': '🔴 Holds',
    'Letzter Einsatz:': 'Last Bet:',
    'Auszahlung:': 'Payout:',
    'Einsatz:': 'Bet:',
    'Spieler-Bargeld': 'Player Cash',
    'Global-Jackpot': 'Global Jackpot',
    'Registrierte Spieler': 'Registered Players',
    'Keine Daten.': 'No data.',
    'Keine Gewinne in 24h.': 'No wins in 24h.'
  })

  I18N_PHRASES.push(
    ['EIGENER ', 'OWN '],
    ['ECHTER ', 'REAL '],
    ['TRESOR JACKPOT', 'VAULT JACKPOT'],
    ['Paar ', 'Pair '],
    ['Drilling ', 'Triple '],
    ['Walzen', 'Reels'],
    ['Mindesteinsatz', 'Min Bet'],
    ['Multiplikator', 'Multiplier'],
    ['Auszahlung', 'Payout'],
    ['Ticket-Multiplikator:', 'Ticket Multiplier:'],
    ['Chance:', 'Chance:'],
    ['Einsatz zurück', 'Bet returned'],
    ['Freirubbeln', 'Scratch'],
    ['Alle aufdecken', 'Reveal All'],
    ['Schwierigkeit:', 'Difficulty:'],
    ['Leicht', 'Easy'],
    ['Mittel', 'Medium'],
    ['Schwer', 'Hard'],
    ['Extrem', 'Extreme'],
    ['Risiko:', 'Risk:'],
    ['Niedrig', 'Low'],
    ['Hoch', 'High'],
    ['Reihen:', 'Rows:'],
    ['Bomben:', 'Bombs:'],
    ['Minen:', 'Mines:'],
    ['Geschwindigkeit:', 'Speed:'],
    ['Schnell', 'Fast'],
    ['Abgestürzt bei ', 'Crashed at '],
    ['Ausgezahlt bei ', 'Cashed out at '],
    ['Treffer!', 'Hit!'],
    ['Daneben!', 'Missed!'],
    ['Gleichstand!', 'Tie!'],
    ['Gewonnen!', 'Won!'],
    ['Verloren!', 'Lost!'],
    ['Verfügbar:', 'Available:'],
    ['Nächste Ziehung in', 'Next draw in'],
    ['Runde #', 'Round #'],
    ['Aktueller Einsatz:', 'Current Bet:'],
    ['Noch kein ', 'No '],
    ['Keine ', 'No '],
    ['Lade ', 'Loading ']
  )

  const _origTrText = trText
  trText = function (str) {
    if (LANG !== 'en' || !str) return str
    let out = _origTrText(str)
    out = out
      .replace(/^Streak:\s*(\d+)\s*–\s*([\d.,]+)\s*%\s*Chance auf\s*(.+)$/i, 'Streak: $1 – $2% chance for $3')
      .replace(/(\d+)\s*Walzen/g, '$1 Reels')
      .replace(/Tür\s*(\d+)/g, 'Door $1')
      .replace(/(\d+)\s*Kisten/g, '$1 Cases')
      .replace(/(\d+)\s*Treffer/g, '$1 Hits')
      .replace(/(\d+)\s*Ebenen/g, '$1 Levels')
      .replace(/(\d+)\s*Felder/g, '$1 Fields')
      .replace(/(\d+)\s*Drähte/g, '$1 Wires')
      .replace(/(\d+)\s*Minen/g, '$1 Mines')
      .replace(/(\d+)\s*Bomben/g, '$1 Bombs')
      .replace(/Chance:\s*([\d.,]+)\s*%\s*\(1\s*:\s*([\d.,]+)\)/g, 'Chance: $1% (1 : $2)')
    return out
  }

  if (typeof applyLangToDOM === 'function' && LANG === 'en') {
    applyLangToDOM(document.body)
  }
})()
