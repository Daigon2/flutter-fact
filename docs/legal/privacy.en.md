# Privacy policy for the FACT app

> **Draft (P89), as of 22.12.2026.** For legal review by Janek Postpischil, do
> not publish. Every `[PRÜFEN: …]` marks a point the code does not prove or that
> depends on an open decision. The source of each statement is listed in
> `docs/legal/README.md`. The German version is the reference text.

Effective date: [DATE OF PUBLICATION]

## 1. Controller

Janek Postpischil
Deisenhofener Straße 47
81539 Munich
Germany
Email: support@fact-guide.com

We have not appointed a data protection officer because we are not required to.
[PRÜFEN: Section 38 BDSG, fewer than 20 people regularly processing data]

## 2. Using FACT without an account

You can use FACT as a guest. We then do not create an account for you on our
server. Your collection, saved facts, answers to the story of the day, an
unfinished scavenger hunt and your settings stay on your device (section 10).

Even as a guest, the app loads content over the internet: cities, facts and
riddles from our server (section 9.1) and map tiles from OpenFreeMap (9.4). The
pictures in city introductions are part of the app (9.5). As with any request on the
internet, each of these servers receives your IP address and technical details
of the request. Guests collect on the device only, so your location is not sent
to us when you do. If you ask the app to show you the way, your location is sent
even without an account (section 4). If you later create an account or sign in, the app moves your guest
collection into your account once. Only the numbers of the facts are sent to
us, no location.

## 3. Your account

To create an account we need your email address, a password and a username.
You may also pick a home city from the list of FACT cities. When you sign up,
you confirm that you are at least 16 years old (section 13). We store neither
your age nor your date of birth. [PRÜFEN: confirmation in the app since P90,
proof on the server open (D34)]

With an account, we store the following on our server:

| What | Why |
|---|---|
| Email address, password (hashed only, never in plain text), sign-in times, active sessions | Sign-in, confirmation and password emails |
| The sign-in service's log, containing your email address and IP address | Security, detecting abuse [PRÜFEN: content and retention at Supabase Auth] |
| Username, a random public identifier, whether you want to appear on the leaderboard | Player card and leaderboard; if you choose, the username also appears on your stories (section 6) |
| Home city (if chosen), content language | Settings |
| Your device's time zone (for example "Europe/Berlin") | So that "today" for the story of the day is your day |
| Collected facts with time and kind (collected on site, or noted while offline), saved facts with time | Collection, travel book, city progress |
| Coins, experience points, points and the history of how you earned and spent them | Game progress, level, leaderboard |
| Items bought with coins in the kiosk and equipped, how your character looks, medals and the medals shown on your card | Player card, character |
| Riddle answers (right or wrong, language, time) and tips you revealed | Riddles, rewards |
| Your action on the story of the day (read, skipped, answered), your answer, whether it was right, time and time zone | Story of the day |
| Stories you submit (section 6) | Submitting and reviewing |
| A receipt for every action that changes something: kind of action, time, result and a checksum of the data sent | So that a repeated request (for example after a dropped connection) is not booked twice |
| A log of certain actions (for example changed settings, submitted stories) | Accountability, detecting abuse |

Coins and items are play money. FACT sells nothing for real money and does not
process payment details.

The legal basis is Art. 6(1)(b) GDPR: we need this data to provide the game to
you under the terms of use. For sign-in logs, receipts and the action log we
also rely on Art. 6(1)(f) GDPR; our legitimate interest is secure, traceable
operation without double bookings.

When you sign up, the sign-in service first stores your chosen username and
home city as extra details on your login. The home city is removed there once
it has been taken over. The username stays there until you delete your account.

## 4. Your location

The app asks for your location so it can show you what happened around you,
and so that facts can only be collected on site. Without permission you can
still look at the map, but you cannot collect anything nearby. You can withdraw
the permission at any time in your phone's settings. The app only uses your
location while it is open, never in the background.

On your device, the app uses your location for the map, the distance to facts,
the scavenger hunt and the compass. None of this sends it to us.

**A location is sent to us in exactly four cases:**

1. **When you collect with an account.** The app sends latitude, longitude,
   the accuracy of the reading, the time of the reading and the number of the
   fact. The server uses this to check that you are no more than 50 metres
   away. It does not store the coordinates; it keeps only a checksum of the
   request to recognise repeats. What it does store is **that** you collected
   this fact at this time. Because every fact has a fixed place, your
   collection therefore shows roughly where you were and when. Only you and, as
   far as operation requires, we can see your collection. Without a connection
   the app notes a fact and later sends only its number, without a location.
2. **When you submit a story.** Every story has a place. It is preset to your
   own exact location. Instead, you can search for an address or choose a
   different spot on the map. The app sends only the place you have set. It is
   stored with the story and, if we publish it, becomes the story's public place
   on the map (section 6). If you choose a different spot, we do not learn where
   you are yourself. Section 9.8 explains what happens when you search for an
   address.
3. **When you tap “Show the way”.** The app sends your location, rounded to about
   ten metres, and the place of the fact to our server. On the way back from a tour,
   the destination is your starting point, rounded in the same way. The server uses them to ask
   the service openrouteservice for the walking route (section 9.9). As long as you
   have the way shown and the map is visible, the app sends your current location
   again: when you stray from the route, or when no route has arrived yet and you
   have walked at least 100 metres further. That is ten requests at most until you
   hide the way or pick another destination. The app does not include any details of
   your account, even if you are signed in. We store neither your location nor the
   route. The app does not ask for places more than ten kilometres away.
4. **When you plan a tour.** Once the suggestion is there, the app sends the starting
   point, rounded to about ten metres, and the places of the stops to our server. The
   starting point is your location unless you choose a different one. The server uses
   them to ask openrouteservice for the walking route through all stops (section 9.9).
   If you change the tour, the app asks again, ten times at most until you close the
   planning. It does not include any details of your account, and we store neither the
   starting point nor the route. [PRÜFEN: this case and the sentence about the way back
   in case 3 only apply once the switch `walking-tour` is on]

The app names the same four cases before it asks for your location, behind the link
"What happens with your location" on the card that explains it.

The legal basis is Art. 6(1)(b) GDPR. You grant access to location on the
device through your operating system's permission prompt.

## 5. What other people see

**Leaderboard and player card.** Once you have a username, you appear on the
leaderboards. They show your username, your points and your rank, including on
a city's weekly leaderboard. Anyone on a city's leaderboard collected there
that week, or solved a riddle about a fact in that city. Your player card also
shows the items you have equipped and the medals you picked. Nobody sees your
email address, your home city or your collection.

In your profile you can turn off "Show me on the leaderboard". You then no
longer appear on any leaderboard, and other people can no longer open your
player card.

The leaderboards can technically be read without an account.

The legal basis is Art. 6(1)(b) GDPR, because the leaderboard is part of the
game, and Art. 6(1)(f) GDPR for "visible" as the default. [PRÜFEN: whether
"visible" by default holds up (J22)]

**Reporting and blocking.** With an account you can report a published story
or a person on the leaderboard. We then store who reported, what was reported, the reason picked
from the list, your optional sentence (500 characters at most), the time, and
later how our moderators decided and the note they wrote. Only our moderators
see a report, and even their list does not show who sent it; the reported
person never finds out. If you block someone, we store who blocked whom and
whether it applies to the leaderboard or to stories, and for stories the one
where it happened. The blocked person is not told. You can undo any block in
your profile, and we then delete it. When you delete your
account, we delete your reports, other people's reports about you as a person, and
every block you set or that concerns you.
The legal basis is Art. 6(1)(f) GDPR; our legitimate interest is protecting you
and others from unlawful or hurtful content. [PRÜFEN: publish only once
reporting and blocking are live on the server (D35)]

## 6. Submitted stories

When you submit a story, we store its title, text, category, source, language,
city, the place you have set (section 4), its review status
and a note from the editorial team about the decision. Before you submit, your
draft is kept on your device only.

Our editorial team reads every story before it appears. Please do not put
information about other people in your story unless it is already publicly known.

**Your name on the story.** A story is published without your username unless you
turn it on before sending. Everyone who opens the story can then read it, even
without an account. The switch applies to each story separately and does not
depend on whether you appear on the leaderboard. We store your choice with the
submission and, once the story is published, since when the name has been on it.
If you turn it on or off on a published story, the receipt for that action
(section 3) records it too, including your username when you turn it on.

While our editors are reviewing the story, neither the story nor your name is
public, and you cannot change the choice in the app. If you want to change it
before then, write to support@fact-guide.com and we will return the story to you
for revision. Once it is published, you can change it in the app at any time:
travel book, “My stories”, open the story, flip the switch. If you turn the name
off, our server no longer hands it out. Devices that have already loaded the
story may show it until they load it again.

If someone blocks you on a story, they no longer see any of your stories,
including those without a name. If the blocked story carried your name, they can
work out which of the others are yours.

The legal basis is Art. 6(1)(b) GDPR, and for your name on the story your consent
under Art. 6(1)(a) GDPR. You can withdraw it for the future at any time with the
switch. [PRÜFEN: consent or contract as the basis; whether the text at the switch
is enough information]

## 7. Emails

We only send emails you trigger: to confirm your address and to reset your
password. We do not send newsletters or advertising. The emails are sent
through [MAILANBIETER] (section 9.2).

If you write to support@fact-guide.com, we process your message and address to
answer you (Art. 6(1)(b) or (f) GDPR). The mailbox is hosted by Hostinger
(section 9.3).

## 8. Deleting your account

You can delete your account in the app at any time, under **Profile**, **Legal &
account**, **Delete account**. It is then closed right away, and we delete everything
else usually within an hour and within one month at the latest. Without the app, email
support@fact-guide.com. We then check with you at your account's address and delete it
within one month after you confirm. What is deleted and what remains is described at
[LINK DELETE ACCOUNT PAGE].

## 9. Service providers and other recipients

### 9.1 Supabase (server and database)

Our server, database and sign-in run on Supabase, Inc., USA. [PRÜFEN: contract
party and address per the data processing agreement] Supabase processes the
data on our behalf under Art. 28 GDPR. The database is located in a data
centre in the EU. [PRÜFEN: project region in the Supabase dashboard, not
recorded in the repository] Supabase logs requests to the server, including
the IP address. [PRÜFEN: content and retention of server logs on the booked
plan]

### 9.2 Email delivery

[MAILANBIETER, address] sends confirmation and password emails on our behalf.
The provider receives your email address and the content of the email.
[PRÜFEN: provider not chosen yet (J76, recommendation Brevo); add seat, server
location and data processing agreement]

### 9.3 Hostinger (mailbox and website)

The mailbox support@fact-guide.com and the website www.fact-guide.com are
hosted by Hostinger. [PRÜFEN: contract party, server location, data processing;
whether the website is hosted there]

### 9.4 OpenFreeMap (map tiles)

The map loads tiles, fonts and symbols from tiles.openfreemap.org. OpenFreeMap
receives your IP address and can tell from the requested tiles which part of
the map you are looking at. That is usually the area you are in. No personal
data from your account is sent to OpenFreeMap. The legal basis is
Art. 6(1)(f) GDPR; our legitimate interest is a map without running our own
tile server. [PRÜFEN: operator, server location and logging at OpenFreeMap]

Map data comes from OpenStreetMap (© OpenStreetMap contributors).

### 9.5 Pictures in city introductions

The pictures in a city's introduction are part of the app. Showing them does not
request anything from the internet. The image credits contain links to Wikimedia
Commons, Flickr and Creative Commons. Only when you tap one of them does your
browser open the page, and the provider then receives your IP address. Its own
privacy policy applies there.

### 9.6 Sentry (crash reports)

[PRÜFEN: publish this section only once the app is built with a Sentry project;
without one it sends nothing.] If an error occurs that the app does not handle
itself, it sends a report to Sentry (Functional Software, Inc., USA), stored in
the EU. The report contains the technical location of the error, the time, the
app and operating system version and the device model. Your account, your
username and an identifier of your device are not in it. The app removes email
addresses, coordinates and access keys from the error message before it sends the
report.

For technical reasons Sentry sees your IP address during the transfer; we have
configured it not to be stored. [PRÜFEN: setting in the Sentry project, by Janek,
see `docs/rebuild/p88-absturzberichte.md`] Reports are deleted after
[SENTRY-FRIST]. [PRÜFEN: period in the booked plan] The legal basis is
Art. 6(1)(f) GDPR; our legitimate interest is an app that does not crash.
[PRÜFEN: whether consent or an opt-out switch is required (J87)]

### 9.7 App Store and Google Play

You download FACT from Apple's App Store or Google Play. Apple and Google
process data under their own responsibility, for example for downloads and
updates. We have no influence on this.

### 9.8 Photon (address search)

[PRÜFEN: this section describes the search service used during testing. The
provider changes before the public launch, and this section must then be rewritten
(`docs/rebuild/p107-ort-suche.md`)] If you search for an address while submitting
a story, the app asks Photon, a service of komoot GmbH (photon.komoot.io). This
starts at three characters and happens while you type. If you type nothing, no
request is sent.

The service receives the text you typed, the app's language, your IP address and
the name of the app. So that nearby results come first, the app also sends the
centre of the map section you are looking at, roughly rounded to about ten
kilometres. That is often the area you are in. The service does not receive your
exact location or any details of your account. The app remembers the results only
until you close it.

The legal basis is Art. 6(1)(f) GDPR; our legitimate interest is letting you find
a place by its address. [PRÜFEN: address, server location and logging; we found
nothing published by komoot about this for the service]

### 9.9 openrouteservice (walking routes)

The walking route to a fact and through a tour is worked out by openrouteservice, a service of HeiGIT
gGmbH in Heidelberg, Germany. Our server asks it in the cases named in section 4. The
service receives your location, rounded to about ten metres, and the place of the
fact, or for a tour the starting point, rounded in the same way, and the places of the
stops. It does not receive your IP address or any details of your account, because
the request comes from our server.

The legal basis is Art. 6(1)(b) GDPR: the route you ask for cannot be worked out
without your location. [PRÜFEN: address, data processing agreement or separate
responsibility, logging and retention at HeiGIT]

[PRÜFEN: this paragraph and the next only apply once the app is built with
`PLACE_SEARCH=ors`. Section 9.8 is then removed] If you search for an address while
submitting a story, that search also goes through our server to openrouteservice.
This starts at three characters and happens while you type. The service receives the
text you typed, the app's language and the centre of the map section, roughly
rounded to about ten kilometres. It does not receive your IP address or any details
of your account.

Our server keeps the text and the results in memory and uses them for ten minutes, so
that identical searches are not sent twice. After that it deletes them with the next
search it answers, or when the program ends. It does not record who searched. The app
remembers results until you close it. The legal basis is
Art. 6(1)(f) GDPR; our legitimate interest is letting you find a place by its
address.

Routes and addresses: © openrouteservice by HeiGIT, data from OpenStreetMap.

## 10. What is stored on your device

The app stores what it needs to work on your device: your language, text size
and display settings, speech settings, whether you have seen the introduction
and tips, as a guest your collection, saved facts and answers, an unfinished
scavenger hunt and the draft of a story. With an account it keeps collection
and saved facts separate per account, so a second account on the same device
cannot see them. It also stores your sign-in session. FACT sets no advertising
or analytics identifiers.

This storage is strictly necessary for the service you use (Section 25(2) no. 2
TDDDG). Uninstalling the app removes it.

For crash reports (section 9.6), Sentry's software stores a report that has not
been sent yet and a random identifier of the installation on your device. The app
does not send that identifier. [PRÜFEN: whether this too is allowed without
consent under Section 25(2) no. 2 TDDDG (J87)]

## 11. Speech, compass and sharing

**Speech.** When you let the app read a fact aloud, it uses your operating
system's text-to-speech. The text is spoken on the device, and we do not send
it anywhere. [PRÜFEN: whether Android text-to-speech sends text to Google for
some voices]

**Compass.** The map's direction comes from your device's sensors and stays
there.

**Sharing.** When you share a fact or the story of the day, the app opens your
operating system's share menu with a short text and a link to
www.fact-guide.com. The link contains only what is shared, never who shares
it. You decide where the text goes, and the rules of that app apply.

## 12. How long we keep data

- **Account data** is kept until you delete your account. How deletion works and
  what remains is described on the deletion page.
- **Published stories** are removed with your account if you choose that when you
  delete it. Otherwise they stay in FACT without your name. In the database, a random
  number stays attached to them that no longer leads to a name or an address.
- **The record of the deletion**, meaning this number with the times, is kept so that
  a deleted account stays deleted even after we restore a backup. [PRÜFEN: period, at
  least as long as [BACKUP-FRIST]]
- **Database backups** contain your account until they are overwritten after
  [BACKUP-FRIST]. [PRÜFEN: J73 plans a nightly encrypted dump in a private
  location; decide location and retention]
- **Server and sign-in logs** are deleted by the provider after
  [PROTOKOLL-FRIST]. [PRÜFEN: retention on the booked Supabase plan]
- **Support emails** are deleted once the request is settled, unless we are
  required to keep them. [PRÜFEN: concrete period]

## 13. Minimum age

FACT is meant for people aged 16 and over. Only people who are at least 16 may
create an account. If we learn that an account belongs to someone younger, we
delete it.

## 14. Transfers outside the EU

Supabase, Inc. and Sentry are based in the USA. Where
data reaches the USA, we rely on the European Commission's adequacy decision
for the EU-U.S. Data Privacy Framework if the provider is certified, and
otherwise on the Commission's standard contractual clauses. [PRÜFEN:
certification per provider and the basis in each contract]

## 15. Your rights

You have the right of access (Art. 15 GDPR), rectification (Art. 16), erasure
(Art. 17), restriction of processing (Art. 18) and data portability (Art. 20).
Where we rely on legitimate interests, you can object to the processing on
grounds relating to your particular situation (Art. 21). Write to
support@fact-guide.com, ideally from the address of your account.

You can also lodge a complaint with a data protection supervisory authority,
for example the one responsible for us: [AUFSICHTSBEHÖRDE]. [PRÜFEN: depends on
Janek's place of residence; in Bavaria the Bayerisches Landesamt für
Datenschutzaufsicht]

There is no automated decision-making within the meaning of Art. 22 GDPR.

## 16. Changes

If the app changes so that different data is processed, we will update this
policy. The current version is always available at [LINK PRIVACY].
