//
//  FileInfoRowModel.swift
//  Permanent
//
//  Created by Lucian Cerbu on 28.10.2026.
//

import SwiftUI
import UIKit

/// One row of the Info tab: a label over a value. Boxed with an icon for a member who can edit, plain text for the others.
struct FileInfoRowModel: Equatable {
    enum Kind: CaseIterable {
        case name, description, date, location
    }

    /// Boxed for a member with the edit right, plain for the others.
    enum Style: CaseIterable {
        case boxed, plain
    }

    /// The place line under the coordinates of a Location row: the place name, then the address.
    struct Place: Equatable {
        var name: String?
        var address: String?
        /// The lines the address wraps to in the row; the screen measures it for its width.
        var addressLines = 1
        /// The part of the name the member typed, drawn white; marks around it, such as "Near", are grey.
        var typedName: String?

        var isSet: Bool {
            name != nil || address != nil
        }

        var textLines: Int {
            (name == nil ? 0 : 1) + (address == nil ? 0 : addressLines)
        }
    }

    let kind: Kind
    let value: String?
    let style: Style
    /// A Date row for a complex date: its marks beside the label, its From and To lines in the value.
    var complexDate: ComplexDateText?
    /// A Location row that shows the place line. Nil leaves the row with its one value line.
    var place: Place?

    // MARK: - Look

    static let labelFont = SwiftUI.Font.custom("Usual-Medium", size: 12, relativeTo: .caption)
    static let valueFont = SwiftUI.Font.custom("Usual-Regular", size: 14, relativeTo: .subheadline)
    static let labelLineHeight: CGFloat = 16
    static let valueLineHeight: CGFloat = 24
    static let labelGap: CGFloat = 8
    static let lineGap: CGFloat = 8
    static let lineLabelWidth: CGFloat = 36
    static let lineLabelFont = SwiftUI.Font.custom("Usual-Regular", size: 10, relativeTo: .caption2)
    static let lineLabelTracking: CGFloat = 1.6
    static let boxPadding: CGFloat = 12
    static let boxCornerRadius: CGFloat = 12
    static let iconSize: CGFloat = 24
    static let sideInset: CGFloat = 24
    static let mapHeight: CGFloat = 160
    static let mapGap: CGFloat = 12
    static let mapCornerRadius: CGFloat = 4
    static let placeholderOpacity = 0.64
    static let separatorOpacity = 0.16
    static let placeIconGap: CGFloat = 16
    static let maxAddressLines = 3
    static let valueFontLineHeight = valueUIFont.lineHeight
    static let borderOpacity = 0.32

    /// The label font for a UIKit row that sits among these, such as the tags row.
    static var labelUIFont: UIFont {
        let base = UIFont(name: "Usual-Medium", size: 12) ?? .systemFont(ofSize: 12, weight: .medium)
        return UIFontMetrics(forTextStyle: .caption1).scaledFont(for: base)
    }

    private static var valueUIFont: UIFont {
        UIFont(name: "Usual-Regular", size: 14) ?? .systemFont(ofSize: 14)
    }

    /// The space between two rows of this style.
    static func rowSpacing(for style: Style) -> CGFloat {
        style == .boxed ? 16 : 24
    }

    /// The row's height at the given text size: label, gap and value lines, plus the box around a boxed value,
    /// plus the map under a Location value that has coordinates.
    static func height(for style: Style, lines: Int = 1, hasMap: Bool = false, compatibleWith traits: UITraitCollection) -> CGFloat {
        let label = UIFontMetrics(forTextStyle: .caption1).scaledValue(for: labelLineHeight, compatibleWith: traits)
        let value = UIFontMetrics(forTextStyle: .subheadline).scaledValue(for: valueLineHeight, compatibleWith: traits)
        let box = style == .boxed ? 2 * boxPadding : 0
        let extraLines = CGFloat(max(lines, 1) - 1) * (value + lineGap)
        let map = hasMap ? mapGap + mapHeight : 0
        return (label + labelGap + value + extraLines + map + box).rounded(.up)
    }

    /// The height of a Location row with the place line. Boxed: coordinates, a thin line, the place, the map.
    /// Plain: only the lines that hold a value.
    static func locationHeight(for style: Style, hasCoordinates: Bool, placeLines: Int, hasMap: Bool, compatibleWith traits: UITraitCollection) -> CGFloat {
        let label = UIFontMetrics(forTextStyle: .caption1).scaledValue(for: labelLineHeight, compatibleWith: traits)
        let value = UIFontMetrics(forTextStyle: .subheadline).scaledValue(for: valueLineHeight, compatibleWith: traits)
        let map = hasMap ? mapGap + mapHeight : 0
        switch style {
        case .boxed:
            let place = 2 * mapGap + 1 + CGFloat(max(placeLines, 1)) * value
            return (label + labelGap + 2 * boxPadding + value + place + map).rounded(.up)

        case .plain:
            let gap = hasCoordinates && placeLines > 0 ? lineGap : 0
            return (label + labelGap + (hasCoordinates ? value : 0) + gap + CGFloat(placeLines) * value + map).rounded(.up)
        }
    }

    /// How many lines the address takes in a row this wide, three at most.
    static func addressLineCount(_ address: String, rowWidth: CGFloat, style: Style, compatibleWith traits: UITraitCollection) -> Int {
        let metrics = UIFontMetrics(forTextStyle: .subheadline)
        let font = metrics.scaledFont(for: valueUIFont, compatibleWith: traits)
        let icon = metrics.scaledValue(for: iconSize, compatibleWith: traits)
        let width = style == .boxed ? rowWidth - 2 * boxPadding - placeIconGap - icon : rowWidth
        let bounds = (address as NSString).boundingRect(
            with: CGSize(width: max(width, 1), height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil
        )
        return min(max(Int((bounds.height / font.lineHeight).rounded()), 1), maxAddressLines)
    }

    // MARK: - Content

    var isSet: Bool {
        !(value ?? "").isEmpty
    }

    var isWebOnly: Bool { complexDate != nil }

    /// The value lines: a range's From and To, else the value alone.
    var valueLineCount: Int { complexDate?.infoLines.count ?? 1 }

    var title: String {
        switch kind {
        case .name: return "Name".localized()
        case .description: return "Description".localized()
        case .date: return "Date".localized()
        case .location: return "Location".localized()
        }
    }

    /// What an empty boxed row says. A name is never empty, so it has none.
    var placeholder: String {
        switch kind {
        case .name: return ""
        case .description: return "InfoAddDescription".localized()
        case .date: return "InfoAddDateAndTime".localized()
        case .location: return "InfoAddLocation".localized()
        }
    }

    /// The value when set, else the placeholder.
    var text: String {
        isSet ? (value ?? "") : placeholder
    }

    /// True for name and description, typed in place. A date or location opens its own screen.
    var isTyped: Bool {
        kind == .name || kind == .description
    }

    /// The symbol at the trailing edge: on a box a pencil over a set value, a plus over an empty one, as the design
    /// shows for a web-only date too. A plain web-only date, which cannot be edited, gets (i); other plain rows none.
    var iconName: String? {
        guard style == .boxed else { return isWebOnly ? "info.circle" : nil }
        return isSet ? "square.and.pencil" : "plus"
    }

    /// True when VoiceOver reads the row as a button: a boxed row or a complex date does something on a tap.
    var isButton: Bool {
        style == .boxed || isWebOnly
    }

    var accessibilityLabel: String {
        if let complexDate { return "\(title), \(complexDate.infoText)" }
        // A plain Location row is one element, so it reads the place after the coordinates.
        guard style == .plain, let place, place.isSet else { return "\(title), \(text)" }
        return ([title] + [value, place.name, place.address].compactMap { $0 }.filter { !$0.isEmpty }).joined(separator: ", ")
    }

    /// What the place line shows when it holds no place.
    var placePlaceholder: String {
        "InfoAddPlace".localized()
    }

    /// The symbol at the end of a boxed place line: a pencil over a saved place, a plus over none.
    var placeIconName: String {
        place?.isSet == true ? "square.and.pencil" : "plus"
    }

    /// True when the coordinates line and the place line are two buttons, each read by itself.
    var hasPlaceButton: Bool {
        style == .boxed && place != nil
    }

    var placeAccessibilityLabel: String {
        let parts = [place?.name, place?.address].compactMap { $0 }
        return "\("InfoPlaceAndAddress".localized()), \(parts.isEmpty ? placePlaceholder : parts.joined(separator: ", "))"
    }

    var accessibilityHint: String? {
        if isWebOnly { return "WebOnlyDateHint".localized() }
        return isButton ? "InfoEditHint".localized() : nil
    }
}
