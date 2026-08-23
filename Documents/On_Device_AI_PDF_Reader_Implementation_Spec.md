# On-Device AI PDF Reader — Product, UI/UX & Technical Implementation Plan

## 1. Goal

Transform the existing SwiftUI iOS PDF reader into a private, on-device AI document assistant without breaking existing PDF import, rendering, navigation, annotation, or persistence.

The first AI release contains exactly four core capabilities:

1. Explain selected text
2. Chat about the current PDF
3. AI-powered document search
4. Summarize selection, page, or document

The experience should feel like the PDF reader became smarter—not like a chatbot was attached to a PDF.

Target:
- iOS 26+
- iPhone and iPad
- SwiftUI
- PDFKit
- Apple Foundation Models
- Local document processing and retrieval
- SwiftData or the project's existing persistence layer where appropriate

## 2. Product Principles

- On-device first: core AI processing should happen locally where supported.
- Privacy: do not upload the user's PDF to a mandatory AI server.
- AI is contextual: use the current selection/page/document state.
- Do not send an entire large PDF to the model.
- Retrieve only relevant document chunks for document-grounded questions.
- Every document-grounded answer should expose source page(s).
- Tapping a source should navigate to the PDF page.
- Preserve all existing reader and annotation functionality.
- Keep PDF rendering, extraction, indexing, retrieval, AI generation, and AI UI separate.
- Use deterministic code for deterministic tasks whenever possible.
- Do not make AI automatically appear on every page.

## 3. Main UI/UX

### Existing PDF Reader

Do not redesign the core reader.

Add one unobtrusive AI entry point, for example:

PDF toolbar:
- Back
- Document title
- Existing actions
- `AI` / sparkle button

Tapping AI opens an AI bottom sheet.

### AI Bottom Sheet

Title: `AI Assistant`

Subtitle: `What would you like to do?`

Four actions:
- Explain
- Ask PDF
- Smart Search
- Summarize

The sheet is the central gateway to all AI features.

## 4. Explain UX

### Primary flow

Read PDF
-> Select text
-> Native selection/context menu
-> `Explain with AI`
-> AI explanation sheet
-> Result

The feature should work without document-wide retrieval in the basic case.

### UI

Show:
- Selected text preview
- AI explanation
- Optional `Explain More`
- Optional `Ask About This`
- Source/current page when context is available

Initial explanation mode:
- Simple explanation

Future modes can include:
- Detailed
- With example
- Beginner
- Expert

### Technical flow

Selection
-> ExplainViewModel
-> ExplainUseCase
-> FoundationModelsService
-> LanguageModelSession
-> AI response
-> UI

Optional context:
- selected text
- nearby paragraph/page text
- page number

Do not send the whole PDF.

## 5. Chat About the PDF

### Entry

AI Assistant -> Ask PDF

Open a dedicated document-chat screen/sheet.

### Initial state

Show useful suggested prompts instead of an empty chat:

- What is this document about?
- What are the key points?
- What are the important dates?
- What are the risks?
- What does this document say about payment?

### Conversation

User:
"What is the cancellation period?"

AI:
"The agreement requires 30 days notice before cancellation."

Sources:
- Page 12

User can ask:
"Where does it mention that?"

AI answers using the conversation plus newly retrieved document context.

### Source UX

Every document-grounded answer should have a Sources section.

Example:

Answer
"The cancellation period is 30 days."

Sources
Page 12
Page 18

Tapping a source:
- dismiss/minimize AI
- navigate PDF to page
- optionally highlight the relevant text if the existing PDF architecture supports it

### Technical flow

User question
-> ChatViewModel
-> ChatUseCase
-> RetrievalService
-> relevant DocumentChunks
-> ContextBuilder
-> FoundationModelsService
-> LanguageModelSession
-> Answer + source references
-> Chat UI

### Conversation context

Do not append the entire PDF to the conversation.

Use:

Conversation context
+
Current user question
+
Relevant retrieved chunks

Reuse a LanguageModelSession for multi-turn chat where appropriate.

Manage context size and prevent unbounded transcript growth.

## 6. AI-Powered Search

Do not remove existing exact PDF search.

Provide:
- Exact search
- Smart Search

### UX

Search screen:

Search field:
"What are you looking for?"

Mode:
- Exact
- Smart

Smart query example:
"Where does the agreement discuss ending the contract?"

Results may include:

Termination — Page 12
Cancellation — Page 15
Notice Period — Page 18

Tap result:
-> navigate to page
-> optionally highlight matched/relevant text

### Technical architecture

User query
-> SearchViewModel
-> SearchUseCase
-> RetrievalService
-> ranked DocumentChunks
-> SearchResult
-> PDF navigation

Foundation Models may help interpret the natural-language query, but the LLM must NOT be the only search engine.

Use a local retrieval/indexing layer for actual document lookup.

## 7. Summarization

Support three scopes:

1. Selected text
2. Current page
3. Entire document

### UX

AI -> Summarize

Show:
- Current Page
- Selected Text
- Entire Document

For page/selection:
- generate directly from available text

For a long document:
- extract page text
- chunk
- summarize chunks
- combine summaries
- generate final summary

### Summary UI

Document Summary

Overview:
short paragraph

Key Points:
- point 1
- point 2
- point 3

Optional:
- important sections
- source pages

Provide `Ask About This` after summary.

## 8. Shared AI Architecture

Do NOT create four independent AI implementations.

Use one shared AI/document intelligence layer:

AI UI
-> AI Use Cases
-> AI Service
-> Context Provider
-> Retrieval Service
-> Document Index
-> Document Processor
-> PDFKit

Feature-specific use cases:
- ExplainUseCase
- ChatUseCase
- SearchUseCase
- SummarizeUseCase

Shared infrastructure:
- FoundationModelsService
- DocumentProcessor
- DocumentIndexService
- RetrievalService
- ContextBuilder
- AIAvailabilityService

## 9. Suggested Project Responsibilities

Adapt to the existing project's architecture rather than blindly creating folders.

Conceptual structure:

Features/
- PDFReader/
- AI/
  - AIHome/
  - Explain/
  - Chat/
  - Search/
  - Summary/

Domain/
- Document/
- AI/
- Search/

Services/
- PDFDocumentService
- DocumentProcessor
- DocumentIndexService
- RetrievalService
- FoundationModelsService
- AIAvailabilityService

Persistence/
- existing persistence layer or SwiftData

The exact names can follow the existing project's conventions.

## 10. Document Processing Pipeline

When a PDF becomes available:

PDF
-> PDFKit
-> page-by-page text extraction
-> chunking
-> DocumentChunk objects
-> local index/persistence

Do not block normal PDF reading while the entire document is indexed.

The PDF should open immediately if possible.

AI preparation can happen in the background.

Process the current page/high-value content first where practical, then process remaining pages.

### DocumentChunk

Conceptually:

```swift
struct DocumentChunk {
    let id: UUID
    let documentID: UUID
    let pageNumber: Int
    let text: String
    let section: String?
    let chunkIndex: Int
}
```

Additional metadata may be added if useful:
- source range
- bounding information
- heading
- token estimate
- indexing state

Every chunk must retain its page number.

## 11. Local Retrieval

Core flow:

PDF
-> Extract text
-> Chunk
-> Index locally

Question/query
-> retrieval
-> top relevant chunks
-> context builder
-> Foundation Models

The retrieval layer must be independent of Foundation Models.

Conceptual API:

```swift
protocol RetrievalService {
    func retrieve(
        query: String,
        documentID: UUID,
        limit: Int
    ) async throws -> [DocumentChunk]
}
```

Do not make the language model the database or search engine.

## 12. Foundation Models Integration

Use Apple's Foundation Models framework as the primary on-device AI layer.

Core concepts/APIs to learn:
- `SystemLanguageModel`
- `LanguageModelSession`
- `Prompt`
- `Instructions`
- `GenerationOptions`
- `@Generable`
- `@Guide`
- `Tool`

### Availability

Before using the model:
- check whether the system language model is available
- handle unavailable/restricted cases gracefully
- show a user-friendly fallback message

### Basic generation

Conceptually:

```swift
import FoundationModels

let session = LanguageModelSession(
    instructions: "You explain PDF content clearly and accurately."
)

let response = try await session.respond(
    to: prompt
)
```

Use async/await and never block the main UI thread.

### Explain

Use a focused prompt containing:
- selected text
- optional nearby context
- requested explanation style

### Summary

Use page/selection text directly.

For long documents use hierarchical summarization.

### Chat

Reuse a `LanguageModelSession` for multi-turn conversation when appropriate, while controlling transcript/context growth.

### Search

Use retrieval first. Foundation Models can interpret the natural-language query and help with semantic understanding, but actual document retrieval should remain deterministic/local.

## 13. Structured Generation

Use `@Generable` and `@Guide` when the UI needs reliable structured output.

Although not required for the first four features, it is useful for:
- structured search results
- source references
- summary sections
- future extracted metadata

Example:

```swift
@Generable
struct AIAnswer {
    let answer: String
    let sourcePages: [Int]
}
```

Keep generated schemas small because their schema contributes to context usage.

Do not rely on the model to invent page numbers. Page references should come from the retrieval layer/application state.

## 14. Tool Calling

Tool calling is optional for the first implementation.

Later, Foundation Models `Tool` can expose controlled application operations such as:

- searchDocument(query)
- getCurrentPage()
- getPageText(pageNumber)
- getSelectedText()
- getDocumentMetadata()

For document Q&A, a controlled search tool can allow the model to request relevant document content.

The model must never directly manipulate the PDF.

Application tools enforce rules.

If tool calling is adopted, prefer requiring the retrieval tool before document-grounded answers where the UX demands it.

## 15. Apple API Responsibilities

### PDFKit
Use for:
- PDF loading
- page navigation
- text extraction
- text selection
- rendering
- existing annotations
- page metadata

### Foundation Models
Use for:
- explanation
- summarization
- document Q&A
- natural-language interpretation
- optional structured generation
- future tool calling

### SwiftData / Existing Persistence
Use for:
- document AI metadata
- extracted text/chunks
- indexing state
- cached summaries if appropriate
- chat history if the product requires persistence

Do not duplicate existing persistence unnecessarily.

### NaturalLanguage
Optional/local supporting technology for:
- tokenization
- linguistic processing
- keyword extraction
- language detection
- retrieval preprocessing

Do not introduce it if the existing project already has an adequate local search implementation and it provides no concrete benefit.

### Vision
Not part of the first four features unless scanned PDFs must be supported immediately.

Future use:
- OCR scanned PDFs
- image/document understanding

## 16. UI States

Every AI feature needs clear states.

Use an explicit state model rather than one generic `isLoading`.

Suggested states:

- idle
- preparing
- retrieving
- generating
- success
- empty
- unavailable
- unsupported
- cancelled
- error

Examples:

Preparing:
"Preparing this document…"

Retrieving:
"Finding relevant sections…"

Generating:
"Thinking…"

Unavailable:
"On-device AI isn't available on this device."

Error:
"Something went wrong. Try again."

Do not expose raw framework errors to users.

## 17. Concurrency and Performance

- Use Swift concurrency.
- Keep UI updates on the main actor where appropriate.
- Never perform heavy PDF extraction/indexing synchronously on the main thread.
- Prevent concurrent requests against the same `LanguageModelSession`.
- Cancel stale requests when the user dismisses a feature or changes the query.
- Avoid processing the entire PDF unnecessarily.
- Preprocess/index in the background.
- Measure response latency and memory usage on real iPhone/iPad hardware.

## 18. Context Management

Never do:

```swift
session.respond(
    to: entirePDFText + userQuestion
)
```

Prefer:

```text
System instructions
+
User question
+
Relevant chunks
+
Minimal necessary conversation context
```

Foundation Models sessions have context limits. The implementation must monitor and manage context growth.

For long chat sessions:
- limit history
- compact older context where appropriate
- avoid repeating document chunks unnecessarily

## 19. Privacy

The product promise:

"Your documents stay on your device."

Core flow:

PDF
-> local storage
-> local extraction
-> local index
-> on-device AI
-> result

Do not introduce a mandatory server or cloud AI dependency.

If the existing app already has analytics/crash reporting, do not send PDF contents, extracted document text, prompts, or AI answers unless there is an explicit product/privacy requirement and user consent.

## 20. Trust and Source Grounding

Every document-grounded answer should distinguish:

Source content
vs
AI interpretation.

Recommended answer UI:

AI-generated answer

Based on:
Page 12
Page 18

[View Sources]

For important documents:

"AI can make mistakes. Verify important information against the original document."

Do not market the AI as professional legal, medical, or financial advice.

## 21. Exact User Flows

### Explain

PDF Reader
-> Select text
-> Explain with AI
-> Explain sheet
-> Generate
-> Show explanation
-> Optional Explain More / Ask About This

### Chat

PDF Reader
-> AI
-> Ask PDF
-> Chat screen
-> Suggested prompts or user question
-> Retrieve chunks
-> Foundation Models
-> Answer + sources
-> Tap source
-> Navigate to PDF page
-> Continue conversation

### Smart Search

PDF Reader
-> Search
-> Smart Search
-> Natural-language query
-> Local retrieval
-> Ranked results
-> Tap result
-> Navigate to relevant page

### Summary

PDF Reader
-> AI
-> Summarize
-> Choose Selection/Page/Document
-> Prepare context
-> Foundation Models
-> Summary
-> Optional Ask About This

## 22. MVP Development Order

### Phase 0 — Understand Existing App

Before coding:
- inspect project architecture
- identify PDF loading flow
- identify PDFKit wrapper(s)
- identify text selection implementation
- identify annotation architecture
- identify persistence
- identify navigation
- identify concurrency patterns
- identify existing search
- identify testing setup

Do not rewrite working architecture without justification.

### Phase 1 — AI Foundation

Implement:
- Foundation Models availability service
- FoundationModelsService
- session lifecycle
- prompt/instruction strategy
- error mapping
- cancellation
- basic AI state model

Prove a simple text -> model -> response flow.

### Phase 2 — Explain

Implement:
- selection integration
- Explain action
- ExplainViewModel
- ExplainUseCase
- AI explanation UI
- loading/error states

### Phase 3 — Page Summary

Implement:
- current-page text extraction
- summary use case
- summary UI
- source/page metadata

### Phase 4 — Document Processing

Implement:
- page-by-page extraction
- chunking
- DocumentChunk
- local persistence/index
- indexing state
- background processing

### Phase 5 — Retrieval

Implement:
- RetrievalService
- local search/index
- ranking
- page references
- tests independent of AI

### Phase 6 — Document Chat

Implement:
- chat UI
- chat session management
- retrieval + context builder
- answer generation
- source citations
- page navigation
- follow-up questions

### Phase 7 — Smart Search

Implement:
- Smart Search UI
- natural-language query handling
- retrieval
- result ranking
- page navigation

### Phase 8 — Full Document Summary

Implement:
- chunk summaries
- hierarchical summary
- final document summary
- caching if appropriate

## 23. Testing Requirements

Test at minimum:

### PDFs
- 1-page PDF
- 10-page PDF
- 100-page PDF
- large PDF
- text-heavy PDF
- technical PDF
- legal-style PDF
- English PDF
- mixed English/Bangla PDF if supported by the model/device

### Explain
- short selection
- long selection
- selection containing tables/special characters
- no selection

### Chat
- simple factual question
- question requiring multiple pages
- follow-up question
- question with no answer in document
- unrelated question
- very long conversation

### Search
- exact query
- natural-language query
- synonyms
- no results
- many results

### Summary
- page
- selection
- long document
- empty page
- page with unusual formatting

### Device/model
- model available
- model unavailable
- generation failure
- cancellation
- context-size failure

### Regression
Existing:
- import
- rendering
- navigation
- annotations
- annotation persistence
- reopening documents
must continue working.

## 24. Definition of Done

The AI MVP is complete when:

1. User can select text and explain it.
2. User can ask questions about the current PDF.
3. Answers are grounded in retrieved PDF content.
4. Answers expose source pages.
5. Source taps navigate to the correct PDF page.
6. User can perform natural-language document search.
7. Search results navigate to relevant pages.
8. User can summarize selected text.
9. User can summarize the current page.
10. User can summarize the entire document.
11. Large PDFs are not blindly sent to the model.
12. AI requests do not freeze the UI.
13. Errors and unavailable model states are handled.
14. Existing PDF/annotation functionality is unchanged.
15. Core document processing remains local.
16. The architecture keeps retrieval independent from Foundation Models.

## 25. Future Features — Do Not Implement in MVP

Keep these for later:
- PDF comparison
- version change explanation
- scanned PDF OCR
- image/diagram understanding
- flashcards
- quizzes
- study mode
- smart bookmarks
- AI reading companion
- App Intents
- advanced Foundation Models Tool calling
- optional cloud fallback

## 26. Cursor/LLM Implementation Rules

The implementation agent MUST:

1. Inspect the existing project before modifying it.
2. Reuse existing PDFKit, annotation, persistence, navigation, and architecture where possible.
3. Avoid rewriting unrelated code.
4. Follow existing naming/style/concurrency conventions.
5. Make changes incrementally.
6. Keep AI services testable and protocol-based where appropriate.
7. Keep UI, use cases, retrieval, document processing, and Foundation Models integration separated.
8. Never send an entire large PDF to the model.
9. Never invent source page numbers.
10. Never allow AI to directly mutate the PDF.
11. Preserve annotation behavior.
12. Add unit tests for retrieval, context construction, and AI use cases where practical.
13. Handle cancellation and model availability.
14. Do not introduce cloud AI.
15. Do not add unrelated features.
16. Before changing architecture, explain why the change is necessary.

## 27. Final Product Goal

The final experience should communicate:

"Read less. Understand faster."

The user opens a PDF and can naturally:
- select something and understand it
- ask questions about the document
- search by meaning instead of exact words
- get a useful summary

The AI should feel like a natural extension of the reader.

The core architecture is:

SwiftUI
-> PDF Reader
-> AI UI
-> AI Use Cases
-> FoundationModelsService
-> Context/Retrieval
-> Local Document Index
-> PDFKit

The strongest initial technical combination is:
PDFKit + local document processing/retrieval + Foundation Models + SwiftUI.

