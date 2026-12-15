//
//  ChooseCoordinatesView.swift
//  Permanent
//
//  Created by Lucian Cerbu on 02.12.2026.
//

import GoogleMaps
import SwiftUI

/// The "Choose coordinates" sheet: a map with one pin, and over it the title, the X and the coordinates field.
/// Save shows at the bottom after a change.
struct ChooseCoordinatesView: View {
    @StateObject var viewModel: ChooseCoordinatesViewModel
    /// Told whether the coordinates were saved; the presenter closes the sheet.
    let onClose: (Bool) -> Void

    @FocusState private var fieldIsFocused: Bool
    @ScaledMetric(relativeTo: .subheadline) private var iconSize = 24.0

    var body: some View {
        GeometryReader { screen in
            GeometryReader { proxy in
                ZStack(alignment: .top) {
                    // With Save up, the keyboard and the Save bar lie over the map; with no Save the pin keeps its place.
                    map(
                        coveredTop: coveredTop(keyboardIsUp: Self.keyboardIsUp(under: screen.safeAreaInsets.bottom)),
                        coveredBottom: viewModel.showsSave ? proxy.safeAreaInsets.bottom : 0
                    )
                    VStack(spacing: 0) {
                        header
                        field
                            .padding(.horizontal, 24)
                            .disabled(viewModel.isSaving)
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if viewModel.showsSave {
                    saveButton
                        .padding(.bottom, Self.saveBottomSpace(under: screen.safeAreaInsets.bottom))
                }
            }
        }
        .background(Color.blue25.ignoresSafeArea())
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

    private func map(coveredTop: CGFloat, coveredBottom: CGFloat) -> some View {
        let pin = Binding(get: { viewModel.coordinates }, set: { place in
            fieldIsFocused = false
            viewModel.pick(place)
        })
        let start = GMSCameraPosition(target: viewModel.startPlace, zoom: viewModel.startZoom)
        let haptic = { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
        return MapView(
            coordinates: pin, keepsMapStill: true, start: start, pin: .sheet,
            coveredBottom: coveredBottom, coveredTop: coveredTop, pinMoveHaptic: haptic
        )
            .ignoresSafeArea()
            .allowsHitTesting(!viewModel.isSaving)
    }

    /// A 52pt top cover puts the pin tip 26pt under the sheet's middle, as the design has it. Between the field
    /// and Save over the keyboard, a cover that ends 38pt under the field puts the tip 11pt under the gap's middle.
    private func coveredTop(keyboardIsUp: Bool) -> CGFloat {
        let headerHeight: CGFloat = 84
        let fieldHeight = 32 + iconSize
        let spaceUnderField: CGFloat = 38
        return keyboardIsUp && viewModel.showsSave ? headerHeight + fieldHeight + spaceUnderField : 52
    }

    private var header: some View {
        HStack(spacing: 0) {
            Color.clear
                .frame(width: 48, height: 1)
            Text("ChooseCoordinates".localized())
                .font(.custom("Usual-Medium", size: 16, relativeTo: .body))
                .tracking(-0.16)
                .foregroundColor(.darkBlue)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 48)
                .accessibilityAddTraits(.isHeader)
            SheetCircleButton(symbol: "xmark", label: "Close".localized(), look: .light) { close() }
                .frame(width: 48, height: 48)
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 22)
        .background(headerFade.allowsHitTesting(false))
    }

    /// White at the top that fades to clear, so the title reads over the map.
    private var headerFade: LinearGradient {
        let stops = [Gradient.Stop(color: .white, location: 0.1), Gradient.Stop(color: .white.opacity(0), location: 1)]
        return LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
    }

    private var field: some View {
        let typed = Binding(get: { viewModel.text }, set: { viewModel.type($0) })
        let prompt = Text("CoordinatesPlaceholder".localized()).foregroundColor(.darkBlue.opacity(0.64))
        return HStack(spacing: 16) {
            Image(systemName: "scope")
                .font(.system(size: 16))
                .foregroundStyle(Gradient.purpleYellowGradient)
                .frame(width: iconSize, height: iconSize)
                .accessibilityHidden(true)
            TextField("", text: typed, prompt: prompt)
                .font(.custom("Usual-Regular", size: 14, relativeTo: .subheadline))
                .foregroundColor(.darkBlue)
                .tint(.darkBlue)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.characters)
                .focused($fieldIsFocused)
                .onSubmit { viewModel.announcePin() }
                .frame(minHeight: 24)
                .accessibilityLabel("Coordinates".localized())
            if !viewModel.text.isEmpty {
                Button {
                    viewModel.clear()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(fieldIsFocused ? .darkBlue : .blue200)
                        .frame(width: iconSize, height: iconSize)
                        .contentShape(Rectangle().inset(by: -10))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("ClearCoordinates".localized())
            }
        }
        .padding(16)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(fieldIsFocused ? Color.blue100 : Color.blue50, lineWidth: 1))
        .shadow(color: Color.darkBlue.opacity(0.12), radius: 16, y: 24)
    }

    private var saveButton: some View {
        Button {
            // Text that names no place keeps the keyboard, so the member can correct it after the alert.
            if viewModel.isValid { fieldIsFocused = false }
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
        .disabled(viewModel.isSaving)
        .font(.custom("Usual-Medium", size: 14, relativeTo: .subheadline))
        .dynamicTypeSize(...DynamicTypeSize.large)
        .padding(.horizontal, 24)
        .padding(.top, 16)
    }

    /// The space below Save. The button floats on the map, so the space to the screen edge stays about 32pt:
    /// the home indicator area counts as a part of it, and above the keyboard it is 24pt.
    static func saveBottomSpace(under safeAreaBottom: CGFloat) -> CGFloat {
        keyboardIsUp(under: safeAreaBottom) ? 24 : max(32 - safeAreaBottom, 0)
    }

    /// A bottom safe area this high is the keyboard; the home indicator area is far lower.
    static func keyboardIsUp(under safeAreaBottom: CGFloat) -> Bool {
        safeAreaBottom > 100
    }

    // MARK: - Actions

    private func close() {
        fieldIsFocused = false
        if viewModel.canCloseNow() { onClose(false) }
    }

    private func alert(for message: ChooseCoordinatesViewModel.Message) -> Alert {
        switch message {
        case .discardChanges:
            let discard = Alert.Button.destructive(Text("Discard".localized())) { onClose(false) }
            let keep = Alert.Button.cancel(Text("KeepEditing".localized()))
            let title = Text("CoordinatesDiscardTitle".localized())
            return Alert(title: title, message: Text("CoordinatesDiscardMessage".localized()), primaryButton: discard, secondaryButton: keep)

        case .saveFailed:
            return Alert(title: Text("Error".localized()), message: Text("ErrorMessage".localized()), dismissButton: .default(Text(String.ok)))

        case .notRecognized:
            let edit = Alert.Button.default(Text("EditCoordinates".localized())) { fieldIsFocused = true }
            let title = Text("CoordinatesNotRecognizedTitle".localized())
            return Alert(title: title, message: Text("CoordinatesNotRecognizedMessage".localized()), dismissButton: edit)
        }
    }
}

extension ChooseCoordinatesView {
    /// The sheet for one record, for UIKit to present. It closes itself, then tells `onClose` whether it saved.
    static func host(for viewModel: FilePreviewViewModel, onClose: @escaping (Bool) -> Void) -> UIViewController {
        let location = viewModel.recordVO?.recordVO?.locnVO
        var opening: CLLocationCoordinate2D?
        if let latitude = location?.latitude, let longitude = location?.longitude {
            opening = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        }
        let sheetModel = ChooseCoordinatesViewModel(coordinates: opening) { [weak viewModel] coordinates, completion in
            guard let viewModel else { completion(false); return }
            viewModel.saveCoordinates(coordinates, completion: completion)
        }
        weak var host: UIViewController?
        let view = ChooseCoordinatesView(viewModel: sheetModel) { saved in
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
