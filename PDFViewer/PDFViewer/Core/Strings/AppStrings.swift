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
        static let appName = "PureRead"
        static let tagline = "Your personal PDF library"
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
        static let searchPrompt = "Search by title or author"
        static let selectAll = "Select All"
        static let deselectAll = "Deselect All"
        static let layoutList = "List view"
        static let layoutGrid = "Grid view"
        static let clearSearch = "Clear search"
        
        static func documentCount(_ count: Int) -> String {
            count == 1 ? "1 document" : "\(count) documents"
        }

        static let selectDocumentTitle = "Select a Document"
        static let selectDocumentSubtitle = "Choose a PDF from your library to start reading."
    }
    
    // MARK: - Empty State
    
    enum EmptyState {
        static let title = "No PDFs yet"
        static let subtitle = "Import your first PDF to start reading"
        static let importButton = "Import PDF"
    }
    
    // MARK: - Filters
    
    enum Filters {
        static let all = "All"
        static let favorites = "Favorites"
        static let recent = "Recent"
        static let new = "New"
    }
    
    // MARK: - Folders
    
    enum Folders {
        static let newFolderTitle = "New Folder"
        static let folderNamePlaceholder = "Folder Name"
        static let moveToFolder = "Move to Folder"
        static let noFolder = "No Folder"
    }
    
    // MARK: - Actions
    
    enum Actions {
        static let delete = "Delete"
        static let move = "Move"
        static let deletePDF = "Delete PDF?"
        static let deleteSelectedPDFs = "Delete Selected PDFs?"
    }
    
    // MARK: - Confirmation Messages
    
    enum Confirmation {
        static func deleteConfirmation(title: String?) -> String {
            "Are you sure you want to delete '\(title ?? "this PDF")'? This action cannot be undone."
        }
        
        static func deleteMultipleConfirmation(count: Int) -> String {
            "Are you sure you want to delete \(count) selected PDFs? This action cannot be undone."
        }
    }
    
    // MARK: - PDF Info
    
    enum PDFInfo {
        static let untitledDocument = "Untitled Document"
        static let unknownAuthor = "Unknown"
        static let unknownFile = "Unknown file"
        static let pages = "Pages"
        static let opened = "Opened"
        static let justNow = "just now"
        static let noData = "No data"
        
        static func pageCount(_ count: Int) -> String {
            "\(count) Pages"
        }
    }
    
    // MARK: - Reading Mode
    
    enum ReadingMode {
        static let title = "Reading Mode"
        static let normal = "Normal"
        static let sepia = "Sepia"
        static let night = "Night"
        static let eyeComfort = "Eye Comfort"
    }
    
    // MARK: - Annotation
    
    enum Annotation {
        static let setWidth = "Set Width"
        static let savingPDF = "Saving PDF…"
    }
    
    // MARK: - AI
    
    enum AI {
        static let assistantTitle = "AI Assistant"
        static let assistantSubtitle = "What would you like to do?"
        static let explain = "Explain"
        static let askPDF = "Ask PDF"
        static let smartSearch = "Smart Search"
        static let summarize = "Summarize"
        static let explainWithAI = "Explain with AI"
        static let explainMore = "Explain More"
        static let askAboutThis = "Ask About This"
        static let searchPrompt = "What are you looking for?"
        static let exact = "Exact"
        static let smart = "Smart"
        static let sources = "Sources"
        static let basedOn = "Based on:"
        static let viewSources = "View Sources"
        static let currentPage = "Current Page"
        static let selectedText = "Selected Text"
        static let entireDocument = "Entire Document"
        static let documentSummary = "Document Summary"
        static let overview = "Overview"
        static let keyPoints = "Key Points"
        static let selectedTextPreview = "Selected Text"
        static let explanation = "Explanation"
        static let disclaimer = "AI can make mistakes. Verify important information against the original document."
        static let preparing = "Preparing this document…"
        static let retrieving = "Finding relevant sections…"
        static let generating = "Thinking…"
        static let unavailable = "On-device AI isn't available on this device."
        static let unsupported = "On-device AI requires iOS 26 or later."
        static let modelNotReady = "Apple Intelligence is still setting up on this device. Try again in a few minutes."
        static let deviceNotEligible = "This device doesn't support Apple Intelligence."
        static let assetsUnavailable = "On-device AI models aren't available yet. On Simulator, use macOS 26+ with Apple Intelligence enabled and matching Xcode/Simulator versions. On device, turn on Apple Intelligence in Settings."
        static let simulatorUnavailable = "On-device AI in Simulator requires macOS 26 or later with Apple Intelligence enabled on your Mac, plus matching Xcode and Simulator versions."
        static let errorGeneric = "Something went wrong. Try again."
        static let emptySelection = "Select some text to continue."
        static let tryAgain = "Try Again"
        static let cancel = "Cancel"
        static let noResults = "No results found."
        static let suggestedPromptsTitle = "Suggested questions"
        static let messagePlaceholder = "Message"
        
        static let suggestedPrompts = [
            "What is this document about?",
            "What are the key points?",
            "What are the important dates?",
            "What are the risks?",
            "What does this document say about payment?"
        ]
        
        static func pageLabel(_ page: Int) -> String {
            "Page \(page)"
        }
    }
    
    // MARK: - Errors
    
    enum Errors {
        static let bookmarkCreationFailed = "Bookmark creation failed"
        static let couldNotAccessResource = "Could not access security scoped resource."
        static let pickerCancelled = "Picker was cancelled."
    }

    // MARK: - Import
    
    enum Import {
        static let title = "PDF Import"
        static let importing = "Importing PDFs..."
        static let complete = "Import Complete"
        static let cancelled = "Import Cancelled"
        static let alreadyInLibrary = "Already in Library"
        static let unreadable = "This file couldn't be opened as a PDF."
        static let waiting = "Waiting..."
        static let success = "Success"
        
        static func progressCompleted(_ success: Int, _ total: Int) -> String {
            "\(success) of \(total) completed"
        }
        
        static func completeSummary(_ success: Int, _ total: Int) -> String {
            "Successfully imported \(success) out of \(total) files"
        }
        
        static func cancelledSummary(_ success: Int) -> String {
            "Import stopped after \(success) files"
        }
    }
    
    // MARK: - Viewer
    
    enum Viewer {
        static let goToPage = "Go to Page"
        static let pageNumberPlaceholder = "Page number"
        static let go = "Go"
        static let setBrightness = "Set Brightness"
        static let lineWidth = "Line Width"
        static let share = "Share"
        static let success = "Success"
        static let openLocation = "Open Location"
        
        static func totalPages(_ count: Int) -> String {
            "Total pages: \(count)"
        }
        
        static func invalidPageNumber() -> String {
            "Please enter a valid number"
        }
        
        static func pageRange(_ total: Int) -> String {
            "Page range: 1 to \(total)"
        }
        
        static func saveSuccessMessage(_ fileName: String, _ location: String) -> String {
            "\"\(fileName)\" is saved successfully at \(location)."
        }
    }
    
    // MARK: - Premium
    
    enum Premium {
        static let featureTitle = "Premium Feature"
        static let upgrade = "Upgrade"
    }
    
    // MARK: - Common
    
    enum Common {
        static let loading = "Loading…"
        static let retry = "Try Again"
    }

    // MARK: - Settings

    enum Settings {
        static let title = "Settings"
        static let appName = "PDF Viewer"
        static let heroSubtitle = "Your personal PDF library"
        static let appearance = "Appearance"
        static let theme = "Theme"
        static let themeSystem = "System"
        static let themeLight = "Light"
        static let themeDark = "Dark"
        static let themeSystemSubtitle = "Follows your device setting"
        static let themeLightSubtitle = "Always use light appearance"
        static let themeDarkSubtitle = "Always use dark appearance"
        static let subscription = "Subscription"
        static let currentPlan = "Current Plan"
        static let status = "Status"
        static let upgradePlan = "Upgrade to Premium"
        static let changePlan = "Change Plan"
        static let restorePurchases = "Restore Purchases"
        static let manageSubscription = "Manage Subscription"
        static let account = "Account"
        static let active = "Active"
        static let premiumUnlockSubtitle = "Unlimited PDFs, folders, and premium tools"
        static let restoring = "Restoring…"
        static let restoreSuccess = "Purchases restored successfully."
        static let restoreNothingFound = "No previous purchases were found for this Apple Account."
        static let restoreError = "Could not restore purchases. Please try again."
        static let renewsOn = "Renews on"
        static let expiresOn = "Expires on"
        static let lifetimeAccess = "Lifetime access"
        static let freePlan = "Free"
        static let themeSectionHint = "Choose how the app looks on this device"
        static let backupSubtitle = "Back up PDFs and annotations to iCloud"
        static let accountSubtitle = "Purchases and billing"
        
        static let premiumFeatures = [
            "Unlimited PDFs & folders",
            "iCloud backup with annotations",
            "Export, favorites & go to page",
            "Full annotation history"
        ]
    }

    // MARK: - iCloud Sync

    enum Cloud {
        static let backupTitle = "iCloud Backup"
        static let browseTitle = "iCloud Backup"
        static let uploadAction = "Upload"
        static let importAction = "Import"
        static let imported = "Imported"
        static let emptyTitle = "Nothing in iCloud yet"
        static let emptySubtitle = "Select PDFs in your library and tap Upload to back them up here."
        static let signedOutTitle = "Sign in to iCloud"
        static let signedOutSubtitle = "Turn on iCloud Drive in Settings to back up and sync your PDFs across devices."
        static let premiumTitle = "iCloud Backup is Premium"
        static let premiumSubtitle = "Upgrade to back up your PDFs — with annotations — to iCloud and restore them on any device."
        static let premiumUpgrade = "Upgrade to Premium"
        static let loading = "Loading your iCloud library…"
        static let retry = "Try Again"
        static let uploadRestricted = "Upgrade to Premium to back up your PDFs to iCloud."

        static func uploadingCount(_ count: Int) -> String {
            count == 1 ? "Uploading 1 file to iCloud…" : "Uploading \(count) files to iCloud…"
        }

        static func uploaded(_ title: String) -> String {
            "Backed up '\(title)'"
        }

        static func importedTitle(_ title: String) -> String {
            "Imported '\(title)'"
        }
        
        static let includesAnnotations = "Includes annotations"
    }
}
