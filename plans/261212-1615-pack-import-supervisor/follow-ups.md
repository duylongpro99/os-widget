# Follow-ups

- export: command pack → .xlsx/.json in the import format, to edit and re-import existing items (operator, 2026-12-12, D7 "A")
- web import page: former phase 7 moves to the web-app plan 261202-1503 as a follow-up (operator, 2026-12-12, D5)
- web-app plan: phase-03 (line 49) still says POST /vocab/words "as today"; drop that line when the web-app plan runs, the route is retired by pack import (from pack-import-replan, 2026-12-12)
- flaky swift test VocabTests.audioThatDoesNotStartInTimeIsSpoken failed once under load (8 s, speech.spoken empty), passes alone and in accept; debug if it recurs (from pack-import-p05-review, 2026-12-12)
- widget sizes have no committed render test (views live in the extension target); checked on device in live acceptance (from pack-import-p05-review, 2026-12-12)
- worker: a chunked import body without Content-Length is read in full before the 5 MB check (publish token only); streaming with per-chunk counting would fix it and lower CPU (from pack-import-p03-review, 2026-12-12)
