//
//  AppStrings.swift
//  PDFViewer
//
//  Core Design System - UI Text Strings
//

import Foundation

/// Centralized UI text strings for the app.
/// Designed for easy localization in the future.
enum AppStrings {
    
    // MARK: - Splash
    
    enum Splash {
        static let appName = "PDF Reader"
    }
    
    // MARK: - Navigation
    
    enum Navigation {
        static let library = "Library"
        static let cancel = "Cancel"
        static let close = "Close"
        static let ok = "Ok"
        static let create = "Create"
        static let done = "Done"
    }
    
    // MARK: - PDF List
    
    enum PDFList {
        static let searchPrompt = "Search library"
        static let selectAll = "Select all"
        static let deselectAll = "Deselect all"
        static let layout = "Layout"
        static let layoutList = "List"
        static let layoutGrid = "Grid"
        static let sortBy = "Sort by"
        static let sortLastOpened = "Last opened"
        static let sortTitle = "Title"
        static let sortDateAdded = "Date added"
        static let viewOptions = "View options"
        static let selectDocuments = "Select documents"
        static let allDocuments = "All documents"
        static let showSidebar = "Show sidebar"
        static let hideSidebar = "Hide sidebar"
        static let importShort = "Import"
        static let continueReading = "Continue reading"
        static let resume = "Resume"

        static func selectedCount(_ count: Int) -> String { "\(count) selected" }
        static let clearSearch = "Clear search"
        static let importPDFs = "Import PDFs"
        
    }
    
    // MARK: - Empty State
    
    enum EmptyState {
        static let title = "Add your first PDF"
        static let subtitle = "Choose files from iCloud Drive or this device. PDF Reader keeps your place in every one."
        static let dropTitle = "Drop your PDFs here"
        static let dropSubtitle = "Drag them in from Files, or choose them yourself. PDF Reader keeps your place in every one."
        static let restore = "Restore from iCloud backup"
        static let noFavoritesTitle = "No favorites yet"
        static let noFavoritesSubtitle = "Press and hold a document, then choose Favorite."
        static let noRecentTitle = "Nothing opened yet"
        static let noRecentSubtitle = "Documents you read show up here."
        static let emptyFolderTitle = "This folder is empty"
        static let emptyFolderSubtitle = "Press and hold a document, then choose Move."
    }
    
    // MARK: - Filters
    
    enum Filters {
        static let all = "All"
        static let favorites = "Favorites"
        static let recent = "Recent"
    }
    
    // MARK: - Folders
    
    enum Folders {
        static let title = "Folders"
        static let newFolderTitle = "New folder"
        static let folderNamePlaceholder = "Folder name"
        static let moveToFolder = "Move to folder"
        static let newFolderDetail = "Keep related PDFs together"
        static let current = "In this folder now"

        static func documentCount(_ count: Int) -> String {
            count == 1 ? "1 document" : "\(count.formatted()) documents"
        }

        static let options = "Folder options"
        static let delete = "Delete folder"
        static let rename = "Rename"
        static let renameTitle = "Rename folder"
        static let deleteTitle = "Delete folder?"
        static let deleteMessage = "The documents in it stay in your library."

        static func search(_ folder: String) -> String { "Search \(folder)" }

        static func newFolder(with count: Int) -> String {
            count == 1 ? "New folder with this document" : "New folder with these documents"
        }

        static func takeOut(of folders: [FolderModelData]) -> String {
            folders.count == 1 ? "Take out of \(folders[0].title)" : "Take out of their folders"
        }

        static func moved(_ pdfs: [PDFModelData], to folder: FolderModelData?) -> String {
            let what = pdfs.count == 1 ? "‘\(pdfs[0].displayTitle)’" : "\(pdfs.count) documents"
            guard let folder else { return "Took \(what) out of its folder" }
            return "Moved \(what) to \(folder.title)"
        }
    }
    
    // MARK: - Actions
    
    enum Actions {
        static let delete = "Delete"
        static let move = "Move"
        static let select = "Select"
        static let backUp = "Back up"
        static let favorite = "Favorite"
        static let unfavorite = "Remove from favorites"

        static func deleteTitle(_ count: Int) -> String {
            count == 1 ? "Delete this document?" : "Delete \(count) documents?"
        }
    }
    
    // MARK: - Confirmation Messages
    
    enum Confirmation {
        static func delete(_ pdfs: [PDFModelData]) -> String {
            let what = pdfs.count == 1 ? "‘\(pdfs[0].displayTitle)’" : "They"
            return "\(what) and any markup will be removed from PDF Reader. The original files stay where they are."
        }

        static let missingTitle = "This file can't be found"
        static let missingMessage = "It may have been moved, deleted or not downloaded from iCloud Drive. Your place and markup are still here."
        static let locate = "Locate file"
    }
    
    // MARK: - PDF Info
    
    enum PDFInfo {
        static let untitledDocument = "Untitled Document"
        static let unknownAuthor = "Unknown"
        static let unknownFile = "Unknown file"
        static let pages = "Pages"
        static let opened = "Opened"
        static let justNow = "just now"
        static let notOpened = "Not opened yet"
        static let noData = "No data"
        
        static func pageCount(_ count: Int) -> String {
            count == 1 ? "1 page" : "\(count.formatted()) pages"
        }

        static func pagePosition(_ page: Int, of count: Int) -> String {
            "Page \(max(1, page).formatted()) of \(count.formatted())"
        }

        static func percentRead(_ progress: Double) -> String {
            "\(progress.formatted(.percent.precision(.fractionLength(0)))) read"
        }
    }
    
    // MARK: - Reading Mode
    
    enum ReadingMode {
        static let title = "Reading mode"
        static let open = "Reading mode and brightness"
        static let pageMovement = "Page movement"
        static let normal = "White"
        static let sepia = "Sepia"
        static let night = "Night"
        static let eyeComfort = "Comfort"
        static let scroll = "Scroll"
        static let turnPages = "Turn pages"
        static let sample = "Aa"
    }

    // MARK: - Markup

    enum Markup {
        static let title = "Markup"
        static let pen = "Pen"
        static let highlight = "Highlight"
        static let erase = "Erase"
        static let undo = "Undo"
        static let redo = "Redo"
        static let width = "Line width"
        static let colorAndWidth = "Color and width"
        static let yellow = "Yellow"
        static let green = "Green"
        static let blue = "Blue"
        static let pink = "Pink"
        static let black = "Black"
        static let saving = "Saving PDF…"
        static let exportFailedTitle = "Couldn't save a copy"
        static let exportFailedMessage = "Check that there is free space on this device, then try again."
        static let inputAutomatic = "Automatic"
        static let inputPencilOnly = "Pencil draws, fingers scroll"
        static let inputFingersDraw = "Fingers draw"
    }
    
    // MARK: - AI
    
    enum AI {
        static let ask = "Ask"
        static let explainWithAI = "Explain"
        static let summarize = "Summarize"
        static let thisPage = "This page"
        static let chooseChapter = "Choose a chapter"
        static let copy = "Copy"
        static let wholeDocument = "Whole document"
        static let quickOverview = "Quick overview"
        static let explainSimply = "Explain simply"
        static let whatIsItAbout = "What is this about?"
        static let placeholder = "Ask about this document"
        static let send = "Send"
        static let stop = "Stop"
        static let intro = "Ask a question, or start with one of these."
        static let disclaimer = "Runs on this device. Check answers against the page."
        static let cloudDisclaimer = "Uses Apple's private cloud. Check answers against the page."
        static let answeredInCloud = "Answered with Apple's private cloud"
        static let tryAgain = "Try again"

        // What it is doing
        static let preparing = "Reading the document…"
        static let retrieving = "Finding the right pages…"
        static let generating = "Thinking…"

        static func readingPage(_ done: Int, of total: Int) -> String { "Reading page \(done.formatted()) of \(total.formatted())…" }

        static func recognizing(_ done: Int, of total: Int) -> String { "Reading scanned pages: \(done.formatted()) of \(total.formatted())" }

        static func recognizingPaused(_ done: Int, of total: Int) -> String {
            "Read \(done.formatted()) of \(total.formatted()) pages. Continues when Low Power Mode is off and the device is cool."
        }

        static func summarizingPart(_ part: Int, of total: Int) -> String { "Summarizing part \(part.formatted()) of \(total.formatted())…" }

        // About an answer
        static let notFound = "I couldn't find that in this document."
        static let overviewNote = "Based on the contents list and the opening pages, not the whole document."
        static let stopped = "Stopped."
        static let stoppedEarly = "Stopped before the end."

        static func partlyRead(_ done: Int, of total: Int) -> String {
            "Based on the \(done.formatted()) of \(total.formatted()) pages read so far."
        }

        // Why it can't answer
        static let unavailable = "Ask isn't available right now. Try again later."
        static let unsupported = "Ask needs iOS 26 or later and Apple Intelligence."
        static let modelNotReady = "Apple Intelligence is still setting up on this device. Try again in a few minutes."
        static let deviceNotEligible = "Ask needs Apple Intelligence, which this device doesn't support."
        static let turnedOff = "Turn on Apple Intelligence in the Settings app to use Ask."
        static let errorGeneric = "Something went wrong. Try again."
        static let noText = "There is no text here to read."
        static let unreadableScan = "The text in this scan can't be recognized, so Ask can't read it."
        static let cannotOpen = "This document can't be read. It may be locked or damaged."
        static let tooLong = "That is too much text at once. Try a smaller part."
        static let refused = "Apple Intelligence won't answer this one. Try asking in different words."
        static let busy = "Apple Intelligence is busy. Try again in a moment."

        static func unsupportedLanguage(_ name: String?) -> String {
            name.map { "Apple Intelligence doesn't support \($0) yet." } ?? "Apple Intelligence doesn't support this language yet."
        }

        // What you asked for
        static func explain(_ text: String) -> String { "Explain “\(text)”" }

        static func summarize(page: Int) -> String { "Summarize page \(page.formatted())" }

        static func summarize(_ title: String) -> String { "Summarize “\(title)”" }

        static func summarize(_ pages: ClosedRange<Int>) -> String { "Summarize pages \(range(pages))" }

        static let summarizeDocument = "Summarize the whole document"

        static func pages(_ pages: ClosedRange<Int>) -> String { "Pages \(range(pages))" }

        private static func range(_ pages: ClosedRange<Int>) -> String { "\(pages.lowerBound.formatted()) to \(pages.upperBound.formatted())" }

        static func explainSimply(page: Int) -> String { "Explain page \(page.formatted()) simply" }

        static func pageLabel(_ page: Int) -> String { "Page \(page.formatted())" }
    }
    
    // MARK: - Errors
    
    enum Errors {
        static let bookmarkCreationFailed = "Bookmark creation failed"
        static let couldNotAccessResource = "Could not access security scoped resource."
        static let pickerCancelled = "Picker was cancelled."
    }

    // MARK: - Import
    
    enum Import {
        static let alreadyInLibrary = "Already in your library"
        static let unreadable = "This file couldn't be opened as a PDF"
        static let notSaved = "This file couldn't be saved to your library"
        static let waiting = "Waiting"
        static let adding = "Adding…"
        static let notAdded = "Not added"
        static let success = "Added"

        static func title(_ count: Int) -> String {
            count == 1 ? "Adding 1 PDF" : "Adding \(count) PDFs"
        }

        static func finishedTitle(_ added: Int) -> String {
            switch added {
            case 0: return "No PDFs added"
            case 1: return "Added 1 PDF"
            default: return "Added \(added) PDFs"
            }
        }

        static func progress(added: Int, remaining: Int) -> String {
            "\(added) added, \(remaining) to go"
        }

        static func skipped(_ count: Int) -> String {
            count == 1 ? "1 file was skipped" : "\(count) files were skipped"
        }

        static let stopped = "Stopped early. What was added stays in your library."
    }
    
    // MARK: - Viewer
    
    enum Viewer {
        static let back = "Back"
        static let ask = "Ask"
        static let more = "More"
        static let search = "Search"
        static let share = "Share with markup"
        static let contents = "Contents"
        static let pages = "Pages"
        static let showContents = "Show contents"
        static let hideContents = "Hide contents"
        static let brightness = "Brightness"
        static let zoomIn = "Zoom in"
        static let zoomOut = "Zoom out"
        static let goToPage = "Go to page"
        static let go = "Go"
        static let pageScrubber = "Page"
        static let previousPage = "Previous page"
        static let nextPage = "Next page"
        static let expand = "Show sections"
        static let collapse = "Hide sections"
        static let relatedPages = "Related pages"
        static let searchPrompt = "Search this document"
        static let searching = "Searching…"
        static let searchHint = "Find words or an idea."
        static let cannotOpen = "This document can't be opened"

        static func position(_ page: Int, of count: Int) -> String {
            "\(page.formatted()) of \(count.formatted())"
        }

        static func ofCount(_ count: Int) -> String { "of \(count.formatted())" }

        static func matches(_ count: Int, in title: String) -> String {
            let shown = count >= SearchService.mostMatches ? "\(count.formatted())+" : count.formatted()
            return count == 1 ? "1 match in \(title)" : "\(shown) matches in \(title)"
        }

        static func noMatches(_ text: String) -> String { "Nothing found for “\(text)”" }

        static func askInstead(_ text: String) -> String { "Ask about “\(text)” instead" }
    }
    
    // MARK: - Premium
    
    enum Premium {
        static let title = "Room for every PDF"
        static let see = "See Premium"
        static let get = "Get Premium"
        static let notNow = "Not now"
        static let name = "Premium"

        static let unlimitedTitle = "Unlimited PDFs and folders"
        static func unlimitedDetail(pdfs: Int, folders: Int) -> String {
            "Free includes \(pdfs) PDFs and \(folders == 1 ? "1 folder" : "\(folders) folders")"
        }
        static let backupTitle = "iCloud backup"
        static let backupDetail = "Your documents and your markup"
        static let exportTitle = "Export"
        static let exportDetail = "Save a copy with your markup included"

        static let yearly = "Yearly"
        static let monthly = "Monthly"
        static let lifetime = "Lifetime, pay once"
        static func perYear(_ price: String) -> String { "\(price) a year" }
        static func perMonth(_ price: String) -> String { "\(price) a month" }

        static let renews = "Renews automatically until you cancel."
        static let paidOnce = "One payment. Nothing to renew or cancel."
        static let terms = "Terms of use"
        static let privacy = "Privacy policy"

        static let loadingPrices = "Loading prices"
        static let noPricesTitle = "Prices didn’t load"
        static let noPricesMessage = "Check your internet connection and try again."
        static let purchaseFailedTitle = "The purchase didn’t go through"
        static let purchaseFailedMessage = "You haven’t been charged. Try again in a moment."
        static let pendingTitle = "Waiting for approval"
        static let pendingMessage = "Premium turns on by itself once the purchase is approved."

        static func pdfLimitTitle(_ limit: Int) -> String { "You’ve used all \(limit) free PDFs" }
        static let pdfLimitMessage = "Premium has no limit. You can also remove a PDF to make room."
        static func pdfsLeftOutTitle(_ limit: Int) -> String { "Free includes \(limit) PDFs" }
        static func pdfsLeftOutMessage(_ count: Int) -> String {
            (count == 1 ? "1 PDF wasn’t added." : "\(count) PDFs weren’t added.") + " Premium has no limit."
        }
        static let folderLimitTitle = "Free includes one folder"
        static let folderLimitMessage = "Premium gives you as many folders as you like."
        static let exportTitleAlert = "Export is part of Premium"
        static let exportMessage = "Save a copy of this PDF with your markup included."
        static let backupTitleAlert = "iCloud backup is part of Premium"
        static let backupMessage = "Keep your PDFs and markup safe, and open them on your other devices."
    }
    
    // MARK: - Common
    
    enum Common {
        static let loading = "Loading…"
        static let retry = "Try Again"
    }

    // MARK: - Settings

    enum Settings {
        static let title = "Settings"

        static let cloudModel = "Use Apple's private cloud"
        static let cloudModelDetail = "Reads more pages at once. Sends the parts of the document it needs to Apple, which doesn't keep them. Without internet, Ask runs on this device."

        static let appearance = "Appearance"
        static let themeSystem = "System"
        static let themeLight = "Light"
        static let themeDark = "Dark"

        static let pageColor = "Default reading mode"
        static let reading = "Reading"
        static let pageTurning = "Page turning"
        static let applePencil = "Apple Pencil"
        static let ask = "Ask"

        static let account = "Account"
        static let restorePurchases = "Restore purchases"
        static let restoreSuccess = "Premium is back on this device."
        static let restoreNothingFound = "There are no earlier purchases on this Apple Account."
        static let restoreError = "Your purchases couldn’t be restored. Check your internet connection and try again."
        static let manageSubscription = "Manage subscription"

        static let onFree = "Your library is on Free"
        static let onPremium = "You have Premium"
        static let freeDetail = "Premium removes both limits and adds iCloud backup."
        static let premiumDetail = "Unlimited PDFs and folders, iCloud backup and export."
        static let lifetime = "Yours for good."
        static func renews(_ date: String) -> String { "Renews on \(date)." }
        static func ends(_ date: String) -> String { "Ends on \(date)." }
        static let pdfs = "PDFs"
        static let folders = "Folders"
        static func used(_ count: Int, of limit: Int) -> String { "\(count.formatted()) of \(limit.formatted())" }
        static func version(_ version: String) -> String { "PDF Reader \(version)" }
    }

    // MARK: - iCloud backup

    enum Cloud {
        static let backupTitle = "iCloud backup"
        static func inCloud(_ count: Int) -> String { count == 1 ? "1 PDF in iCloud" : "\(count.formatted()) PDFs in iCloud" }
        static let includesMarkup = "Includes markup"
        static let savedWithMarkup = "Markup is saved with each one"
        static let choose = "Choose PDFs to back up"
        static let backedUp = "Backed up"
        static let importAction = "Import"
        static func importLabel(_ title: String) -> String { "Import \(title)" }
        static func onThisDevice(isPad: Bool) -> String { isPad ? "On this iPad" : "On this iPhone" }
        static let loading = "Checking iCloud"

        static let emptyTitle = "Nothing in iCloud yet"
        static let emptySubtitle = "Back up a PDF and it shows up here, on all your devices."
        static let signedOutTitle = "iCloud Drive is off"
        static let signedOutSubtitle = "Open the Settings app, tap your name, then iCloud, and turn on iCloud Drive."
        static let premiumTitle = "Keep your PDFs safe"
        static let premiumSubtitle = "Premium backs up your PDFs and markup to iCloud, so you can open them on your other devices."
        static let failedTitle = "iCloud didn’t answer"
        static let actionFailedTitle = "That didn’t work"
        static let retry = "Try again"

        static func uploadingCount(_ count: Int) -> String {
            count == 1 ? "Backing up 1 PDF" : "Backing up \(count) PDFs"
        }
        static func uploaded(_ title: String) -> String { "Backed up “\(title)”" }
        static func importedTitle(_ title: String) -> String { "Imported “\(title)”" }
    }
}
