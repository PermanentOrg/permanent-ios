//
//  PlaceAddressViewModelTests.swift
//  PermanentTests
//
//  Created by Lucian Cerbu on 07.12.2026.
//

import Foundation
import Testing
@testable import Permanent

/// The place and address sheet: which screen opens, what the search shows, how the form and its title change,
/// when Save is on, and what a close and a save do.
@MainActor
struct PlaceAddressViewModelTests {
    private let westin = PlaceAddress(
        name: "The Westin Houston Downtown", address: "1520 Texas Ave", city: "Houston", state: "Texas",
        postalCode: "77002", country: "United States of America"
    )
    private let match = PlaceSearch.Match(id: "westin", name: "The Westin Houston Downtown", address: "1520 Texas Ave, Houston, TX 77002, United States")

    // MARK: - Opening

    @Test("With no saved place the sheet opens on the search, with only the X")
    func opensOnSearch() {
        let sheet = makeSheet()

        #expect(sheet.screen == .search)
        #expect(sheet.title == "Add a place or address")
        #expect(!sheet.showsBack)
        #expect(sheet.matches == .none)
        #expect(!sheet.canSave)
        #expect(!sheet.losesChangesOnClose)
    }

    @Test("A saved place opens on the form as Edit place or address, with the search row and no Save")
    func opensOnEdit() {
        let sheet = makeSheet(saved: westin)

        #expect(sheet.screen == .form)
        #expect(sheet.title == "Edit place or address")
        #expect(!sheet.showsBack)
        #expect(sheet.showsSearchRow)
        #expect(sheet.showsClear)
        #expect(!sheet.showsNameChip)
        #expect(sheet.place == westin)
        #expect(!sheet.canSave)
    }

    // MARK: - Search

    @Test("Typed text shows the loading row, then the matches, and says so to VoiceOver once")
    func searchShowsMatches() {
        let server = FakeServer()
        server.matches = [match]
        var heard: [String] = []
        let sheet = makeSheet(server: server)
        sheet.announce = { heard.append($0) }

        sheet.typeSearch("The")
        sheet.typeSearch("The Westin")

        #expect(sheet.matches == .loading)
        #expect(heard == ["Searching places"])
        #expect(server.searched.isEmpty, "nothing is sent while the member types")

        server.endTyping()

        #expect(server.searched == ["The Westin"])
        #expect(sheet.matches == .found([match]))
    }

    @Test("A search with no match shows No places found and says it")
    func searchWithNoMatch() {
        let server = FakeServer()
        var heard: [String] = []
        let sheet = makeSheet(server: server)
        sheet.announce = { heard.append($0) }

        sheet.typeSearch("zzzzqqqq")
        server.endTyping()

        #expect(sheet.matches == .empty)
        #expect(heard.last == "No places found")
    }

    @Test("A failed search with internet shows the error alert, not No places found and not the loading row for ever")
    func failedSearchShowsTheError() {
        let server = FakeServer()
        server.searchFails = true
        let sheet = makeSheet(server: server)

        sheet.typeSearch("The Westin")
        server.endTyping()

        #expect(sheet.matches == .none)
        #expect(sheet.message == .searchFailed)
    }

    @Test("A search that fails after the member opened the custom form shows no alert over the form")
    func failedSearchBehindTheFormShowsNoAlert() {
        let server = FakeServer()
        server.searchFails = true
        server.holdsAnswers = true
        let sheet = makeSheet(server: server)

        sheet.typeSearch("The Westin")
        server.endTyping()
        sheet.addCustom()
        server.answerHeldSearches()

        #expect(sheet.screen == .form)
        #expect(sheet.message == nil)
    }

    @Test("Emptied text removes the matches and drops the answer that is on its way")
    func emptiedTextDropsTheAnswer() {
        let server = FakeServer()
        server.matches = [match]
        server.holdsAnswers = true
        let sheet = makeSheet(server: server)

        sheet.typeSearch("The Westin")
        server.endTyping()
        sheet.typeSearch("")
        server.answerHeldSearches()

        #expect(sheet.matches == .none)
    }

    @Test("With no internet a search shows the No Internet Connection alert and no loading row")
    func searchWithNoInternet() {
        let server = FakeServer()
        server.isConnected = false
        let sheet = makeSheet(server: server)

        sheet.typeSearch("The Westin")
        server.endTyping()

        #expect(sheet.message == .noInternet)
        #expect(sheet.matches == .none)
        #expect(server.searched.isEmpty)
    }

    // MARK: - A picked match

    @Test("A tapped match fills the form, keeps the title, shows the name as a chip and turns Save on")
    func pickedMatchFillsTheForm() {
        let server = FakeServer()
        server.fetched = westin
        let sheet = makeSheet(server: server)

        sheet.pick(match)

        #expect(server.fetchedIds == ["westin"])
        #expect(sheet.screen == .form)
        #expect(sheet.title == "Add a place or address")
        #expect(sheet.showsBack)
        #expect(sheet.showsNameChip)
        #expect(!sheet.showsSearchRow)
        #expect(sheet.place == westin)
        #expect(sheet.canSave)

        sheet.back()

        #expect(sheet.screen == .search)
    }

    @Test("While a tapped match is read the loading row shows and is said, and a second tap is not sent")
    func heldPickShowsLoadingOnce() {
        let server = FakeServer()
        server.matches = [match]
        server.fetched = westin
        server.holdsAnswers = true
        var heard: [String] = []
        let sheet = makeSheet(server: server)
        sheet.announce = { heard.append($0) }

        sheet.pick(match)
        sheet.pick(match)

        #expect(sheet.isPicking)
        #expect(sheet.shownMatches == .loading)
        #expect(heard == ["Searching places"])
        #expect(server.fetchedIds == ["westin"])
        #expect(sheet.screen == .search)

        server.answerHeldFetches()

        #expect(!sheet.isPicking)
        #expect(sheet.screen == .form)
        #expect(sheet.place == westin)
    }

    @Test("A late answer for a tapped match does not replace the custom form the member types in")
    func lateAnswerKeepsTheCustomForm() {
        let server = FakeServer()
        server.fetched = westin
        server.holdsAnswers = true
        let sheet = makeSheet(server: server)
        sheet.pick(match)

        sheet.addCustom()
        sheet.type("Our house", in: .name)
        server.answerHeldFetches()

        #expect(sheet.place == PlaceAddress(name: "Our house"))
        #expect(sheet.title == "Custom place or address")
        #expect(!sheet.isPicking)
    }

    @Test("A late answer for a tapped match is dropped after new search text and after the back arrow")
    func lateAnswerIsDroppedAfterTheMemberMovesOn() {
        let server = FakeServer()
        server.fetched = PlaceAddress(name: "Other")
        server.holdsAnswers = true
        let typing = makeSheet(server: server)
        typing.pick(match)
        typing.typeSearch("Hilton")
        let edit = makeSheet(saved: westin, server: server)
        edit.openSearch()
        edit.pick(match)
        edit.back()

        server.answerHeldFetches()

        #expect(typing.screen == .search)
        #expect(typing.shownMatches == .loading, "the new search runs")
        #expect(!typing.isPicking)
        #expect(edit.place == westin)
        #expect(edit.title == "Edit place or address")
    }

    @Test("A match whose address cannot be read fills only its name")
    func unreadableMatchKeepsItsName() {
        let sheet = makeSheet()

        sheet.pick(match)

        #expect(sheet.place == PlaceAddress(name: "The Westin Houston Downtown"))
        #expect(sheet.screen == .form)
    }

    @Test("The chip's × removes only the name; the title stays")
    func chipRemovesOnlyTheName() {
        let server = FakeServer()
        server.fetched = westin
        let sheet = makeSheet(server: server)
        sheet.pick(match)

        sheet.removeName()

        #expect(sheet.place.name.isEmpty)
        #expect(sheet.place.address == "1520 Texas Ave")
        #expect(!sheet.showsNameChip)
        #expect(sheet.title == "Add a place or address")
    }

    @Test("A typed change in any field makes the place custom", arguments: PlaceAddressViewModel.Field.allCases)
    func typingMakesItCustom(field: PlaceAddressViewModel.Field) {
        let server = FakeServer()
        server.fetched = westin
        let sheet = makeSheet(server: server)
        sheet.pick(match)

        sheet.type(sheet.text(of: field), in: field)
        #expect(sheet.title == "Add a place or address", "the same text is no change")

        sheet.type("Other", in: field)

        #expect(sheet.text(of: field) == "Other")
        #expect(sheet.title == "Custom place or address")
        #expect(!sheet.showsNameChip)
    }

    // MARK: - Custom and edit

    @Test("Add custom place or address opens the empty form; Save turns on with the first letter")
    func customFormStartsEmpty() {
        let sheet = makeSheet()

        sheet.addCustom()

        #expect(sheet.screen == .form)
        #expect(sheet.title == "Custom place or address")
        #expect(sheet.showsBack)
        #expect(sheet.place.isEmpty)
        #expect(!sheet.showsClear)
        #expect(!sheet.canSave)

        sheet.type(" ", in: .name)
        #expect(!sheet.canSave, "a space is no text")

        sheet.type("O", in: .name)
        #expect(sheet.canSave)
        #expect(sheet.showsClear)
    }

    @Test("Search a place... opens the search over the edit form, and the back arrow returns with nothing changed")
    func searchFromEditAndBack() {
        let sheet = makeSheet(saved: westin)

        sheet.openSearch()

        #expect(sheet.screen == .search)
        #expect(sheet.title == "Add a place or address")
        #expect(sheet.showsBack)

        sheet.back()

        #expect(sheet.screen == .form)
        #expect(sheet.title == "Edit place or address")
        #expect(sheet.place == westin)
        #expect(!sheet.losesChangesOnClose)
    }

    @Test("A match picked from the edit form's search replaces the place and has no search to go back to")
    func matchReplacesTheSavedPlace() {
        let other = PlaceAddress(name: "The Westin Harbour Castle", city: "Toronto", country: "Canada")
        let server = FakeServer()
        server.fetched = other
        let sheet = makeSheet(saved: westin, server: server)
        sheet.openSearch()

        sheet.pick(match)

        #expect(sheet.screens == [.form])
        #expect(sheet.place == other)
        #expect(sheet.showsSearchRow)
        #expect(sheet.canSave)
    }

    @Test("A country chosen from the list fills the field, makes the place custom and goes back")
    func countryChoice() {
        let sheet = makeSheet(saved: westin)

        sheet.openCountry()
        #expect(sheet.screen == .country)
        #expect(sheet.title == "Country")
        #expect(sheet.showsBack)

        sheet.chooseCountry("Romania")

        #expect(sheet.screen == .form)
        #expect(sheet.place.country == "Romania")
        #expect(sheet.title == "Custom place or address")
        #expect(sheet.canSave)
    }

    @Test("The same country chosen again changes nothing")
    func sameCountryIsNoChange() {
        let sheet = makeSheet(saved: westin)
        sheet.openCountry()

        sheet.chooseCountry("United States of America")

        #expect(sheet.title == "Edit place or address")
        #expect(!sheet.canSave)
    }

    @Test("Clear empties the six texts; Save then sends the empty place")
    func clearThenSave() {
        let server = FakeServer()
        let sheet = makeSheet(saved: westin, server: server)

        sheet.clear()

        #expect(sheet.place.isEmpty)
        #expect(!sheet.showsClear)
        #expect(sheet.canSave)

        sheet.saveChanges()

        #expect(server.saves == [PlaceAddress()])
        #expect(sheet.didSave)
    }

    // MARK: - Switches

    private typealias Option = PlaceAddressViewModel.Option

    @Test("A saved place opens with its switches as saved")
    func opensWithSavedSwitches() {
        var saved = westin
        saved.isApproximate = true
        let sheet = makeSheet(saved: saved)

        #expect(Option.allCases.map(sheet.isOn) == [true, false, false])
        #expect(Option.allCases.allSatisfy(sheet.isEnabled))
        #expect(!sheet.canSave)
    }

    @Test("A switch alone turns Save on, keeps the title, and its change is asked about on close", arguments: PlaceAddressViewModel.Option.allCases)
    func switchIsAChange(option: PlaceAddressViewModel.Option) {
        let sheet = makeSheet(saved: westin)

        sheet.setOption(option, on: true)

        #expect(sheet.isOn(option))
        #expect(sheet.title == "Edit place or address")
        #expect(sheet.canSave)
        #expect(sheet.losesChangesOnClose)

        sheet.setOption(option, on: false)

        #expect(!sheet.canSave)
        #expect(!sheet.losesChangesOnClose)
    }

    @Test("A switch on a picked place keeps the title and the name chip")
    func switchKeepsThePickedForm() {
        let sheet = makeSheet()
        sheet.typeSearch("westin")
        sheet.pick(match)

        sheet.setOption(.approximate, on: true)

        #expect(sheet.title == "Add a place or address")
        #expect(sheet.showsNameChip)
        #expect(sheet.place.isApproximate)
    }

    @Test("Unknown shows the other two switches off and disabled, hides the search row, and gives all back when it goes off")
    func unknownHoldsTheOtherSwitches() {
        let sheet = makeSheet(saved: westin)
        sheet.setOption(.uncertain, on: true)

        sheet.setOption(.unknown, on: true)

        #expect(Option.allCases.map(sheet.isOn) == [false, false, true])
        #expect(Option.allCases.map(sheet.isEnabled) == [false, false, true])
        #expect(!sheet.showsSearchRow)
        #expect(sheet.showsClear)

        sheet.setOption(.approximate, on: true)
        #expect(!sheet.place.isApproximate)

        sheet.setOption(.unknown, on: false)

        #expect(Option.allCases.map(sheet.isOn) == [false, true, false])
        #expect(Option.allCases.allSatisfy(sheet.isEnabled))
        #expect(sheet.showsSearchRow)
        #expect(sheet.text(of: .name) == "The Westin Houston Downtown")
    }

    @Test("An unknown place saves with no text and no other switch")
    func unknownSavesNoText() {
        let server = FakeServer()
        let sheet = makeSheet(saved: westin, server: server)
        sheet.setOption(.approximate, on: true)
        sheet.setOption(.unknown, on: true)

        sheet.saveChanges()

        #expect(server.saves == [PlaceAddress(isUnknown: true)])
        #expect(sheet.didSave)
    }

    @Test("A saved unknown place opens with no search row; text that Unknown hides is not a change")
    func savedUnknownOpens() {
        let sheet = makeSheet(saved: PlaceAddress(isUnknown: true))

        #expect(sheet.screen == .form)
        #expect(sheet.isOn(.unknown))
        #expect(!sheet.showsSearchRow)
        #expect(sheet.showsClear)
        #expect(!sheet.canSave)

        sheet.setOption(.unknown, on: false)
        sheet.type("Farm", in: .name)
        sheet.setOption(.unknown, on: true)

        #expect(!sheet.canSave)
        #expect(!sheet.losesChangesOnClose)
    }

    @Test("A new custom place with only a switch on can be saved")
    func switchAloneCanBeSaved() {
        let server = FakeServer()
        let sheet = makeSheet(server: server)
        sheet.addCustom()
        #expect(!sheet.canSave)

        sheet.setOption(.unknown, on: true)
        #expect(sheet.canSave)
        sheet.saveChanges()

        #expect(server.saves == [PlaceAddress(isUnknown: true)])
    }

    @Test("Clear turns the switches off too")
    func clearTurnsSwitchesOff() {
        var saved = westin
        saved.isApproximate = true
        saved.isUncertain = true
        let server = FakeServer()
        let sheet = makeSheet(saved: saved, server: server)

        sheet.clear()

        #expect(Option.allCases.map(sheet.isOn) == [false, false, false])
        sheet.saveChanges()
        #expect(server.saves == [PlaceAddress()])
    }

    @Test("During a save no switch changes")
    func switchesWaitForTheSave() {
        let server = FakeServer()
        server.holdsAnswers = true
        let sheet = makeSheet(saved: westin, server: server)
        sheet.setOption(.approximate, on: true)
        sheet.saveChanges()

        sheet.setOption(.uncertain, on: true)

        #expect(!Option.allCases.contains(where: sheet.isEnabled))
        #expect(!sheet.place.isUncertain)
        server.answerHeldSaves(true)
        #expect(sheet.didSave)
    }

    // MARK: - Close and save

    @Test("The X closes at once with no change, and asks first after a change")
    func closeAsksAfterAChange() {
        let sheet = makeSheet(saved: westin)

        #expect(sheet.canCloseNow())
        #expect(sheet.message == nil)

        sheet.type("Dallas", in: .city)

        #expect(!sheet.canCloseNow())
        #expect(sheet.message == .discardChanges)
    }

    @Test("Typed search text alone is nothing to lose")
    func searchTextIsNoChange() {
        let sheet = makeSheet()

        sheet.typeSearch("The Westin")

        #expect(sheet.canCloseNow())
    }

    @Test("A save sends the form's place once and closes the sheet")
    func saveSendsThePlace() {
        let server = FakeServer()
        server.holdsAnswers = true
        let sheet = makeSheet(saved: westin, server: server)
        sheet.type("Dallas", in: .city)

        sheet.saveChanges()
        sheet.saveChanges()

        #expect(sheet.isSaving)
        #expect(!sheet.canCloseNow(), "the sheet waits for the save")
        #expect(sheet.message == nil)
        var expected = westin
        expected.city = "Dallas"
        #expect(server.saves == [expected])

        server.answerHeldSaves(true)

        #expect(!sheet.isSaving)
        #expect(sheet.didSave)
    }

    @Test("A failed save shows the error alert and keeps the sheet and its text")
    func failedSaveKeepsTheSheet() {
        let server = FakeServer()
        server.saveSucceeds = false
        let sheet = makeSheet(saved: westin, server: server)
        sheet.type("Dallas", in: .city)

        sheet.saveChanges()

        #expect(sheet.message == .saveFailed)
        #expect(!sheet.didSave)
        #expect(!sheet.isSaving)
        #expect(sheet.place.city == "Dallas")
        #expect(sheet.canSave)
    }

    @Test("With no internet Save shows the No Internet Connection alert and sends nothing")
    func saveWithNoInternet() {
        let server = FakeServer()
        server.isConnected = false
        let sheet = makeSheet(saved: westin, server: server)
        sheet.type("Dallas", in: .city)

        sheet.saveChanges()

        #expect(sheet.message == .noInternet)
        #expect(server.saves.isEmpty)
        #expect(!sheet.isSaving)
    }

    @Test("With no internet a tapped match shows the alert and stays on the search")
    func pickWithNoInternet() {
        let server = FakeServer()
        server.isConnected = false
        let sheet = makeSheet(server: server)

        sheet.pick(match)

        #expect(sheet.message == .noInternet)
        #expect(sheet.screen == .search)
        #expect(server.fetchedIds.isEmpty)
    }

    // MARK: - Helpers

    /// Stands in for Google Places, the network state, the typing pause and the save.
    private final class FakeServer {
        var matches: [PlaceSearch.Match] = []
        var searchFails = false
        var fetched: PlaceAddress?
        var isConnected = true
        var saveSucceeds = true
        /// Held answers wait for `answerHeldSearches`, `answerHeldFetches` or `answerHeldSaves`.
        var holdsAnswers = false

        private(set) var searched: [String] = []
        private(set) var fetchedIds: [String] = []
        private(set) var saves: [PlaceAddress] = []
        private var pausedWork: (() -> Void)?
        private var heldSearches: [() -> Void] = []
        private var heldSaves: [(Bool) -> Void] = []
        private var heldFetches: [() -> Void] = []

        var search: PlaceSearch {
            var search = PlaceSearch()
            search.find = { [self] text, completion in
                searched.append(text)
                let answer = { [self] in completion(searchFails ? .failure(APIError.unknown) : .success(matches)) }
                if holdsAnswers { heldSearches.append(answer) } else { answer() }
            }
            search.fetch = { [self] id, completion in
                fetchedIds.append(id)
                let answer = { [self] in completion(fetched) }
                if holdsAnswers { heldFetches.append(answer) } else { answer() }
            }
            return search
        }

        func wait(_ work: @escaping () -> Void) -> () -> Void {
            pausedWork = work
            return { [self] in pausedWork = nil }
        }

        /// The member stops typing: the search that waited is sent.
        func endTyping() {
            let work = pausedWork
            pausedWork = nil
            work?()
        }

        func save(_ place: PlaceAddress, _ completion: @escaping (Bool) -> Void) {
            saves.append(place)
            if holdsAnswers { heldSaves.append(completion) } else { completion(saveSucceeds) }
        }

        func answerHeldSearches() {
            heldSearches.forEach { $0() }
            heldSearches = []
        }

        func answerHeldFetches() {
            heldFetches.forEach { $0() }
            heldFetches = []
        }

        func answerHeldSaves(_ saved: Bool) {
            heldSaves.forEach { $0(saved) }
            heldSaves = []
        }
    }

    private func makeSheet(saved: PlaceAddress = PlaceAddress(), server: FakeServer = FakeServer()) -> PlaceAddressViewModel {
        PlaceAddressViewModel(
            saved: saved, search: server.search, isConnected: { server.isConnected },
            wait: { server.wait($0) }, save: { server.save($0, $1) }
        )
    }
}
