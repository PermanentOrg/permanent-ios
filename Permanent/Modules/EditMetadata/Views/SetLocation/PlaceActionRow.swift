//
//  PlaceActionRow.swift
//  Permanent
//
//  Created by Lucian Cerbu on 07.12.2026.
//

import SwiftUI

/// One tappable row of the place sheet: an icon, a title and, on a row that opens a screen, a chevron.
struct PlaceActionRow: View {
    let icon: Image
    let title: String
    var color: Color = .darkBlue
    /// A row that opens a screen has a medium title and a chevron; a row that acts in place has neither.
    var opensScreen = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                icon
                    .renderingMode(.template)
                    .font(.system(size: 16))
                    .foregroundColor(color)
                    .frame(width: 48, height: 24)
                    .accessibilityHidden(true)
                Text(title)
                    .font(opensScreen ? PlaceAddressField.mediumFont : PlaceAddressField.font)
                    .foregroundColor(color)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                if opensScreen {
                    Chevron(color: color)
                }
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The right-pointing chevron of a row that opens a screen; it grows with the text size.
    struct Chevron: View {
        let color: Color
        @ScaledMetric(relativeTo: .subheadline) private var side = 24.0

        var body: some View {
            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(color)
                .frame(width: side, height: side)
                .accessibilityHidden(true)
        }
    }
}
