//
//  CountryPickerSheet.swift
//  Permanent
//
//  Created by Lucian Cerbu on 07.12.2026.
//

import SwiftUI

/// The Country screen of the place sheet: a search field over every country, A to Z, with the chosen one marked.
/// A row tap chooses and goes back to the form.
struct CountryPickerSheet: View {
    /// The form's country text; the row with the same name shows the check.
    let chosen: String
    let onChoose: (String) -> Void

    @State private var searchText = ""
    @State private var didSettleOverKeyboard = false
    @ScaledMetric(relativeTo: .subheadline) private var checkSize = 24.0

    var body: some View {
        let countries = CountryCatalog.search(searchText)
        VStack(spacing: 0) {
            PlaceAddressField(
                icon: .symbol("magnifyingglass"), prompt: "", label: "CountrySearchLabel".localized(), text: $searchText,
                size: .large, isSearch: true, startsFocused: true
            )
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
            if countries.isEmpty {
                noResults
                Spacer(minLength: 0)
            } else {
                list(countries)
            }
        }
        .onChange(of: countries.isEmpty) { isEmpty in
            if isEmpty { UIAccessibility.post(notification: .announcement, argument: "CountryNoResults".localized()) }
        }
    }

    private var noResults: some View {
        Text("CountryNoResults".localized())
            .font(PlaceAddressField.font)
            .foregroundColor(.darkBlue)
            .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
            .padding(.horizontal, 40)
            .padding(.vertical, 12)
    }

    private func list(_ countries: [CountryCatalog.Country]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(countries) { country in
                        row(country)
                            .id(country.code)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.immediately)
            .onChange(of: searchText) { _ in
                // A shorter list keeps the old scroll position, which can be past its end.
                if let first = countries.first { proxy.scrollTo(first.code, anchor: .top) }
            }
            .onAppear {
                // The list comes back after "No results" with text in the field; it then stays at its top.
                if searchText.isEmpty { showChosen(with: proxy) }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                guard !didSettleOverKeyboard else { return }
                didSettleOverKeyboard = true
                if searchText.isEmpty { showChosen(with: proxy) }
            }
        }
    }

    /// Puts the chosen row in the upper part of the list, which the keyboard never covers.
    private func showChosen(with proxy: ScrollViewProxy) {
        guard let code = CountryCatalog.all.first(where: { $0.name == chosen })?.code else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { proxy.scrollTo(code, anchor: UnitPoint(x: 0.5, y: 0.25)) }
    }

    private func row(_ country: CountryCatalog.Country) -> some View {
        let isChosen = country.name == chosen
        return Button {
            onChoose(country.name)
        } label: {
            HStack(spacing: 8) {
                Text(country.name)
                    .font(PlaceAddressField.font)
                    .foregroundColor(.darkBlue)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                if isChosen {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundColor(.success500)
                        .frame(width: checkSize, height: checkSize)
                        .accessibilityHidden(true)
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, isChosen ? 12 : 16)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 8).fill(isChosen ? Color.blue25 : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(country.name)
        .accessibilityAddTraits(isChosen ? [.isSelected] : [])
    }
}
