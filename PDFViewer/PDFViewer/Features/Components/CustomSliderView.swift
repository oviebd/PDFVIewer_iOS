//
//  CustomSliderView.swift
//  PDFViewer
//
//  Created by Habibur_Periscope on 29/5/25.
//

import SwiftUI

struct CustomSliderView: View {
    var title: String
    var startValue: CGFloat
    var endValue: CGFloat
    @State var currentValue: CGFloat
    var iconName: String
    var iconColor: Color
    var onSliderChange: ((Double) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.lg) {
            Text(title)
                .font(AppFonts.headline)
                .foregroundColor(AppColors.textPrimary)

            HStack(spacing: AppSpacing.sm) {
                ZStack(alignment: .bottom) {
                    Image(systemName: iconName)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: AppSpacing.colorIndicatorMedium, height: AppSpacing.colorIndicatorMedium)
                        .foregroundColor(AppColors.textTertiary)

                    Image(systemName: iconName)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: AppSpacing.colorIndicatorMedium, height: AppSpacing.colorIndicatorMedium)
                        .foregroundColor(iconColor)
                        .mask(
                            Rectangle()
                                .frame(height: getProgress() * AppSpacing.colorIndicatorMedium)
                                .offset(y: (1 - getProgress()) * (AppSpacing.colorIndicatorMedium / 2))
                        )
                }

                Slider(value: Binding(
                    get: { currentValue },
                    set: { newValue in
                        currentValue = newValue
                        onSliderChange?(newValue)
                    }
                ), in: startValue...endValue, step: 1)
                .tint(iconColor)

                Text("\(Int(currentValue))")
                    .font(AppFonts.metadata)
                    .foregroundColor(AppColors.textSecondary)
                    .frame(width: AppSpacing.xxxl, alignment: .trailing)
            }
        }
    }
    
    private func getProgress() -> CGFloat {
        max(0, min(1, endValue != startValue ? (currentValue - startValue) / (endValue - startValue) : 0))
    }
}

#Preview {
    CustomSliderView(
        title: AppStrings.Viewer.lineWidth,
        startValue: 2,
        endValue: 50,
        currentValue: 25,
        iconName: AppImages.lineSettings,
        iconColor: AppColors.primary
    )
    .padding()
}
