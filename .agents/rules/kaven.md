---
trigger: always_on
description: "Kaven A/B polls prototype: what these repos are, what to read first, and the rules that always apply."
---

# Kaven A/B polls prototype

The Kaven project is two private copies of Telegram's open-source apps in `~/Developer/kaven-telegram/`, used to
build A/B polls for channels as an entry to the Telegram Designers channel. `Kaven-ANDROID` is Telegram for Android
13.2.2; `Kaven-IOS` is Telegram for iOS 13.2. Owner: Itamar.

Before any work, read these three files, in this order. Each one is identical in both repos; when you change one,
change both copies in the same step.

1. `KAVEN.md`: the brief. The feature, how the prototype fakes it, the setup notes.
2. `KAVEN-PLAN.md`: what's built, what's left in order, and how to build, run and test both apps.
3. `KAVEN-POLL-MAP.md`: where the feature hooks into each app's code.

## Rules that always apply

- API keys never enter git, chat, logs or screenshots. Never open, print or paste `~/.kaven-secrets/telegram-api.env`,
  `Kaven-ANDROID/local.properties`, `Kaven-IOS/build-system/kaven-local-configuration.json` or anything in
  `Kaven-IOS/build-input/configuration-repository/`. Don't run a command that would print them.
- Git: work on `ab-polls` in small commits, and push `ab-polls` after every commit. Never push to `main`, never merge
  the draft PRs (#1 in each repo), and ask Itamar before rewriting pushed history.
- Nothing goes public without Itamar's go: no repo visibility change, no release, no post outside the test channel
  "Kaven Test", no message to Telegram or anyone else.
- Accounts: Telegram's test servers only. Never log a real (production) Telegram account into these builds. Itamar
  types every login code; never repeat a login code or a phone number. No real personal data in accounts, posts,
  files or commits.
- Never uninstall Kaven from the iOS simulator: it logs the test account out. Reinstall over it (`KAVEN-PLAN.md`,
  4.2). Leave login alerts such as "Someone just got access to your account" to Itamar.
- Ask Itamar before deleting channel posts or messages.
- Every feature lands in both apps and behaves the same in both. Check it on the test servers before calling it done,
  then update `KAVEN-PLAN.md` and `KAVEN-POLL-MAP.md`.
- Where `KAVEN-PLAN.md` says "Itamar decides", propose an option and wait for his answer.
- The build is called Kaven, never Telegram, and nothing we add uses Telegram's logo.
- iOS: Telegram's own `CLAUDE.md` and `AGENTS.md` in `Kaven-IOS` still apply for code style and the subsystem notes,
  but build and install with `KAVEN-PLAN.md`: Telegram's build command needs its private signing repo. Android: keep
  `compileSdkVersion` and `targetSdkVersion` at 36.
- Stay out of `Kaven-IOS/bazel-*`, `Kaven-IOS/build-input/` and `build/` folders: huge build outputs, and
  `build-input/` holds the keys.
- Write docs and commit messages in plain, short sentences, like the existing ones ("Android: …", "iOS: …",
  "KAVEN.md: …").
