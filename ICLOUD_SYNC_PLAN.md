# iCloud Sync — Implementation Plan (PDFViewer)

**Feature:** Upload PDFs + their annotations to the user's iCloud Drive (under a visible **"PDFViewer"** folder), browse what's uploaded, and selectively import them back to any device — with annotations fully restored on download.

**Guiding principle:** Purely **additive**. No existing feature changes behavior. Every step below leaves the app compiling, shippable, and behaving exactly as today until the final UI step turns the feature on.

---

## Table of Contents
- [Chosen Approach](#chosen-approach)
- [Non-Negotiable Invariants ("nothing breaks")](#non-negotiable-invariants-nothing-breaks)
- [Annotation Round-Trip (explicit)](#annotation-round-trip-explicit)
- [Document Package Format](#document-package-format)
- [Architecture Overview](#architecture-overview)
- [The 5 Steps](#the-5-steps)
  - [Step 1 — Foundation & Availability](#step-1--foundation--availability-no-user-visible-change)
  - [Step 2 — Data Model & Package Format](#step-2--data-model--package-format-safe-migration)
  - [Step 3 — Cloud Sync Engine](#step-3--cloud-sync-engine-no-ui)
  - [Step 4 — Local Integration & Annotation Round-Trip](#step-4--local-integration--annotation-round-trip)
  - [Step 5 — UI & Premium Gating](#step-5--ui--premium-gating-feature-goes-live)
- [Execution Order & Safety Gates](#execution-order--safety-gates)
- [Manual Actions Only You Can Do](#manual-actions-only-you-can-do)
- [Testing Strategy](#testing-strategy)
- [Rollback Plan](#rollback-plan)

---

## Chosen Approach

**iCloud Drive ubiquity container** (not CloudKit), because you asked for files under a visible **app-named folder** in the Files app.

- Container: `iCloud.com.habiburrahmanovie.PDFViewer`
- Visible folder name: `PDFViewer` (via `NSUbiquitousContainers` in Info.plist)
- Each PDF is stored as a **document package** (a folder) containing the PDF, its annotations, metadata, and a thumbnail — so annotations always travel with the file.
- Premium-gated through the existing `SubscriptionManager`.

**Key safety pattern:** the iCloud folder is treated as a *sync/backup channel only*. On import, the file is **copied into the app's own sandbox** and bookmarked there — so a user deleting/moving the file in the Files app can never break the local library.

---

## Non-Negotiable Invariants ("nothing breaks")

| # | Invariant |
|---|---|
| **INV1** | Cloud code only **reads** existing `PDFModelData` and calls the **existing** `repository.insert(...)`. No existing method's behavior is modified. |
| **INV2** | Every new Core Data attribute is **optional** (or has a default) → automatic **lightweight migration**. Existing rows load untouched. |
| **INV3** | Feature is **additive + premium-gated**. If iCloud is unavailable or the user is free-tier, the app behaves exactly as it does today. |
| **INV4** | Imported files are **copied into the app sandbox** and bookmarked there → immune to iCloud eviction/deletion. They behave like today's local files. |
| **INV5** | Each step compiles and ships on its own. New engine code is **not wired to UI** until Step 5, so no half-finished path is reachable by users. |

---

## Annotation Round-Trip (explicit)

This is a hard requirement, so it gets its own section.

**Today:** annotations are serialized `PKDrawing` data stored in `PDFEntity.annotationData` (a per-page dictionary encoded to `Data`). `PDFAnnotationManager` loads that blob when a document opens.

**On upload:** we read the **current** `annotationData` straight from Core Data and write it verbatim into the package as `annotations.dat`. No re-encoding — same bytes, same format.

**On download/import:** we read `annotations.dat` from the package and place those bytes into the new `PDFModelData.annotationdata` **before** calling `repository.insert(...)`. Because the bytes and format are identical to a locally-created annotation blob, when the user opens the imported PDF, `PDFAnnotationManager.loadAnnotations(from:)` restores every stroke **with zero changes to the viewer**.

> Compatibility requirement: `annotations.dat` must be the exact byte-for-byte content of `PDFEntity.annotationData`. We copy, never transform. This guarantees the viewer needs no modification.

---

## Document Package Format

One folder per document inside the iCloud `Documents/` directory:

```
PDFViewer/                         ← visible iCloud Drive folder
└── <cloudFileName>.pdfdoc/        ← one package per document (a directory)
    ├── document.pdf               ← the PDF bytes
    ├── annotations.dat            ← verbatim copy of PDFEntity.annotationData (may be absent if none)
    ├── thumbnail.jpg              ← small preview for the browse list
    └── manifest.json              ← metadata (see below)
```

`manifest.json` (Codable `CloudDocumentManifest`):

```json
{
  "schemaVersion": 1,
  "cloudFileName": "a1b2c3…",
  "originalKey": "a1b2c3…",
  "title": "…",
  "author": "…",
  "pageCount": 120,
  "lastOpenedPage": 14,
  "hasAnnotations": true,
  "updatedAt": "2026-08-27T10:00:00Z"
}
```

- `cloudFileName` is a stable UUID/hash used as the package name and the local `PDFEntity.cloudFileName` link.
- `updatedAt` drives last-writer-wins conflict resolution.
- Using a package (folder) keeps PDF + annotations + metadata atomic and shown as a single item.

---

## Architecture Overview

```
                 ┌─────────────────────────────┐
                 │        SwiftUI Views         │
                 │  Settings row → CloudView     │  (Step 5)
                 │  PDF list: "Upload" + badge   │
                 └───────────────┬─────────────┘
                                 │
                 ┌───────────────▼─────────────┐
                 │      CloudSyncViewModel       │  (Step 5)
                 └───────┬───────────────┬───────┘
                         │               │
        ┌────────────────▼──┐   ┌────────▼──────────────────┐
        │ CloudPDFRepository │   │ existing PDFRepository     │  ← UNCHANGED
        │ (iCloud Drive)     │   │ (Core Data, local)         │
        │  upload/list/      │   └────────────────────────────┘
        │  download          │
        └───────┬────────────┘
                │ NSFileCoordinator / NSMetadataQuery
        ┌───────▼────────────┐
        │ CloudAvailability   │  (Step 1)
        │ Service             │
        └────────────────────┘
```

New protocol, mirroring your existing Combine style:

```swift
protocol CloudPDFRepositoryProtocol {
    func isAvailable() -> Bool
    func listRemote() -> AnyPublisher<[RemotePDFItem], Error>
    func upload(_ pdf: PDFModelData) -> AnyPublisher<CloudSyncProgress, Error>
    func download(cloudFileName: String) -> AnyPublisher<DownloadedDocument, Error>
    func deleteRemote(cloudFileName: String) -> AnyPublisher<Bool, Error>
}
```

---

## The 5 Steps

Each step is independently shippable and non-breaking. Verification must pass before the next step starts.

### Step 1 — Foundation & Availability (no user-visible change)

**Goal:** Enable the iCloud capability and detect availability. No UI, no data changes.

**Work**
- Add **iCloud → iCloud Documents** capability for the app target(s); container `iCloud.com.habiburrahmanovie.PDFViewer`. *(Manual Xcode/portal step — see below.)*
- Add `NSUbiquitousContainers` to `Info.plist` (public scope, name `PDFViewer`, folder levels `Any`).
- New file `Cloud/CloudAvailabilityService.swift`:
  - Resolve container URL off the main thread via `FileManager.url(forUbiquityContainerIdentifier:)`.
  - Expose `isAvailable` from `ubiquityIdentityToken != nil`.
  - Observe `.NSUbiquityIdentityDidChange`.

**New files:** `CloudAvailabilityService.swift`
**Modified files:** `Info.plist`, entitlements, project settings
**Non-breaking:** nothing calls this yet; app runs identically.
**Verification:** app launches; container URL resolves on a signed-in device; `isAvailable` is correct when iCloud is on/off. No behavior change for existing features.

---

### Step 2 — Data Model & Package Format (safe migration)

**Goal:** Add sync-tracking fields and the package model. Backward-compatible.

**Work**
- New Core Data model version `PDFDataContainer v2`; set as current. On `PDFEntity` add **optional** attributes:
  - `cloudFileName: String?`
  - `syncState: String?` (`"local" | "uploaded" | "modified"`; nil = local)
  - `remoteUpdatedAt: Date?`
  - `thumbnailData: Binary?` (optional; enables fast browse previews)
- Confirm **lightweight migration** (optional attrs / defaults only).
- New files: `CloudDocumentManifest.swift` (Codable), `RemotePDFItem.swift`, `DownloadedDocument.swift`, `CloudSyncProgress.swift`.
- Extend mappers in `PDFCoreDataModel` / `PdfEntity+Ext` to carry the new **optional** fields (defaulting to nil).

**New files:** manifest + DTO models, new `.xcdatamodel` version
**Modified files:** `PDFCoreDataModel.swift`, `PdfEntity+Ext.swift`, `PDFModelData.swift` (add optional properties)
**Non-breaking:** optional attributes → existing DB migrates automatically; existing code paths ignore the new fields.
**Verification:** install v1 build with data → upgrade to v2 build → all existing PDFs/folders/annotations still load. Run existing Core Data tests (`PDFLocalDataStoreTests`, `PDFLocalRepositoryImplTests`) green.

---

### Step 3 — Cloud Sync Engine (no UI)

**Goal:** Implement `CloudPDFRepositoryProtocol` against iCloud Drive. Fully unit-testable, not wired to UI.

**Work**
- New file `Cloud/CloudPDFRepository.swift`:
  - **upload:** resolve bookmark → read PDF bytes → read `annotationData` from Core Data → build the `.pdfdoc` package (pdf + annotations.dat + thumbnail.jpg + manifest.json) → coordinated write into the container `Documents/` via `NSFileCoordinator` (or write locally then `FileManager.setUbiquitous`). Emit progress.
  - **listRemote:** `NSMetadataQuery` scoped to the container → parse each `manifest.json` + `thumbnail.jpg` → `[RemotePDFItem]`. Trigger `startDownloadingUbiquitousItem` for manifests/thumbnails only.
  - **download:** ensure package is downloaded (monitor `NSMetadataUbiquitousItemDownloadingStatusKey`) → return `DownloadedDocument` (temp PDF URL + annotation bytes + manifest).
  - **deleteRemote:** coordinated remove of the package.
- All file I/O wrapped in `NSFileCoordinator`; all callbacks marshalled to Combine publishers (match existing `Future`/`AnyPublisher` style in `PDFLocalDataStore`).

**New files:** `CloudPDFRepository.swift` (+ helpers)
**Modified files:** none
**Non-breaking:** standalone module; nothing references it in the app yet.
**Verification:** new unit tests using a **local temp directory as a fake container** (same injection pattern as `PDFLocalDataStore(storeURL:)`): upload→list→download round-trips PDF + annotation bytes exactly; delete works; missing/partial files handled.

---

### Step 4 — Local Integration & Annotation Round-Trip

**Goal:** Connect the engine to the existing local repository so imported files (with annotations) appear in the normal library. Still no user-facing entry point.

**Work**
- New file `Cloud/CloudSyncCoordinator.swift`:
  - **Import:** `download(cloudFileName:)` → **copy PDF into app sandbox** `Documents/` → create a bookmark to the sandbox copy → build `PDFModelData` with `annotationdata` set from the package → call existing `repository.insert(...)` → set `cloudFileName`/`syncState`/`remoteUpdatedAt`.
  - **Upload:** read latest `PDFModelData` (incl. fresh `annotationData`) → `cloudRepo.upload(...)` → on success set `syncState = "uploaded"`, store `cloudFileName`.
  - **De-dup:** skip import if a local row already has that `cloudFileName`; skip upload if unchanged since `remoteUpdatedAt`.
  - **Conflict:** last-writer-wins by `updatedAt`.
- No changes to the viewer or `PDFAnnotationManager` — imported `annotationData` flows through the existing load path (see [Annotation Round-Trip](#annotation-round-trip-explicit)).

**New files:** `CloudSyncCoordinator.swift`
**Modified files:** none required (reuses `PDFRepositoryProtocol.insert/update`)
**Non-breaking:** import creates **new** rows via the existing insert path; existing rows untouched; viewer unchanged.
**Verification:** integration test — upload a PDF that has annotations on device/context A → import into a fresh context B → open it → **annotations render identically**. Confirm the sandbox copy opens even after the iCloud package is deleted.

---

### Step 5 — UI & Premium Gating (feature goes live)

**Goal:** Expose upload, browse, and import to users. This is the only step that changes what users see.

**Work**
- `SubscriptionManager`: add `var isCloudBackupAllowed: Bool { isPremium }`.
- Settings: add an **"iCloud Backup"** row in `SettingsView` → opens `CloudBrowseView`.
- `CloudBrowseView` + `CloudSyncViewModel`: list `RemotePDFItem`s (thumbnail, title, size), per-item **Download/Import** with progress; empty/loading/error states; not-signed-in and quota states.
- PDF list: add **"Upload to iCloud"** to the existing multi-select action set, and a per-row **sync badge** (☁️ uploaded / not uploaded / modified) driven by `syncState`.
- Gate all entry points behind `isCloudBackupAllowed` (reuse `PremiumFeatureAlert`); if `CloudAvailabilityService.isAvailable == false`, show a friendly "Sign in to iCloud" state.
- Optional: trigger an upload after annotation save for already-synced docs.

**New files:** `CloudBrowseView.swift`, `CloudSyncViewModel.swift`, small row/badge components
**Modified files:** `SettingsView.swift`, `SubscriptionManager.swift`, PDF list item/toolbar, `AppStrings`/`Images` (new labels/icons)
**Non-breaking:** all additions are new UI; gated by premium + availability. Free/offline users see today's app.
**Verification:** full manual flow on two devices/simulators signed into the same iCloud account: upload from A → appears in B's browse list → import in B → opens with annotations. Free-tier sees paywall; signed-out sees the iCloud prompt; existing features unaffected.

---

## Execution Order & Safety Gates

Steps run **sequentially**; each has a gate that must pass before the next begins:

1. **Step 1** → build succeeds, container resolves, availability correct.
2. **Step 2** → **upgrade-in-place migration verified** with real pre-existing data + existing tests green.
3. **Step 3** → engine unit tests green (fake local container).
4. **Step 4** → annotation round-trip integration test green; sandbox-copy survives cloud deletion.
5. **Step 5** → end-to-end two-device manual test; premium/availability gating verified; regression pass on existing features.

Because Steps 1–4 add code that is **never reachable from the UI**, they can be merged safely even if Step 5 is deferred — the app keeps shipping as-is.

---

## Manual Actions Only You Can Do

These require Xcode signing UI / Apple Developer portal and cannot be automated from code:

1. **Enable iCloud capability** (iCloud Documents) on the app target(s) — note there appear to be two signing configs (`8LW87559X5`, `274HLPKXV5`); apply to each that ships.
2. **Create/confirm the iCloud container** `iCloud.com.habiburrahmanovie.PDFViewer` in the Developer portal and select it for the target.
3. **Regenerate provisioning profiles** if managed signing doesn't do it automatically.
4. **Test on real devices / simulators signed into iCloud** — iCloud Drive sync and eviction behavior can't be validated in a headless build.

Everything else (services, engine, model, coordinator, UI, tests) is code I can implement step by step.

---

## Testing Strategy

- **Migration test:** load a v1 store fixture, open with v2 model, assert all entities intact.
- **Engine unit tests:** inject a local temp directory as the container (mirrors `PDFLocalDataStore(storeURL:)`); assert upload→list→download byte-equality for PDF and `annotations.dat`.
- **Round-trip integration test:** annotationData in → package → out → new row; assert equality and that `PDFAnnotationManager` loads it.
- **Resilience:** simulate partial/undownloaded items, deleted package, signed-out iCloud, quota error.
- **Regression:** run existing suites (`PDFListViewModelTests`, Core Data + AI tests) after Steps 2 & 4.

---

## Rollback Plan

- Steps 1–4 are dormant (no UI reference); reverting Step 5 alone fully hides the feature.
- Core Data v2 only adds optional attributes — a build on v2 still reads v1 data; no destructive migration is introduced.
- The iCloud folder is a copy of user data; deleting the feature never deletes local library entries (working copies live in the app sandbox — INV4).

---

*Plan generated 2026-08-27 for PDFViewer (branch `feature/IAP`). Approach: additive iCloud Drive sync with document packages; annotations preserved byte-for-byte on round-trip.*
