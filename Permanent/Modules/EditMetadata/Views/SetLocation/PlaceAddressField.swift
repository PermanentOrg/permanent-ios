//
//  PlaceAddressField.swift
//  Permanent
//
//  Created by Lucian Cerbu on 07.12.2026.
//

import SwiftUI

/// One boxed text field of the place sheet: a gradient icon on a pale square, the typed text, and a circle that
/// clears it. A large field shows the circle also when empty; a regular one only while it has the keyboard and text.
struct PlaceAddressField: View {
    /// Large for the search fields and the place name, regular for the address lines.
    enum Size {
        case large, regular
    }

    enum Icon {
        case asset(String), symbol(String)
    }

    let icon: Icon
    let prompt: String
    /// What VoiceOver calls the field.
    let label: String
    @Binding var text: String
    var size: Size = .regular
    var isSearch = false
    var capitalization: TextInputAutocapitalization = .words
    var startsFocused = false
    /// Told when the field gets the keyboard.
    var onFocus: (() -> Void)?

    @FocusState private var isFocused: Bool
    @ScaledMetric(relativeTo: .subheadline) private var clearSize = 24.0

    static let font = SwiftUI.Font.custom("Usual-Regular", size: 14, relativeTo: .subheadline)
    static let mediumFont = SwiftUI.Font.custom("Usual-Medium", size: 14, relativeTo: .subheadline)
    static let cornerRadius: CGFloat = 12
    static let regularMinHeight: CGFloat = 48

    var body: some View {
        HStack(spacing: size == .large ? 12 : 16) {
            IconSquare(icon: icon)
            TextField("", text: $text, prompt: Text(prompt).foregroundColor(.blue400))
                .font(Self.font)
                .foregroundColor(.darkBlue)
                .tint(.darkBlue)
                .focused($isFocused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(capitalization)
                .submitLabel(isSearch ? .search : .done)
                .frame(minHeight: 24)
                .accessibilityLabel(label)
                .accessibilityAddTraits(isSearch ? .isSearchField : [])
            if size == .large || (isFocused && !text.isEmpty) {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.blue200)
                        .frame(width: clearSize, height: clearSize)
                        .contentShape(Rectangle().inset(by: -10))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("ClearText".localized())
                .accessibilityHidden(text.isEmpty)
            }
        }
        .modifier(Box(size: size, isFocused: isFocused))
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .onChange(of: isFocused) { focused in
            if focused { onFocus?() }
        }
        .onAppear {
            if startsFocused { isFocused = true }
        }
    }

    /// The gradient icon on its 32pt pale square.
    struct IconSquare: View {
        let icon: Icon
        @ScaledMetric(relativeTo: .subheadline) private var side = 32.0

        var body: some View {
            image
                .foregroundStyle(Gradient.purpleYellowGradient)
                .frame(width: side, height: side)
                .background(RoundedRectangle(cornerRadius: 4).fill(Color.blue25))
                .accessibilityHidden(true)
        }

        @ViewBuilder private var image: some View {
            switch icon {
            case .asset(let name):
                Image(name)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()

            case .symbol(let name):
                Image(systemName: name)
                    .font(.system(size: 16))
            }
        }
    }

    /// The white box with its border: pale at rest, darker with a soft shadow around the field in use.
    struct Box: ViewModifier {
        let size: Size
        let isFocused: Bool

        func body(content: Content) -> some View {
            content
                .padding(.leading, size == .large ? 12 : 8)
                .padding(.trailing, size == .large ? 16 : 12)
                .padding(.vertical, size == .large ? 12 : 8)
                .frame(minHeight: size == .large ? nil : PlaceAddressField.regularMinHeight)
                .background(
                    RoundedRectangle(cornerRadius: PlaceAddressField.cornerRadius)
                        .fill(Color.white)
                        .shadow(color: Color.darkBlue.opacity(isFocused ? 0.16 : 0), radius: 24)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: PlaceAddressField.cornerRadius)
                        .stroke(isFocused ? Color.blue100 : Color.blue50, lineWidth: 1)
                )
        }
    }
}
