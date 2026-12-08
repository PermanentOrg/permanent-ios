//
//  DateTimeFieldErrorTests.swift
//  PermanentTests
//
//  Created by Lucian Cerbu on 08.12.2026.
//

import Foundation
import Testing
@testable import Permanent

/// The date and time sheet's field rules: which typed value is an error, which message it shows, and when a field
/// is not checked yet. The digits never change.
struct DateTimeFieldErrorTests {
    private let dateFields: [DateTimeEntry.Field] = [.year, .month, .day]
    private let timeFields: [DateTimeEntry.Field] = [.hour, .minute, .second]
    private let now = Date(timeIntervalSince1970: 1_796_731_200) // 8 Dec 2026, 12:00 UTC

    @Test("An empty entry and a valid one have no error")
    func emptyAndValidHaveNoError() {
        var entry = DateTimeEntry()
        #expect(entry.fieldError(in: DateTimeEntry.Field.allCases, now: now) == nil)

        entry.year = "1985"
        entry.month = "10"
        entry.day = "23"
        entry.hour = "12"
        entry.minute = "0"
        entry.second = "59"
        #expect(entry.fieldError(in: DateTimeEntry.Field.allCases, now: now) == nil)
    }

    @Test("A field out of its range has its error and keeps its digits", arguments: [
        (DateTimeEntry.Field.month, "13", DateTimeFieldError.monthOutOfRange),
        (.month, "0", .monthOutOfRange),
        (.month, "00", .monthOutOfRange),
        (.day, "32", .dayOutOfRange),
        (.day, "00", .dayOutOfRange),
        (.minute, "60", .minuteOutOfRange),
        (.second, "99", .secondOutOfRange),
        (.hour, "13", .hourOutOfHalfDay),
        (.hour, "0", .hourOutOfHalfDay),
        (.year, "198", .yearTooShort),
        (.year, "2027", .yearInFuture)
    ])
    func outOfRange(field: DateTimeEntry.Field, typed: String, expected: DateTimeFieldError) {
        var entry = DateTimeEntry()
        entry[field] = typed

        #expect(entry.fieldError(in: DateTimeEntry.Field.allCases, now: now) == expected)
        #expect(entry[field] == typed)
    }

    @Test("A value at the edge of its range has no error", arguments: [
        (DateTimeEntry.Field.month, "1"), (.month, "12"), (.day, "1"), (.day, "31"), (.minute, "00"), (.minute, "59"),
        (.second, "0"), (.second, "59"), (.hour, "1"), (.hour, "12"), (.year, "2026"), (.year, "1850"), (.year, "0000")
    ])
    func edgesAreValid(field: DateTimeEntry.Field, typed: String) {
        var entry = DateTimeEntry()
        entry[field] = typed

        #expect(entry.fieldError(in: DateTimeEntry.Field.allCases, now: now) == nil)
    }

    @Test("The hour follows the pill: 1 to 12 on AM and PM, 0 to 23 on 24H", arguments: [
        ("17", DateTimeEntry.TimeFormat.am, DateTimeFieldError.hourOutOfHalfDay),
        ("17", .pm, .hourOutOfHalfDay),
        ("17", .h24, nil),
        ("0", .h24, nil),
        ("23", .h24, nil),
        ("24", .h24, .hourOutOfDay),
        ("12", .pm, nil)
    ] as [(String, DateTimeEntry.TimeFormat, DateTimeFieldError?)])
    func hourFollowsThePill(typed: String, format: DateTimeEntry.TimeFormat, expected: DateTimeFieldError?) {
        var entry = DateTimeEntry()
        entry.hour = typed
        entry.format = format

        #expect(entry.fieldError(in: timeFields, now: now) == expected)
        #expect(entry.hour == typed)
    }

    @Test("The day follows the month and the leap year; a short year reads as a leap year")
    func dayFollowsMonthAndYear() {
        var entry = DateTimeEntry()
        entry.day = "31"
        #expect(entry.fieldError(in: dateFields, now: now) == nil, "no month yet")

        entry.month = "04"
        #expect(entry.fieldError(in: dateFields, now: now) == .dayNotInMonth)

        entry.month = "02"
        entry.day = "29"
        #expect(entry.fieldError(in: dateFields, now: now) == nil, "no year yet, so the leap day stays")

        entry.year = "2023"
        #expect(entry.fieldError(in: dateFields, now: now) == .dayNotInMonth)

        entry.year = "2024"
        #expect(entry.fieldError(in: dateFields, now: now) == nil)
        #expect(entry.day == "29")
    }

    @Test("The field in use is not checked until it is full; a full one and a left one are")
    func fieldInUseWaits() {
        var entry = DateTimeEntry()
        entry.year = "198"
        entry.month = "0"

        #expect(entry.fieldError(in: dateFields, editing: .year, now: now) == .monthOutOfRange, "the month is left")
        #expect(entry.fieldError(in: dateFields, editing: .month, now: now) == .yearTooShort, "the year is left")
        #expect(entry.fieldError(in: dateFields, editing: nil, now: now) == .yearTooShort)

        entry.year = ""
        entry.month = "13"
        #expect(entry.fieldError(in: dateFields, editing: .month, now: now) == .monthOutOfRange, "a full field is checked")
    }

    @Test("The day waits for a month or a year that is still typed")
    func dayWaitsForTheMonth() {
        var entry = DateTimeEntry()
        entry.year = "1985"
        entry.month = "2"
        entry.day = "30"

        #expect(entry.fieldError(in: dateFields, editing: .month, now: now) == nil)
        #expect(entry.fieldError(in: dateFields, editing: nil, now: now) == .dayNotInMonth)
    }

    @Test("A box shows its own fields' first error, in the order year, month, day and hour, minute, second")
    func firstErrorOfABox() {
        var entry = DateTimeEntry()
        entry.year = "198"
        entry.month = "13"
        entry.day = "40"
        entry.hour = "17"
        entry.minute = "75"

        #expect(entry.fieldError(in: dateFields, now: now) == .yearTooShort)
        #expect(entry.fieldError(in: timeFields, now: now) == .hourOutOfHalfDay)

        entry.year = "1985"
        #expect(entry.fieldError(in: dateFields, now: now) == .monthOutOfRange)
        entry.month = "10"
        #expect(entry.fieldError(in: dateFields, now: now) == .dayOutOfRange)
        entry.hour = "05"
        #expect(entry.fieldError(in: timeFields, now: now) == .minuteOutOfRange)
    }

    @Test("Each error has its text; the hour text is the design's")
    func messages() {
        #expect(DateTimeFieldError.allCases.map(\.message) == [
            "Year must have 4 digits.",
            "Year can't be in the future.",
            "Month must be 1–12.",
            "Day must be 1–31.",
            "That day does not exist in the selected month and year.",
            "Hour must be 1–12 for AM/PM time. Switch to 24h.",
            "Hour must be 0–23.",
            "Minutes must be 0–59.",
            "Seconds must be 0–59."
        ])
    }
}
