//! Body of a `vocab` envelope: one word with its meanings, and optionally their
//! translations into other languages.

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

use crate::parse::{EnvelopeError, https_url, not_blank, path_error};

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct VocabBody {
    pub word: String,
    pub ipa: String,
    /// Part of speech, for example `noun`.
    pub pos: String,
    /// Pronunciation audio; must be HTTPS.
    #[serde(default)]
    pub audio_url: Option<String>,
    /// At least one meaning.
    pub meanings: Vec<Meaning>,
    #[serde(default)]
    pub context: Option<String>,
    #[serde(default)]
    pub synonyms: Vec<String>,
    #[serde(default)]
    pub antonyms: Vec<String>,
    /// Translations keyed by language code, such as `vi`. Left out of the JSON
    /// when empty, so a body without translations keeps its exact shape.
    #[serde(default, skip_serializing_if = "BTreeMap::is_empty")]
    pub translations: BTreeMap<String, VocabTranslation>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Meaning {
    pub definition: String,
    #[serde(default)]
    pub examples: Vec<String>,
}

/// The word's meanings in one other language.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct VocabTranslation {
    /// Short meaning of the word in its context; one line.
    pub gloss: String,
    /// One per source meaning, in the same order, each with as many examples
    /// as its source meaning.
    pub meanings: Vec<TranslatedMeaning>,
    /// The service that translated it, such as `azure`, `google` or `deepl`.
    /// Google's terms require a notice wherever its output is shown.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub provider: Option<String>,
}

/// A source meaning translated: same shape as [`Meaning`].
pub type TranslatedMeaning = Meaning;

/// Decodes and validates a standalone `vocab` body, as sent to `POST /vocab/words`
/// or built by the ingest command. Fields are named relative to the body, such as
/// `ipa` or `meanings[1].definition`.
pub fn parse_vocab(value: &serde_json::Value) -> Result<VocabBody, EnvelopeError> {
    let body: VocabBody = serde_path_to_error::deserialize(value).map_err(|e| path_error("", e))?;
    check_vocab(&body, "")?;
    Ok(body)
}

/// Rules of a `vocab` body that the types cannot express. `prefix` is put before
/// every field name, so `envelope::parse` passes `body.`.
pub fn check_vocab(body: &VocabBody, prefix: &str) -> Result<(), EnvelopeError> {
    let field = |name: &str| format!("{prefix}{name}");
    not_blank(&field("word"), &body.word)?;
    // The word becomes the card title, which is one line.
    if body.word.contains(['\n', '\r']) {
        return Err(EnvelopeError::new(field("word"), "must be a single line"));
    }
    not_blank(&field("ipa"), &body.ipa)?;
    not_blank(&field("pos"), &body.pos)?;
    if let Some(url) = &body.audio_url {
        https_url(&field("audio_url"), url)?;
    }
    if body.meanings.is_empty() {
        return Err(EnvelopeError::new(
            field("meanings"),
            "must have at least one meaning",
        ));
    }
    for (i, m) in body.meanings.iter().enumerate() {
        not_blank(&field(&format!("meanings[{i}].definition")), &m.definition)?;
    }
    for (lang, t) in &body.translations {
        let at = |name: &str| field(&format!("translations.{lang}{name}"));
        if !is_language_code(lang) {
            return Err(EnvelopeError::new(
                at(""),
                "must be keyed by a 2 or 3 letter lower-case language code",
            ));
        }
        not_blank(&at(".gloss"), &t.gloss)?;
        if t.gloss.contains(['\n', '\r']) {
            return Err(EnvelopeError::new(at(".gloss"), "must be a single line"));
        }
        if t.meanings.len() != body.meanings.len() {
            return Err(EnvelopeError::new(
                at(".meanings"),
                format!(
                    "must have {} meanings, one per source meaning",
                    body.meanings.len()
                ),
            ));
        }
        for (i, (tm, source)) in t.meanings.iter().zip(&body.meanings).enumerate() {
            not_blank(&at(&format!(".meanings[{i}].definition")), &tm.definition)?;
            if tm.examples.len() != source.examples.len() {
                return Err(EnvelopeError::new(
                    at(&format!(".meanings[{i}].examples")),
                    format!(
                        "must have {} examples, like its source meaning",
                        source.examples.len()
                    ),
                ));
            }
        }
    }
    Ok(())
}

/// Same rule as the database's `^[a-z]{2,3}$`.
fn is_language_code(code: &str) -> bool {
    (2..=3).contains(&code.len()) && code.bytes().all(|b| b.is_ascii_lowercase())
}
