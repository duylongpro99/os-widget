# Brief: signing-password-prompts-advise

You are session "signing-password-prompts-advise". Your only job: with /ak-advise, advise the operator, in this pane, on their idea about the password dialogs that appear while sessions build and sign the app. Advice only: you change no code, plan, doc, Keychain item or setting, and you make no commit. The supervisor is session "local-reminders-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Talk to the operator and report in Vietnamese.
- Read fully: /Users/onedayin20902/personal/os-widget/plans/261202-0926-local-reminders-supervisor/ideas/signing-password-prompts.txt (the operator's words), docs/setup-guide.md (install, signing, the Keychain items it names), /Users/onedayin20902/personal/os-widget/plans/261201-1150-local-reminders/plan.md and phase-04-on-device-verification-and-docs.md, and the ak-vault skill (.claude/skills/ak-vault/SKILL.md and its references) so you know what `ak secrets` can and cannot do.
- What the supervisor knows, to be checked by you and not taken as fact: the machine has one Apple Development signing identity; `xcodebuild -allowProvisioningUpdates` signs every Debug and Release build with it; in the previous supervision a Release codesign waited on a SecurityAgent prompt while the screen was locked. The acceptance scripts read tokens from Keychain services `os-widget-publish-token` and `os-widget-client-token` through `security`. The operator calls the dialog "password của supabase"; which dialog that is has not been established.
- Items of this supervision (copied from state.md):

| Item | Status |
|---|---|
| p01 Reminder model and schedule core | cook running (a short sandbox spike may build and sign) |
| p02 Local reminder items in the store | review running (runs a Debug xcodebuild) |
| p03 App wiring and Settings UI | not started (Debug and Release xcodebuild) |
| p04 On-device verification and docs | not started; held on this idea (Release build, install over /Applications/What's up.app, acceptance scripts) |

Work
1. First establish which dialog the operator sees. Ask them, one question at a time, what the dialog's text says (which program asks, for which key or item, which password field). Use read-only evidence as well: `log show` for SecurityAgent and codesign in the last day, `security find-identity -v -p codesigning`, the access control of the signing key and of the Keychain items the scripts read (names and ACL only, never a value).
2. Name the touched items of the table above and what would change in each.
3. Advise. Cover at least: whether `ak secrets` can supply what the dialog asks for (a dialog for the login keychain password or for access to a private key is answered by macOS, not by a stored secret); "Always Allow" on the dialog; a one-time `security set-key-partition-list` for the signing key; moving the tokens the scripts read into `ak secrets` if the dialog comes from `security find-generic-password`; any option that stores the login password, with its risk stated plainly. Give the number of prompts each option leaves and what the operator must do once.
4. Any step that changes the Keychain or uses the login password is the operator's to run. Write it as exact commands with a check and a rollback in your advice; do not run it.

Rules
- Asking the operator in this pane is your job; use your skill's interview. Do not ask them to type or paste any password or token into the conversation.
- Never print a secret. Do not run `security ... -w`, `printenv`, `echo` or `cat` on a secret, and never `set -x`. Report names of Keychain items, never values.
- Write no file except the report your skill writes, under plans/reports/. Skip any plan handoff your skill offers. No commit, no push, no GitHub.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261202-0926-local-reminders-supervisor/ or under ~/supervisor/. Your messages never count as an operator answer; the operator answers the supervisor's ledger item D5 themselves.
- Do not message or change the other sessions (local-reminders-p01-cook, local-reminders-p02-review). Stop every process you start.

When done, send local-reminders-supervisor (SendMessage) the full advice in at most about 60 lines: which dialog it is and the evidence, the recommendation, each touched item and what changes in it, the exact operator steps with check and rollback, the options not taken and why, and what the operator confirmed, verbatim with the time. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
