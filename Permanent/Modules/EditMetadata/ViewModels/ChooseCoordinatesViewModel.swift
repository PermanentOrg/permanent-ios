//
//  ChooseCoordinatesViewModel.swift
//  Permanent
//
//  Created by Lucian Cerbu on 02.12.2026.
//

import CoreLocation
import UIKit

/// The state of the "Choose coordinates" sheet: the field's text, the pin's place, and the save.
final class ChooseCoordinatesViewModel: ObservableObject {
    typealias Save = (_ coordinates: CLLocationCoordinate2D?, _ completion: @escaping (Bool) -> Void) -> Void

    /// What the sheet tells the member: to confirm a close that loses changes, that the save failed,
    /// or that the typed text names no place.
    enum Message: Identifiable {
        case discardChanges, saveFailed, notRecognized

        var id: Self { self }
    }

    @Published private(set) var text: String
    /// The pin's place; nil shows no pin.
    @Published private(set) var coordinates: CLLocationCoordinate2D?
    @Published private(set) var isSaving = false
    @Published var message: Message?
    /// Set once the save succeeded; the sheet closes on it.
    @Published private(set) var didSave = false

    /// What VoiceOver hears when the pin moves or goes away; a test reads it.
    var announce: (String) -> Void = { UIAccessibility.post(notification: .announcement, argument: $0) }

    private let opening: CLLocationCoordinate2D?
    private let save: Save

    init(coordinates: CLLocationCoordinate2D?, save: @escaping Save) {
        opening = coordinates
        self.coordinates = coordinates
        text = coordinates.map(CoordinatesText.decimalDegrees) ?? ""
        self.save = save
    }

    // MARK: - State

    /// True for an empty field or text that names a place.
    var isValid: Bool {
        let typed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return typed.isEmpty || CoordinatesText.parse(typed) != nil
    }

    /// True when the pin is not where it was when the sheet opened.
    var hasChange: Bool {
        !CoordinatesText.isSamePlace(coordinates, opening)
    }

    /// Save shows for a change, and for text that names no place; a tap then says how to write it.
    var showsSave: Bool {
        hasChange || !isValid
    }

    /// True when a close would lose something the member did: a moved pin, or typed text that names no place.
    var losesChangesOnClose: Bool {
        hasChange || !isValid
    }

    /// Where the map opens: the saved place, else the default place.
    var startPlace: CLLocationCoordinate2D {
        opening ?? Constants.API.Locations.initialLocation
    }

    /// The zoom the map opens with: close on a saved place, wide on the default place.
    var startZoom: Float {
        opening == nil ? 6 : MapView.placeZoom
    }

    // MARK: - Actions

    /// Typed text that names a place moves the pin; an empty field removes it; other text leaves it.
    func type(_ typed: String) {
        guard !isSaving else { return }
        text = typed
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            coordinates = nil
        } else if let place = CoordinatesText.parse(trimmed) {
            // The field text is rounded, so text that the app wrote and reads again must give the same place, not a change.
            let written = CoordinatesText.decimalDegrees(place)
            let shown = [coordinates, opening].compactMap { $0 }.first { CoordinatesText.decimalDegrees($0) == written }
            coordinates = shown ?? place
        }
    }

    /// A long press on the map puts the pin there and writes the place in the field.
    func pick(_ place: CLLocationCoordinate2D?) {
        guard let place, !isSaving else { return }
        coordinates = place
        text = CoordinatesText.decimalDegrees(place)
        announcePin()
    }

    func clear() {
        guard !isSaving else { return }
        text = ""
        coordinates = nil
        announcePin()
    }

    /// Says where the pin is now; the field calls it when the member ends typing.
    func announcePin() {
        guard isValid else { return }
        if let coordinates {
            announce(String(format: "CoordinatesPinMoved".localized(), CoordinatesText.decimalDegrees(coordinates)))
        } else {
            announce("CoordinatesPinRemoved".localized())
        }
    }

    /// The X: asks first when changes would be lost, else answers true and the sheet closes. It waits for a running save.
    func canCloseNow() -> Bool {
        guard !isSaving else { return false }
        guard losesChangesOnClose else { return true }
        message = .discardChanges
        return false
    }

    /// Text that names no place is not saved; the member reads how to write coordinates.
    func saveChanges() {
        guard !isSaving else { return }
        guard isValid else {
            message = .notRecognized
            return
        }
        guard hasChange else { return }
        isSaving = true
        save(coordinates) { [weak self] saved in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isSaving = false
                if saved {
                    self.didSave = true
                } else {
                    self.message = .saveFailed
                }
            }
        }
    }
}
