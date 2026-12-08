# Research: free-tier MT providers + English dictionary source for the vocab pipeline

Date: 2026-12-02. Scope: Azure AI Translator F0, Google Cloud Translation, DeepL API Free, Free Dictionary API, and alternatives. This is read-only research, and none of it is legal advice.

## Recommendations (ranked)

1. **Use Azure F0 as the primary provider for the full word payload and for glosses.** It has the largest free quota (2M chars/month). It is the only provider with word alignment, and its alignment covers en->vi. It also has a bilingual Dictionary Lookup that returns POS-tagged Vietnamese candidates for en->vi, which we verified live via the `/languages` API. Every response carries an `X-metered-usage` header, which gives an authoritative per-request count for the 95% counter.
2. **Build the gloss from both Azure Dictionary Lookup and alignment, rather than from alignment alone.** Microsoft labels alignment as "experimental", and it is empty for "canned" high-frequency sentences. The recommended flow:
   1. Call `dictionary/lookup` on the bare word. This costs about 5-10 chars, and it returns candidates with `posTag` and `confidence`.
   2. Translate the example sentence with `includeAlignment=true`.
   3. Pick the dictionary candidate that matches the POS and appears in, or overlaps, the aligned Vietnamese span.
   4. If nothing matches, use the raw aligned span. If there is no alignment, use the top candidate whose POS matches.

   This is cheaper and more robust than a "word + POS" free-text fallback.
3. **Use Google Cloud Translation Basic v2 as the secondary provider, for bulk definitions and examples only.** It gives 500k chars/month, but as a $10 monthly credit on a billing account, so overage is billed. A hard cap is mandatory: set a quota override on "Characters sent to general model per project per day" to about 15,000. The pipeline's own 95% counter is not enough, because a counter bug or a retry storm would bill.
4. **Leave DeepL API Free out of this pipeline**, even though the `context` parameter is technically ideal (context chars are not billed). There are three blockers:
   - The terms forbid using DeepL "to create a similar product… including… bilingual/multilingual dictionaries" (§8.1.1 f), and a pre-translated vocabulary dataset falls squarely into that category.
   - On the free plan, DeepL "reserves the right to perpetually store any Content or Processed Content" (§3.3.2).
   - VI launched as "next-gen models only" (DeepL's LLM), which conflicts with the no-LLM rule.
5. **Replace Free Dictionary API with Open English WordNet (CC BY 4.0) if the dataset will be sold.** Free Dictionary data is Wiktionary under CC BY-SA. A Vietnamese translation of it is an "Adapted Material" that must itself be released under BY-SA, so buyers could redistribute it. OEWN 2025 has POS, definitions, examples, and IPA, needs attribution only, and can be loaded offline by the existing Rust CLI. For extra example sentences, Tatoeba (CC BY 2.0 FR) has human-translated en-vi pairs.
6. **Keep one account per vendor.** Both Google (§3.3(d)(iii)) and the Microsoft AUP forbid multiplying accounts or projects to avoid fees or get around limits. Rotating across *different* vendors is fine.

Capacity: Azure 2M plus Google 500k, at 95%, is about 2.37M chars/month. At about 500 chars per word, that is roughly 4,700 words/month for one target language, and each added target language divides that figure.

## Comparison table

| Dimension | Azure Translator F0 | Google Translation v2 (Basic) | DeepL API Free |
|---|---|---|---|
| Endpoint | `POST https://api.cognitive.microsofttranslator.com/translate?api-version=3.0&from=en&to=vi` [1] | `POST https://translation.googleapis.com/language/translate/v2` [8] | `POST https://api-free.deepl.com/v2/translate` [13][14] |
| Auth | `Ocp-Apim-Subscription-Key: <key>`; `Ocp-Apim-Subscription-Region` is optional for a Global resource [3] | `X-goog-api-key: <key>` header (or `key=` query) [10][8] | `Authorization: DeepL-Auth-Key <key>`; legacy query/body auth returns 403 on Free since Nov 2025 [13][17] |
| Batch limits | 1,000 elements, 50,000 chars/request (summed over targets) [2] | 128 strings (`q`), 100K bytes/request, 5K code points recommended [8][9] | 128 KiB total request; no per-item max stated [13][15] |
| Body / response | `[{"Text":"..."}]` -> `[{translations:[{text,to,alignment:{proj}}]}]` [1] | `{q:[...],target,source,format:"text"}` -> `{data:{translations:[{translatedText}]}}` [8] | `{text:[...],target_lang,source_lang,context}` -> `{translations:[{detected_source_language,text,billed_characters?}]}` [13] |
| Free quota | 2M chars/month, plus a 2M/hour sliding window [4][2] | 500,000 chars/month as a $10 credit, shared by v2 and v3 [7] | 500,000 chars/month [16] (plan naming is in flux, see Unresolved) |
| Char counting | Every Unicode code point in the input, including spaces, tabs, and markup; surrogate pairs count 2; each target language counts separately; Dictionary Lookup is billed [5] | Every character sent, including whitespace and untranslated markup; an empty query bills 1 [7] | Source text in code points; `context` and tags are not billed [13][15][16] |
| At the limit | `403001` "exceeded its free quota"; `429000-429002` for rate limits [6] | 403 "Daily Limit Exceeded" / "User Rate Limit Exceeded" only when you have set a quota; otherwise you are **billed** [9] | 456 "Quota exceeded" (do not retry); 429 means back off [13][16] |
| Can it charge silently? | No. F0 stops; moving to S1 is a manual tier change. One F0 per subscription [4][11] | **Yes.** Usage above the credit is billed at $20/M unless you set a quota cap [7][9] | Free plan has no overage per the plan design [UNVERIFIED in current docs] |
| Rate limits | F0: about 33,300 chars/min (2M/h ÷ 60); no concurrency limit [2] | 6M chars/min/project by default [9] | "At least 600 chars/min" guaranteed; above that, 429 [17] |
| en->vi | Yes [12] | Yes [8] | VI listed [18]; launched "Pro v2… next-gen models only" (LLM) [19][20]; Free availability [UNVERIFIED] |
| Context-aware gloss | `includeAlignment` (en->any except zh-Hant/yue/sr-Cyrl, so **en->vi is OK**); Dictionary Lookup/Examples en->vi with `posTag` [1][12][21] | None (no alignment, no dictionary) | `context` param, not billed [13] |
| Store / resell output | Microsoft has no ownership claim found; text is not persisted ("no trace") [22]. AUP bars "data extraction" and circumventing API limits [23] | Google claims no ownership and does not train on your content; you may not resell the *API*, and attribution "Google Translate" is required when showing translations [24][25][26] | Bilingual dictionaries are forbidden (§8.1.1 f); free plan output may be stored perpetually (§3.3.2); no personal data on Free (§8.3.11) [17] |
| Recommended role | Primary provider; gloss source | Secondary; definitions and examples only | Exclude |

## 1. Provider details

### Azure AI Translator (F0)

- **Translate.** Send a JSON array of `{Text}` objects. Responses come back in input order. The `X-metered-usage` response header reports billed chars ("Hello" en->fr = `5`) [1]. Limits are 1,000 elements and 50,000 chars per request, multiplied by the number of `to` targets [2].
- **Auth.** For a Global resource, send the key in `Ocp-Apim-Subscription-Key`. The region header is "optional when using a global translator resource". For a regional or multi-service resource, the region header is required [3]. Microsoft recommends choosing Global [11].
- **Free tier.** F0 gives "2 million characters… free per month" [4] and is limited to 2M chars/hour on a sliding window [2]. "Only one free tier resource is available per subscription" and it "doesn't expire" [11]. At the cap, the API returns `403001` [6]. There is no auto-upgrade, because the tier is a resource setting.
- **Counting.** The FAQ counts text for Translate and Dictionary Lookup, plus both text and translation for Dictionary Examples. It counts whitespace and markup, counts repeats every time, and does not count the JSON keys. Detect and BreakSentence are free [5].
- **Alignment.** Format: `proj: "srcStart:srcEnd-tgtStart:tgtEnd ..."`. Indices are inclusive and a word may map to non-contiguous spans. Limitations: it is experimental, it is not available with `textType=html`, it is missing for canned sentences, and it is missing when you use notranslate or dynamic-dictionary markup. English to any language except Chinese Traditional, Cantonese (Traditional), and Serbian Cyrillic is supported, so en->vi qualifies [1].
- **Dictionary Lookup.** `POST /dictionary/lookup?api-version=3.0&from=en&to=vi`. It accepts at most 10 elements of 100 chars each, and 1,000 chars per request [2]. It returns `translations[]` with `displayTarget`, `posTag` (NOUN/VERB/ADJ…), `confidence`, and `backTranslations` [21]. A live check of `GET /languages?scope=dictionary` showed `vi` among English's 49 dictionary targets [12]. **Dictionary Examples** (`/dictionary/examples`, body `[{Text, Translation}]`) returns usage sentences for a pair. It is limited to 10 items and 2,000 chars, and it bills both fields [2][5].

### Google Cloud Translation

- **v2 Basic** is `POST .../language/translate/v2` with fields `q` (at most 128 strings), `target`, `source`, and `format` (default `html`; **send `format:"text"`** so that `&` and `<` are not treated as markup) [8]. Pass the API key in the `X-goog-api-key` header [10]. Use v2 rather than v3, because the v3 docs centre on OAuth/service accounts, which would require signing an RS256 JWT in wasm [UNVERIFIED whether v3 accepts API keys].
- **Free tier.** "First 500,000 characters per month: Free (applied as $10 credit every month)". The credit is shared "collectively" between Basic and Advanced and does not roll over [7]. Using the API requires a billing-enabled project [27].
- **Counting.** "Charged for all characters… even untranslated… includes whitespace", HTML tags count, and an empty query is billed as 1 char [7]. No per-response billed count is returned, so count code points locally.
- **Limits and errors.** The default daily character quota is **unlimited**. You can lower it in the console, and a request over the quota returns 403 "Daily Limit Exceeded" (daily quotas reset at midnight Pacific) [9]. The general model allows 6M chars/min [9]. Basic requests are capped at 100K bytes, and a larger request returns 400 [9].
- **No LLM concern** for the default `nmt` model. Translation LLM and adaptive translation are separate opt-ins [8][9].

### DeepL API Free

- **Endpoint and auth.** Use `https://api-free.deepl.com` with `Authorization: DeepL-Auth-Key <key>`. Free keys end in `:fx` [13][14]. The request size limit is 128 KiB [15].
- **`context`.** It is "additional context that can influence a translation but is not translated itself", and "characters included in the `context` parameter will not be counted toward billing" [13]. Translating `"run"` with `context` set to the example sentence would give a context-aware gloss in which only the word itself is billed. Technically this is the best gloss mechanism, but see the terms below.
- **Quota.** 500k/month [16]. HTTP 456 means the quota is exhausted. Do not retry 456, and retry 429/5xx with backoff [13]. `show_billed_characters=true` returns an authoritative count [13].
- **LLM concern.** `model_type` defaults to `latency_optimized`. "As of December 2025, all source and target languages are supported by next-gen models" [28]. VI was introduced as "next-gen models only" [19], and DeepL markets next-gen as an LLM [20]. There is no API flag that guarantees a non-LLM model.

## 2. Gloss strategy evidence (summary)

- **Azure alignment** works for en->vi [1]. It is the only provider that has it.
- **Azure Dictionary Lookup** works for en->vi, with POS and confidence [12][21]. Microsoft notes that the POS tags come from the English side and can be wrong [21].
- **Google** has no equivalent.
- **DeepL `context`** would be equivalent, but it is excluded on terms grounds (§3).

## 3. Commercial use / data terms

- **Microsoft.** Text translation "doesn't persist customer data" [22]. The Product Terms AUP bars use "to replicate product functionality; to scrape or use other data extraction methods to extract data from the Online Service… to attempt to circumvent the limitations Microsoft sets on the use of any APIs" [23]. Translating your own content and storing the output is normal use. Bulk Dictionary Lookup to compile a bilingual dictionary is the grey zone, so keep it to one lookup per headword in your own word list. I found no attribution requirement [UNVERIFIED absence].
- **Google.** "Google does not claim any ownership in any of the content… you transmit", and Google does not use that content to train. "You are not permitted to resell the Cloud Translation API service. You can still integrate Cloud Translation API into applications of independent value" [24]. The Service Terms §25 require the attribution guidelines [26]. When you "display translation results from Google Translate directly to users, you must make it clear… they are viewing automatic translations from Google Translate", and the app description must say so [25]. The Cloud ToS §3.3(d)(iii) bars "creating multiple… Projects… to avoid incurring Fees… or to circumvent… quotas" [29]. **Consequence: any Google-translated field shown in the app needs a "Translated by Google" attribution.** That is a reason to route glosses to Azure and track the provider per field.
- **DeepL.** The terms cover API Free/"Developer". §8.1.1 f bars use "to create a similar product, service or API whose primary purpose is to provide services based on machine learning, including… translations, bilingual/multilingual dictionaries". §3.3.2 says the free API "reserves the right to perpetually store any Content or Processed Content". §8.3.11 bars personal data on Free [17]. Commercial use is not banned outright, but this product type is.

## 4. English source data

- **Free Dictionary API.**
  - The code is GPL-3.0, the repo was last pushed 2023-11-27, and it has 108 open issues [30].
  - A live response for `run` returned `license: CC BY-SA 3.0`, Wiktionary `sourceUrls`, IPA text (`/ɹʊn/`), and audio files licensed BY-SA 4.0 per file [31].
  - The response headers were `x-ratelimit-limit: 450` and `cache-control: max-age=14400`, served from the Cloudflare cache. No documented rate limit or window exists [UNVERIFIED].
  - It is a single-maintainer, effectively unmaintained free service with no SLA.
- **Wiktionary license.** Text is dual-licensed under CC BY-SA 4.0 and GFDL, and reusers "have to follow CC-BY-SA / the GFDL" [32]. Under CC BY-SA 4.0, a translation is "Adapted Material" (§1(a)). Sharing it requires a BY-SA-compatible license (§3(b)), and you may not impose additional terms or DRM that restrict recipients (§2(a)(5)(C)) [33]. Selling is allowed, but you cannot stop buyers from redistributing the BY-SA portions, and attribution with a link is required.
- **Open English WordNet.**
  - Licensed CC BY 4.0, with attribution to both Princeton WordNet and the OEWN team [34].
  - Latest release `2025-edition` (2025-12-31), and the repo is active (pushed 2026-11) [34].
  - The data has POS, definitions, and examples, plus IPA: `run: n: pronunciation: ɹʌn` in `src/yaml/entries-r.yaml` [34].
  - Trade-offs: glosses are terse and academic, senses are very fine-grained, some synsets have no examples, and there is no audio. Rank senses and take the top 3.
- **Tatoeba.** Sentences are CC BY 2.0 FR, partly CC0 [35]. It has human en-vi sentence pairs that could reduce MT spend for examples. Coverage per headword is uneven [UNVERIFIED for vi volume].
- **Princeton WordNet 3.x.** Permissive BSD-style license, but frozen since 2011. Prefer OEWN, which inherits from it [34].

## 5. workers-rs / wasm gotchas

- **Plain `worker::Fetch` plus `serde` is enough.** All three providers use API-key headers. Avoid Google v3 and OAuth, which need JWT signing.
- **Workers Free plan limits: 50 subrequests per invocation and 10 ms CPU per Cron run.** Waiting on fetch is not counted [36]. Batch about 10-20 words per Azure call. Response JSON parsing counts as CPU, so keep each response to tens of KB.
- **Azure alignment indices are character offsets, not UTF-8 byte offsets** [1]. The unit (UTF-16 vs code point) is unstated [UNVERIFIED]. It is identical for English and NFC Vietnamese (all BMP characters). Map indices with `char_indices()`, never by slicing bytes, and add a test for a future non-BMP language.
- **Counter.** Prefer the `X-metered-usage` header (Azure) and `billed_characters` (DeepL) over local counts. For Google, count `s.chars()` over every `q`, plus 1 for any empty string.
- **Error mapping.** On 403001, 456, or a Google 403 whose message contains "Daily Limit", mark the provider exhausted for the period. On 429, back off and resume on the next Cron tick. Do not retry within the same invocation (CPU and subrequest budget).

## Sources

1. https://learn.microsoft.com/en-us/azure/ai-services/translator/text-translation/reference/v3/translate
2. https://learn.microsoft.com/en-us/azure/ai-services/translator/service-limits
3. https://learn.microsoft.com/en-us/azure/ai-services/translator/text-translation/reference/authentication
4. https://azure.microsoft.com/en-us/pricing/details/translator/
5. https://learn.microsoft.com/en-us/azure/ai-services/translator/translator-faq
6. https://learn.microsoft.com/en-us/azure/ai-services/translator/text-translation/reference/status-response-codes
7. https://cloud.google.com/translate/pricing
8. https://cloud.google.com/translate/docs/reference/rest/v2/translate
9. https://cloud.google.com/translate/quotas
10. https://cloud.google.com/docs/authentication/api-keys-use
11. https://learn.microsoft.com/en-us/azure/ai-services/translator/create-translator-resource
12. https://api.cognitive.microsofttranslator.com/languages?api-version=3.0&scope=translation,dictionary (live, keyless)
13. https://developers.deepl.com/api-reference/translate
14. https://developers.deepl.com/docs/getting-started/quickstart
15. https://developers.deepl.com/docs/resources/usage-limits
16. https://developers.deepl.com/docs/best-practices/estimating-character-usage ; https://support.deepl.com/hc/en-us/articles/360021200939-DeepL-API-Free (403 to fetch; content via search snippet)
17. https://www.deepl.com/en/pro-license (§1.13, §3.3, §4, §8.1.1, §8.3.11)
18. https://developers.deepl.com/docs/getting-started/supported-languages
19. https://github.com/DeepL/api-docs/blob/main/docs/resources/roadmap-and-release-notes.mdx (Q2 2025, Nov 2025, Jan 2026 entries)
20. https://www.deepl.com/en/blog/next-gen-language-model
21. https://learn.microsoft.com/en-us/azure/ai-services/translator/text-translation/reference/v3/dictionary-lookup
22. https://learn.microsoft.com/en-us/azure/ai-foundry/responsible-ai/translator/data-privacy-security
23. https://www.microsoft.com/licensing/terms/en-US/product/ForOnlineServices/all (Acceptable Use Policy)
24. https://cloud.google.com/translate/data-usage
25. https://cloud.google.com/translate/attribution
26. https://cloud.google.com/terms/service-terms (§25 Cloud Translation API)
27. https://cloud.google.com/translate/docs/setup
28. https://github.com/DeepL/api-docs/blob/main/docs/translate/understanding-model-types.mdx
29. https://cloud.google.com/terms (§3.3, §5.1)
30. https://github.com/meetDeveloper/freeDictionaryAPI
31. https://api.dictionaryapi.dev/api/v2/entries/en/run (live response, 2026-12-02)
32. https://en.wiktionary.org/wiki/Wiktionary:Copyrights
33. https://creativecommons.org/licenses/by-sa/4.0/legalcode.en
34. https://github.com/globalwordnet/english-wordnet (README, LICENSE.md, src/yaml/entries-r.yaml)
35. https://tatoeba.org/en/downloads
36. https://developers.cloudflare.com/workers/platform/limits/

## Unresolved questions

1. **DeepL plan naming.** The terms define "DeepL API Developer" as the free-of-charge API. A support snippet mentions "Developer: 1,000,000 characters in total", but the docs still say "Free plan: 500k/month". What does a new signup get today? This only matters if DeepL is reconsidered.
2. **Azure alignment index unit.** UTF-16 or code point? It is harmless for vi, so test it before adding a non-BMP language.
3. **Google v3 with API keys.** Not checked, and not needed if v2 is used.
4. **Is the dataset sold, or only shown inside a paid app?** Under CC BY-SA both count as sharing, but the answer changes how hard the OEWN migration push should be. This is a product/legal call for the owner.
5. **Free Dictionary API rate-limit window.** The header shows 450, but the window is undocumented. This becomes moot if the pipeline moves to OEWN.
