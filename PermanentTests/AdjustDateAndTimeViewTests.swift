//
//  AdjustDateAndTimeViewTests.swift
//  PermanentTests
//
//  Created by Lucian Cerbu on 28.10.2026.
//

import Foundation
import SwiftUI
import Testing
import UIKit
@testable import Permanent

/// The "Adjust date and time" sheet: it renders empty, prefilled and with each native picker, opens on the files'
/// common date, takes digits the way a member types them, and names its fields and pill for VoiceOver.
@MainActor
struct AdjustDateAndTimeViewTests {
    // MARK: - Rendering

    @Test("The sheet renders empty for an undated record")
    func rendersEmpty() throws {
        let viewModel = try viewModel(for: [child(#""recordId": "301", "archiveId": "5""#)])

        let host = render(EditDateAndTimeView(viewModel: viewModel))

        #expect(host.view != nil)
        #expect(viewModel.entry.isEmpty)
        #expect(viewModel.entry.preview == nil)
    }

    @Test("The sheet renders prefilled from a record's displayTime, with its preview line")
    func rendersPrefilled() throws {
        let viewModel = try viewModel(for: [child(#""recordId": "301", "archiveId": "5", "displayTime": "1985-10-23T17:00:00""#)])

        let host = render(EditDateAndTimeView(viewModel: viewModel))

        #expect(host.view != nil)
        #expect([viewModel.entry.year, viewModel.entry.month, viewModel.entry.day] == ["1985", "10", "23"])
        #expect([viewModel.entry.hour, viewModel.entry.minute, viewModel.entry.second] == ["05", "00", "00"])
        #expect(viewModel.entry.format == .pm)
        #expect(viewModel.entry.preview == "October 23, 1985 • 5PM")
    }

    // MARK: - More options

    @Test("The simple view offers More options, and the row opens the full view")
    func moreOptionsRowOpensTheFullView() throws {
        let viewModel = try fullViewModel(displayTime: "1985-10-23")

        #expect(viewModel.offersMoreOptions)
        #expect(!viewModel.showsOptions)
        #expect(MoreOptionsRow.title(isOpen: false) == "More options")
        #expect(MoreOptionsRow.title(isOpen: true) == "Fewer options")
        #expect(render(EditDateAndTimeView(viewModel: viewModel)).view != nil)

        viewModel.showsOptions = true

        #expect(render(EditDateAndTimeView(viewModel: viewModel)).view != nil)
        #expect(render(MoreOptionsRow(isOpen: true) {}).view != nil)
    }

    @Test("The sheet opens in the full view for a qualifier, an unknown date or a range, and simple otherwise", arguments: [
        ("1985-10-23~", true), ("XXXX-XX-XX", true), ("1985-10-23/1985-11-23", true), ("1985-10-23/..", true),
        ("1985-10-23", false), ("1985-10-23T17:00:00+01:00", false)
    ])
    func opensFullForAStage2Record(displayTime: String, opensFull: Bool) throws {
        let viewModel = try fullViewModel(displayTime: displayTime)

        #expect(viewModel.showsOptions == opensFull)
        #expect(viewModel.range.edtfString == displayTime)
        #expect(render(EditDateAndTimeView(viewModel: viewModel)).view != nil)
    }

    @Test("A shared record keeps the simple sheet: no More options row and no full view")
    func sharedRecordKeepsTheSimpleSheet() throws {
        let viewModel = try fullViewModel(displayTime: "1985-10-23", archiveId: 9)

        #expect(!viewModel.offersMoreOptions)
        #expect(!viewModel.showsOptions)
        #expect(!viewModel.range.isRange)
        #expect(viewModel.entry.preview == "October 23, 1985")
        #expect(render(EditDateAndTimeView(viewModel: viewModel)).view != nil)
    }

    @Test("Use a date range adds the To boxes with the caps label, and the line under the title joins both sides")
    func rangeAddsTheToBoxes() throws {
        let viewModel = try fullViewModel(displayTime: "1985-10-23")
        viewModel.showsOptions = true

        viewModel.setRange(on: true)
        #expect(viewModel.range.isRange)
        #expect(viewModel.endEntry.isEmpty)
        #expect(viewModel.range.preview == "Oct. 23, 1985 —")

        viewModel.endEntry.year = "1985"
        viewModel.endEntry.month = "11"
        viewModel.endEntry.day = "23"
        viewModel.toggle(.approximate, on: true, side: .start)

        #expect(viewModel.range.preview == "~ Oct. 23, 1985 — Nov. 23, 1985")
        #expect("RangeFrom".localized() == "From")
        #expect("RangeTo".localized() == "To")
        #expect(render(RangeSideLabel(title: "RangeTo".localized())).view != nil)
        #expect(render(RangeSideLabel(title: "RangeFrom".localized()) {}).view != nil)
        #expect(String(format: "ClearRangeSide".localized(), "From") == "Clear From")
        #expect(render(EditDateAndTimeView(viewModel: viewModel)).view != nil)

        viewModel.setRange(on: false)
        #expect(!viewModel.range.isRange)
        #expect(viewModel.endEntry.isEmpty, "with the range off the To side reads empty and takes no digits")
    }

    @Test("Each switch has a name, an on or off value and the button trait, and renders on, off and greyed")
    func switchesAreNamed() {
        let names = ["UseADateRange", "DateApproximate", "DateUncertain", "DateUnknown"].map { $0.localized() }

        #expect(names == ["Use a date range", "Approximate", "Uncertain", "Unknown"])
        #expect(OptionToggleRow.spokenValue(isOn: true) == "On")
        #expect(OptionToggleRow.spokenValue(isOn: false) == "Off")
        #expect(OptionToggleRow.traits.contains(.isButton))
        #expect(OptionToggleRow.switchSize == CGSize(width: 36, height: 20))
        #expect(OptionToggleRow.lineHeight == 24)
        #expect(render(OptionToggleRow(title: names[1], isOn: true) { _ in }).view != nil)
        #expect(render(OptionToggleRow(title: names[2], isOn: false, isEnabled: false) { _ in }).view != nil)
    }

    @Test("A symbol greys the clock and Unknown greys the whole side; both render and come back")
    func greyedStates() throws {
        let viewModel = try fullViewModel(displayTime: "1985-10-23T17:00:00")
        viewModel.showsOptions = true

        viewModel.toggle(.approximate, on: true)
        #expect(!viewModel.entry.hasTime)
        #expect(viewModel.entry.qualifiers.symbol == "~")
        #expect(viewModel.range.preview == "~ October 23, 1985")
        #expect(render(EditDateAndTimeView(viewModel: viewModel)).view != nil)

        viewModel.toggle(.unknown, on: true)
        #expect(viewModel.entry.isEmpty)
        #expect(viewModel.range.preview == "Unknown")
        #expect(render(EditDateAndTimeView(viewModel: viewModel)).view != nil)
        #expect(render(TimeZoneRow(zone: nil, wallClock: viewModel.entry.offsetClock(), isEnabled: false) {}).view != nil)

        viewModel.toggle(.unknown, on: false)
        viewModel.toggle(.approximate, on: false)
        #expect(viewModel.range.edtfString == "1985-10-23T17:00:00")
    }

    @Test("An end at the start shows its reason under the title, and Clear on a side empties that side and the reason")
    func errorLineAndClear() throws {
        let viewModel = try fullViewModel(displayTime: "1985-10-23/1985-10-23")

        #expect(viewModel.validation == "The end must come after the start")
        #expect(render(EditDateAndTimeView(viewModel: viewModel)).view != nil)

        viewModel.clear(.end)

        #expect(viewModel.validation == nil)
        #expect(viewModel.range.edtfString == "1985-10-23/..")
        #expect(viewModel.canSave)

        viewModel.clear(.start)

        #expect(viewModel.range.isEmpty)
        #expect(!viewModel.canSave, "Save needs a date")
    }

    @Test("The date sheet and the wheel card render on their own")
    func rendersPickers() throws {
        let entry = DateTimeEntry(displayTime: "1985-10-23T17:00:00", legacy: nil)
        let range = try #require(Calendar.current.date(from: DateComponents(year: 1900)))...Date()

        let dateSheet = render(PickADateSheet(selection: entry.pickerDate(), range: range) { _ in })
        let wheels = render(TimeWheelCard(entry: .constant(entry)))

        #expect(dateSheet.view != nil)
        #expect(wheels.view != nil)
    }

    @Test("UIKit gets the sheet with the design's corner radius and no bar look")
    func hostHasSheetCorners() throws {
        let file = try child(#""recordId": "301", "archiveId": "5""#)
        let barBefore = UINavigationBar.appearance().standardAppearance.backgroundColor

        let host = EditDateAndTimeView.host(for: file) { _ in }

        #expect(host.sheetPresentationController?.preferredCornerRadius == EditDateAndTimeView.sheetCornerRadius)
        #expect(UINavigationBar.appearance().standardAppearance.backgroundColor == barBefore, "the sheet leaves the bar look as it found it")
    }

    // MARK: - Common date

    @Test("Files that share a date open on it; files that differ open empty; an undated file is left out")
    func commonDate() throws {
        let dated = try child(#""recordId": "301", "archiveId": "5", "displayTime": "1985-10""#)
        let same = try child(#""recordId": "302", "archiveId": "5", "displayTime": "1985-10""#)
        let other = try child(#""recordId": "303", "archiveId": "5", "displayTime": "2001-02-03""#)
        let undated = try child(#""recordId": "304", "archiveId": "5""#)

        #expect(EditDateAndTimeViewModel.commonEntry(for: [dated, same], full: true).edtfString == "1985-10")
        #expect(EditDateAndTimeViewModel.commonEntry(for: [dated, other]).isEmpty)
        #expect(EditDateAndTimeViewModel.commonEntry(for: [dated, undated]).edtfString == "1985-10")
        #expect(EditDateAndTimeViewModel.commonEntry(for: [undated]).isEmpty)
        #expect(EditDateAndTimeViewModel.commonEntry(for: []).isEmpty)
    }

    // MARK: - VoiceOver

    @Test("Every field has a name and a placeholder, and the pill reads its format with a hint")
    func accessibilityStrings() {
        let fields = DateTimeEntry.Field.allCases

        #expect(fields.map(\.label) == ["Year", "Month", "Day", "Hour", "Minute", "Second"])
        #expect(fields.map(\.placeholder) == ["YYYY", "MM", "DD", "hh", "mm", "ss"])
        #expect(fields.map(\.limit) == [4, 2, 2, 2, 2, 2])
        #expect(fields.map(\.next) == [.month, .day, nil, .minute, .second, nil])
        #expect("TimeFormatLabel".localized() == "Time format")
        #expect("TimeFormatHint".localized() == "Double tap to change")
        #expect("TimeFormat24H".localized() == "24H")
        #expect("ClearDateAndTime".localized() == "Clear date and time")
        #expect("SaveNeedsDate".localized() == "Enter a date first")
        #expect("TimeNeedsFullDate".localized() == "A complete date is required when time is provided.")
        #expect(["DateNeedsYear", "DateNeedsMonth", "TimeNeedsHour"].map { $0.localized() } == ["Add a year", "Add a month", "Add an hour"])
        #expect("PickADate".localized() == "Pick a date")
        #expect("PickATime".localized() == "Pick a time")
    }

    // MARK: - Typing

    @Test("A field selects all its digits as it takes the focus, so the next digit replaces them")
    func focusSelectsAll() {
        let typed = typedField(.year, text: "1985")
        let window = shown(typed.textField)
        defer { window.isHidden = true }

        #expect(typed.textField.becomeFirstResponder())
        typed.coordinator.selectAll(in: typed.textField)

        #expect(typed.values.focus == .year)
        #expect(typed.textField.selectedTextRange.flatMap { typed.textField.text(in: $0) } == "1985")
        #expect(typed.coordinator.textField(typed.textField, shouldChangeCharactersIn: NSRange(location: 0, length: 4), replacementString: "2"))
    }

    @Test("A letter and a digit past the field's width are refused; a backspace and a replacement go through")
    func refusesWhatDoesNotFit() {
        let typed = typedField(.month, text: "10")
        let field = typed.textField

        #expect(!typed.coordinator.textField(field, shouldChangeCharactersIn: NSRange(location: 2, length: 0), replacementString: "2"))
        #expect(!typed.coordinator.textField(field, shouldChangeCharactersIn: NSRange(location: 0, length: 2), replacementString: "a"))
        #expect(typed.coordinator.textField(field, shouldChangeCharactersIn: NSRange(location: 1, length: 1), replacementString: ""))
        #expect(typed.coordinator.textField(field, shouldChangeCharactersIn: NSRange(location: 0, length: 2), replacementString: "7"))
    }

    @Test("The fourth digit fills the year and passes the focus to the month; a full day keeps it")
    func fullFieldPassesFocus() {
        let year = typedField(.year, text: "198", focus: .year)
        year.textField.text = "1985"
        year.coordinator.textChanged(year.textField)

        #expect(year.values.entry.year == "1985")
        #expect(year.values.focus == .month)

        let day = typedField(.day, text: "2", focus: .day)
        day.textField.text = "23"
        day.coordinator.textChanged(day.textField)

        #expect(day.values.entry.day == "23")
        #expect(day.values.focus == .day)
    }

    @Test("A field that fills without the focus writes its digits and moves nothing")
    func fillWithoutFocusStays() {
        let month = typedField(.month, text: "1")
        month.textField.text = "10"
        month.coordinator.textChanged(month.textField)

        #expect(month.values.entry.month == "10")
        #expect(month.values.focus == nil)
    }

    @Test("A full month past 12 keeps its digits, passes the focus on and has its error")
    func fullFieldKeepsItsDigits() {
        let month = typedField(.month, text: "2", focus: .month)
        month.textField.text = "22"
        month.coordinator.textChanged(month.textField)

        #expect(month.values.entry.month == "22")
        #expect(month.textField.text == "22")
        #expect(month.values.focus == .day)
        #expect(month.values.entry.fieldError(in: [.year, .month, .day], editing: month.values.focus) == .monthOutOfRange)
    }

    @Test("A zero left in the day keeps its digit when the focus leaves it, and then has its error")
    func leavingAFieldKeepsItsDigits() {
        let day = typedField(.day, text: "0", focus: .day)
        #expect(day.values.entry.fieldError(in: [.year, .month, .day], editing: day.values.focus) == nil)

        day.coordinator.textFieldDidEndEditing(day.textField)

        #expect(day.values.entry.day == "0")
        #expect(day.textField.text == "0")
        #expect(day.values.focus == nil)
        #expect(day.values.entry.fieldError(in: [.year, .month, .day], editing: day.values.focus) == .dayOutOfRange)
    }

    @Test("The pill has one width for AM, PM and 24H, so the time fields stay where they are")
    func pillKeepsOneWidth() throws {
        let formats = DateTimeEntry.TimeFormat.allCases
        let pillWidths = formats.map { render(TimeFormatPill(format: $0) {}).sizeThatFits(in: CGSize(width: 390, height: 100)).width }
        #expect(Set(pillWidths).count == 1, "pill widths \(pillWidths)")
        #expect((pillWidths.first ?? 0) > 36, "the pill fits 24H, its widest label")

        let fieldFrames = try formats.map { format -> [CGRect] in
            var entry = DateTimeEntry(displayTime: "1985-10-23T05:30:15", legacy: nil)
            entry.format = format
            let box = DateTimeFieldsBox(fields: [.hour, .minute, .second], separator: ":", entry: .constant(entry), focus: .constant(nil)) {
                TimeFormatPill(format: format) {}
            }
            let host = render(box.frame(width: 342))
            let fields = textFields(in: host.view).map { $0.convert($0.bounds, to: host.view) }.sorted { $0.minX < $1.minX }
            try #require(fields.count == 3)
            return fields
        }
        #expect(fieldFrames[1] == fieldFrames[0], "PM against AM")
        #expect(fieldFrames[2] == fieldFrames[0], "24H against AM")
    }

    @Test("The date fields and the time fields start at the same positions and have the same widths")
    func dateAndTimeFieldsLineUp() throws {
        let entry = DateTimeEntry(displayTime: "1985-10-23T05:30:15", legacy: nil)
        let boxes: [([DateTimeEntry.Field], String)] = [([.year, .month, .day], "/"), ([.hour, .minute, .second], ":")]
        let fieldFrames = try boxes.map { fields, separator -> [CGRect] in
            let box = DateTimeFieldsBox(fields: fields, separator: separator, entry: .constant(entry), focus: .constant(nil)) {
                TimeFormatPill(format: .am) {}
            }
            let host = render(box.frame(width: 342))
            let frames = textFields(in: host.view).map { $0.convert($0.bounds, to: host.view) }.sorted { $0.minX < $1.minX }
            try #require(frames.count == 3)
            return frames
        }
        #expect(fieldFrames[0].map(\.minX) == fieldFrames[1].map(\.minX), "date \(fieldFrames[0]) time \(fieldFrames[1])")
        #expect(fieldFrames[0].map(\.width) == fieldFrames[1].map(\.width))
    }

    // MARK: - Error banner

    @Test("The banner renders alone and under a box, on each side of a range, and a valid box has none")
    func bannerRenders() throws {
        let viewModel = try fullViewModel(displayTime: "1985-10-23/1990-11-23")
        viewModel.endEntry.month = "14"

        #expect(viewModel.entry.fieldError(in: [.year, .month, .day]) == nil, "the From side has no error")
        #expect(viewModel.endEntry.fieldError(in: [.year, .month, .day]) == .monthOutOfRange)
        #expect(viewModel.endEntry.fieldError(in: [.hour, .minute, .second]) == nil, "the time box has none")
        #expect(render(EditDateAndTimeView(viewModel: viewModel)).view != nil)
        #expect(render(DateTimeErrorBanner(message: DateTimeFieldError.hourOutOfHalfDay.message)).view != nil)
        #expect(DateTimeErrorBanner.padding == 8)
        #expect(DateTimeErrorBanner.cornerRadius == 4)
    }

    @Test("A field error keeps the line under the title empty and Save off; Unknown on that side removes both")
    func fieldErrorReplacesTheTitleLine() throws {
        let viewModel = try fullViewModel(displayTime: "1985-10-23/1990-11-23")
        viewModel.endEntry.month = "14"

        #expect(viewModel.fieldError == .monthOutOfRange)
        #expect(viewModel.validation == nil)
        #expect(viewModel.preview == nil, "no date reads from a field that is not valid")
        #expect(!viewModel.canSave)
        #expect(viewModel.saveBlockedReason == "Month must be 1–12.")

        viewModel.toggle(.unknown, on: true, side: .end)

        #expect(viewModel.fieldError == nil)
        #expect(viewModel.preview == "Oct. 23, 1985 — Unknown")
        #expect(viewModel.canSave)
    }

    @Test("Starting and ending an edit reach the sheet's focus")
    func editingReportsFocus() {
        let typed = typedField(.hour, text: "")

        typed.coordinator.textFieldDidBeginEditing(typed.textField)
        #expect(typed.values.focus == .hour)

        typed.coordinator.textFieldDidEndEditing(typed.textField)
        #expect(typed.values.focus == nil)
    }

    @Test("A field is a centred number pad with its name and placeholder for VoiceOver")
    func fieldIsANumberPad() {
        let field = DateTimeDigitsField.textField(for: .year)

        #expect(field.keyboardType == .numberPad)
        #expect(field.accessibilityLabel == "Year")
        #expect(field.attributedPlaceholder?.string == "YYYY")
        #expect(field.textAlignment == .center)
        #expect(field.adjustsFontForContentSizeCategory)
    }

    // MARK: - Helpers

    private func child(_ fields: String) throws -> FileModel {
        let json = #"{ "items": [ { "type": "type.record.image", "folderLinkId": "900", \#(fields) } ] }"#
        let response = try FolderChildrenV2Response.decoder.decode(FolderChildrenV2Response.self, from: Data(json.utf8))
        let item = try #require(response.items?.first)
        return FileModel(model: item, permissions: [.read, .edit], accessRole: .editor)
    }

    /// One record opened on its `displayTime`, with the session's archive known from the start, as in the app.
    private func fullViewModel(displayTime: String, archiveId: Int = 5) throws -> EditDateAndTimeViewModel {
        let file = try child(#""recordId": "301", "archiveId": "\#(archiveId)", "displayTime": "\#(displayTime)""#)
        return EditDateAndTimeViewModel(selectedFiles: [file], hasUpdates: .constant(false), recordZone: .known(nil), sessionArchiveId: { 5 })
    }

    private func viewModel(for files: [FileModel]) -> EditDateAndTimeViewModel {
        let viewModel = EditDateAndTimeViewModel(selectedFiles: files, hasUpdates: .constant(false))
        viewModel.sessionArchiveId = { 5 }
        return viewModel
    }

    /// Puts the view in a window the size of a phone and lays it out once.
    private func render<Content: View>(_ view: Content) -> UIHostingController<Content> {
        let host = UIHostingController(rootView: view)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.layoutIfNeeded()
        return host
    }

    private func textFields(in view: UIView) -> [UITextField] {
        view.subviews.flatMap { ($0 as? UITextField).map { [$0] } ?? textFields(in: $0) }
    }

    /// The two values a digits field writes, held where a test can read them back.
    private final class FieldValues {
        var entry = DateTimeEntry()
        var focus: DateTimeEntry.Field?

        init(focus: DateTimeEntry.Field?) {
            self.focus = focus
        }
    }

    /// A digits field made outside a view: its values, its UIKit field and the coordinator that joins them.
    private func typedField(_ field: DateTimeEntry.Field, text: String, focus: DateTimeEntry.Field? = nil)
        -> (values: FieldValues, textField: UITextField, coordinator: DateTimeDigitsField.Coordinator) {
        let values = FieldValues(focus: focus)
        values.entry[field] = text
        let view = DateTimeDigitsField(
            field: field,
            entry: Binding(get: { values.entry }, set: { values.entry = $0 }),
            focus: Binding(get: { values.focus }, set: { values.focus = $0 })
        )
        let coordinator = view.makeCoordinator()
        let textField = DateTimeDigitsField.textField(for: field)
        textField.text = text
        textField.delegate = coordinator
        return (values, textField, coordinator)
    }

    /// Puts the field in a key window, as the sheet does, so it can take the first responder.
    private func shown(_ textField: UITextField) -> UIWindow {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let host = UIViewController()
        textField.frame = CGRect(x: 16, y: 100, width: 100, height: 24)
        host.view.addSubview(textField)
        window.rootViewController = host
        window.makeKeyAndVisible()
        return window
    }
}
