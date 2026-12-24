//
//  AnnotationViewModel.swift
//  PDFViewer
//
//  Created by Antigravity on 12/2/26.
//

import Combine
import PDFKit
import SwiftUI

class AnnotationViewModel: ObservableObject {
    /// What the next stroke looks like. `.none` while reading.
    @Published var annotationSettingData: PDFAnnotationSetting = .noneData()
    @Published var canUndo: Bool = false
    @Published var canRedo: Bool = false

    @Published var isExportingPDF: Bool = false
    /// The exported copy, ready to share.
    @Published var shareURL: URL?
    @Published var exportFailed = false

    var tool: AnnotationTool { annotationSettingData.annotationTool }

    // MARK: - Subscription Check
    private let subscriptionManager = SubscriptionManager.shared
    var onPremiumRestricted: (() -> Void)?
    
    private let actions: PDFKitViewActions
    private var currentPDF: URL?
    /// Receives the serialized drawings. The document record has one owner, the viewer's view
    /// model: two copies of it used to overwrite each other's markup and page.
    var onSave: ((Data) -> Void)?

    init(currentPDF: URL?, actions: PDFKitViewActions) {
        self.currentPDF = currentPDF
        self.actions = actions
        
        setupBindings()
    }
    
    private func setupBindings() {
        actions.$canUndo
            .receive(on: RunLoop.main)
            .assign(to: &$canUndo)

        actions.$canRedo
            .receive(on: RunLoop.main)
            .assign(to: &$canRedo)
            
        actions.onAnnotationEditFinished = { [weak self] in
             self?.autoSaveAnnotations()
        }
    }
    
    func select(_ tool: AnnotationTool, in tools: DrawingToolManager) {
        tools.use(tool)
        annotationSettingData = tools.setting(for: tool)
    }

    func set(color: MarkupColor, in tools: DrawingToolManager) {
        // The eraser has no color: picking one means you want to draw again.
        let target = tool.hasColor ? tool : tools.lastTool
        tools.set(color: color, for: target)
        select(target, in: tools)
    }

    func set(width: CGFloat, in tools: DrawingToolManager) {
        guard tool.hasColor else { return }
        tools.set(width: width, for: tool)
        annotationSettingData = tools.setting(for: tool)
    }

    /// Puts the tools away and saves.
    func finish() {
        annotationSettingData = .noneData()
        actions.savePendingChanges()
    }

    func undo() {
        actions.undo()
    }

    func redo() {
        actions.redo()
    }

    func autoSaveAnnotations() {
        guard let url = currentPDF, let data = PDFAnnotationManager().getSerializedAnnotations(for: url) else { return }
        onSave?(data)
    }

    func exportPdf() {
        guard subscriptionManager.isExportAllowed else {
            onPremiumRestricted?()
            return
        }
        
        guard currentPDF != nil else { return }
        isExportingPDF = true
        actions.savePendingChanges()
        actions.exportAnnotatedPdf { [weak self] savedURL in
            DispatchQueue.main.async {
                self?.isExportingPDF = false
                self?.shareURL = savedURL
                self?.exportFailed = savedURL == nil
            }
        }
    }
}
