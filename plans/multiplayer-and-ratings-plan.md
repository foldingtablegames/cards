# Multiplayer and skill tracking plan

Status: proposal, December 2026. Builds on
[accountless-identity.md](accountless-identity.md).

The goal is more to do online (friends, history, clubs, tournaments) without
asking players for personal data or for more of their time than they choose
to give, and without turning a single self-hosted Dart server into a fleet.

## Principles

1. **Guests are first-class.** Every game, solo or online, works without a
   name. Names add leaderboards and history, nothing else is gated.
2. **Store results, not people.** The server keeps names, public keys,
   ratings and game results. No email, phone, contacts, location, device
   fingerprint, advertising id or analytics SDK.
3. **Respect time.** No streaks that punish a day off, no daily login
   rewards, no notifications unless the player turns them on for a specific
   game. Games show an honest length estimate before you sit down.
4. **Server-authoritative play.** The server already holds the real state and
   sends each seat only what it may see; keep it that way for every new mode.
5. **One small process.** Stay a single Dart server behind Caddy. Add SQLite,
   not a database server. Anything that needs a third party is optional.

## Today (baseline)

- Rooms with 5-letter codes and `?room=CODE` invite links; empty seats get
  bots; a 60-second reconnect grace, then a bot takes over.
- Quick match by rating, widening over time; every quick-match game rated.
- TrueSkill per game via `matchmaker`, shown as μ − 3σ scaled to start at
  1000; partnerships supported.
- Solo high scores per variant.
- JSON-file store, self-hosted with Docker Compose + Caddy.

## Phase 1: identity groundwork (with the mobile beta)

- Device keys, device linking, platform backup, recovery words
  ([details](accountless-identity.md)).
- `DELETE /api/me` and `GET /api/me/export`.
- **Name policy for stores:** a blocklist + normalisation check on claimed
  names, a "Report name" action on leaderboards and in rooms, and an admin
  command to rename or release a name. App stores treat usernames as
  user-generated content, so this is required before launch.
- **No free-text chat.** Keep in-room communication to a small set of preset
  reactions ("Nice!", "Good game", "Thinking…"). That avoids moderation,
  keeps age ratings low, and suits the calm tone. Revisit only if players ask.
- **Block a player:** hides them from your quick match and leaderboards view
  (stored on the device, sent as a list with match requests).

## Phase 2: history and better ratings

- **SQLite store** (`sqlite3` package, single file next to today's JSON).
  Tables: `players`, `devices`, `ratings(game, name, mu, sigma, games,
  updated)`, `matches(id, game, mode, started, ended)`,
  `match_seats(match, seat, name, team, placement, rating_before,
  rating_after)`, `high_scores`. One-time import from the JSON file.
- **Match history** for named players: last 100 games per player, kept 1
  year, then summarised into per-game totals. Players can wipe it.
- **Stats page** per game: games, wins, placement spread, rating chart,
  best rating. Drawn from the tables above; nothing new is collected.
- **Provisional ratings:** show "Provisional" until σ drops below a
  threshold (roughly 10 to 15 rated games), instead of a misleadingly low
  conservative number.
- **Rating decay without punishment:** σ grows slowly after long breaks
  (TrueSkill's dynamics factor applied at match time), so returning players
  re-settle quickly. Their displayed rating does not tick down while away.
- **Seasons (optional):** quarterly leaderboards that start fresh, while the
  underlying all-time rating continues. Gives new players a fair board.
- **Choose rated or casual** when hosting a private room (default casual).
  Rated private rooms require all human seats to be named and no bots.
- **Bots in ratings:** never. Games where a bot took over a seat for more
  than a third of the hands are unrated for everyone.

## Phase 3: friends without accounts

- **Friend codes.** Each named player has a short friend code (derived from
  the name, rotatable). Adding is mutual: both players must add each other,
  so nobody can be followed without consent.
- **Recent opponents** list on the device, with "Add friend" one tap away.
- **Friends online + "Invite to table"** over the existing WebSocket: an
  in-app banner if the friend has the app open. No push needed.
- **Clubs:** a private leaderboard with a join code (a family, an office, a
  Discord). Membership is just a list of names; anyone can leave; the creator
  can remove members. Clubs can host club-only rated rooms.

## Phase 4: tournaments

Built on rooms, ratings and clubs (roadmap item 9, https://foldingtable.games/developers/roadmap.html).

- **Formats:** single elimination for 2-player games, Swiss for larger
  fields, "best total over N hands" for trick and meld games.
- **Scheduled or sit-and-go.** Sit-and-go starts when the bracket fills, which
  needs no scheduling and respects time; scheduled ones show the expected
  finish time up front.
- A tournament is a server object that creates rooms for each round and
  records results; ratings update per game as usual.
- Club tournaments first (small, trusted), public ones later.

## Phase 5: play at your own pace (asynchronous games)

Long games like Bridge or Rummy 500 are hard to finish in one sitting on a
phone.

- **Correspondence rooms:** turn timer of hours, not seconds; the server
  keeps the room for up to a week; bots never take over unless all players
  agree.
- **Notifications, opt-in per room:** "It's your turn" only.
  - Android: [UnifiedPush](https://unifiedpush.org/) (self-hostable, e.g.
    ntfy) for the F-Droid build; Firebase Cloud Messaging for the Play build.
  - iOS: APNs directly from the server with a token-based `.p8` key (no
    Firebase SDK in the app).
  - Web: Web Push with VAPID keys.
  - The server stores a push token per device only while the player has an
    active correspondence game, and deletes it after.
- This is the only phase that adds outside services, so it comes last and
  stays optional.

## Fair play

- Server-authoritative state means clients can't see hidden cards or make
  illegal moves.
- Collusion in multi-player games (two friends in one quick-match Hearts
  table) is the realistic risk. Mitigations: quick match avoids seating
  friends or players from the same IP at the same rated table; ratings from
  private rooms stay separate from quick-match ratings.
- Rate limits on name claims, link tickets and room creation per IP.
- Keep IP addresses only in memory for rate limiting; don't log them to disk.

## Backend footprint

| Piece | Now | After this plan |
| --- | --- | --- |
| Process | 1 Dart server | 1 Dart server |
| Storage | JSON file | SQLite file (+ nightly copy for backup) |
| Proxy / TLS | Caddy | Caddy |
| Outside services | None | Optional push gateways (phase 5 only) |
| Expected load | Home lab | Home lab fine to a few hundred concurrent players; a 2 vCPU VPS beyond that |

**Hosting note for the mobile launch:** store reviewers and players expect
online play to be up. Before the apps go public, either make the home-lab
server reliable (UPS, monitoring, an uptime check) or move it to a small VPS.
The mobile apps should treat the server as optional: every solo and bot game
works offline, and the lobby says plainly when online play is unavailable.

## Privacy summary (for the privacy policy)

- Guests: nothing stored beyond the live table.
- Named players: the name, device public keys, ratings, high scores and up
  to a year of match results. Optional push tokens while a correspondence game
  is running.
- Never collected: email, phone, real name, contacts, location, advertising
  ids, analytics.
- Players can export and delete everything from the app or the website.

## To-do checklist

### Phase 1
- [ ] Device keys + challenge/response (server and app)
- [ ] Device linking with QR and short code; approval on the old device
- [ ] iCloud Keychain and Block Store backup; F-Droid fallback
- [ ] Recovery words; revoke and reissue
- [ ] Devices list and sign-out per device
- [ ] Delete my name (app, website, API) and export my data
- [ ] Name blocklist, Report name, admin rename/release
- [ ] Preset reactions in rooms; Block player
- [ ] Privacy policy page on the website

### Phase 2
- [ ] SQLite store with JSON import
- [ ] Match history and per-game stats page
- [ ] Provisional label, σ growth after breaks
- [ ] Rated/casual toggle for private rooms; bot-takeover rule
- [ ] Seasonal leaderboards (optional)

### Phase 3
- [ ] Mutual friend codes, recent opponents
- [ ] Friends online and invite to table
- [ ] Clubs with private leaderboards

### Phase 4
- [ ] Tournament model: single elimination, Swiss, best total
- [ ] Sit-and-go, then scheduled; club tournaments first

### Phase 5
- [ ] Correspondence rooms
- [ ] Opt-in turn notifications (APNs, FCM/UnifiedPush, Web Push)
