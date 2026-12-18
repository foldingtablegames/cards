# Privacy policy

**Effective 17 December 2026.** This policy covers Folding Table, the card
games app, and its official game server at
[foldingtable.cards](https://foldingtable.cards), run by the Folding Table
Games project. It also covers this website,
[foldingtablegames.github.io](https://foldingtablegames.github.io).

## The short version

- **You never need an account, or any personal details, to play.** Every
  game works for guests, alone or online.
- **Account details are never shared with or sold to anyone.** No
  advertising, no trackers, no analytics, no data brokers.
- **Accounts are optional and collect almost nothing:** a username, the
  public half of your passkeys, and your game results. No password, no real
  name, no phone number. Email only if you choose to add one for recovery,
  and then only a scrambled form of it.
- **Your data is yours.** Download everything the server holds about you, or
  delete it all, from the app at any time.

## What we collect, and why

What we keep depends on how you play. Each level adds to the one before.

### Playing as a guest

Nothing is stored about you on the server. While you sit at an online table,
the server holds the game in memory (the cards, a random guest name such as
`Guest4821`) and forgets it when the table closes.

Your browser keeps a few settings on your own device: a random id so a
reload puts you back in your seat, and your chosen cards and table theme.
These never leave your device except the random id, which is sent to the
game server to find your seat again.

### Claiming a username

If you claim a username for the leaderboards, the server stores:

- **The username**, and the day you claimed it.
- **A hashed device token for each signed-in device.** Your device keeps the
  token itself; the server keeps only a one-way hash (SHA-256) of it, so the
  token can't be recovered from our data.
- **A label for each device**, such as "Firefox on Windows", so you can tell
  your devices apart, and the day each was last used. Dates are kept to the
  day, not the minute.
- **Your game results:** skill ratings, games played and won, and solitaire
  high scores.

### Creating an optional account

An account lets your name follow you to other devices. On top of the above,
the server stores:

- **Passkey public keys.** A passkey is made and kept by your phone,
  computer or password manager (for example iCloud Keychain, Google Password
  Manager or 1Password, under their own privacy policies). We receive only
  the public key, a label and the days it was added and last used. Your
  fingerprint, face or PIN never leave your device and are never seen by us.
  We ask for no attestation, so we don't learn what make of device or
  password manager you use.
- **A hashed recovery code.** You see the code once; we keep only its hash.
- **Your profile setting** (private unless you switch it to public), your
  **friends list** (names you added) and your **rating history** (your
  rating after each rated game).
- **A recovery email, only if you add one.** We store a keyed hash
  (HMAC-SHA256 with a secret kept on the server), not the address. When you
  ask for a sign-in link, you type the address again, we match the hash, and
  send the link to the address you typed. We cannot read your address back
  from our data, and we send nothing else to it: no newsletters, no
  marketing. To deliver the link, the message passes through the server's
  email delivery service, which handles it only to deliver it.

### What we never collect

Real names, birthdays, phone numbers, postal addresses, location, contacts,
photos, payment details (the games are free and have no purchases or real
money), advertising ids, device fingerprints, or your activity on other
sites. We use no cookies, no analytics and no third-party trackers or
advertising.

### Technical data

The game server software does not record IP addresses. It keeps short-lived
counters in memory to slow down password-guessing style attacks; these
expire within an hour and are never written to disk. Error logs record what
went wrong and which address was requested, not who asked.

The official server sits behind a standard web server (reverse proxy) that
may keep ordinary access logs, which include IP addresses, for a short time
to keep the service running and stop abuse. They are not used to identify,
profile or track players, and are not shared.

The web app loads everything (code, fonts, card art) from the game server
itself. It makes no requests to Google or any other third party.

This website is hosted by GitHub Pages. GitHub may log visits to it, as
described in the
[GitHub Privacy Statement](https://docs.github.com/site-policy/privacy-policies/github-general-privacy-statement).
The website itself sets no cookies and runs no analytics.

## What others can see

- **Your username** is public: other players see it at the table, and it
  appears on leaderboards and high-score tables with your rating or score.
  Guests appear only by their random guest name.
- **Your profile** (ratings, rating history, account age) is private unless
  you switch on "Public profile".
- **Friends** see whether you are online only if you have added each other.

## How we use it

Only to run the games: seating you at tables, rating games, showing
leaderboards, signing you in, linking your devices, recovering your account
and connecting you with friends. Nothing else.

## Sharing

**We never share, sell, rent or trade account details or any other player
data with third parties.** There are no advertisers, partners or data
brokers. The only outside services involved are those described above: your
own passkey provider, which you choose, and the email delivery service, only
for a recovery email you asked for.

If we were ever legally compelled to hand over data, we would push back
where we can, and there is little to hand over: no email addresses, IP
records or real names, only what this policy lists. Where the law allows, we
would tell the players affected.

## Keeping and deleting data

- Usernames, accounts and results are kept until you delete them.
- Sign-in challenges, device-link codes (5 minutes) and emailed sign-in links
  (15 minutes) live only in server memory and expire.
- **Delete my account** (or **Delete my name**) in the app removes your
  username, devices, passkey keys, recovery code and email hashes, ratings,
  rating history, high scores and friend links straight away, and frees the
  name for others. Copies may remain in server backups until those are
  replaced. Passkeys saved in your password manager stay there until you
  remove them; once the account is gone they no longer work.
- **Download my data** gives you everything the server holds about you as a
  JSON file.
- To remove a single device, passkey, friend or the recovery email, use the
  account screen.

## Your rights

Wherever you live, you can see, download and delete your data yourself in
the app, without asking us. If you can't (for example, you lost access to
your name), open an issue on
[GitHub](https://github.com/foldingtablegames/cards/issues) and we will help
as far as we can without being able to prove who you are. These tools are
how we meet access, portability and erasure rights such as those in the
GDPR and the CCPA.

## Children

Anyone can play without giving us personal information, so children can
play as guests safely. We don't knowingly collect personal information from
children; an account stores none. Poker games use play chips only.

## Servers run by others

Folding Table is free software, and anyone may run their own server. This
policy covers only the official server and this website. Someone else's
server is run by them, under their own policy.

## Changes

We will update this page if anything changes, and change the date at the
top. The full history of this policy is public in the
[repository](https://github.com/foldingtablegames/cards/commits/main/PRIVACY.md).
We will never weaken the promises in "The short version" for data we already
hold.

## Contact

Questions or concerns: open an issue at
[github.com/foldingtablegames/cards/issues](https://github.com/foldingtablegames/cards/issues).
