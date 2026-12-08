//
//  DateTimeFieldsBox.swift
//  Permanent
//
//  Created by Lucian Cerbu on 28.10.2026.
//

import SwiftUI

/// The bordered box of the date or time fields and its controls; the focused field sits on a pale ground and the
/// border darkens. A field that is not valid shows its message under the box, and the border stays as it is.
struct DateTimeFieldsBox<Accessory: View>: View {
    let fields: [DateTimeEntry.Field]
    let separator: String
    @Binding var entry: DateTimeEntry
    @Binding var focus: DateTimeEntry.Field?
    @ViewBuilder let accessory: () -> Accessory

    private var isFocused: Bool {
        fields.contains { $0 == focus }
    }

    /// What is wrong in this box's fields; the field in use is not checked until it is full.
    private var error: DateTimeFieldError? {
        entry.fieldError(in: fields, editing: focus)
    }

    static var bannerSpacing: CGFloat { 8 }

    /// Each separator the boxes use; a mark takes the width of the widest one.
    private static var separators: [String] { ["/", ":"] }

    var body: some View {
        VStack(spacing: Self.bannerSpacing) {
            box
            if let error {
                DateTimeErrorBanner(message: error.message)
            }
        }
    }

    private var box: some View {
        HStack(spacing: DateTimeDigitsField.boxPadding) {
            HStack(spacing: 8) {
                ForEach(fields, id: \.self) { field in
                    DateTimeDigitsField(field: field, entry: $entry, focus: $focus)
                        .frame(maxWidth: .infinity, minHeight: 24)
                        .background(RoundedRectangle(cornerRadius: 4).fill(focus == field ? Color.blue25 : Color.clear))
                    if field != fields.last {
                        separatorMark
                    }
                }
            }
            accessory()
        }
        .padding(DateTimeDigitsField.boxPadding)
        .background(
            RoundedRectangle(cornerRadius: DateTimeDigitsField.boxCornerRadius)
                .fill(Color.white)
                .shadow(color: Color.darkBlue.opacity(isFocused ? 0.12 : 0), radius: 8, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DateTimeDigitsField.boxCornerRadius)
                .strokeBorder(isFocused ? Color.blue100 : Color.blue50, lineWidth: 1)
        )
    }

    /// The mark between two fields, as wide in the date box as in the time box, so the fields line up.
    private var separatorMark: some View {
        ZStack {
            ForEach(Self.separators, id: \.self) { other in
                Text(other).hidden()
            }
            Text(separator)
        }
        .font(DateTimeDigitsField.font)
        .foregroundColor(.blue100)
    }
}
