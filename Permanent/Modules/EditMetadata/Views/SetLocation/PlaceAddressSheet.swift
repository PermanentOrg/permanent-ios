//
//  PlaceAddressSheet.swift
//  Permanent
//
//  Created by Lucian Cerbu on 07.12.2026.
//

import SwiftUI

/// The place and address sheet: a header with the back arrow and the X, over the search, the form or the
/// country list. The header is a bar at the top edge, so the screen scrolls under it.
struct PlaceAddressSheet: View {
    @StateObject var viewModel: PlaceAddressViewModel
    /// Told whether the place was saved; the presenter closes the sheet.
    let onClose: (Bool) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            screen
                .transition(.opacity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .scrollEdgeBar(edge: .top) { header }
        .background(Color.white.ignoresSafeArea())
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: viewModel.screens)
        .interactiveDismissDisabled(viewModel.losesChangesOnClose || viewModel.isSaving)
        .onChange(of: viewModel.didSave) { saved in
            if saved { onClose(true) }
        }
        .onChange(of: viewModel.isSaving) { saving in
            if saving { UIAccessibility.post(notification: .announcement, argument: "Saving".localized()) }
        }
        .alert(item: $viewModel.message, content: alert)
    }

    // MARK: - Parts

    private var header: some View {
        HStack(spacing: 0) {
            Group {
                if viewModel.showsBack {
                    SheetCircleButton(symbol: "arrow.left", label: "Back".localized(), look: .light) { viewModel.back() }
                } else {
                    Color.clear
                }
            }
            .frame(width: 48, height: 48)
            Text(viewModel.title)
                .font(.custom("Usual-Medium", size: 16, relativeTo: .body))
                .tracking(-0.16)
                .foregroundColor(.darkBlue)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 48)
                .accessibilityAddTraits(.isHeader)
            Group {
                if viewModel.screen == .country {
                    Color.clear
                } else {
                    SheetCircleButton(symbol: "xmark", label: "Close".localized(), look: .light) { close() }
                }
            }
            .frame(width: 48, height: 48)
        }
        .padding(14)
    }

    @ViewBuilder private var screen: some View {
        switch viewModel.screen {
        case .search:
            let typed = Binding(get: { viewModel.searchText }, set: { viewModel.typeSearch($0) })
            PlaceSearchView(text: typed, matches: viewModel.shownMatches, onPick: { viewModel.pick($0) }, onCustom: { viewModel.addCustom() })

        case .form:
            PlaceAddressFormView(viewModel: viewModel) { close() }

        case .country:
            CountryPickerSheet(chosen: viewModel.place.country) { viewModel.chooseCountry($0) }
        }
    }

    // MARK: - Actions

    private func close() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        if viewModel.canCloseNow() { onClose(false) }
    }

    private func alert(for message: PlaceAddressViewModel.Message) -> Alert {
        switch message {
        case .discardChanges:
            let discard = Alert.Button.destructive(Text("Discard".localized())) { onClose(false) }
            let keep = Alert.Button.cancel(Text("KeepEditing".localized()))
            let title = Text("CoordinatesDiscardTitle".localized())
            return Alert(title: title, message: Text("PlaceDiscardMessage".localized()), primaryButton: discard, secondaryButton: keep)

        case .saveFailed, .searchFailed:
            return Alert(title: Text("Error".localized()), message: Text("ErrorMessage".localized()), dismissButton: .default(Text(String.ok)))

        case .noInternet:
            let message = Text("NoInternetMessage".localized())
            return Alert(title: Text("NoInternetTitle".localized()), message: message, dismissButton: .default(Text("OK".localized())))
        }
    }
}

extension PlaceAddressSheet {
    /// The sheet for one record, for UIKit to present. It closes itself, then tells `onClose` whether it saved.
    static func host(for viewModel: FilePreviewViewModel, onClose: @escaping (Bool) -> Void) -> UIViewController {
        let saved = PlaceAddress(location: viewModel.recordVO?.recordVO?.locnVO)
        let sheetModel = PlaceAddressViewModel(saved: saved) { [weak viewModel] place, completion in
            guard let viewModel else { completion(false); return }
            viewModel.savePlace(place, completion: completion)
        }
        weak var host: UIViewController?
        let view = PlaceAddressSheet(viewModel: sheetModel) { saved in
            // Asked of the presenter, so a message that is still open over the sheet closes with it.
            host?.presentingViewController?.dismiss(animated: true) { onClose(saved) }
        }
        let controller = UIHostingController(rootView: view)
        controller.modalPresentationStyle = .pageSheet
        controller.sheetPresentationController?.preferredCornerRadius = EditDateAndTimeView.sheetCornerRadius
        host = controller
        return controller
    }
}
