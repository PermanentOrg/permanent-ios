//
//  FileInfoRowTests.swift
//  PermanentTests
//
//  Created by Lucian Cerbu on 28.10.2026.
//

import Foundation
import SwiftUI
import Testing
import UIKit
@testable import Permanent

/// The Info tab's row: its text, icon, VoiceOver reading and height in both styles.
@MainActor
struct FileInfoRowTests {
    typealias Kind = FileInfoRowModel.Kind
    typealias Style = FileInfoRowModel.Style

    private let values: [Kind: String] = [
        .name: "August_Hike_003", .description: "Picnic", .date: "October 23, 1985 • 5PM", .location: "Yamanakako, Japan"
    ]
    private let titles: [Kind: String] = [.name: "Name", .description: "Description", .date: "Date", .location: "Location"]
    private let placeholders: [Kind: String] = [
        .name: "", .description: "Add description...", .date: "Add date and time...", .location: "Add coordinates..."
    ]
    private let defaultSize = UITraitCollection(preferredContentSizeCategory: .large)

    @Test("A boxed row with a value shows it in white with a pencil, and reads as a button with the edit hint", arguments: Kind.allCases)
    func boxedSetRow(kind: Kind) throws {
        let value = try #require(values[kind])
        let row = FileInfoRowModel(kind: kind, value: value, style: .boxed)

        #expect(row.isSet)
        #expect(row.title == titles[kind])
        #expect(row.text == value)
        #expect(row.iconName == "square.and.pencil")
        #expect(row.isButton)
        #expect(row.accessibilityLabel == "\(titles[kind] ?? ""), \(value)")
        #expect(row.accessibilityHint == "Double tap to edit")
    }

    @Test("An empty boxed row shows its placeholder with a plus", arguments: Kind.allCases)
    func boxedEmptyRow(kind: Kind) {
        for value in [nil, ""] {
            let row = FileInfoRowModel(kind: kind, value: value, style: .boxed)

            #expect(!row.isSet)
            #expect(row.text == placeholders[kind])
            #expect(row.iconName == "plus")
            #expect(row.isButton)
            #expect(row.accessibilityLabel == "\(titles[kind] ?? ""), \(placeholders[kind] ?? "")")
        }
    }

    @Test("A complex Date row has only the Date label, From and To lines with their marks, and reads as a button in both styles", arguments: Style.allCases)
    func complexDateRow(style: Style) {
        let complexDate = ComplexDateText("1985-10-23~/1985-11-23?", timeZone: TimeZone(secondsFromGMT: 0) ?? .current)
        let row = FileInfoRowModel(kind: .date, value: complexDate.infoText, style: style, complexDate: complexDate)

        #expect(row.valueLineCount == 2)
        #expect(row.iconName == (style == .boxed ? "square.and.pencil" : "info.circle"))
        #expect(row.isButton)
        #expect(row.accessibilityLabel == "Date, From c. October 23, 1985, To November 23, 1985 ?")
        #expect(row.accessibilityHint == "Opens a message")
        #expect(FileInfoRowModel.height(for: style, lines: 2, compatibleWith: defaultSize)
            == FileInfoRowModel.height(for: style, compatibleWith: defaultSize) + 32)
    }

    @Test("A plain row has no icon, no hint and is not a button", arguments: Kind.allCases)
    func plainRow(kind: Kind) throws {
        let value = try #require(values[kind])
        let row = FileInfoRowModel(kind: kind, value: value, style: .plain)

        #expect(row.text == value)
        #expect(row.iconName == nil)
        #expect(!row.isButton)
        #expect(row.accessibilityLabel == "\(titles[kind] ?? ""), \(value)")
        #expect(row.accessibilityHint == nil)
    }

    @Test("Name and description are typed in place; date and location open a screen")
    func typedKinds() {
        #expect(FileInfoRowModel(kind: .name, value: "A", style: .boxed).isTyped)
        #expect(FileInfoRowModel(kind: .description, value: "A", style: .boxed).isTyped)
        #expect(!FileInfoRowModel(kind: .date, value: "A", style: .boxed).isTyped)
        #expect(!FileInfoRowModel(kind: .location, value: "A", style: .boxed).isTyped)
    }

    @Test("A boxed row is 72 pt and a plain row 48 pt at the default text size, and both grow with it")
    func heights() {
        let larger = UITraitCollection(preferredContentSizeCategory: .extraExtraExtraLarge)

        #expect(FileInfoRowModel.height(for: .boxed, compatibleWith: defaultSize) == 72)
        #expect(FileInfoRowModel.height(for: .plain, compatibleWith: defaultSize) == 48)
        #expect(FileInfoRowModel.height(for: .boxed, hasMap: true, compatibleWith: defaultSize) == 244)
        #expect(FileInfoRowModel.height(for: .plain, hasMap: true, compatibleWith: defaultSize) == 220)
        #expect(FileInfoRowModel.height(for: .boxed, compatibleWith: larger) > 72)
        #expect(FileInfoRowModel.height(for: .plain, compatibleWith: larger) > 48)
        #expect(FileInfoRowModel.rowSpacing(for: .boxed) == 16)
        #expect(FileInfoRowModel.rowSpacing(for: .plain) == 24)
    }

    // MARK: - The place line

    private let westin = FileInfoRowModel.Place(
        name: "The Westin Houston Downtown", address: "1520 Texas Ave, Houston, Texas 77002, United States of America", addressLines: 2
    )

    @Test("A boxed Location row with a place has two buttons: the coordinates, then the place with a pencil")
    func boxedPlaceLine() {
        var row = FileInfoRowModel(kind: .location, value: "48.858370, 2.294481", style: .boxed)
        row.place = westin

        #expect(row.hasPlaceButton)
        #expect(row.text == "48.858370, 2.294481")
        #expect(row.iconName == "square.and.pencil")
        #expect(row.placeIconName == "square.and.pencil")
        #expect(row.accessibilityLabel == "Location, 48.858370, 2.294481")
        #expect(row.placeAccessibilityLabel
            == "Place and address, The Westin Houston Downtown, 1520 Texas Ave, Houston, Texas 77002, United States of America")
        #expect(westin.textLines == 3)
    }

    @Test("A boxed Location row with no place asks for one with a plus, under its own coordinates line")
    func boxedEmptyPlaceLine() {
        var row = FileInfoRowModel(kind: .location, value: nil, style: .boxed)
        row.place = FileInfoRowModel.Place()

        #expect(row.text == "Add coordinates...")
        #expect(row.iconName == "plus")
        #expect(row.placePlaceholder == "Add a place or address...")
        #expect(row.placeIconName == "plus")
        #expect(row.placeAccessibilityLabel == "Place and address, Add a place or address...")
        #expect(row.place?.textLines == 0)
    }

    @Test("A plain Location row with a place is one element that reads the coordinates, then the place")
    func plainPlaceLine() {
        var row = FileInfoRowModel(kind: .location, value: "48.858370, 2.294481", style: .plain)
        row.place = FileInfoRowModel.Place(name: "Old family farm", address: "Houston")

        #expect(!row.hasPlaceButton)
        #expect(!row.isButton)
        #expect(row.accessibilityLabel == "Location, 48.858370, 2.294481, Old family farm, Houston")

        var placeOnly = FileInfoRowModel(kind: .location, value: nil, style: .plain)
        placeOnly.place = FileInfoRowModel.Place(name: "Old family farm")
        #expect(placeOnly.accessibilityLabel == "Location, Old family farm")
    }

    @Test("A row with no place line is as it was: one value line and no place button", arguments: Style.allCases)
    func noPlaceLine(style: Style) {
        let row = FileInfoRowModel(kind: .location, value: "Yamanakako, Japan", style: style)

        #expect(row.place == nil)
        #expect(!row.hasPlaceButton)
        #expect(row.accessibilityLabel == "Location, Yamanakako, Japan")
    }

    @Test("The place line adds a thin line and its text lines to a boxed row; a plain row counts only lines with a value")
    func locationHeights() {
        let boxed = { FileInfoRowModel.locationHeight(for: .boxed, hasCoordinates: $0, placeLines: $1, hasMap: $2, compatibleWith: defaultSize) }
        let plain = { FileInfoRowModel.locationHeight(for: .plain, hasCoordinates: $0, placeLines: $1, hasMap: $2, compatibleWith: defaultSize) }

        #expect(boxed(false, 0, false) == 121, "coordinates line, 12, thin line, 12, the placeholder line")
        #expect(boxed(true, 1, false) == 121)
        #expect(boxed(true, 3, true) == 341)
        #expect(plain(true, 0, false) == 48)
        #expect(plain(false, 2, false) == 72)
        #expect(plain(true, 3, true) == 300)
    }

    @Test("A short address takes one line and a long one wraps, three lines at most")
    func addressLines() {
        let count = { FileInfoRowModel.addressLineCount($0, rowWidth: 342, style: .boxed, compatibleWith: defaultSize) }

        #expect(count("Houston") == 1)
        #expect(count("1520 Texas Ave, Houston, Texas 77002, United States of America") == 2)
        #expect(count(String(repeating: "Saint Vincent and the Grenadines, ", count: 12)) == 3)
    }

    @Test("A hosted Location row with the place line is as tall as its model says", arguments: Style.allCases)
    func hostedPlaceRowMatchesTheModelHeight(style: Style) {
        var model = FileInfoRowModel(kind: .location, value: "48.858370, 2.294481", style: style)
        let address = "1520 Texas Ave, Houston, Texas 77002, United States of America"
        let width: CGFloat = 342
        let host = UIHostingController(rootView: FileInfoRow(model: model))
        host.loadViewIfNeeded()
        let lines = FileInfoRowModel.addressLineCount(address, rowWidth: width, style: style, compatibleWith: host.traitCollection)
        model.place = FileInfoRowModel.Place(name: "The Westin Houston Downtown", address: address, addressLines: lines)
        host.rootView = FileInfoRow(model: model)

        let fitted = host.sizeThatFits(in: CGSize(width: width, height: 1000)).height
        let expected = FileInfoRowModel.locationHeight(
            for: style, hasCoordinates: true, placeLines: 1 + lines, hasMap: false, compatibleWith: host.traitCollection
        )

        #expect(abs(fitted - expected) <= 1, "fitted \(fitted), model \(expected)")
    }

    @Test("A hosted row is as tall as its model says", arguments: Style.allCases)
    func hostedRowMatchesTheModelHeight(style: Style) {
        let model = FileInfoRowModel(kind: .name, value: "August_Hike_003", style: style)
        // Measured outside a window, where no safe area is added to the row.
        let host = UIHostingController(rootView: FileInfoRow(model: model))
        host.loadViewIfNeeded()

        let fitted = host.sizeThatFits(in: CGSize(width: 342, height: 1000)).height
        let expected = FileInfoRowModel.height(for: style, compatibleWith: host.traitCollection)

        #expect(abs(fitted - expected) <= 1, "fitted \(fitted), model \(expected)")
    }
}
