//! Vocabulary: the scheduled handler asks the database to send the next word to
//! every user who is due.
//!
//! All word-picking logic lives in the `vocab_tick` SQL function; this module only
//! calls it and logs one short line per tick.

use serde::Deserialize;
use serde_json::Value;
use worker::Env;

use crate::supabase;

#[derive(Debug, Deserialize)]
struct TickResult {
    status: String,
    sent: u64,
    exhausted_today: u64,
    not_due: u64,
}

/// The one log line of a tick, from the database's answer: the status and the
/// counts of users sent a word, done for the day and not due. It never carries
/// a word or a user.
fn tick_log_line(result: &Value) -> String {
    match serde_json::from_value::<TickResult>(result.clone()) {
        Ok(tick) => format!(
            "vocab.tick status={} sent={} exhausted_today={} not_due={}",
            sanitize(&tick.status),
            tick.sent,
            tick.exhausted_today,
            tick.not_due
        ),
        Err(_) => "vocab.tick status=unknown".to_owned(),
    }
}

/// Keeps a status to plain identifier characters so a log line stays one token.
fn sanitize(status: &str) -> String {
    status
        .chars()
        .map(|c| {
            if c.is_ascii_alphanumeric() || c == '_' {
                c
            } else {
                '?'
            }
        })
        .take(32)
        .collect()
}

/// One cron run: a single call to `vocab_tick`. Failures are logged, never raised.
pub async fn tick(env: &Env) {
    match supabase::rpc::<Value>(env, "vocab_tick", "{}".to_owned()).await {
        Ok(result) => worker::console_log!("{}", tick_log_line(&result)),
        Err(e) => worker::console_error!("vocab.tick failed: {e}"),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn tick_line_has_the_status_and_never_the_word() {
        let sent =
            json!({ "status": "sent", "word": "serendipity", "item_id": "x", "warnings": [] });
        assert_eq!(tick_log_line(&sent), "vocab.tick status=sent");
        for status in ["not_due", "empty", "exhausted", "disabled", "duplicate"] {
            let line = tick_log_line(&json!({ "status": status, "warnings": [] }));
            assert_eq!(line, format!("vocab.tick status={status}"));
        }
    }

    #[test]
    fn tick_line_survives_an_unexpected_answer() {
        assert_eq!(tick_log_line(&json!(null)), "vocab.tick status=unknown");
        assert_eq!(
            tick_log_line(&json!({ "x": 1 })),
            "vocab.tick status=unknown"
        );
        assert_eq!(
            tick_log_line(&json!({ "status": "a b\nc" })),
            "vocab.tick status=a?b?c"
        );
    }
}
