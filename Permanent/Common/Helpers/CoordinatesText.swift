//
//  CoordinatesText.swift
//  Permanent
//
//  Created by Lucian Cerbu on 02.12.2026.
//

import CoreLocation
import Foundation

/// Reads typed coordinates and writes them as text, by the same rules as the web app, so both apps agree.
enum CoordinatesText {
    private struct Angle {
        let degrees: Double
        let minutes: Double
        let seconds: Double
        let hemisphere: String?
        /// Read from the text, because the number -0 has no sign to test.
        let hasMinusSign: Bool

        var isLatitude: Bool? {
            hemisphere.map { ["N", "S"].contains($0) }
        }

        var decimalDegrees: Double {
            let magnitude = abs(degrees) + minutes / 60 + seconds / 3600
            let isNegative = hemisphere.map { ["S", "W"].contains($0) } ?? hasMinusSign
            return isNegative ? -magnitude : magnitude
        }
    }

    private static let pairPattern: NSRegularExpression? = {
        let signed = #"[+-]?[0-9]+(?:\.[0-9]+)?"#
        let unsigned = #"[0-9]+(?:\.[0-9]+)?"#
        // The phone keyboard types curly quotes, so they count as minute and second marks too.
        let minuteMark = "['′’‘]"
        let secondMark = "(?:''|\"|″|”|“)"
        let angle = "(\(signed))\\s*[°º]?\\s*(?:(\(unsigned))\\s*\(minuteMark)\\s*(?:(\(unsigned))\\s*\(secondMark)\\s*)?)?([NSEW])?"
        // A separator is required: without it "38.70" reads as the pair 38.7 and 0.
        let separator = #"(?:\s*[,;]\s*|\s+)"#
        return try? NSRegularExpression(pattern: "^\\s*\(angle)\(separator)\(angle)\\s*$", options: .caseInsensitive)
    }()

    // MARK: - Reading

    /// The place the text names, in degrees, minutes and seconds or in decimal degrees, in either order.
    /// Nil when the text is not a pair of coordinates on Earth.
    static func parse(_ text: String) -> CLLocationCoordinate2D? {
        let range = NSRange(text.startIndex..., in: text)
        guard let match = pairPattern?.firstMatch(in: text, range: range) else { return nil }
        let angles = [0, 4].compactMap { angle(in: match, of: text, at: $0) }
        guard angles.count == 2,
              angles.allSatisfy({ $0.minutes < 60 && $0.seconds < 60 }),
              !angles.contains(where: { $0.hemisphere != nil && $0.hasMinusSign }) else { return nil }

        let first = angles[0].isLatitude
        let second = angles[1].isLatitude
        if let first, let second, first == second { return nil }

        let longitudeFirst = first == false || second == true
        let latitude = (longitudeFirst ? angles[1] : angles[0]).decimalDegrees
        let longitude = (longitudeFirst ? angles[0] : angles[1]).decimalDegrees
        guard abs(latitude) <= 90, abs(longitude) <= 180 else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    private static func angle(in match: NSTextCheckingResult, of text: String, at offset: Int) -> Angle? {
        func capture(_ index: Int) -> String? {
            Range(match.range(at: offset + index), in: text).map { String(text[$0]) }
        }
        guard let written = capture(1), let degrees = Double(written) else { return nil }
        let minutes = capture(2).flatMap(Double.init) ?? 0
        let seconds = capture(3).flatMap(Double.init) ?? 0
        let hemisphere = capture(4)?.uppercased()
        return Angle(degrees: degrees, minutes: minutes, seconds: seconds, hemisphere: hemisphere, hasMinusSign: written.hasPrefix("-"))
    }

    // MARK: - Writing

    /// Decimal degrees with six decimals, a point and a minus sign in every region, as the field and the Info tab
    /// show them: `48.858370, 2.294481`.
    static func decimalDegrees(_ coordinates: CLLocationCoordinate2D) -> String {
        func part(_ value: Double) -> String {
            let rounded = (value * 1_000_000).rounded() / 1_000_000
            // Zero has no minus sign, also when a small negative number rounds to it.
            return String(format: "%.6f", locale: Locale(identifier: "en_US_POSIX"), rounded == 0 ? 0 : rounded)
        }
        return part(coordinates.latitude) + ", " + part(coordinates.longitude)
    }

    /// True when both name the same point, or both name none.
    static func isSamePlace(_ first: CLLocationCoordinate2D?, _ second: CLLocationCoordinate2D?) -> Bool {
        switch (first, second) {
        case (nil, nil): return true
        case let (first?, second?): return first.latitude == second.latitude && first.longitude == second.longitude
        default: return false
        }
    }
}
