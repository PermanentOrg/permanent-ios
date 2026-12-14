//
//  PlaceAddressFormView.swift
//  Permanent
//
//  Created by Lucian Cerbu on 07.12.2026.
//

import SwiftUI

/// The form of the place sheet: the place name, the five address lines, the three switches, the clear row, and
/// Cancel and Save at the bottom. One greyed box stands in for the name and the address of an unknown place.
struct PlaceAddressFormView: View {
    @ObservedObject var viewModel: PlaceAddressViewModel
    let onCancel: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .subheadline) private var removeSize = 24.0
    /// The height of the fade above Cancel and Save.
    private static let fadeHeight: CGFloat = 48
    private static let countryID = "country"
    private static let knobShadow = Color(red: 16 / 255, green: 24 / 255, blue: 40 / 255)

    var body: some View {
        ScrollViewReader { scroller in
            form(scroller)
        }
    }

    private func form(_ scroller: ScrollViewProxy) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 24) {
                if viewModel.place.isUnknown {
                    unknownBox
                } else {
                    fields(scroller)
                }
                optionRow(.approximate, title: "ComplexDateApproximate".localized())
                optionRow(.uncertain, title: "ComplexDateUncertain".localized())
                optionRow(.unknown, title: "ComplexDateUnknown".localized())
                if viewModel.showsClear || viewModel.showsSearchRow {
                    Rectangle()
                        .fill(Color.blue50)
                        .frame(height: 1)
                }
                VStack(spacing: 16) {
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
            // A tap outside a field closes the keyboard. A field and a row take their own taps first.
            .contentShape(Rectangle())
            .onTapGesture {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .bouncesOnlyWhenContentIsLonger()
        .scrollEdgeBar(edge: .bottom) { buttons }
    }

    // MARK: - Parts

    @ViewBuilder
    private func fields(_ scroller: ScrollViewProxy) -> some View {
        capsLabel("PlaceNameLabel".localized())
        if viewModel.showsNameChip {
            nameChip
        } else {
            field(.name, scroller, icon: "place_name_icon", prompt: "PlaceNamePrompt".localized(), size: .large)
        }
        capsLabel("PlaceAddressLabel".localized())
        VStack(spacing: 16) {
            field(.address, scroller, icon: "place_street_icon", prompt: "PlaceStreetPrompt".localized())
            field(.city, scroller, icon: "place_city_icon", prompt: "PlaceCityPrompt".localized())
            field(.state, scroller, icon: "place_state_icon", prompt: "PlaceStatePrompt".localized())
            field(.postalCode, scroller, icon: "place_postal_code_icon", prompt: "PlacePostalCodePrompt".localized(), capitalization: .characters)
            countryRow
                .id(Self.countryID)
        }
    }

    /// Stands in for the name and the address fields of an unknown place; it takes no text.
    private var unknownBox: some View {
        HStack(spacing: 12) {
            PlaceAddressField.IconSquare(icon: .asset("place_name_icon"))
            Text("PlaceUnknownPrompt".localized())
                .font(PlaceAddressField.font)
                .foregroundColor(.blue200)
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
        }
        .modifier(PlaceAddressField.Box(size: .large, isFocused: false))
        .padding(.top, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("PlaceUnknownPrompt".localized())
    }

    /// One switch row: the label, then a 36pt by 20pt switch. VoiceOver reads the row as one system switch.
    private func optionRow(_ option: PlaceAddressViewModel.Option, title: String) -> some View {
        let isOn = Binding(get: { viewModel.isOn(option) }, set: { viewModel.setOption(option, on: $0) })
        let isEnabled = viewModel.isEnabled(option)
        return Button {
            isOn.wrappedValue.toggle()
        } label: {
            HStack(spacing: 16) {
                Text(title)
                    .font(PlaceAddressField.font)
                    .foregroundColor(.darkBlue)
                    .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                Circle()
                    .fill(Color.white)
                    .frame(width: 16, height: 16)
                    .shadow(color: Self.knobShadow.opacity(0.06), radius: 1, x: 0, y: 1)
                    .shadow(color: Self.knobShadow.opacity(0.1), radius: 1.5, x: 0, y: 1)
                    .padding(2)
                    .frame(width: 36, height: 20, alignment: isOn.wrappedValue ? .trailing : .leading)
                    .background(Capsule().fill(isOn.wrappedValue ? Color.success500 : Color.blue50))
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: isOn.wrappedValue)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // A switch that is off for an unknown place looks as any off switch; it only takes no tap.
        .allowsHitTesting(isEnabled)
        .accessibilityRepresentation {
            Toggle(title, isOn: isOn)
                .disabled(!isEnabled)
        }
    }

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
        _ field: PlaceAddressViewModel.Field, _ scroller: ScrollViewProxy, icon: String, prompt: String,
        size: PlaceAddressField.Size = .regular, capitalization: TextInputAutocapitalization = .words
    ) -> some View {
        let typed = Binding(get: { viewModel.text(of: field) }, set: { viewModel.type($0, in: field) })
        return PlaceAddressField(
            icon: .asset(icon), prompt: prompt, label: prompt, text: typed, size: size, capitalization: capitalization,
            onFocus: { showNext(after: field, scroller) }
        )
        .id(field)
    }

    /// Brings the line after the field in use above the buttons, so the member sees where to tap next.
    /// It waits for the keyboard to come up.
    private func showNext(after field: PlaceAddressViewModel.Field, _ scroller: ScrollViewProxy) {
        let fields = PlaceAddressViewModel.Field.allCases
        let next: AnyHashable
        if let index = fields.firstIndex(of: field), index + 1 < fields.count {
            next = fields[index + 1]
        } else {
            next = Self.countryID
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            withAnimation(.easeInOut(duration: 0.25)) {
                scroller.scrollTo(next, anchor: .bottom)
            }
        }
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
        .padding([.horizontal, .bottom], 24)
        // More room above the buttons: a field fades to white there, before it touches them.
        .padding(.top, Self.fadeHeight)
        .background(
            VStack(spacing: 0) {
                LinearGradient(colors: [Color.white.opacity(0), .white], startPoint: .top, endPoint: .bottom)
                    .frame(height: Self.fadeHeight)
                Color.white
            }
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        )
    }
}
