# AI Rebuild Plan (PureRead, iPhone and iPad)

**Goal:** rebuild Ask, Explain, Summarize and document search in one go, so that answers are reliable, point to the right page, and say clearly when something can't be done.

**Replaces:** the technical parts of `Documents/On_Device_AI_PDF_Reader_Implementation_Spec.md`. The look of the reader and the Ask panel stays as designed in `UI_REDESIGN_PLAN.md`.

**Not touched:** the library database, annotations, iCloud backup, purchases.

---

## 1. What is wrong today

Measured on a Mac (macOS 27) with the app's own AI code and Apple's real on-device model, using a 24-page technical document. iPhone speed is not measured yet.

| # | Problem | Evidence | Where |
|---|---|---|---|
| 1 | Chat stops working. One session is kept, and history and excerpts are sent again with each question. | 3 answers, then 7 failures in a row | `LiveFoundationModelsService.answer` |
| 2 | Document summary fails on dense pages. | 8 pages need about 5,700 tokens; the limit is 4,096 | `SummarizeUseCase` |
| 3 | Page links list every page searched, not the pages used. | From the code | `LiveFoundationModelsService.answer` |
| 4 | A question asked before indexing ends is sent with no document text. | From the code | `ChatUseCase`, `DocumentIndexService` |
| 5 | Scans have no usable text. In two of the sample PDFs the only text is a website watermark, which would be treated as the book. | `think.pdf`, `humayun.pdf` | `DocumentProcessor` |
| 6 | "By meaning" is mostly word matching. | Right passage in the top 6 for 8 of 12 questions | `RetrievalService` |
| 7 | "Too long", "unsupported language" and "refused" all show "Something went wrong". | From the code | `AIErrorMapper` |
| 8 | Nothing appears until the whole answer is ready. | In a test summary, the first words were ready after 1.4 s, the rest after 5.9 s | `AskViewModel` |

---

## 2. What people will get

| Feature | After the rebuild |
|---|---|
| **Explain** | Select text, tap Explain. The answer appears as it is written. |
| **Ask** | Any number of questions. Page links show only pages the answer used. If the document doesn't say, it says so. |
| **Summarize** | Choose this page, this chapter or the whole document. Shows progress, can be stopped, and is saved so it opens at once next time. |
| **Search** | One search, no toggle: exact matches first, then "Related pages". Works on every device, with or without Apple Intelligence. |
| **Scans** | Text is recognized on the device while you read, starting at the current page. Search, Ask and Summarize then work on scans. |
| **Long documents** | An optional Apple cloud model, built but switched off until Apple approves the app (section 6). |

### Limits that stay

- **Bangla, Hindi and Arabic:** Apple's model doesn't support them, so Ask says so by name. Text recognition does read Hindi and Arabic, so search can work in those scans. It doesn't read Bangla.
- **Devices:** Ask needs iOS 26 and an iPhone 15 Pro or later, or an iPad with an M1, an A17 Pro or newer. Other devices still get search and text recognition.
- **Whole books:** a 1,078-page book would take roughly 25 minutes to summarize on the device. Above about 40 dense pages, the app offers chapters, plus a quick overview made from the contents list and opening pages, labeled as such.

---

## 3. New structure

```
Ask panel · Search · Explain menu
        |
AnswerService · SummaryService · ExplainService
        |                    |
  DocumentText          LanguageModelClient
  (text, scans,         (on device / Apple cloud / fake for tests)
   ranking)                  |
        |               TokenBudget
   AI files on disk
```

| Part | Job | Replaces |
|---|---|---|
| `LanguageModelClient` | The only code that talks to Apple's model. New session for every request. Streams text. | `FoundationModelsServiceProtocol`, `LiveFoundationModelsService` |
| `TokenBudget` | Measures text before sending and trims it to fit. Uses Apple's token counter on iOS 26.4 and later, and a cautious estimate before that. Never assumes 4,096. | Fixed limits of 6,000 characters |
| `DocumentText` | Reads pages, removes repeated watermarks and headers, detects scans, recognizes text, reports progress, resumes later. | `DocumentProcessor`, `DocumentIndexService`, `PDFTextExtractor` |
| `PassageRanker` | Ranks passages, giving rare words more weight and ignoring words like "what" and "the". | `RetrievalService` |
| `AnswerService` | Finds passages, asks the model, checks page numbers. | `ChatUseCase`, `ContextBuilder` |
| `SummaryService` | Splits by token budget, summarizes parts, combines, saves. | `SummarizeUseCase` |
| `ExplainService` | Explains a selection or page. | `ExplainUseCase` |
| `AIError` | One clear message and one next step for each problem. | `AIErrorMapper`, which matches words in error text |

### Decisions

- **AI data gets its own files, outside the library database.** It can always be rebuilt, and changing the library's data model could put people's documents and markup at risk. Files are left out of device backups and deleted with the document. The old index rows are cleared once.
- **Page numbers are checked by code.** The model picks from the passages it was given, and anything else is dropped.
- **Follow-up questions** use the last two exchanges, shortened, and the previous question also helps find passages.
- **No text embeddings.** Apple's found the right passage for 3 to 4 of 12 questions, against 8 for keyword ranking. Having the model suggest search terms didn't help either (7 of 12). This was one small test, so the new test set can reopen the question.
- **No outside AI company.** It would add running costs and send documents off the device.
- **Ask stays free**, as it is now.

---

## 4. Build order

All of it is delivered together. The order only makes sure each part is tested before the next one uses it.

1. **Tests first:** fake model, generated test PDFs (text, scan, watermarked scan, empty, 300 pages) and the question set.
2. **Model layer:** `LanguageModelClient`, `TokenBudget`, `AIError`, language check.
3. **Document layer:** `DocumentText`, scan detection, text recognition, files on disk, `PassageRanker`.
4. **Services:** answer, summary, explain.
5. **Screens:** Ask panel, summary choices, progress, single search, Settings text.
6. **Cloud option**, switched off.
7. **Clean-up:** remove the replaced code and its tests, clear the old index rows.
8. **Full test pass** (section 5) and a results table added to this file.

---

## 5. Testing

**Starting point (26 December 2026, iPhone 17e simulator):** 96 tests, 94 passed, 2 skipped (`PDFListViewModelTests`: `testImportPDFs_Success` and `testImportPDFs_IgnoreDuplicates`), none failed. Run them on one simulator with parallel testing off. Several at once overloaded the Mac and gave a false failure.

### Automatic, with a fake model

- 20 questions in a row never overflow, and each starts a new session.
- Text always fits the budget, including Chinese and Japanese, where a token is about one character.
- If the model still says "too long", the request is retried once with less text.
- Made-up page numbers are removed. "Not found" shows no page links.
- A question asked during indexing waits, shows progress, then answers.
- Watermark-only pages count as scans. Normal pages with a repeated header don't.
- Closing the document stops the work, and reopening continues it.
- Stopping, retrying, and switching between questions quickly.
- Every error has its own message.
- Deleting a document deletes its AI files. An existing library opens unchanged.

### With Apple's real model

A fixed set of 30 questions with known pages: 20 the documents answer, 10 they don't.

| Check | Today | Must reach |
|---|---|---|
| 20 questions in one chat | Fails at the 4th | No failures |
| Right passage in the top 6, same 12 questions | 8 of 12 | At least 8 |
| Answer links to a correct page (20 questions) | Not measured | At least 16 |
| Says "not found" when it should (10 questions) | Not measured | At least 9 |
| Summary of 24 dense pages | Fails | Finishes |

If a target is missed, the results table says so with the real number.

### In the app, on simulators

- iPhone 17e, iPhone SE and iPad Pro 11-inch: Ask, Explain, Summarize, Search, scans.
- Light, dark, largest text size, VoiceOver labels.
- Ask unavailable, still setting up, unsupported language, no text, stopped.
- Still working as before: import, open, page position, markup and saving it, export, delete.

### Needs you

- **A real iPhone 15 Pro or later:** speed, heat and battery, above all for text recognition. On the Mac it took 1.3 s a page after a one-time 73 s setup.
- **The cloud option**, after Apple approves it.

---

## 6. Apple's cloud model (optional)

Handles about 32,000 tokens, roughly 35 to 40 dense pages at once. Apple charges developers nothing for it. It needs iOS 27, internet and an Apple Intelligence device, and has a daily limit per person.

- **You need to:** be in the App Store Small Business Program, have fewer than 2 million first-time downloads, and [request access from Apple](https://developer.apple.com/private-cloud-compute/).
- **Until then:** the code is there but switched off and hidden. It is tested only with the fake model.
- **When on:** people choose it in Settings, off by default. Answers made there say "Answered with Apple's private cloud" instead of "Runs on this device". With no internet or no quota left, Ask uses the device.

---

## 7. Risks

| Risk | What reduces it |
|---|---|
| The on-device model still gives some wrong answers | Page links, "not found", and the note to check the page |
| Text recognition drains the battery on long scans | Starts at the current page, pauses in Low Power Mode or when the device is hot, saves its progress |
| Apple changes the model in an update | The question set can be run again on each iOS version |
| Large change in one go | Library data is not touched, and each part is tested before the next |

**Before release, separate from this plan:** the app target still contains sample PDFs, including a full textbook. Remove them, as `UI_REDESIGN_PLAN.md` already says.

---

## 8. Built differently from the plan

| Planned | Built | Why |
|---|---|---|
| The model names the pages it used | The app compares the answer's words with the passages and links the best page, plus a second one only if it fits nearly as well | More reliable than asking the model |
| `PassageRanker` | `PassageIndex` | Name only |
| Summarize "this chapter" | The section you are in, plus "Choose a chapter" with nested sections | In a textbook, one "chapter" can be 600 pages |
| Every scan becomes searchable | Scans the device can't read are refused with a clear message | Bangla scans were read as Hindi-like nonsense |

### Problems found and fixed while testing the app

- Dragging on an answer didn't scroll it, because selectable text took the drag. The old version had this too. Answers now scroll, and touch and hold offers Copy.
- The overview of the 1,078-page book was made up ("a cover with a picture of a woman"). Invisible characters in the PDF's contents list made the model stop reading. They are now removed, and the overview starts from real text instead of the title page.
- Pages of different widths in one PDF were off-center or too large. They now fit the usual page width.
