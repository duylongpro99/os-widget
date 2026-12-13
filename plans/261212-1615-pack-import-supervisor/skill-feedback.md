# Skill feedback

- setup re-run after the supervisor's own D4 commit kept the old verified head; the first accept then failed on that commit. The skill could say: pass `--also <sha>` for the supervisor's own authorised commit, or let setup move the verified head when the operator authorised the commit.
- A worker pane's prompt line can show Claude Code's grey prompt suggestion; I mistook one for an operator instruction typed in the pane (corrected in state.md). monitoring-loop.md step 4 could warn that text after `❯` in `pane read` may be a suggestion, not typed input.
- Several Decisions/sessions times were written ahead of the clock before I switched to `date`; the skill could say to always stamp times from `date` in the same command that writes them.
- A zsh `for x in "a b"; set -- $x` dispatch loop did not split words and sent nothing (agent_not_found). Briefs/dispatch examples should stay one explicit command per pane.
- The test-run guard hook refused `cargo -j 4`; preflight did not report the limit. Preflight could print the hook's allowed -j so Config "Test limits" is right from Start.
