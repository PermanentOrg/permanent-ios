//
//  QuotaExceededAlertTests.swift
//  PermanentTests
//
//  Created by Lucian Cerbu on 03.12.2026.
//

import XCTest
@testable import Permanent

@MainActor
final class QuotaExceededAlertTests: XCTestCase {
    func testAlert_ShowsTheFullArchiveText() {
        let alert = UIViewController.quotaExceededAlert()

        XCTAssertEqual(alert.title, "Storage Balance Exceeded")
        XCTAssertEqual(alert.message, "Your archive is full. New uploads are paused.")
        XCTAssertEqual(alert.preferredStyle, .alert)
    }

    func testAlert_HasOnlyAnOKButton() {
        let alert = UIViewController.quotaExceededAlert()

        XCTAssertEqual(alert.actions.count, 1)
        XCTAssertEqual(alert.actions.first?.title, "OK")
        XCTAssertEqual(alert.actions.first?.style, .default)
    }

    func testAlert_TextHasNoBuyWording() {
        let alert = UIViewController.quotaExceededAlert()
        let text = [alert.title, alert.message, alert.actions.first?.title]
            .compactMap { $0 }
            .joined(separator: " ")
            .lowercased()

        for word in ["add storage", "buy", "upgrade", "purchase", "donat"] {
            XCTAssertFalse(text.contains(word), "The alert must not say \"\(word)\".")
        }
    }
}
