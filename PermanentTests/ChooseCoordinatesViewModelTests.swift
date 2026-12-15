//
//  ChooseCoordinatesViewModelTests.swift
//  PermanentTests
//
//  Created by Lucian Cerbu on 02.12.2026.
//

import CoreLocation
import Foundation
import Testing
@testable import Permanent

/// The "Choose coordinates" sheet: what the field and the pin show, when Save shows, and what a close and a save do.
@MainActor
struct ChooseCoordinatesViewModelTests {
    private let lisbon = CLLocationCoordinate2D(latitude: 38.7078614, longitude: -9.4001392)
    private let lisbonText = "38.707861, -9.400139"

    // MARK: - Opening

    @Test("A record with coordinates opens on them, zoomed in, with the field text and no Save")
    func opensOnSavedCoordinates() {
        let sheet = ChooseCoordinatesViewModel(coordinates: lisbon) { _, _ in }

        #expect(sheet.text == lisbonText)
        #expect(CoordinatesText.isSamePlace(sheet.coordinates, lisbon))
        #expect(CoordinatesText.isSamePlace(sheet.startPlace, lisbon))
        #expect(sheet.startZoom == 12)
        #expect(!sheet.showsSave)
        #expect(!sheet.losesChangesOnClose)
    }

    @Test("A record with no coordinates opens with an empty field, no pin, the default place and no Save")
    func opensEmpty() {
        let sheet = ChooseCoordinatesViewModel(coordinates: nil) { _, _ in }

        #expect(sheet.text.isEmpty)
        #expect(sheet.coordinates == nil)
        #expect(CoordinatesText.isSamePlace(sheet.startPlace, Constants.API.Locations.initialLocation))
        #expect(sheet.startZoom == 6)
        #expect(sheet.isValid)
        #expect(!sheet.showsSave)
    }

    // MARK: - Changing

    @Test("A place picked on the map moves the pin, writes the field in decimal degrees and shows Save")
    func mapPickMovesThePin() {
        var heard: [String] = []
        let sheet = ChooseCoordinatesViewModel(coordinates: nil) { _, _ in }
        sheet.announce = { heard.append($0) }

        sheet.pick(lisbon)

        #expect(CoordinatesText.isSamePlace(sheet.coordinates, lisbon))
        #expect(sheet.text == lisbonText)
        #expect(sheet.showsSave)
        #expect(heard.count == 1)
        #expect(heard.first?.contains(lisbonText) == true)
    }

    @Test("Typed text that names a place moves the pin and stays as typed")
    func typedPlaceMovesThePin() throws {
        let sheet = ChooseCoordinatesViewModel(coordinates: lisbon) { _, _ in }

        sheet.type("35°24'36\" N 138°52'12\" E")

        #expect(sheet.text == "35°24'36\" N 138°52'12\" E")
        let pin = try #require(sheet.coordinates)
        #expect(abs(pin.latitude - 35.41) < 0.000001)
        #expect(abs(pin.longitude - 138.87) < 0.000001)
        #expect(sheet.showsSave)
    }

    @Test("Text that names no place keeps the pin and still shows Save, and a close still asks")
    func invalidTextKeepsThePin() {
        let sheet = ChooseCoordinatesViewModel(coordinates: nil) { _, _ in }
        sheet.pick(lisbon)

        sheet.type("95 N 10 E")

        #expect(CoordinatesText.isSamePlace(sheet.coordinates, lisbon))
        #expect(!sheet.isValid)
        #expect(sheet.showsSave)
        #expect(sheet.losesChangesOnClose)
    }

    @Test("Save on text that names no place saves nothing and says how to write coordinates")
    func saveOnInvalidTextShowsNotRecognized() {
        var calls = 0
        let sheet = ChooseCoordinatesViewModel(coordinates: lisbon) { _, _ in calls += 1 }

        sheet.type("38°kjhd")
        sheet.saveChanges()

        #expect(calls == 0)
        #expect(!sheet.isSaving)
        #expect(sheet.message == .notRecognized)

        sheet.message = nil
        sheet.type("35.41, 138.87")
        sheet.saveChanges()
        #expect(calls == 1)
        #expect(sheet.message == nil)
    }

    @Test("The same place typed another way is no change")
    func samePlaceIsNoChange() {
        let place = CLLocationCoordinate2D(latitude: 38.5, longitude: -9.25)
        let sheet = ChooseCoordinatesViewModel(coordinates: place) { _, _ in }

        sheet.type("38.5, -9.25")

        #expect(!sheet.showsSave)
        #expect(!sheet.losesChangesOnClose)
    }

    @Test("The field's own text typed again is no change, though its rounded numbers differ")
    func sameFieldTextIsNoChange() {
        let sheet = ChooseCoordinatesViewModel(coordinates: lisbon) { _, _ in }

        sheet.type(lisbonText + " ")

        #expect(CoordinatesText.isSamePlace(sheet.coordinates, lisbon))
        #expect(!sheet.showsSave)
        #expect(!sheet.losesChangesOnClose)
    }

    @Test("The text of a picked place read again does not move the pin")
    func pickedTextIsNoMove() {
        let picked = CLLocationCoordinate2D(latitude: 40.48250750140245, longitude: -3.377832882106304)
        let sheet = ChooseCoordinatesViewModel(coordinates: lisbon) { _, _ in }
        sheet.pick(picked)

        sheet.type(sheet.text)

        #expect(CoordinatesText.isSamePlace(sheet.coordinates, picked))
        #expect(sheet.showsSave)
    }

    @Test("Clear empties the field, removes the pin, tells VoiceOver, and shows Save only when there was a pin to remove")
    func clearRemovesThePin() {
        var heard: [String] = []
        let saved = ChooseCoordinatesViewModel(coordinates: lisbon) { _, _ in }
        saved.announce = { heard.append($0) }
        saved.clear()
        #expect(saved.text.isEmpty)
        #expect(saved.coordinates == nil)
        #expect(saved.showsSave)
        #expect(heard == ["CoordinatesPinRemoved".localized()])

        let empty = ChooseCoordinatesViewModel(coordinates: nil) { _, _ in }
        empty.type("12")
        empty.clear()
        #expect(!empty.showsSave)
    }

    @Test("An emptied field removes the pin as the clear button does")
    func emptiedFieldRemovesThePin() {
        let sheet = ChooseCoordinatesViewModel(coordinates: lisbon) { _, _ in }
        sheet.type("  ")
        #expect(sheet.coordinates == nil)
        #expect(sheet.showsSave)
    }

    // MARK: - Closing

    @Test("The X closes at once with no change, and asks to confirm after one")
    func closeAsksAfterAChange() {
        let sheet = ChooseCoordinatesViewModel(coordinates: lisbon) { _, _ in }
        #expect(sheet.canCloseNow())
        #expect(sheet.message == nil)

        sheet.clear()
        #expect(!sheet.canCloseNow())
        #expect(sheet.message == .discardChanges)
    }

    // MARK: - Saving

    @Test("Save sends the pin's place and then closes; a clear sends no place")
    func saveSends() async {
        var sent: [CLLocationCoordinate2D?] = []
        let sheet = ChooseCoordinatesViewModel(coordinates: nil) { coordinates, completion in
            sent.append(coordinates)
            completion(true)
        }
        sheet.pick(lisbon)
        sheet.saveChanges()
        await wait { sheet.didSave }

        #expect(sheet.didSave)
        #expect(!sheet.isSaving)
        #expect(sent.count == 1)
        #expect(CoordinatesText.isSamePlace(sent.first.flatMap { $0 }, lisbon))

        var cleared: [CLLocationCoordinate2D?] = []
        let saved = ChooseCoordinatesViewModel(coordinates: lisbon) { coordinates, completion in
            cleared.append(coordinates)
            completion(true)
        }
        saved.clear()
        saved.saveChanges()
        await wait { saved.didSave }
        #expect(cleared.count == 1)
        #expect(cleared.first.map { $0 == nil } == true)
    }

    @Test("A failed save shows the error, keeps the change, and stays open")
    func failedSaveStaysOpen() async {
        let sheet = ChooseCoordinatesViewModel(coordinates: nil) { _, completion in completion(false) }
        sheet.pick(lisbon)
        sheet.saveChanges()
        await wait { sheet.message != nil }

        #expect(sheet.message == .saveFailed)
        #expect(!sheet.didSave)
        #expect(!sheet.isSaving)
        #expect(sheet.text == lisbonText)
        #expect(sheet.showsSave)
    }

    @Test("The pin and the field do not change while a save runs")
    func noChangeWhileSaving() {
        let sheet = ChooseCoordinatesViewModel(coordinates: nil) { _, _ in }
        sheet.pick(lisbon)
        sheet.saveChanges()

        sheet.clear()
        sheet.type("35.41, 138.87")
        sheet.pick(CLLocationCoordinate2D(latitude: 1, longitude: 2))

        #expect(sheet.isSaving)
        #expect(sheet.text == lisbonText)
        #expect(CoordinatesText.isSamePlace(sheet.coordinates, lisbon))
    }

    @Test("Nothing is sent with no change, with text that names no place, or while a save runs; the X waits for a save")
    func saveGuards() {
        var calls = 0
        var answer: ((Bool) -> Void)?
        let sheet = ChooseCoordinatesViewModel(coordinates: lisbon) { _, completion in
            calls += 1
            answer = completion
        }
        sheet.saveChanges()
        sheet.type("abc")
        sheet.saveChanges()
        #expect(calls == 0)
        #expect(sheet.message == .notRecognized)
        sheet.message = nil

        sheet.clear()
        sheet.saveChanges()
        sheet.saveChanges()
        #expect(calls == 1)
        #expect(sheet.isSaving)
        #expect(!sheet.canCloseNow())
        #expect(sheet.message == nil)

        sheet.pick(lisbon)
        sheet.type("35.41, 138.87")
        #expect(sheet.coordinates == nil)
        #expect(sheet.text.isEmpty)
        answer?(true)
    }

    // MARK: - Helpers

    /// Lets queued main-queue work run until the condition holds, for at most five seconds.
    private func wait(until condition: () -> Bool) async {
        let deadline = Date().addingTimeInterval(5)
        while !condition(), Date() < deadline {
            await Task.yield()
        }
    }
}
