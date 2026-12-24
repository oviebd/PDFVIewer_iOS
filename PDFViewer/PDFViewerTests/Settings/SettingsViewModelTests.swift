//
//  SettingsViewModelTests.swift
//  PDFViewerTests
//

import XCTest
@testable import PDFViewer

@MainActor
final class SettingsViewModelTests: XCTestCase {
    func test_planDetail_saysWhenItRenewsOrEnds() {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let text = date.formatted(date: .long, time: .omitted)
        XCTAssertEqual(SettingsViewModel.detail(isPremium: false, expires: nil, renews: false), AppStrings.Settings.freeDetail)
        XCTAssertTrue(SettingsViewModel.detail(isPremium: true, expires: date, renews: true).hasSuffix("Renews on \(text)."))
        XCTAssertTrue(SettingsViewModel.detail(isPremium: true, expires: date, renews: false).hasSuffix("Ends on \(text)."))
        XCTAssertTrue(SettingsViewModel.detail(isPremium: true, expires: nil, renews: false).hasSuffix(AppStrings.Settings.lifetime))
    }
}
