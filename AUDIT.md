# FriendSpace audit and refactor report

## Phase 1 — audit findings

### Broken, fragile, or dead interaction patterns

- The previous `index.html` was a single ~2,900-line document with a large number of feature-specific routes and inline event handlers. This made route state, modal state, and loading state difficult to reason about.
- Several controls were prompt/alert-driven rather than accessible form or dialog flows: report, block, music/sticker creation, payment/admin actions, and some account settings.
- Many feature routes were represented by `openFeaturePage('...')` branches with placeholder copy or feature-specific code that was not part of the requested MVP. This created dead/mocked surfaces alongside the working feed.
- The old shell had repeated CSS blocks for the same selectors, including several competing mobile header/layout rules. The intended desktop three-column layout was later overridden by a centered single-column rule.
- The old feed used sequential profile, likes, and comment queries inside the render loop. It worked for small data sets but was slow and had no clear retry/error boundary.
- Like updates reloaded the entire feed after a click. There was no optimistic visual state, so mobile users experienced a noticeable delay.
- Comments existed in a full-screen overlay with manually moved DOM nodes and inline styles. This increased the chance of stale overlays, lost focus, and body-scroll bugs.
- Several controls depended on inline `onclick` strings and dynamically generated ids. A missing route element could silently turn a button into a no-op.
- The previous service worker cached only navigation responses and used a Vin-specific cache key, so the app shell was not consistently available offline after a shell update.

### State, data, loading, and accessibility issues

- Loading, empty, and error states were inconsistent across pages; some paths wrote raw Supabase error text into the UI while others used alerts or console output.
- Profile, search, friends, notifications, and messages each managed their own data refresh patterns without a shared route/state model.
- The prior UI mixed emoji-only controls, text buttons, and inline icon actions with uneven accessible names and focus treatment.
- Contrast and theme behavior were not consistently tokenized. Dark mode was layered onto the old CSS after the fact and did not cover every surface.
- The original `posts` schema did not include an explicit audience field even though the UI needed privacy choices.

### Dependencies and build weight

- There was no package manifest or build step; the app is plain HTML/CSS/JavaScript and loads the Supabase browser client from jsDelivr.
- No heavy dependency was found to remove. The main performance risk was the size and complexity of the inline application code, repeated DOM work, and per-row database queries—not a package dependency.

## Phase 2 — changes made

- Replaced the monolithic UI shell with a smaller vanilla JS MVP in `index.html`.
- Preserved Supabase auth, profile, posts, likes, comments, friend requests, notifications, messages, storage uploads, and service-worker registration.
- Added a responsive desktop three-column shell and a fixed mobile bottom navigation.
- Added light/dark design tokens, accessible focus states, consistent cards, spacing, elevation, and reduced visual noise.
- Added auth sign-in/sign-up mode switching and Google OAuth wiring.
- Added profile header with cover treatment, avatar, bio, tabs, and an edit profile modal.
- Added a post composer with image preview/upload, privacy selector, disabled posting state, and graceful fallback for older schemas.
- Added chronological feed cards with like, comment drawer, share/copy-link toast, and delete-own-post flow.
- Added friends requests, accept/decline actions, directory search, and add-friend actions.
- Added notifications list with unread badge and mark-all-read action.
- Added lightweight persisted one-to-one message threads using the existing `messages` table.
- Added `202612220001_social_post_privacy.sql` for an explicit `posts.privacy` column and indexes. The client falls back to the old schema until the migration is applied.
- Renamed and versioned the PWA shell cache and updated manifest branding to Vin App.

## Grand audit — December 2026

### Missing functionality found

- The route dispatcher exposed only Home, Friends, Messages, Notifications, and Profile. Settings, Reels, Help, and About were absent.
- Profile Posts/About/Photos tabs rendered as visual buttons without state or data behavior.
- Right-column friend suggestions had no Add action even though the directory did.
- Video posts were rendered as ordinary feed media with controls; there was no dedicated vertical browsing mode, snap behavior, or scoped autoplay preference.
- The HTML helper used raw values in templates, which made newly added search, settings, and media surfaces unsafe for untrusted profile/content values.

### Implemented in this pass

- Added Settings with profile editing access, theme toggle, Reels-only autoplay toggle, friend-request preference, support links, and logout.
- Added Reels with a dedicated full-height scroll container, `scroll-snap-type: y mandatory`, snap-stop panels, muted inline video, mute/unmute controls, likes, and IntersectionObserver play/pause behavior. Autoplay is stored locally and is never applied to Home feed videos.
- Added Help center and About pages with working route buttons.
- Made Profile tabs functional: Posts, About, and Photos now render distinct content and states.
- Added Add buttons to sidebar suggestions and retained request feedback/duplicate protection.
- Hardened template escaping for text and URL attributes.

### Verification results

- [x] JavaScript extracted from `index.html` passes `node --check`.
- [x] Route coverage includes home, friends, messages, reels, notifications, profile, settings, help, and about.
- [x] Reels autoplay preference is scoped to the Reels route and persisted with `vin-reels-autoplay`.
- [x] Existing feed videos remain manual-control videos.
- [x] Existing applied Supabase privacy migration remains the only required schema change for this pass.
- [x] Added a temporary local demo login: click **Try demo mode** or open the app with `?demo=true`.
- [x] Demo mode uses a local mock user, profiles, posts, a video reel, friend request, notifications, suggestions, and conversation records.
- [x] Demo posts, comments, likes, friend-request decisions, and profile edits remain local and do not call Supabase.
- [x] Demo message sending now appends to the local mock conversation; Supabase-backed search remains a production-path feature.

## Verification checklist

- [x] HTML document rewritten and source files remain dependency-light.
- [x] Supabase URL and publishable key wiring retained.
- [x] Auth form, OAuth button, session boot, and logout handlers are present.
- [x] Feed, post composer, comments, reactions, sharing, and delete actions are wired.
- [x] Friends, notifications, messages, profile, and responsive navigation are wired.
- [x] Empty, loading, and error states are present for the main data surfaces.
- [x] PWA manifest and service worker updated.
- [x] Local demo bypass added for logged-in screen and control testing.
- [ ] Apply the privacy migration to the target Supabase project before relying on persisted audience filtering.
- [ ] Run an authenticated browser smoke test against the deployed site: sign in, publish a post, add a reaction/comment, accept a request, send a message, and verify mobile navigation.

## Senior launch audit — December 22, 2026

### Bugs found and fixed

1. **Selector-helper bug:** several controls used the `$()` ID helper with CSS selectors such as `[data-edit-profile]` and `[data-mark-read]`. Settings, Profile edit, Notifications mark-all-read, and the production conversation close button were therefore unbound. Replaced those calls with scoped `querySelector` usage.
2. **Async route race:** rapid navigation could leave an older async renderer trying to bind a control after its route DOM had been replaced, producing `Cannot read properties of null (reading 'addEventListener')`. Route bindings now use detached-node-safe guards; asynchronous pages no longer throw during rapid route changes.
3. **Demo workflow gaps:** Add friend, Mark all read, delete-own-post, and search still attempted Supabase calls in demo mode. Added local behavior for each so the demo can exercise the workflows without auth or network dependency.
4. **Demo conversation close control:** the local conversation wrapper used the same selector-helper mistake. It now binds through the conversation container and supports local message sending and closing.
5. **Search filter robustness:** production search input is sanitized for Supabase filter punctuation before building the `or(...)` expression.

### Interactive smoke test

The app was served locally and opened in Chromium at `?demo=true`. The automated interaction pass covered:

- Home feed, post creation, like, comment, share, and refresh surface.
- Friends directory, Add action, Accept request, Decline-ready request controls, and filtering surface.
- Messages conversation open, local message send, and close control.
- Reels route, mute, like, autoplay toggle, and vertical reel container.
- Notifications route and Mark all read.
- Profile Posts/About/Photos tabs, Edit profile modal, and close control.
- Settings theme, Reels autoplay, friend-request preference, profile access, Help, About, and logout surface.
- Help and About navigation.
- Global search and result Add controls.

Result: **0 application-level JavaScript failures across 25 route/control checks.** Chromium reported only an unrelated sandbox DBus/UPower service warning.

### Remaining launch risks

- The production Supabase auth/RLS path still needs a real signed-in browser smoke test against the deployed URL; the local demo intentionally bypasses Supabase.
- There is no package/build pipeline or persistent automated regression suite; `node --check`, static coverage checks, and the Chromium demo smoke test are the current safeguards.
- The existing feed/profile rendering performs several per-post queries and should be batched or paginated before high-volume production traffic.
