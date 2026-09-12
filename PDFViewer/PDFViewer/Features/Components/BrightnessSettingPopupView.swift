//
//  BrightnessSettingPopupView.swift
//  PDFViewer
//
//  Created by Habibur_Periscope on 29/5/25.
//

import SwiftUI

struct BrightnessSettingPopupView: View {
    @Binding var showPalette: Bool
    @State var value: CGFloat

    var onDataChanged: ((CGFloat) -> Void)?

    var body: some View {
        VStack(spacing: AppSpacing.md) {
            CustomSliderView(
                title: AppStrings.Viewer.setBrightness,
                startValue: 20,
                endValue: 100,
                currentValue: value,
                iconName: AppImages.brightness,
                iconColor: AppColors.brandSecondary
            ) { newValue in
                value = newValue
                onDataChanged?(value)
            }
        }
        .padding(AppSpacing.md)
        .appScreenBackground()
    }
}

#Preview {
    BrightnessSettingPopupView(showPalette: .constant(false), value: 50)
}
