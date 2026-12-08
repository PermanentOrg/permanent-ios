//
//  DateTimeFieldError.swift
//  Permanent
//
//  Created by Lucian Cerbu on 08.12.2026.
//

import Foundation

/// What can be wrong in one typed field of the date and time sheet, with the message the sheet shows under its box.
enum DateTimeFieldError: CaseIterable, Equatable {
    case yearTooShort, yearInFuture
    case monthOutOfRange
    case dayOutOfRange, dayNotInMonth
    case hourOutOfHalfDay, hourOutOfDay
    case minuteOutOfRange, secondOutOfRange

    var message: String {
        switch self {
        case .yearTooShort: return "DateErrorYearTooShort".localized()
        case .yearInFuture: return "DateErrorYearInFuture".localized()
        case .monthOutOfRange: return "DateErrorMonth".localized()
        case .dayOutOfRange: return "DateErrorDay".localized()
        case .dayNotInMonth: return "DateErrorDayNotInMonth".localized()
        case .hourOutOfHalfDay: return "TimeErrorHourHalfDay".localized()
        case .hourOutOfDay: return "TimeErrorHourDay".localized()
        case .minuteOutOfRange: return "TimeErrorMinute".localized()
        case .secondOutOfRange: return "TimeErrorSecond".localized()
        }
    }
}
