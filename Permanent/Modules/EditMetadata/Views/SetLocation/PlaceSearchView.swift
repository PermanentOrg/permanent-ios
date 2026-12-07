//
//  PlaceSearchView.swift
//  Permanent
//
//  Created by Lucian Cerbu on 07.12.2026.
//

import SwiftUI

/// The search screen of the place sheet: the search field, the matches under it, then the row that opens the
/// custom form. While a search runs one grey row stands in for the matches.
struct PlaceSearchView: View {
    @Binding var text: String
    let matches: PlaceAddressViewModel.Matches
    let onPick: (PlaceSearch.Match) -> Void
    let onCustom: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                PlaceAddressField(
                    icon: .symbol("magnifyingglass"), prompt: "", label: "PlaceSearchLabel".localized(), text: $text,
                    size: .large, isSearch: true, startsFocused: true
                )
                results
                Rectangle()
                    .fill(Color.blue50)
                    .frame(height: 1)
                PlaceActionRow(icon: Image("place_name_icon"), title: "PlaceAddCustom".localized(), action: onCustom)
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    @ViewBuilder private var results: some View {
        switch matches {
        case .none:
            EmptyView()

        case .loading:
            loadingRow

        case .empty:
            resultRow(
                name: "PlaceNoResultsTitle".localized(), address: "PlaceNoResultsMessage".localized(),
                icon: "place_no_result_icon", showsChevron: false
            )
                .accessibilityElement(children: .combine)

        case .found(let found):
            VStack(spacing: 16) {
                ForEach(found) { match in
                    Button {
                        onPick(match)
                    } label: {
                        resultRow(name: match.name, address: match.address, showsChevron: true)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(match.name), \(match.address)")
                }
            }
        }
    }

    private func resultRow(name: String, address: String, icon: String = "place_result_icon", showsChevron: Bool) -> some View {
        HStack(alignment: .top, spacing: 0) {
            pin(icon)
            VStack(alignment: .leading, spacing: 0) {
                Text(name)
                    .font(PlaceAddressField.mediumFont)
                    .foregroundColor(.darkBlue)
                    .frame(minHeight: 24)
                Text(address)
                    .font(.custom("Usual-Regular", size: 12, relativeTo: .caption))
                    .foregroundColor(.blue400)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            if showsChevron {
                PlaceActionRow.Chevron(color: .blue300)
            }
        }
    }

    /// Two grey bars where a match's name and address will be.
    private var loadingRow: some View {
        HStack(alignment: .top, spacing: 0) {
            pin("place_result_icon")
                .opacity(0.4)
            VStack(alignment: .leading, spacing: 8) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.blue50)
                    .frame(width: 128, height: 14)
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.blue25)
                    .frame(height: 10)
            }
            .padding(.top, 5)
            .padding(.trailing, 24)
        }
        .accessibilityElement()
        .accessibilityLabel("PlaceSearching".localized())
    }

    private func pin(_ icon: String) -> some View {
        Image(icon)
            .renderingMode(.template)
            .foregroundColor(.blue200)
            .accessibilityHidden(true)
    }
}
