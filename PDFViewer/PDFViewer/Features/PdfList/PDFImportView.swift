//
//  PDFImportView.swift
//  PDFViewer
//
//  Created by Antigravity on 8/2/26.
//

import SwiftUI

struct PDFImportView: View {
    @StateObject var viewModel: PDFImportViewModel
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if viewModel.isImporting {
                    VStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .stroke(AppColors.primary.opacity(0.15), lineWidth: 8)
                                .frame(width: 80, height: 80)
                            
                            ProgressView()
                                .scaleEffect(1.5)
                        }
                        
                        VStack(spacing: 4) {
                            Text(viewModel.currentlyImportingItem?.fileName ?? "Importing PDFs...")
                                .font(.headline)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                            
                            Text("\(viewModel.successCount) of \(viewModel.totalCount) completed")
                                .font(.subheadline)
                                .foregroundColor(AppColors.textSecondary)
                        }
                    }
                    .padding(.vertical, 32)
                    .frame(maxWidth: .infinity)
                    .background(AppColors.surfaceLight)
                } else if viewModel.isCompleted {
                    VStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 64))
                            .foregroundColor(AppColors.success)
                            .shadow(color: AppColors.success.opacity(0.2), radius: 10, x: 0, y: 5)
                        
                        VStack(spacing: 4) {
                            Text("Import Complete")
                                .font(.title2.bold())
                            
                            Text("Successfully imported \(viewModel.successCount) out of \(viewModel.totalCount) files")
                                .font(.subheadline)
                                .foregroundColor(AppColors.textSecondary)
                        }
                    }
                    .padding(.vertical, 32)
                    .frame(maxWidth: .infinity)
                    .background(AppColors.surfaceLight)
                } else if viewModel.isCancelled {
                    VStack(spacing: 12) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 64))
                            .foregroundColor(AppColors.warning)
                            .shadow(color: AppColors.warning.opacity(0.2), radius: 10, x: 0, y: 5)
                        
                        VStack(spacing: 4) {
                            Text("Import Cancelled")
                                .font(.title2.bold())
                            
                            Text("Import stopped after \(viewModel.successCount) files")
                                .font(.subheadline)
                                .foregroundColor(AppColors.textSecondary)
                        }
                    }
                    .padding(.vertical, 32)
                    .frame(maxWidth: .infinity)
                    .background(AppColors.surfaceLight)
                }
                
                Divider()
                
                List(viewModel.importItems) { item in
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(AppColors.buttonBackground)
                                .frame(width: 40, height: 40)
                            
                            Image(systemName: "doc.fill")
                                .foregroundColor(AppColors.primary.opacity(0.75))
                        }
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.fileName)
                                .font(.system(.body, design: .rounded))
                                .fontWeight(.medium)
                                .lineLimit(1)
                            
                            if case let .failed(error) = item.status {
                                Text(error)
                                    .font(.caption)
                                    .foregroundColor(AppColors.error)
                            } else if item.status == .duplicate {
                                Text("Already in Library")
                                    .font(.caption)
                                    .foregroundColor(AppColors.warning)
                            } else if item.status == .pending {
                                Text("Waiting...")
                                    .font(.caption)
                                    .foregroundColor(AppColors.textSecondary)
                            } else if item.status == .success {
                                Text("Success")
                                    .font(.caption)
                                    .foregroundColor(AppColors.success)
                            }
                        }
                        
                        Spacer()
                        
                        if item.status == .importing {
                            ProgressView()
                        } else {
                            Image(systemName: item.status.iconName)
                                .foregroundColor(item.status.iconColor)
                                .font(.title3)
                        }
                    }
                    .padding(.vertical, 4)
                    .listRowSeparator(.visible)
                }
                .listStyle(.plain)
            }
            .navigationTitle("PDF Import")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if viewModel.isImporting {
                        Button(AppStrings.Navigation.cancel) {
                            viewModel.cancelImport()
                        }
                        .foregroundColor(AppColors.error)
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    if viewModel.isCompleted || viewModel.isCancelled {
                        Button(AppStrings.Navigation.done) {
                            dismiss()
                        }
                        .fontWeight(.bold)
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }
            }
            .onAppear {
                viewModel.startImport()
            }
        }
    }
}
