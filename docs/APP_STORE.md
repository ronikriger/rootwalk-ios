# Getting Rootwalk onto the App Store

Work through this from top to bottom. IDs must match exactly, because the app
uses the same ones.

## 1. Account and signing

1. Join the [Apple Developer Program](https://developer.apple.com/programs/) ($99 a year).
2. In `project.yml`, change `com.example.rootwalk` to your own bundle ID (it
   appears twice: the app and its tests) and put your team ID in
   `DEVELOPMENT_TEAM`. Then run `xcodegen`.
3. Open `Rootwalk.xcodeproj`. Under **Signing & Capabilities**, check that
   HealthKit and Game Center are listed with no errors.
4. In [App Store Connect](https://appstoreconnect.apple.com), create a new
   iOS app with that bundle ID.

## 2. Try it on a real iPhone first

These can't be checked in a simulator or by the automated tests:

- [ ] Steps match the Health app, and go up after a walk
- [ ] "Not now" on the last welcome page really skips the Health question
- [ ] A guard conversation on iPhone 15 Pro or later with iOS 26 and Apple
      Intelligence on. Play each guard once: is it winnable, and is it fun?
- [ ] On an older iPhone, the guard card explains why it's locked
- [ ] The 7 pm and 8:30 am reminders arrive
- [ ] Game Center sign-in, both all-time leaderboards and an achievement
- [ ] Buying, restoring and cancelling Plus with a sandbox Apple Account

## 3. Game Center

Leaderboards (Integer, high to low):

| ID | Name | Type |
| --- | --- | --- |
| `rootwalk.vaults_cracked` | Vaults cracked | Classic, best score |
| `rootwalk.best_streak` | Best streak | Classic, best score |
| `rootwalk.daily_steps` | Steps today | Recurring: starts at midnight, lasts 1 day, repeats every day |

The recurring board resets at one moment worldwide, while the vault changes at
each player's own midnight. Choose a start time that suits most of your players.

Achievements (points can total up to 1,000; each needs a 512 × 512 or larger image):

| ID | Name | Description | Points |
| --- | --- | --- | --- |
| `rootwalk.first_crack` | First breach | Crack your first daily vault. | 25 |
| `rootwalk.ghost_entry` | Ghost | Crack a daily vault in three guesses or fewer. | 100 |
| `rootwalk.clean_hands` | Clean hands | Crack a daily vault without sniff or probe. | 50 |
| `rootwalk.streak_3` | Three nights running | Crack the daily vault three days in a row. | 50 |
| `rootwalk.streak_7` | Week on the mesh | Crack the daily vault seven days in a row. | 75 |
| `rootwalk.steps_10k` | Long way round | Walk 10,000 steps in one day. | 50 |
| `rootwalk.smooth_talker` | Smooth talker | Talk your way past a guard. | 50 |
| `rootwalk.season_1` | Under the river | Crack 28 vaults and read all of Season 1. | 100 |

Add the leaderboards and achievements to the version you submit.

## 4. Rootwalk Plus

1. Accept the Paid Apps agreement and fill in tax and bank details. Until
   then the price won't load in the app.
2. Create a subscription group called **Rootwalk Plus** with one subscription:
   - Product ID: `rootwalk.plus.monthly`
   - Duration: 1 month
   - Price: $1.99 is the starting point; the app shows whatever you set
   - Display name: Rootwalk Plus
   - Description: Past vaults and unlimited guards
3. Attach a screenshot of the paywall (`plus.png`) for review.
4. Submit the subscription together with the first version of the app.

In Xcode, the app uses `Rootwalk.storekit`, so you can try buying without any
of this.

## 5. Store page details

| Field | Value |
| --- | --- |
| Category | Games: Puzzle (second: Health & Fitness is optional) |
| Privacy policy URL | https://github.com/ronikriger/rootwalk-ios/blob/main/docs/PRIVACY.md |
| Support URL | https://github.com/ronikriger/rootwalk-ios/issues |
| Encryption | Already answered in the app (no non-exempt encryption) |

**Privacy label.** The developer has no server and receives nothing, which
points to "Data Not Collected". Read Apple's definitions before confirming:
it's your declaration, and Game Center is the part to think about.

**Age rating.** Answer the questionnaire yourself. The points that apply:
there are leaderboards (contests), steps (health or wellness topics), and
AI-written guard replies. There's no violence, gambling, chat between
players or advertising.

**Mainland China.** Apple asks for extra filings for apps with AI chat.
Leaving China out at first avoids that.

**Screenshots.** Every push to `main` draws them again and puts them on the
[`screenshots` branch](https://github.com/ronikriger/rootwalk-ios/tree/screenshots).
Use `large/1-today.png` to `large/4-story.png` for **iPhone with Dynamic
Island (large display)**; Apple scales them for the other iPhones. Apple says
that from April 2027, apps built with the iOS 27.1 SDK or later also need
iPhone Duo screenshots.

**Notes for the reviewer** (paste this):

> Rootwalk is a number puzzle. "Hacking" is only the theme: all companies and
> characters are fictional and nothing real is accessed. Steps are read from
> Apple Health and become energy for guesses. If the review device has no
> steps, 10 MB is free every day (enough for two guesses), and Training mode
> is free and unlimited. Guard missions use Apple's on-device Foundation Models and need
> iOS 26 with Apple Intelligence; on other devices the card says so. Steps
> are sent to Game Center only if the player turns on "Share my daily steps".

## 6. Listings

The game itself is in English. The Hebrew and Portuguese pages say so. Ask a
native speaker to read those two before you publish them.

### English (U.S.)

**Name:** Rootwalk: Step Code Puzzle

**Subtitle:** Walk to crack the daily vault

**Keywords:** `pedometer,daily,logic,brain,number,cipher,steps,heist,codebreaker,streak,walking,deduction`

**Promotional text:** One vault a day, the same for everyone. Walk to charge up, crack the code, and read the next message of the story.

**Description:**

Your steps are the power source.

Every 100 steps gives you bandwidth. Spend it on guesses to crack the daily vault: one 4-digit code, the same for everyone. Each guess tells you how many digits are locked in place and how many are loose. Eight guesses and the trace closes.

THE DAILY VAULT
• A new code every day at midnight
• Each guess costs more than the last, so think before you tap
• Sniff out a dead digit, or probe a slot, if you've walked enough
• Share your result and compare with friends

THE STORY
• Crack a vault, intercept a message
• 28 messages in Season 1

TALK PAST THE GUARD
• Win a guard's trust with your own words and spot a digit on the way past
• Eight guards, each with a soft spot
• Runs on your iPhone. Needs iOS 26 and an iPhone with Apple Intelligence

ALSO
• Free, unlimited training
• Game Center leaderboards and achievements
• Optional reminders
• No ads and no Rootwalk account. Your steps stay on your iPhone unless you choose to share them

ROOTWALK PLUS (optional)
A monthly subscription that opens every past vault and unlimited guard missions. The daily vault, story and training stay free. It renews monthly until cancelled. Manage or cancel it in your Apple Account settings.

Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/

Fictional companies and characters. No real systems are hacked.

### Hebrew

**Name:** Rootwalk: חידת צעדים יומית

**Subtitle:** הולכים, צוברים, מפצחים קוד

**Keywords:** `צעדים,הליכה,חידה,קוד,היגיון,מספרים,כספת,מוח`

**Promotional text:** כספת אחת ביום, אותו קוד לכולם. הולכים כדי להיטען, מפצחים את הקוד ומגלים את ההודעה הבאה בסיפור.

**Description:**

הצעדים שלכם הם מקור האנרגיה.

כל 100 צעדים נותנים לכם רוחב פס. משתמשים בו כדי לנחש את קוד הכספת היומית: ארבע ספרות, אותו קוד לכולם. אחרי כל ניחוש רואים כמה ספרות נמצאות במקום הנכון וכמה נמצאות בקוד אבל במקום אחר. אחרי שמונה ניחושים הכספת ננעלת עד מחר.

הכספת היומית
• קוד חדש בכל יום בחצות
• כל ניחוש עולה יותר מהקודם, אז כדאי לחשוב לפני שלוחצים
• רמזים למי שהלך מספיק
• משתפים את התוצאה ומשווים עם חברים

הסיפור
• כל כספת שפוצחה חושפת הודעה
• 28 הודעות בעונה הראשונה

לעבור את השומר
• משכנעים שומר במילים שלכם ומגלים ספרה בדרך
• פועל על האייפון עצמו. דורש iOS 26 ואייפון עם Apple Intelligence

ועוד
• אימון חופשי ללא הגבלה
• טבלאות והישגים ב-Game Center
• בלי פרסומות ובלי חשבון Rootwalk. הצעדים נשארים באייפון, אלא אם תבחרו לשתף אותם

ROOTWALK PLUS (לא חובה)
מינוי חודשי שפותח את כל הכספות מהעבר ומשימות שומר ללא הגבלה. הכספת היומית, הסיפור והאימון נשארים בחינם. המינוי מתחדש בכל חודש עד לביטול, ואפשר לבטל אותו בהגדרות חשבון Apple.

תנאי שימוש: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/

המשחק באנגלית. החברות והדמויות בדיוניות, ושום מערכת אמיתית לא נפרצת.

### Portuguese (Brazil)

**Name:** Rootwalk: enigma de passos

**Subtitle:** Ande e decifre o cofre do dia

**Keywords:** `caminhada,pedômetro,lógica,código,senha,números,diário,cérebro,andar,desafio`

**Promotional text:** Um cofre por dia, igual para todo mundo. Ande para carregar, decifre o código e leia a próxima mensagem da história.

**Description:**

Seus passos são a fonte de energia.

A cada 100 passos você ganha banda. Use-a para dar palpites e decifrar o cofre do dia: um código de 4 dígitos, igual para todo mundo. Cada palpite mostra quantos dígitos estão no lugar certo e quantos estão no código, mas em outro lugar. Depois de oito palpites, o cofre trava até amanhã.

O COFRE DO DIA
• Um código novo todo dia à meia-noite
• Cada palpite custa mais que o anterior, então pense antes de tocar
• Dicas para quem andou o bastante
• Compartilhe o resultado e compare com os amigos

A HISTÓRIA
• Decifre um cofre e intercepte uma mensagem
• 28 mensagens na Temporada 1

PASSE PELO GUARDA
• Ganhe a confiança do guarda com suas próprias palavras e descubra um dígito
• Funciona no próprio iPhone. Requer iOS 26 e um iPhone com Apple Intelligence

E MAIS
• Treino gratuito e ilimitado
• Rankings e conquistas no Game Center
• Sem anúncios e sem conta Rootwalk. Seus passos ficam no iPhone, a menos que você escolha compartilhá-los

ROOTWALK PLUS (opcional)
Uma assinatura mensal que abre todos os cofres anteriores e missões ilimitadas com guardas. O cofre do dia, a história e o treino continuam gratuitos. A assinatura é renovada todo mês até ser cancelada. Gerencie ou cancele nos ajustes da sua Conta Apple.

Termos de uso: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/

O jogo está em inglês. Empresas e personagens fictícios. Nenhum sistema real é invadido.

## 7. TestFlight, then release

1. In Xcode, choose **Any iOS Device**, then **Product > Archive**, then
   **Distribute App**. For each later upload, raise `CURRENT_PROJECT_VERSION`
   in `project.yml` and run `xcodegen` again.
2. Invite friends in TestFlight. Outside testers need a short Apple review.
3. The plan's test: how many people still open it a week later? The plan says
   to stop if it's fewer than 1 in 5.
4. If it passes, submit version 1.0.0.
