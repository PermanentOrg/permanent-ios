//
//  DateTimeErrorBanner.swift
//  Permanent
//
//  Created by Lucian Cerbu on 08.12.2026.
//

import SwiftUI

/// The pale red message under a date or time box that says what is wrong in its fields. It shows with no
/// animation, and VoiceOver speaks it when it shows and when its text changes.
struct DateTimeErrorBanner: View {
    let message: String
    @ScaledMetric(relativeTo: .caption) private var lineHeight = 16.0

    static let padding: CGFloat = 8
    static let cornerRadius: CGFloat = 4

    var body: some View {
        Text(message)
            .font(.custom("Usual-Regular", size: 12, relativeTo: .caption))
            .foregroundColor(.error500)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: lineHeight, alignment: .leading)
            .padding(Self.padding)
            .background(RoundedRectangle(cornerRadius: Self.cornerRadius).fill(Color.error50))
            .onAppear { announce(message) }
            .onChange(of: message) { announce($0) }
    }

    private func announce(_ text: String) {
        UIAccessibility.post(notification: .announcement, argument: text)
    }
}
