# App Store indienen: Truth or Dare??

Stap voor stap, per tab in App Store Connect (https://appstoreconnect.apple.com → Apps → Truth or Dare??).
Alles wat je kunt kopiëren staat in een codeblok.

Doe het in deze volgorde: eerst **App-informatie**, dan **Prijzen**, **App-privacy** en de **abonnementen**, als laatste de **versiepagina** met screenshots.
Engels is de hoofdtaal. Voeg Nederlands toe via de taalknop rechtsboven op de versiepagina (`+` → Nederlands).

---

## 1. Tab "App-informatie" (General → App Information)

| Veld | Invullen |
|---|---|
| Naam (EN) | `Truth or Dare?? Party Game` |
| Ondertitel (EN, max 30) | `Spicy questions & dares 18+` |
| Naam (NL) | `Truth or Dare?? Feestspel` |
| Ondertitel (NL) | `Pikante vragen & opdrachten` |
| Primaire categorie | **Games** → subcategorieën **Card** en **Casual** |
| Secundaire categorie | **Entertainment** |
| Content Rights | **Yes, it contains, shows, or accesses third-party content, and I have the necessary rights** (dit gaat over de Madparty-vragen; bewaar hun toestemming als e-mail of PDF) |

### Age Rating (leeftijdsclassificatie): klik "Edit" en beantwoord zo

Het doel is **18+**.

| Vraag | Antwoord |
|---|---|
| Parental Controls | No |
| Age Assurance | No (een "ik ben 18+"-knop is geen echte leeftijdscontrole) |
| Unrestricted Web Access | No |
| User-Generated Content | No (eigen kaarten blijven alleen op het toestel) |
| Messaging and Chat | No |
| Advertising | No |
| Profanity or Crude Humor | **Frequent or Intense** |
| Horror/Fear Themes | None |
| Dating and Relationships | **No** (de app koppelt geen echte mensen om te daten) |
| Mature or Suggestive Themes | **Frequent or Intense** |
| Sexual Content or Nudity | **Frequent or Intense** |
| Graphic Sexual Content and Nudity | **None** (alleen tekst, geen beelden) |
| Alcohol, Tobacco, or Drug Use or References | **Infrequent or Mild** |
| Horror/Fear, Violence (all), Medical, Gambling, Contests, Loot boxes | None / No |

Kies daarna **18+**. Als App Store Connect een lagere leeftijd voorstelt, zet dan "Override to higher age rating" op 18+.

---

## 2. Tab "Prijzen en beschikbaarheid" (Pricing and Availability)

- Prijs: **Free (0)**. Het geld komt uit de in-app-aankopen.
- Beschikbaarheid: alle landen, **behalve China (vasteland)**. Daar is voor games een licentienummer verplicht.

---

## 3. Tab "App-privacy" (App Privacy)

- **Privacy Policy URL:**
  ```
  https://gbict48-lang.github.io/ThruthorDare/privacy.html
  ```
- Klik **Get Started** → "Do you or your third-party partners collect data from this app?" → **No, we do not collect data from this app**.
  Alles (spelers, scores, instellingen) blijft op het toestel. Aankopen lopen via Apple zelf en tellen hier niet mee.
- Klik **Publish**.

---

## 4. Abonnementen en eenmalige aankoop (Monetization)

Per product (`tod.premium.weekly`, `tod.premium.yearly`, `tod.premium.lifetime`):

1. **Review Information → Screenshot:** maak op je iPhone (TestFlight-build) een screenshot van het abonnementsscherm en upload die. Dezelfde screenshot mag bij alle drie.
2. **Review Notes:**
   ```
   Unlocks the Flirty, Spicy and Extreme levels, all game modes and custom cards. Open the app, tap any locked level (lock icon) or "Try Premium free for 3 days" on the home screen to see the paywall.
   ```
3. De status moet **Ready to Submit** zijn.
4. Controleer of de abonnementsgroep een weergavenaam per taal heeft (dat had je al gedaan).

> Belangrijk: de eerste keer moeten de in-app-aankopen **samen met de app-versie** ingediend worden. Dat doe je in stap 5.

---

## 5. Versiepagina "1.0 Prepare for Submission" (iOS App → 1.0)

### Screenshots (iPhone 6,9")
Upload de afbeeldingen uit `appstore/screenshots/en` (Engels) en `appstore/screenshots/nl` (Nederlands) in deze repo, op volgorde 1 t/m 6.
Ze zijn 1320 × 2868, precies wat Apple vraagt voor het 6,9"-scherm. Apple maakt de kleinere maten zelf.
Geen iPad nodig: de app is alleen voor iPhone.

### Promotional Text (max 170, mag je altijd wijzigen zonder review)
EN:
```
New: points with bonuses, awards and a winner at the end. Choose 10, 20 or 35 rounds and find out who dares the most 🔥
```
NL:
```
Nieuw: punten met bonussen, awards en een winnaar aan het eind. Kies 10, 20 of 35 rondes en ontdek wie het meest durft 🔥
```

### Description
EN:
```
The party game everyone ends up talking about the next day.

Truth or Dare?? turns any night into the night. Add your friends, pick how hot it gets, and let the cards decide who spills a secret and who does the dare.

FIVE LEVELS, FROM CHILL TO EXTREME
🧊 Chill: easy fun for any group
🎉 Party: the classic warm-up
😏 Flirty: a little tension in the room
🌶️ Spicy: for adults who dare (18+)
🔥 Extreme: no limits, only for the bold (18+)

DARES THAT FIT YOUR GROUP
Tell the app who's into who and flirty dares pair you with someone who'd actually enjoy it. No awkward mismatches.

3 GAMES IN 1
• Truth or Dare: with turns or spin the bottle
• Never Have I Ever: 5 fingers, last one standing wins
• Most Likely To: 3, 2, 1… everyone points

POINTS, AWARDS & A WINNER
Dares score more than truths, hotter levels earn bonuses, lucky cards double your points and chickening out costs you. At the end: a podium, awards like Daredevil and Biggest chicken, and a results image to share.

MORE
• 1,500+ truths, dares and party questions
• Choose 10, 20 or 35 rounds, or play endlessly
• Dare timer, Hot Seat rounds and "Double or nothing"
• Write your own cards (Premium)
• Works offline, nothing leaves your phone
• Available in 13 languages

PREMIUM
Chill and Party are free forever, plus 3 Flirty cards every day. Premium unlocks Flirty, Spicy, Extreme, every game mode and custom cards. Weekly or yearly with a 3-day free trial, or a one-time lifetime purchase.

Subscriptions renew automatically unless cancelled at least 24 hours before the end of the period. Manage or cancel anytime in your Apple ID settings.
Terms of Use: https://gbict48-lang.github.io/ThruthorDare/terms.html
Apple EULA: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy: https://gbict48-lang.github.io/ThruthorDare/privacy.html

Spicy and Extreme contain adult content and are only for players 18+. Play responsibly and only do what everyone is comfortable with.
```

NL:
```
Het feestspel waar iedereen de volgende dag nog over praat.

Truth or Dare?? maakt van elke avond dé avond. Voeg je vrienden toe, kies hoe heet het wordt en laat de kaarten bepalen wie een geheim opbiecht en wie de opdracht doet.

VIJF LEVELS, VAN CHILL TOT EXTREME
🧊 Chill: luchtig plezier voor elke groep
🎉 Party: de klassieke opwarmer
😏 Flirty: een beetje spanning in de kamer
🌶️ Spicy: voor volwassenen die durven (18+)
🔥 Extreme: geen grenzen, alleen voor durfals (18+)

OPDRACHTEN DIE BIJ JULLIE PASSEN
Vertel de app wie op wie valt en flirterige opdrachten koppelen je aan iemand die het ook echt leuk vindt. Geen ongemakkelijke combinaties.

3 SPELLEN IN 1
• Truth or Dare: om de beurt of met de draaiende fles
• Ik heb nog nooit: 5 vingers, wie overblijft wint
• Wie zou het eerst: 3, 2, 1… iedereen wijst

PUNTEN, AWARDS EN EEN WINNAAR
Opdrachten leveren meer op dan vragen, hetere levels geven bonuspunten, gelukskaarten verdubbelen je punten en weigeren kost je punten. Aan het eind: een podium, awards zoals Waaghals en Grootste bangerik, en een uitslag om te delen.

MEER
• 1500+ vragen, opdrachten en feestvragen
• Kies 10, 20 of 35 rondes, of speel eindeloos
• Opdrachttimer, Hot Seat-rondes en "Dubbel of niks"
• Schrijf je eigen kaarten (Premium)
• Werkt offline, er gaat niets van je telefoon af
• Beschikbaar in 13 talen

PREMIUM
Chill en Party zijn altijd gratis, plus elke dag 3 Flirty-kaarten. Premium ontgrendelt Flirty, Spicy, Extreme, alle spelvormen en eigen kaarten. Per week of per jaar met 3 dagen gratis proberen, of één keer betalen voor altijd.

Abonnementen worden automatisch verlengd, tenzij je ten minste 24 uur voor het einde van de periode opzegt. Beheer of zeg op wanneer je wilt in je Apple ID-instellingen.
Voorwaarden: https://gbict48-lang.github.io/ThruthorDare/terms.html
Apple EULA: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy: https://gbict48-lang.github.io/ThruthorDare/privacy.html

Spicy en Extreme bevatten inhoud voor volwassenen en zijn alleen voor spelers van 18+. Speel verantwoord en doe alleen wat iedereen oké vindt.
```

### Keywords (max 100 tekens, komma's, geen spaties erna)
De woorden uit de naam en ondertitel (truth, dare, party, game) telt Apple al mee. Die staan hier dus niet nog een keer.

EN (96):
```
never have i ever,most likely to,game night,couples,date night,spicy,questions,friends,adult,18+
```
NL (100):
```
ik heb nog nooit,wie zou het eerst,spelavond,spelletjes,koppels,pikant,vragen,vrienden,uitdaging,18+
```

### Overige velden
| Veld | Invullen |
|---|---|
| Support URL | `https://gbict48-lang.github.io/ThruthorDare/support.html` |
| Marketing URL | `https://gbict48-lang.github.io/ThruthorDare/` |
| Version | `1.0` |
| Copyright | `2026 ` + je naam of bedrijfsnaam |
| Routing App Coverage File | leeg laten |

### Build
Klik **Add Build (+)** en kies de nieuwste TestFlight-build. Een vraag over versleuteling krijg je niet, want dat staat al in de app (`ITSAppUsesNonExemptEncryption = NO`).

### In-App Purchases and Subscriptions
Scroll naar dit blok op de versiepagina → **Select In-App Purchases or Subscriptions** → vink alle drie aan: weekly, yearly en lifetime.

### App Review Information
- Sign-in required: **uit** (er is geen account nodig).
- Contact: je naam, telefoonnummer en e-mail.
- **Notes:**
  ```
  No account needed. Add 2+ players (name, gender, who they are into) and start a game.
  Spicy and Extreme are adult (18+), text-only levels behind an in-app age confirmation and Premium. The app is rated 18+.
  Premium (weekly/yearly with a 3-day free trial, or lifetime) is offered on first launch with a clearly visible "Continue with the free version" option, and when tapping a locked level. Chill and Party are always free, plus 3 Flirty cards per day.
  Notifications are optional, local only (weekend game-night reminders); no data leaves the device.
  ```

### Version Release
Kies **Manually release this version**. Dan zet je hem zelf live na goedkeuring.

Klik rechtsboven **Add for Review** → **Submit to App Review**.

---

## 6. Als Apple afwijst

- **Guideline 1.1.4 (te expliciet):** bouw zonder de expliciete Madparty-kaarten met `python tools/madparty_import.py --no-explicit`, push naar `main` en dien de nieuwe build in.
- **Guideline 2.3.8 (metadata):** screenshots en tekst zijn al bewust netjes. Haal anders "adult" en "18+" uit de keywords.
- **Guideline 3.1.2 (abonnementen):** de prijs, proefperiode, verlenging, voorwaarden en privacy staan al op het abonnementsscherm. Controleer dat de Terms- en Privacy-links in de beschrijving staan (zie hierboven).
