//! Behaviour of the standalone `vocab` body validation, for bodies stored outside an envelope.

use envelope::{EnvelopeError, Kind, VocabBody, check_vocab, parse_vocab};
use serde_json::{Value, json};

fn body() -> Value {
    json!({
        "word": "serendipity",
        "ipa": "/ˌser.ənˈdɪp.ə.ti/",
        "pos": "noun",
        "audio_url": "https://example.com/serendipity.mp3",
        "meanings": [
            { "definition": "the luck of finding good things by chance", "examples": ["a happy serendipity"] },
            { "definition": "an instance of such luck" }
        ],
        "context": "Their meeting was pure serendipity.",
        "synonyms": ["chance", "fluke"],
        "antonyms": ["misfortune"]
    })
}

fn err(v: &Value) -> EnvelopeError {
    parse_vocab(v).expect_err("body should be rejected")
}

#[test]
fn complete_body_is_accepted() {
    let b = parse_vocab(&body()).unwrap();
    assert_eq!(b.word, "serendipity");
    assert_eq!(b.kind, Kind::Word);
    assert_eq!(b.pos.as_deref(), Some("noun"));
    assert_eq!(b.meanings.len(), 2);
    assert_eq!(b.meanings[1].examples, Vec::<String>::new());
    assert_eq!(b.synonyms, ["chance", "fluke"]);
}

#[test]
fn optional_fields_may_be_omitted() {
    let v = json!({
        "word": "lucid", "ipa": "/ˈluː.sɪd/", "pos": "adjective",
        "meanings": [{ "definition": "clear" }]
    });
    let b = parse_vocab(&v).unwrap();
    assert_eq!(b.audio_url, None);
    assert_eq!(b.context, None);
}

#[test]
fn word_without_ipa_names_the_field() {
    let mut v = body();
    v.as_object_mut().unwrap().remove("ipa");
    let e = err(&v);
    assert_eq!(e.field, "ipa");
    assert_eq!(e.message, "is required for a word");
}

#[test]
fn empty_meanings_are_rejected() {
    let mut v = body();
    v["meanings"] = json!([]);
    assert_eq!(err(&v).field, "meanings");
}

#[test]
fn blank_definition_names_its_meaning() {
    let mut v = body();
    v["meanings"][1]["definition"] = json!("");
    assert_eq!(err(&v).field, "meanings[1].definition");
}

#[test]
fn missing_definition_is_a_decoding_error_on_the_meaning() {
    let mut v = body();
    v["meanings"][1]
        .as_object_mut()
        .unwrap()
        .remove("definition");
    assert_eq!(err(&v).field, "meanings[1]");
}

#[test]
fn plain_http_audio_is_rejected() {
    let mut v = body();
    v["audio_url"] = json!("http://example.com/a.mp3");
    let e = err(&v);
    assert_eq!(e.field, "audio_url");
    assert_eq!(e.message, "must start with https://");
}

#[test]
fn blank_word_is_rejected() {
    let mut v = body();
    v["word"] = json!("  ");
    assert_eq!(err(&v).field, "word");
}

#[test]
fn check_vocab_prefixes_the_field() {
    let mut b: VocabBody = serde_json::from_value(body()).unwrap();
    b.meanings[0].definition = String::new();
    let e = check_vocab(&b, "body.").unwrap_err();
    assert_eq!(e.field, "body.meanings[0].definition");
}

#[test]
fn whitespace_ipa_is_rejected() {
    let mut v = body();
    v["ipa"] = json!(" \t");
    let e = err(&v);
    assert_eq!(e.field, "ipa");
    assert_eq!(e.message, "must not be empty");
}

#[test]
fn empty_pos_is_rejected() {
    let mut v = body();
    v["pos"] = json!("");
    assert_eq!(err(&v).field, "pos");
}

#[test]
fn multi_line_word_is_rejected() {
    let mut v = body();
    v["word"] = json!("seren\ndipity");
    let e = err(&v);
    assert_eq!(e.field, "word");
    assert_eq!(e.message, "must be a single line");
}

#[test]
fn envelope_with_empty_ipa_names_the_body_field() {
    let v = json!({
        "v": 1, "kind": "vocab", "source": "vocab-cron", "title": "serendipity", "summary": "(n.)",
        "body": { "word": "serendipity", "ipa": "", "pos": "noun", "meanings": [{ "definition": "luck" }] }
    });
    let e = envelope::parse(&serde_json::to_vec(&v).unwrap()).unwrap_err();
    assert_eq!(e.field, "body.ipa");
}

// Translations --------------------------------------------------------------

/// `v` as the decoder writes it back: a meaning without examples gets `[]`.
fn normalized(mut v: Value) -> Value {
    v["meanings"][1]["examples"] = json!([]);
    if v.get("translations").is_some() {
        v["translations"]["vi"]["meanings"][1]["examples"] = json!([]);
    }
    v
}

fn with_vi() -> Value {
    let mut v = body();
    v["translations"] = json!({
        "vi": {
            "gloss": "sự tình cờ may mắn",
            "meanings": [
                { "definition": "sự may mắn tìm thấy điều tốt một cách tình cờ", "examples": ["một sự tình cờ may mắn"] },
                { "definition": "một lần may mắn như thế" }
            ],
            "provider": "azure"
        }
    });
    v
}

#[test]
fn body_without_translations_serializes_exactly_as_before() {
    let b = parse_vocab(&body()).unwrap();
    assert!(b.translations.is_empty());
    let out = serde_json::to_value(&b).unwrap();
    assert!(out.get("translations").is_none(), "{out}");
    assert_eq!(out, normalized(body()));
}

#[test]
fn valid_translation_round_trips() {
    let b = parse_vocab(&with_vi()).unwrap();
    let vi = &b.translations["vi"];
    assert_eq!(vi.gloss, "sự tình cờ may mắn");
    assert_eq!(vi.provider.as_deref(), Some("azure"));
    assert_eq!(vi.meanings[1].examples, Vec::<String>::new());
    assert_eq!(serde_json::to_value(&b).unwrap(), normalized(with_vi()));
}

#[test]
fn translation_without_provider_has_no_provider_key() {
    let mut v = with_vi();
    v["translations"]["vi"]
        .as_object_mut()
        .unwrap()
        .remove("provider");
    let out = serde_json::to_value(parse_vocab(&v).unwrap()).unwrap();
    assert!(out["translations"]["vi"].get("provider").is_none(), "{out}");
}

#[test]
fn unknown_keys_inside_a_translation_are_dropped() {
    let mut v = with_vi();
    v["translations"]["vi"]["reviewer"] = json!("someone");
    v["translations"]["vi"]["meanings"][0]["note"] = json!(1);
    let out = serde_json::to_value(parse_vocab(&v).unwrap()).unwrap();
    assert_eq!(out, normalized(with_vi()));
}

#[test]
fn translation_key_must_be_a_language_code() {
    for key in ["VI", "v", "viet", "v1", ""] {
        let mut v = with_vi();
        let vi = v["translations"]["vi"].take();
        v["translations"] = json!({ key: vi });
        let e = err(&v);
        assert_eq!(e.field, format!("translations.{key}"));
    }
}

#[test]
fn three_letter_language_code_is_accepted() {
    let mut v = with_vi();
    let vi = v["translations"]["vi"].take();
    v["translations"] = json!({ "fil": vi });
    assert!(parse_vocab(&v).unwrap().translations.contains_key("fil"));
}

#[test]
fn blank_gloss_is_rejected() {
    let mut v = with_vi();
    v["translations"]["vi"]["gloss"] = json!("  ");
    assert_eq!(err(&v).field, "translations.vi.gloss");
}

#[test]
fn multi_line_gloss_is_rejected() {
    let mut v = with_vi();
    v["translations"]["vi"]["gloss"] = json!("một\nhai");
    let e = err(&v);
    assert_eq!(e.field, "translations.vi.gloss");
    assert_eq!(e.message, "must be a single line");
}

#[test]
fn translated_meanings_must_match_the_source_count() {
    let mut v = with_vi();
    v["translations"]["vi"]["meanings"]
        .as_array_mut()
        .unwrap()
        .pop();
    assert_eq!(err(&v).field, "translations.vi.meanings");
}

#[test]
fn blank_translated_definition_names_its_meaning() {
    let mut v = with_vi();
    v["translations"]["vi"]["meanings"][1]["definition"] = json!("");
    assert_eq!(err(&v).field, "translations.vi.meanings[1].definition");
}

#[test]
fn translated_examples_must_match_the_source_meaning() {
    let mut v = with_vi();
    v["translations"]["vi"]["meanings"][1]["examples"] = json!(["thừa"]);
    assert_eq!(err(&v).field, "translations.vi.meanings[1].examples");
}

#[test]
fn envelope_translation_errors_name_the_body_field() {
    let mut b = with_vi();
    b["translations"]["vi"]["meanings"][1]["examples"] = json!(["thừa"]);
    let v = json!({
        "v": 1, "kind": "vocab", "source": "vocab-cron", "title": "serendipity", "summary": "(n.)",
        "body": b
    });
    let e = envelope::parse(&serde_json::to_vec(&v).unwrap()).unwrap_err();
    assert_eq!(e.field, "body.translations.vi.meanings[1].examples");
}

// Item kinds ----------------------------------------------------------------

fn idiom() -> Value {
    json!({
        "word": "break the ice",
        "kind": "idiom",
        "meanings": [
            { "definition": "to make people feel more relaxed", "examples": ["A game will break the ice."] }
        ],
        "context": "He told a joke to break the ice."
    })
}

#[test]
fn idiom_without_ipa_or_pos_is_accepted() {
    let b = parse_vocab(&idiom()).unwrap();
    assert_eq!(b.kind, Kind::Idiom);
    assert_eq!(b.ipa, None);
    assert_eq!(b.pos, None);
}

#[test]
fn null_ipa_and_pos_are_absent() {
    let mut v = idiom();
    v["ipa"] = Value::Null;
    v["pos"] = Value::Null;
    let b = parse_vocab(&v).unwrap();
    assert_eq!((b.ipa, b.pos), (None, None));
}

#[test]
fn every_kind_decodes_from_its_lower_case_name() {
    for (name, kind) in [
        ("word", Kind::Word),
        ("phrase", Kind::Phrase),
        ("idiom", Kind::Idiom),
        ("collocation", Kind::Collocation),
    ] {
        let mut v = body();
        v["kind"] = json!(name);
        assert_eq!(parse_vocab(&v).unwrap().kind, kind);
    }
}

#[test]
fn phrase_may_give_a_part_of_speech() {
    let v = json!({
        "word": "give up", "kind": "phrase", "pos": "verb",
        "meanings": [{ "definition": "to stop trying" }]
    });
    let b = parse_vocab(&v).unwrap();
    assert_eq!(b.pos.as_deref(), Some("verb"));
    assert_eq!(b.ipa, None);
}

#[test]
fn word_without_pos_names_the_field() {
    let mut v = body();
    v.as_object_mut().unwrap().remove("pos");
    let e = err(&v);
    assert_eq!(e.field, "pos");
    assert_eq!(e.message, "is required for a word");
}

#[test]
fn word_with_null_ipa_is_rejected() {
    let mut v = body();
    v["ipa"] = Value::Null;
    assert_eq!(err(&v).field, "ipa");
}

#[test]
fn explicit_word_kind_still_requires_ipa() {
    let mut v = body();
    v["kind"] = json!("word");
    v.as_object_mut().unwrap().remove("ipa");
    assert_eq!(err(&v).field, "ipa");
}

#[test]
fn blank_ipa_on_an_idiom_is_rejected() {
    let mut v = idiom();
    v["ipa"] = json!("  ");
    let e = err(&v);
    assert_eq!(e.field, "ipa");
    assert_eq!(e.message, "must not be empty");
}

#[test]
fn unknown_kind_is_rejected_on_its_field() {
    let mut v = body();
    v["kind"] = json!("proverb");
    assert_eq!(err(&v).field, "kind");
}

#[test]
fn idiom_serializes_its_kind_and_leaves_out_ipa_and_pos() {
    let out = serde_json::to_value(parse_vocab(&idiom()).unwrap()).unwrap();
    assert_eq!(out["kind"], "idiom");
    assert!(out.get("ipa").is_none(), "{out}");
    assert!(out.get("pos").is_none(), "{out}");
}

#[test]
fn a_word_is_written_without_a_kind_key() {
    let mut v = body();
    v["kind"] = json!("word");
    let out = serde_json::to_value(parse_vocab(&v).unwrap()).unwrap();
    assert!(out.get("kind").is_none(), "{out}");
}

/// A `pack_words.entry` as the retired dictionary import stored it: written
/// before items had a kind, with every optional key present.
const STORED_ENTRY: &str = r#"{"word":"serendipity","ipa":"/ˌsɛ.ɹən.ˈdɪ.pɪ.ti/","pos":"noun","audio_url":"https://api.dictionaryapi.dev/media/pronunciations/en/serendipity-us.mp3","meanings":[{"definition":"An unsought, unintended, and/or unexpected, but fortunate, discovery and/or learning experience that happens by accident.","examples":["Finding that book was pure serendipity."]},{"definition":"A combination of events which have come together by chance to make a surprisingly good or wonderful outcome.","examples":[]}],"context":null,"synonyms":["chance","fluke"],"antonyms":[]}"#;

#[test]
fn stored_entry_without_kind_serializes_byte_identically() {
    let b: VocabBody = serde_json::from_str(STORED_ENTRY).unwrap();
    assert_eq!(b.kind, Kind::Word);
    check_vocab(&b, "").unwrap();
    assert_eq!(serde_json::to_string(&b).unwrap(), STORED_ENTRY);
}

#[test]
fn envelope_with_an_idiom_body_is_accepted() {
    let v = json!({
        "v": 1, "kind": "vocab", "source": "vocab-cron", "title": "break the ice", "summary": "(idiom)",
        "body": idiom()
    });
    let e = envelope::parse(&serde_json::to_vec(&v).unwrap()).unwrap();
    assert_eq!(serde_json::to_value(&e).unwrap()["body"]["kind"], "idiom");
}

#[test]
fn envelope_word_without_pos_names_the_body_field() {
    let mut b = body();
    b.as_object_mut().unwrap().remove("pos");
    let v = json!({
        "v": 1, "kind": "vocab", "source": "vocab-cron", "title": "serendipity", "summary": "(n.)",
        "body": b
    });
    let e = envelope::parse(&serde_json::to_vec(&v).unwrap()).unwrap_err();
    assert_eq!(e.field, "body.pos");
}
