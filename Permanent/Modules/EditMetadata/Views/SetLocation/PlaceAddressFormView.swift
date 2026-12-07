//
//  PlaceAddressFormView.swift
//  Permanent
//
//  Created by Lucian Cerbu on 07.12.2026.
//

import SwiftUI

/// The form of the place sheet: the place name, the five address lines, the clear row, and Cancel and Save
/// at the bottom. A picked place shows its name as a chip under a "Place name" label.
struct PlaceAddressFormView: View {
    @ObservedObject var viewModel: PlaceAddressViewModel
    let onCancel: () -> Void

    @ScaledMetric(relativeTo: .subheadline) private var removeSize = 24.0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if viewModel.showsNameChip {
                    capsLabel("PlaceNameLabel".localized())
                    nameChip
                } else {
                    field(.name, icon: "place_name_icon", prompt: "PlaceNamePrompt".localized(), size: .large)
                        .padding(.top, 8)
                }
                capsLabel("PlaceAddressLabel".localized())
                VStack(spacing: 16) {
                    field(.address, icon: "place_street_icon", prompt: "PlaceStreetPrompt".localized())
                    field(.city, icon: "place_city_icon", prompt: "PlaceCityPrompt".localized())
                    field(.state, icon: "place_state_icon", prompt: "PlaceStatePrompt".localized())
                    field(.postalCode, icon: "place_postal_code_icon", prompt: "PlacePostalCodePrompt".localized(), capitalization: .characters)
                    countryRow
                }
                if viewModel.showsClear || viewModel.showsSearchRow {
                    Rectangle()
                        .fill(Color.blue50)
                        .frame(height: 1)
                }
                VStack(spacing: 0) {
                    if viewModel.showsClear {
                        PlaceActionRow(icon: Image("place_clear_icon"), title: "PlaceClear".localized(), color: .error500, opensScreen: false) {
                            viewModel.clear()
                        }
                    }
                    if viewModel.showsSearchRow {
                        PlaceActionRow(icon: Image(systemName: "magnifyingglass"), title: "PlaceSearchAgain".localized()) {
                            viewModel.openSearch()
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .disabled(viewModel.isSaving)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { buttons }
    }

    // MARK: - Parts

    private func capsLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.custom("Usual-Regular", size: 10, relativeTo: .caption2))
            .tracking(1.6)
            .foregroundColor(.darkBlue)
            .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
            .accessibilityLabel(text)
            .accessibilityAddTraits(.isHeader)
    }

    private func field(
        _ field: PlaceAddressViewModel.Field, icon: String, prompt: String,
        size: PlaceAddressField.Size = .regular, capitalization: TextInputAutocapitalization = .words
    ) -> some View {
        let typed = Binding(get: { viewModel.text(of: field) }, set: { viewModel.type($0, in: field) })
        return PlaceAddressField(icon: .asset(icon), prompt: prompt, label: prompt, text: typed, size: size, capitalization: capitalization)
    }

    /// The picked place's name on a pale ground, with an × that removes it.
    private var nameChip: some View {
        HStack(spacing: 12) {
            PlaceAddressField.IconSquare(icon: .asset("place_name_icon"))
            HStack(spacing: 0) {
                Text(viewModel.place.name)
                    .font(PlaceAddressField.mediumFont)
                    .foregroundColor(.darkBlue)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                Button {
                    viewModel.removeName()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.darkBlue)
                        .frame(width: removeSize, height: removeSize)
                        .contentShape(Rectangle().inset(by: -10))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("PlaceRemoveName".localized())
            }
            .padding(.leading, 8)
            .padding(.trailing, 4)
            .padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 4).fill(Color.blue25))
        }
        .modifier(PlaceAddressField.Box(size: .large, isFocused: true))
    }

    private var countryRow: some View {
        let country = viewModel.place.country
        return Button {
            viewModel.openCountry()
        } label: {
            HStack(spacing: 16) {
                PlaceAddressField.IconSquare(icon: .asset("place_country_icon"))
                Text(country.isEmpty ? "Country".localized() : country)
                    .font(PlaceAddressField.font)
                    .foregroundColor(country.isEmpty ? .blue400 : .darkBlue)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                PlaceActionRow.Chevron(color: .blue300)
            }
            .modifier(PlaceAddressField.Box(size: .regular, isFocused: false))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Country".localized())
        .accessibilityValue(country)
    }

    private var buttons: some View {
        HStack(spacing: 24) {
            Button("Cancel".localized(), action: onCancel)
                .buttonStyle(CustomButtonStyle(backgroundColor: .blue25, foregroundColor: .darkBlue, height: 56, cornerRadius: 12))
                .disabled(viewModel.isSaving)
            Button {
                viewModel.saveChanges()
            } label: {
                if viewModel.isSaving {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        .accessibilityLabel("Saving".localized())
                } else {
                    Text("Save".localized())
                }
            }
            .buttonStyle(CustomButtonStyle(backgroundColor: .darkBlue, foregroundColor: .white, height: 56, cornerRadius: 12))
            .opacity(viewModel.canSave || viewModel.isSaving ? 1 : 0.4)
            .disabled(!viewModel.canSave)
        }
        .font(.custom("Usual-Medium", size: 14, relativeTo: .subheadline))
        .dynamicTypeSize(...DynamicTypeSize.large)
        .padding(24)
        .background(.ultraThinMaterial)
    }
}
