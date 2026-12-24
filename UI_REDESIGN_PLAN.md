# UI Redesign Plan (PureRead, iPhone and iPad)

**Mockups:** https://claude.ai/artifact/4jTK98KZnqMZXAoB1whwLK (private to you until you share it)

**Goal:** make the document the most important thing on every screen, and make iPad a real iPad app instead of a phone list beside a viewer.

**Rule for every phase:** the app builds, existing tests pass, and the phase can ship by itself. No Core Data changes are needed.

---

## 1. What is holding the current design back

Found by reading the code and running the app on an iPhone 17 and an iPad Pro 11-inch simulator (iOS 27). The iPad library was empty, so iPad reader notes come from code only.

| # | Problem | Where |
|---|---|---|
| 1 | The reader's top bar has a back button and five actions, so a title as short as "gamma.pdf" shows as "gam…". | `PDFViewerView.topBarOverlay` |
| 2 | On iPad the whole library, including header, search and filters, is squeezed into a sidebar about 360 pt wide. Before you open a file, the main area only says "Select a Document". | `PadLibrarySplitView` |
| 3 | You can't scroll or turn the page while a markup tool is selected. Apple Pencil and finger both draw. | `PDFKitView.updateTool`, `drawingPolicy = .anyInput` |
| 4 | Grid covers are blurry. They are rendered at 100 × 140 and stretched. | `PDFModelData.decomposeBookmarkData` |
| 5 | Every PDF is opened to build the library list, which will slow down as the library grows. | same |
| 6 | Too many competing colors: indigo, coral, system blue, red, green, orange-red tools, and an indigo-to-coral gradient. | `Colors.swift` |
| 7 | Page count appears twice on each card, and grid cards nest a page inside a gray card. | `PDFListItemView`, `PDFGridItemView` |
| 8 | "Resume" is an unlabeled floating book icon. VoiceOver calls it "Bookmark". | `LibraryScreenContent` |
| 9 | VoiceOver reads symbol names such as "gearshape" and "square.and.arrow.down". | `SolidIconButton` |
| 10 | Night mode is a 20% black layer over a white page, so it is still bright. | `ReadingMode` |
| 11 | Settings shows two large promotional cards in a row, the "Subscription" heading touches the first one, and the app is called "PDF Viewer" there but "PureRead" elsewhere. | `SettingsView`, `AppStrings` |
| 12 | AI starts with a menu of four tiles, then opens a second sheet that covers the page being asked about. | `AIAssistantSheet`, `PDFViewerView` |

---

## 2. Design direction

**The page is the interface.** Controls are small, float over the content, and leave when you read.

**One signature: the coral ribbon.** Coral stops being decoration and means one thing: *where you are in a document*. It marks progress on covers, the page scrubber, and page links in AI answers. The data already exists (`lastOpenedPage`, `totalPageCount`).

### Color

| Token | Light | Dark | Use |
|---|---|---|---|
| `ground` | `#F1F2F7` | `#0E0F1C` | Screen background |
| `surface` | `#FFFFFF` | `#1E2035` | Controls, sheets, grouped rows |
| `ink` | `#15172B` | `#F2F3FA` | Titles and icons |
| `inkSecondary` | `#5C6078` | `#A6AAC4` | Metadata |
| `accent` | `#383D94` | `#5A60C8` fill, `#A9AEF5` text | Main action and selection |
| `accentSoft` | `#E6E8F6` | `#2B2F6B` | Selected tool or row |
| `ribbon` | `#F26B59` | `#F26B59` | Reading position only |

`accent` and `ribbon` are your current brand indigo and coral. Red stays for deleting. The gradients, blue filter pill and orange tool highlight go away.

### Type

San Francisco throughout, using system text styles so Dynamic Type keeps working. Screen titles are `.largeTitle.bold()`, document titles `.subheadline.weight(.semibold)`, metadata `.caption`. Page numbers use `.monospacedDigit()`. No all-caps headings.

### Shape, depth and motion

- Radii: 6 for covers, 22 for groups, 26 for feature cards, capsule for controls.
- Only covers and floating controls cast shadows. Rows and sections do not.
- iOS 26 and later: Liquid Glass on floating controls. iOS 18 to 25: `.regularMaterial`. One modifier, `floatingChrome()`, decides.
- Motion explains movement: a cover opens into its page, and the ribbon grows when you return to the library. Both become a fade with Reduce Motion.

---

## 3. Screens

The canvas has 22 artboards. Each phase in section 4 builds from these.

| Phase | iPhone | iPad |
|---|---|---|
| 1 Foundation | Foundations (color, type, controls, cover states) | same |
| 2 Library | Library, dark library, list and view options, select, import, empty library | Library, portrait library, empty library with drop area |
| 3 Reader | Reader, contents, search in document, night and appearance | Night with contents and appearance |
| 4 Markup | Markup | Tools in the reader toolbar |
| 5 Ask | Ask | Reader with Ask |
| 6 Settings | Settings, Premium, iCloud backup | Settings |

Three things in the mockups are new features, not restyling: sorting by title or date added, a table of contents (from the PDF's own outline, so hide the tab when a PDF has none), and turning pages instead of scrolling.

### Library, iPhone
- Continue reading card at the top replaces the floating book button.
- Three-column cover grid, or a list. Two columns at large text sizes.
- Folders have their own shelf under "Continue reading": paper pockets with their covers looking out, and a visible "New folder" button. Without folders, a dashed tile invites you to make one.
- All, Favorites and Recent are simple text tabs with counts. Sort and layout are in the view options menu.
- An open folder is a page of its own, with back, search in the folder, rename and delete. Imports go into the open folder.
- "Move to folder" shows where a document is now, and can make a new folder with the document in it.
- Search and Import sit at the bottom, within thumb reach.
- Under each cover: the title, then either progress ("64% read") or page count, never both.
- Favorite, move, back up and delete live in the long-press menu and swipe actions.

### Library, iPad
- The sidebar holds navigation only: All, Favorites, Recent, folders, iCloud backup, Settings.
- The main area is the library, with up to three recent documents and a five-column grid. It drops to three or four columns in portrait.
- Opening a document gives it the full window.
- Drag PDFs in from Files, and drag covers onto folders.
- When the sidebar is closed, the folder shelf shows in the library, so folders are never out of sight.

### Reader
- iPhone top: back, title with page number, More. Bottom: contents, search, reading mode (sun), markup, Ask.
- iPad: page thumbnails on the left, markup tools in the center of the toolbar, Ask docked on the right. The page stays visible beside the answer.
- One tap hides all controls. The zoom buttons go away because pinch and double-tap already do this; zoom stays available to VoiceOver and the keyboard.
- Page scrubber with the ribbon as its handle. "Go to page" opens by tapping the page number.
- The sun button opens Reading mode: White, Sepia, Comfort or Night, a labelled brightness slider with its percentage, and scroll or page turning. On iPhone the modes are also in the More menu.

### Markup
- iPhone: a separate mode with Done, undo and redo at the top, and tools, colors and width in one tray. No separate color sheet.
- Each tool remembers its own color and width.
- iPad with Apple Pencil: Pencil draws and fingers scroll. Without a Pencil: one finger draws and two fingers scroll.

### Ask
- One place instead of four tiles. Summarize and Explain become suggestions above the text field.
- iPhone uses a half-height sheet so the page stays visible. iPad uses the side panel.
- Page links jump to the page without closing the conversation.
- Search in document stays separate from Ask: "Exact words" and "By meaning" replace Exact and Smart, and a link hands the same words to Ask.
- Hidden on devices that can't run it, with the reason given in Settings.

### Settings
- One plan card that states real usage ("3 of 5 PDFs"), then Appearance, Reading and Account as plain groups.
- Premium limits are shown before someone hits them, instead of only as an alert afterwards.
- The Premium screen offers yearly, monthly and lifetime, the three products in `RevenueCatConfig`. `PlanPage` is now a native screen with prices from the store. The paywall in the RevenueCat dashboard is no longer shown.
- iPad Settings uses two columns beside the sidebar, instead of a page pushed inside the sidebar.

### Empty, loading and error states
- Empty library: a drop area on iPad and one Import button on iPhone.
- Loading: cover-shaped placeholders instead of a spinner.
- Missing file: the cover stays, dimmed, with "Locate file".

---

## 4. Build order

### Phase 0: Safe starting point (done)
The earlier work is in commit `6c07256` on `feature/IAP`. The redesign lives on `feature/ui-redesign`, which starts from it.

### Phase 1: Foundation (built, not committed)
- Raise the app and test targets from iOS 16.0 to 18.0.
- Make favorites, undo and redo, and Go to page free: remove their checks in `SubscriptionManager` and the screens that call them, and update the feature list in `AppStrings.Settings.premiumFeatures`.
- New color, type and shape tokens in `Core/Theme`. Old names point to new values, so nothing breaks while screens move over.
- `floatingChrome()`, `RibbonProgress`, `CoverView`, and an icon button that **requires** an accessibility label.
- `ThumbnailStore`: covers rendered in the background at the size and scale they are shown, cached on disk.
- Store title, author and page count in that cache so the list no longer opens every PDF.
- **Done when:** covers are sharp and a 200-PDF library scrolls smoothly.
- **Also fixed on the way:** the grid could not be scrolled by dragging a cover. Press and hold now opens a menu with Select, Move and Delete, instead of going straight to selecting.
- **Still to decide or check:** `UIDesignRequiresCompatibility` in `Info.plist` turns Liquid Glass off on iOS 26. iOS 27 ignores it. Remove it only after a look at the app on iOS 26.

### Phase 2: Library (built, not committed)
- iPhone: rebuild `LibraryHeaderView`, `PhoneLibraryView`, `PDFGridItemView` and `PDFListItemView`.
- iPad: `PadLibrarySplitView` becomes sidebar plus library, with the reader pushed full window.
- Move the import, folder and upload logic that is duplicated in the phone and iPad views into one shared place.
- **Done when:** import, favorite, move, multi-select, delete and backup all work on both devices, and resizing the iPad window keeps your place.

### Phase 3: Reader (built, not committed)
- New chrome in `PDFViewerView`, plus the scrubber, contents and thumbnails panel, and the Reading mode panel.
- True dark pages for Night mode. Check photos in PDFs, since simple inversion spoils them.
- **Done when:** a long title is readable on the smallest iPhone, and closing the reader still releases memory (existing test).

### Phase 4: Markup (built, not committed)
- Tray on iPhone, toolbar tools on iPad, Pencil and finger rules, per-tool memory.
- This is the riskiest phase because drawing sits on a separate layer above the PDF. Test saving, undo, zoom and page changes on a real iPad with a Pencil.
- **Done when:** you can scroll with a tool selected and no drawing is lost.
- **Also fixed on the way:** the reader and the markup layer each saved their own copy of the document record and could overwrite each other, which lost drawings. There is now one writer, with a test.
- **Still to check:** a real iPad with a Pencil.

### Phase 5: Ask (built, not committed)
- Merge the chat, summarize and explain screens into one Ask view. Existing AI services and use cases stay as they are.
- **Done when:** a page link in an answer jumps the page while the conversation stays open.

### Phase 6: Settings and finish (built, not committed)
- Settings, paywall entry points, empty states, splash and one app name everywhere.
- Shorten the splash, or remove it in favor of the launch screen.
- New app icon using the indigo page and coral ribbon. The current pink and orange icon doesn't match the app.
- Accessibility pass: VoiceOver, largest text sizes, Reduce Motion, Increase Contrast, keyboard shortcuts on iPad.
- **Before release:** add a privacy policy address in `LegalLinks.privacy` (`PlanPage.swift`), and remove the test PDFs and `.storekit` files from the app target.
- **Still to check:** live purchases, real iCloud backup, iOS 18 to 26.

---

## 5. How each phase is checked

- iPhone SE, iPhone 18 Pro Max, iPad mini, iPad Pro 13-inch, portrait and landscape, plus a narrow iPad window.
- Light and dark, default and largest accessibility text size.
- iOS 18 to 25 fallback as well as current iOS. Only iOS 27 simulators are installed on this Mac, so an older runtime is needed.
- The full `PDFViewerTests` suite, including the new library and viewer regression tests.

## 6. Decisions

Agreed on 24 December 2026.

1. **Minimum iOS is 18.** People on iOS 16 and 17 keep the last version that supports them but get no updates.
2. **Liquid Glass** is used on floating controls on iOS 26 and later. Everything else stays solid.
3. **Favorites, undo and redo, and Go to page become free.** Premium is unlimited PDFs and folders, export, and iCloud backup.
