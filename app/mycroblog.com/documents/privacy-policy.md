This policy describes how the mycroblog project ("we") handles personal information on mycroblog.com (<https://mycroblog.com/>, the "Service"). We handle personal information in accordance with Japan's Act on the Protection of Personal Information (the "APPI") and other applicable laws. The Service runs on [my](https://github.com/mycroblog/my), server software for decentralized social networks.

# 1. Who is responsible

- Business operator handling personal information: the mycroblog project (an association without legal personality). We give our address and the name of the responsible person without delay on request.
- Contact for privacy questions: [hello@mycroblog.dev](mailto:hello@mycroblog.dev)

# 2. Whom this covers

This policy covers people with an account here, people who read pages here without an account, and people on other servers whose posts and profiles reach this server.

The mycroblog mobile apps have [their own privacy policy](https://mobile.mycroblog.dev/privacy).

# 3. What we keep, why, and for how long

"Until your account is erased" means: deleting your account hides it at once and erases it 7 days later. A deactivated account stays hidden, can be reactivated for 30 days, and is then deleted the same way.

| Data | Why | How long |
| --- | --- | --- |
| Email addresses | Signing in, confirming the address, resetting the password, and the email you choose to get | Until your account is erased |
| Password hash, two-factor secret (encrypted) and recovery codes (hashed), passkeys | Signing you in | Until your account is erased |
| Language, time zone, default post settings, notification settings and notification filters, and other preferences | Running the service the way you asked | Until your account is erased |
| Registration record: the invite you used, the reason you gave if we asked for one, and any decision on it | Deciding who joins | Until your account is erased |
| IP address at registration | Preventing abuse | 180 days from registration |
| IP address and browser name (User-Agent) at each sign-in | Security and preventing abuse | 180 days from the sign-in |
| Sessions and app access (stored as hashes) | Keeping you signed in | 30 days after they expire. A session lasts 30 days |
| IP address, and for password-reset requests the email address, in rate limit counters | Protecting the service | Removed automatically, within twice the window of the limit |
| Profile: display name, bio, extra fields, avatar, header, aliases, featured hashtags, and earlier versions of them | Showing your profile, which is public | Until your account is erased |
| Posts, their earlier versions, and attached media | Publishing what you write | Until you delete them, your automatic deletion policy deletes them, or your account is erased. Uploads attached to nothing go after 24 hours |
| Favourites, reactions, boosts, bookmarks, pins, poll votes, follows, followed hashtags, blocks, mutes, lists, keyword filters, private notes on accounts | Running the features you use | Until you undo them, or your account is erased |
| Notifications and what you have read, the notification requests you accepted or dismissed | Telling you what happened, and holding back the notifications you chose to filter | Until your account is erased or the post they are about is removed |
| Web Push subscription: your browser's push address and keys | Sending you push notifications | Until you turn it off, the push service ends it, or your account is erased |
| Records that an email bounced or was reported as spam | Not sending mail that is unwanted or cannot arrive | Until your account is erased. Our email provider, Amazon SES, also keeps the address on a list of addresses not to send to, until we remove it |
| Data export archives and data imports | Giving you your data, and bringing it in | 7 days |
| Reports: the comment, the posts and rules named, and moderators' notes | Moderation | 365 days from the last resolution, or as long as an action refers to them. Open reports stay |
| Actions against accounts, and appeals | Moderation, and handling repeat abuse | 365 days from the end of the action. An action with no end stays until it is lifted |
| Posts that a report or an action points to | Evidence for moderation | Hidden when deleted, and removed with that record |
| Audit log of staff actions, which can name accounts | Accountability of staff | 730 days |
| Sign-up blocks: an email domain, a hashed email address, or an IP range | Preventing repeat abuse | While in effect, and 30 days after the lift or expiry |
| Events: title, description, date, places, organizers, and cancellation | Showing events to the people who may see them | Kept. The title, description, and places you wrote are removed when your account is erased |
| Invitations to events, your answers to them and to their candidate dates, and their approval | Showing who comes and who can come on which date, and showing the address and link to the approved | 90 days after the event ended or was cancelled, longer while a report about the event is kept |
| Your posts on the board of an event | Telling its organizers and the people going what the event needs | Until you delete them, or 90 days after the event ended or was cancelled, longer while a report about the event is kept. They are never sent to other servers |
| Copies of activities sent to and received from other servers | Delivering, retrying, and rejecting duplicates | 30 days. The first delivery of a post stays until 30 days after the post or its author is deleted |
| Posts and profiles of people on other servers | Showing them here | Posts: 90 days from publication when nothing here refers to them, 7 days when only a relay brought them, and no limit otherwise. Profiles: until their server deletes the account. Then erased after 7 days |
| Copies of media from other servers | Showing it | 1 day |
| Server logs: request paths, which can contain a username or a post ID. Our server software writes no IP address in them | Running and debugging the service | 30 days |
| Error reports, with personal details removed by pattern | Fixing faults | The latest report of each kind of error stays until a newer one replaces it. Hourly counts: 90 days. Copies in the server logs: 30 days |
| Email you send to our contact address | Answering you | As long as we need it to answer you and to keep a record of the matter |
| Backups | Restoring the service after a failure | For the database, the 6-hour restore history that our database provider keeps. Data you erased stays in that history until the 6 hours pass. We keep no backup of media |

We can stop erasure for one account when a court order or a legal request requires it. The records of that account then stay until the hold is released.

After erasure we keep the account's address and username so that nobody can reuse them, the record that its posts were deleted, its moderation records until their period ends, the record of events in the life of the account (such as its creation and suspension), invites and roles it took part in, moves it made, and events without the titles, descriptions, and places you wrote, with their invitations and answers until their period ends.

# 4. Purposes of use

We use personal information for the following purposes and for no other. The table in section 3 gives the purpose of each kind of data.

- Providing your account and the features you use, including publishing and delivering posts, notifications, and email
- Security, preventing abuse, moderation, auditing, and running, debugging, and restoring the service
- Storing and showing what people on other servers publish
- Meeting legal obligations and answering enquiries

You need an email address to create an account here. Except as described in sections 5 and 6, we do not provide personal information to third parties without your consent, unless the law allows or requires it.

We do not ask for sensitive information, such as your health, beliefs, or criminal record. If you write such information in a post, remember that it reaches other people and servers as described in section 5.

# 5. What other people and other servers receive

**This server is part of a federated network.** Other servers run by other people, in other countries, receive your data as part of how the service works, and their own policies apply to it. We cannot make them delete it.

| What | Who receives it |
| --- | --- |
| Your profile, including your avatar, header, and aliases | Anyone, on the web and through other servers |
| `public` and `unlisted` posts | Anyone with the link. The servers of your followers and of the people you mention. `public` posts can also go to relays we join, and through them to other servers |
| `local` posts | People signed in to this server, and your followers on other servers |
| `private` posts | Your followers and the people you mention, on any server |
| `direct` posts | The people you mention, on any server. They are not end-to-end encrypted: we can technically read them |
| Follows, blocks, boosts, favourites, reactions, poll votes, quotes | The other person's server. Boosts also go to your followers' servers |
| That your account moved, was deactivated, suspended, or deleted | Your followers' servers and, except for a move, other servers we know |
| A report you chose to forward | The reported account's server receives your comment and the posts named. It does not receive your name, IP address, or email address, so do not put those in the comment |

When you edit or delete a post or delete your account, we tell those servers. Most honour it, but we cannot guarantee it, and copies, including ones made by others, can remain.

Other people here see what you publish. Staff with the right permission can reveal your email address and your registration and sign-in IP addresses, and each reveal is recorded in the audit log. Staff can also see email addresses of pending registrations.

Search engines and AI services: this server asks search engines not to index it, and AI services not to use its content, either for training or for AI search, assistants, and agents. It does so through robots.txt, HTTP headers, and page metadata. These are requests, and not every crawler follows them. You can change whether your own profile appears in search in your profile settings.

Apps you authorize can read and do what the permissions you granted allow. Their own policies apply. You can revoke them in your settings.

# 6. Service providers

We use the following providers to run the Service. Each handles personal information under its terms of service and data processing terms.

| Service | Purpose | Data | Country and data location | Their policy |
| --- | --- | --- | --- | --- |
| Amazon Web Services (AWS) | Running the server, storing media, managing secrets and encryption keys, and keeping logs and monitoring data | Everything in section 3 passes through the server. AWS stores the media, the server logs, and monitoring data, which can include the names of other servers we contact | Group based in the USA. Data stored in Singapore | <https://aws.amazon.com/privacy/> |
| Amazon CloudFront (AWS) | Relaying every request to mycroblog.com, and delivering and caching media | Your IP address, and every request and response. We do not keep access logs there | Group based in the USA. Processed at locations around the world | <https://aws.amazon.com/privacy/> |
| Amazon SES (AWS) | Sending email, and telling us about bounces and spam reports | Your address, and the subject and text of each email. Notification email carries the same text as the notification | Group based in the USA. Sent from Singapore | <https://aws.amazon.com/privacy/> |
| Neon (part of Databricks) | The database | Everything in section 3 that the database holds, which is all of it except media and logs | Company in the USA. Data stored in Singapore | <https://www.databricks.com/legal/privacynotice> |
| Cloudflare Turnstile (Cloudflare, Inc.) | Stopping automated sign-ins, sign-ups, and password-reset requests | IP address, browser and device information, cookies, and interactions with the widget. Your browser sends these directly to Cloudflare, from the sign-in, sign-up, and password-reset request pages only. Our server sends Cloudflare only the token to check | Company in the USA. Processed at locations around the world | <https://www.cloudflare.com/turnstile-privacy-policy/> |
| Cloudflare Email Routing (Cloudflare, Inc.) | Receiving the email you send to our contact address and forwarding it to our members' mailboxes | Your email address, and the subject and text of your email | Company in the USA. Processed at locations around the world | <https://www.cloudflare.com/privacypolicy/> |

If you turn on push notifications, your browser's maker or its push service delivers them. The content is encrypted for your browser, but the service sees your browser's push address and when messages are sent.

# 7. Transfers abroad

**Service providers (section 6).** The providers in section 6 belong to groups based in the USA. The main data is stored in Singapore, and some of it is processed at locations around the world. We provide the data on the basis that, through their contracts (terms of service and data processing terms), these providers have established systems to take, on a continuing basis, measures equivalent to those the APPI requires. On request, we tell you without delay about each country's system for protecting personal information and the measures the provider takes.

**Delivery to other servers (section 5).** Delivery to other servers sends your data to the countries where those servers are. We do not choose or know those countries in advance, and we cannot limit delivery by country. This delivery takes place on your instruction, when you post, follow, react, and so on.

# 8. Cookies and storage in your browser

We use no advertising or analytics cookies. Our pages use these strictly to work:

| Name | Purpose | Lasts |
| --- | --- | --- |
| `__Host-my_session` | Keeps you signed in to the sign-in pages | Up to 30 days |
| `__Host-my_rt` | Keeps the app signed in | Up to 30 days |
| `__Host-my_csrf` | Protects forms against forged requests | Until you close your browser |
| `__Host-my_2fa` | Carries a sign-in to the two-factor step | 5 minutes |

The app also stores data in your browser only: display settings, recently used emoji and hashtags, the draft of a post (for the tab), and the newest posts of your home timeline for offline reading, without followers-only and direct posts. The drafts and the timeline are removed when you sign out.

Cloudflare Turnstile may set its own cookies on the sign-in, sign-up, and password-reset request pages.

# 9. How we protect it

- Passwords are stored as Argon2id hashes. Session and access tokens are stored as hashes.
- Two-factor secrets and the keys that sign your activities are encrypted, and the encryption key is kept outside the database, in AWS Secrets Manager.
- Traffic between your browser and the Service uses HTTPS.
- The storage for media is not open to the public. Media is delivered only through the Service.
- Only the operators, and the automation they use to deploy the Service, have administrative access.

If a breach occurs, we notify the people affected and, where the law requires it, report it to the authorities, such as the Personal Information Protection Commission of Japan.

# 10. Your rights

You can ask us to tell you the purposes for which we use your personal information, to disclose it (including the records of providing it to third parties), to correct, add to, or delete it, to stop using or erase it, and to stop providing it to third parties. If the law of the place where you live gives you further rights, you can exercise those too.

- **See and take your data:** your settings offer a data export (your profile, your posts, your keyword filters, your private notes on accounts, and your moderation records) and CSV files of follows, followed hashtags, blocks, mutes, muted domains, and bookmarks. For everything else, including your email and IP addresses, write to us.
- **Correct it:** edit your profile and account settings, or write to us.
- **Delete it:** delete your account in your settings, or deactivate it first. This is what section 3 and section 5 describe.
- **Move:** you can move your followers to an account on another server.
- **Limit it:** choose your notifications in your settings. Every notification email has an unsubscribe link. You can also object to or ask us to restrict a use of your data by writing to us.
- **Reports about you:** we do not reveal who reported you.

Write to [hello@mycroblog.dev](mailto:hello@mycroblog.dev). After confirming that you are the person concerned, we answer without delay, in principle within one month. We charge no fee. If you are not satisfied with our answer, you can consult the [Personal Information Protection Commission of Japan](https://www.ppc.go.jp/en/) or the data protection authority where you live.

We keep some records even when you ask us to delete them, where we need them for moderation or the law requires them (section 3).

# 11. Children

The Service is for people aged 16 or over. We do not ask for a birth date or check age. If we learn that an account belongs to someone under 16, we delete it.

# 12. Automated decisions

We make no decisions about you by automated means alone that have legal or similarly significant effects. These are automatic: a sign-up that matches a sign-up block is refused, an action that Cloudflare Turnstile judges to come from a bot is refused on the sign-in, sign-up, and password-reset request pages, and too many requests in a short time are limited. Staff decide the rest.

# 13. Changes

We change this policy when what we do changes, and the page shows the date of the last revision. We announce changes on the Service, and tell you about important changes that affect your rights in advance, by email and an announcement. If we close the Service, we tell you in advance by email and an announcement, with a deadline for taking your data.
