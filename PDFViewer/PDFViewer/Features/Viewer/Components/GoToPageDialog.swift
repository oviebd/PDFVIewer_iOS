//
//  GoToPageDialog.swift
//  PDFViewer
//
//  Created by Antigravity on 13/2/26.
//

import SwiftUI

struct GoToPageDialog: View {
    @Binding var isPresented: Bool
    let totalPages: Int
    let onGo: (Int) -> Void

    @State private var inputPage: String = ""
    @State private var errorMessage: String? = nil

    var body: some View {
        AppModalContainer(isPresented: $isPresented) {
            AppModalCard {
                VStack(spacing: AppSpacing.lg) {
                    Text(AppStrings.Viewer.goToPage)
                        .font(AppFonts.modalTitle)
                        .foregroundColor(AppColors.textPrimary)

                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        TextField(AppStrings.Viewer.pageNumberPlaceholder, text: $inputPage)
                            .keyboardType(.numberPad)
                            .padding(AppSpacing.md)
                            .background(AppColors.surfaceSecondary)
                            .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusSM, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusSM, style: .continuous)
                                    .stroke(errorMessage != nil ? AppColors.error : AppColors.separator, lineWidth: AppSpacing.borderNormal)
                            )
                            .foregroundColor(AppColors.textPrimary)

                        HStack {
                            Text(AppStrings.Viewer.totalPages(totalPages))
                                .captionStyle()
                            
                            Spacer()
                            
                            if let error = errorMessage {
                                Text(error)
                                    .font(AppFonts.caption)
                                    .foregroundColor(AppColors.error)
                            }
                        }
                    }

                    HStack(spacing: AppSpacing.md) {
                        AppSecondaryButton(title: AppStrings.Navigation.cancel, isFullWidth: true) {
                            isPresented = false
                        }
                        
                        AppPrimaryButton(title: AppStrings.Viewer.go, isFullWidth: true) {
                            validateAndGo()
                        }
                    }
                }
            }
        }
    }

    private func validateAndGo() {
        guard let page = Int(inputPage) else {
            errorMessage = AppStrings.Viewer.invalidPageNumber()
            return
        }

        if page < 1 || page > totalPages {
            errorMessage = AppStrings.Viewer.pageRange(totalPages)
        } else {
            errorMessage = nil
            AppHaptics.success()
            onGo(page)
            isPresented = false
        }
    }
}

#Preview {
    GoToPageDialog(isPresented: .constant(true), totalPages: 10) { page in
        print("Go to page \(page)")
    }
}
