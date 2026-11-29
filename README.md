# Butterflies

The people who changed your path. Talk. Claude remembers them. You never lose touch.

One Flutter app for iPhone and Android, built on Keith Ferrazzi's *Never Eat Alone*. You tap the mic and talk as long as you want. It never talks back. Claude sorts what you said into people and puts them on a real 3D Earth. Every morning it tells you who to give something to. Every evening it asks who you met.

## How it fits together

```
 Your phone (Flutter)                 Supabase (free tier)                 Anthropic
 ┌──────────────────────┐   login    ┌───────────────────────────┐        ┌────────────┐
 │ mic → text on phone  │ ─────────▶ │ Postgres: people,         │        │            │
 │ Talk / Today / People│            │   interactions, dumps     │        │  Claude    │
 │ reminders on phone   │  "sort     │ Edge Function `extract` ──┼──────▶ │  Messages  │
 │                      │   this"    │ Edge Function `draft`  ───┼──────▶ │  API       │
 └──────────────────────┘ ─────────▶ │ secret: ANTHROPIC_API_KEY │        │            │
                                     └───────────────────────────┘        └────────────┘
```

Three rules that keep it safe:

1. **Your Claude API key never goes in the app.** It lives as a secret on Supabase. Anyone could pull a key out of an app file.
2. **Every row belongs to one user.** Row Level Security in Postgres means people only see their own list. That is what lets the whole world use one app.
3. **Claude proposes, you save.** Nothing is written until you tap Save on the review screen.

**Memory:** every time you talk, the `extract` function sends Claude your current list of people (name, relation, slice, city). That is how it knows "Sam" is your Sam and updates him instead of adding a new one.

## What you need

| Thing | Cost | Where |
|---|---|---|
| Mac with Xcode | free | App Store |
| Flutter 3.38 or newer | free | flutter.dev |
| Supabase account | free tier | supabase.com |
| Claude API key | pay per use | console.anthropic.com |
| Apple Developer Program | yearly fee | developer.apple.com (only for TestFlight and App Store) |
| Google Play Console | one time fee | play.google.com/console (only for Play Store) |

**Claude Max does not cover the API.** Max is for the Claude apps. The API is billed on its own at console.anthropic.com. A normal brain dump is a few thousand tokens, so each one costs cents. Set a monthly limit in the Console so it can never surprise you.

---

## Step 1. Get your Claude API key

1. Go to **console.anthropic.com** and sign in.
2. **Settings → Billing**. Add a card and buy a small amount of credit.
3. **Settings → Limits**. Set a monthly spend limit you are happy with.
4. **API Keys → Create Key**. Name it `butterflies`. Copy it. It starts with `sk-ant-`. You only see it once.

Test the key from Terminal:

```bash
curl https://api.anthropic.com/v1/messages \
  -H "x-api-key: $ANTHROPIC_API_KEY" \
  -H "anthropic-version: 2023-06-01" \
  -H "content-type: application/json" \
  -d '{"model":"claude-sonnet-5-5","max_tokens":100,"messages":[{"role":"user","content":"Say hi to Sam in five words."}]}'
```

(Run `export ANTHROPIC_API_KEY=sk-ant-...` first.) You should get JSON back with a short message. That is the whole Claude API: you send messages, it sends text back. Butterflies does the same thing from the server, plus one trick: it gives Claude a **tool** called `save_people` and forces Claude to use it. So Claude always returns clean data (name, slice, ring, story) instead of free text.

## Step 2. Make the Supabase project

1. **supabase.com → New project.** Name it `butterflies`. Save the database password somewhere.
2. Install the CLI and link it:

```bash
brew install supabase/tap/supabase
cd butterflies
supabase login
supabase link --project-ref YOUR-PROJECT-REF     # the ref is in the project URL
```

3. Create the tables:

```bash
supabase db push
```

4. Give the server your Claude key (this is the only place it ever goes):

```bash
supabase secrets set ANTHROPIC_API_KEY=sk-ant-...
# optional: pick models
supabase secrets set CLAUDE_MODEL=claude-sonnet-5-5
```

5. Put Claude on the server:

```bash
supabase functions deploy extract
supabase functions deploy draft
supabase functions deploy locate
supabase functions deploy suggest
supabase functions deploy chat
supabase functions deploy tag
supabase functions deploy delete-account
```

6. Turn on email code login. In the dashboard: **Authentication → Sign In / Providers → Email** is on. Then **Authentication → Emails → Magic Link** template. Make sure the body has the code in it:

```html
<h2>Your Butterflies code</h2>
<p>{{ .Token }}</p>
```

The app asks for the code, so you never need deep links.

7. Copy your keys from **Project Settings → API Keys**: the **Project URL** and the **publishable key** (starts `sb_publishable_`). Never use the secret key in the app.

## Step 3. Make the Flutter app shell

```bash
cd butterflies
flutter create --org com.drdanxd --project-name butterflies --platforms ios,android .
python3 tool/patch_platforms.py
flutter pub get
```

`flutter create` makes the iOS and Android folders. The patch script adds microphone, speech and notification permissions and the Android build settings. Run it again any time. It never breaks anything twice.

## Step 4. Connect the app to Supabase

```bash
cp env.example.json env.json
```

Open `env.json` and paste your Project URL and publishable key. `env.json` is in `.gitignore`, so it never goes to GitHub.

## Step 5. Run it

Check the code first:

```bash
flutter analyze
```

iPhone (plug it in, trust the Mac):

```bash
open ios/Runner.xcworkspace
# Xcode → Runner → Signing & Capabilities → pick your Team
flutter run --dart-define-from-file=env.json
```

Android (USB debugging on):

```bash
flutter run --dart-define-from-file=env.json
```

Speech on a simulator is weak. Use a real phone.

## Step 6. Bring your 55 people

AirDrop or email `butterflies-people.json` to your phone, save it to Files. In the app: **Settings → Import from file**. It skips names you already have, so it is safe to run twice.

## Step 7. TestFlight (iPhone) and Play internal testing (Android)

iPhone:

1. Join the Apple Developer Program.
2. **appstoreconnect.apple.com → My Apps → +**. Bundle ID `com.drdanxd.butterflies`.
3. `flutter build ipa --dart-define-from-file=env.json`
4. Open the `.ipa` folder it prints. Drag it into the **Transporter** app. Upload.
5. In App Store Connect → TestFlight, add yourself as a tester.

Android:

1. `flutter build appbundle --dart-define-from-file=env.json`
2. Play Console → Create app → Testing → Internal testing → upload the `.aab`.

Before a public launch both stores need a privacy policy URL. The app already has in-app account deletion, which both stores require.

---

## Daily use

| Tab | What it does | Never Eat Alone |
|---|---|---|
| **World** | The real Earth (NASA Blue Marble). Every person is a coloured dot on their city. Glassy dotted lines run from your home to everyone far away. Tap a dot for their card. The plane button gives a trip list: everyone in one city. | Trip lists, ch. 20 |
| **Today** | Follow ups first (people you met yesterday), then birthdays and festivals, then who is due. **Ways to give**: Claude finds intros to make and health, wealth or kids moments to help. **Still getting to know you**: new people and their three modes. Sundays show a weekly review. | ch. 13, 18, 19, 20 |
| **Talk** | Tap the mic. Talk. Tap **Sort with Claude**. Tick what is right. Save. | |
| **People** | Search, edit, swipe left to delete. Pin your #1. The tree button opens your family tree. | |
| **Insights** | Ask Butterflies (chat with Claude about your own people). Power map: a spider web of mentors, investors, doctors, vets, insiders, founders, lawyers, politics, media and connectors against your 2027 aim. Focus next: your three biggest gaps with what to give first and where to meet them. Bars of who you have by circle. The Relationship Action Plan (goals, who helps, your lifeline) is one tap away. | ch. 3, 15 |

Every card with a phone number has a WhatsApp button: one tap opens WhatsApp to that person with a short message ready, and logs it. Settings → **Demo mode** swaps in made-up people for screen recordings; nothing is saved and your real list comes back when you turn it off.

Drafts come in four kinds: **Hello**, **Life update** (for mentors, no ask), **Thank you** (the day after you meet), **Wish** (birthdays and festivals). Intros have their own draft. Set **What I am up to** in Settings so life updates are specific.

## Rings (Never Eat Alone, ch. 20)

| Ring | Ping | Who |
|---|---|---|
| Inner circle | never reminded, birthdays only | people you talk to naturally |
| Monthly | every 30 days | mentors, people you are building with |
| Quarterly | every 90 days | people you know well |
| Yearly | once a year | acquaintances |

**Three modes.** A new person needs a message, a call and a face to face meeting before they really know you. Tick them on the person's card.

## Festivals

Fixed and computed every year: New Year, Christmas, Easter, US Thanksgiving.
Moving festivals are listed in `lib/data/festivals.dart` with dates from public calendars. Eid dates depend on the moon and can shift by a day. Onam is not set yet. Add next years there when they are announced.

Butterflies only reminds you of a festival if you said that person celebrates it. It never guesses from a name.

## Files

```
lib/
  main.dart            start, login gate
  config.dart          reads env.json at build time
  theme.dart           Night Glow look
  models/person.dart   a person, slices, rings, who is due
  data/repo.dart       every database and Claude call
  data/store.dart      the shared list
  data/festivals.dart  birthdays and festivals
  services/ear.dart    long listening, auto restart, no voice back
  services/reminders.dart  morning, evening and Sunday notifications
  data/roles.dart      the power map roles, targets, give-first and where to meet
  data/demo.dart       made-up people for demo mode
  screens/             world (3D Earth), today, talk, review, people, person_edit, insights,
                       person_sheet, draft_sheet, mission, family_tree, settings, sign_in
assets/                earth.jpg (NASA Blue Marble, public domain), stars.png
supabase/
  migrations/          tables + Row Level Security
  functions/extract    dump → people (Claude, forced tool use)
  functions/draft      person → short message (Claude): hello, update, thank you, wish, intro
  functions/locate     cities → spots on the Earth (Claude)
  functions/suggest    whole network + goals → intros, chances, who helps (Claude)
  functions/chat       Ask Butterflies: questions about your own people (Claude)
  functions/tag        tags everyone's roles for the power map (Claude)
  functions/delete-account
tool/patch_platforms.py
```

## If something breaks

| You see | Do this |
|---|---|
| "Butterflies is not connected yet" | You ran without `--dart-define-from-file=env.json` |
| Claude could not sort it: invalid x-api-key | `supabase secrets set ANTHROPIC_API_KEY=...` again, then redeploy |
| Claude could not sort it: credit balance | Add credit at console.anthropic.com |
| No code in the email | Step 2.6: the template needs `{{ .Token }}` |
| Mic does nothing | iPhone Settings → Butterflies → turn on Microphone and Speech Recognition |
| Function logs | Supabase dashboard → Edge Functions → pick one → Logs |
