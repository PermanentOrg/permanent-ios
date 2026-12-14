//
//  PlaceAddressViewModel.swift
//  Permanent
//
//  Created by Lucian Cerbu on 07.12.2026.
//

import UIKit

/// The state of the place and address sheet: which screen shows, the search, the form's six texts and three
/// switches, and the save.
final class PlaceAddressViewModel: ObservableObject {
    typealias Save = (_ place: PlaceAddress, _ completion: @escaping (Bool) -> Void) -> Void
    /// Runs the work after the member stops typing, and answers with a way to cancel it.
    typealias Wait = (_ work: @escaping () -> Void) -> (() -> Void)

    enum Screen: Equatable {
        case search, form, country
    }

    /// How the form was filled: from a search match, typed by the member, or opened on a saved place.
    enum Form: Equatable {
        case selected, custom, edit
    }

    enum Field: CaseIterable {
        case name, address, city, state, postalCode
    }

    /// The three switches under the Country row.
    enum Option: CaseIterable {
        case approximate, uncertain, unknown
    }

    enum Matches: Equatable {
        case none, loading, found([PlaceSearch.Match]), empty
    }

    /// What the sheet asks or tells the member in an alert.
    enum Message: Identifiable {
        case discardChanges, saveFailed, searchFailed, noInternet

        var id: Self { self }
    }

    /// The screens from the first to the one that shows; the back arrow removes the last.
    @Published private(set) var screens: [Screen]
    @Published private(set) var form: Form
    @Published private(set) var place: PlaceAddress
    @Published private(set) var searchText = ""
    @Published private(set) var matches: Matches = .none
    /// True from a tap on a match until its address is read or the member moves on.
    @Published private(set) var isPicking = false
    @Published private(set) var isSaving = false
    @Published var message: Message?
    /// Set once the save succeeded; the sheet closes on it.
    @Published private(set) var didSave = false

    /// What VoiceOver hears when the search state changes; a test reads it.
    var announce: (String) -> Void = { UIAccessibility.post(notification: .announcement, argument: $0) }

    private let saved: PlaceAddress
    private let search: PlaceSearch
    private let isConnected: () -> Bool
    private let wait: Wait
    private let save: Save
    private var cancelWait: (() -> Void)?
    private var searchRound = 0
    private var pickRound = 0

    init(
        saved: PlaceAddress,
        search: PlaceSearch = PlaceSearch(),
        isConnected: @escaping () -> Bool = { ReachabilityManager.shared.isConnected },
        wait: @escaping Wait = PlaceAddressViewModel.typingPause,
        save: @escaping Save
    ) {
        self.saved = saved
        self.search = search
        self.isConnected = isConnected
        self.wait = wait
        self.save = save
        place = saved
        form = .edit
        screens = saved.isEmpty ? [.search] : [.form]
    }

    /// Four tenths of a second with no new letter, so a search is not sent for each letter.
    static let typingPause: Wait = { work in
        let timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { _ in work() }
        return { timer.invalidate() }
    }

    /// An answer that is on the main thread already is used at once, so the screen does not wait a turn.
    private static func onMain(_ work: @escaping () -> Void) {
        if Thread.isMainThread {
            work()
        } else {
            DispatchQueue.main.async(execute: work)
        }
    }

    // MARK: - State

    var screen: Screen {
        screens.last ?? .search
    }

    /// What the search screen shows: the loading row stands in for the matches while a tapped match is read.
    var shownMatches: Matches {
        isPicking ? .loading : matches
    }

    var showsBack: Bool {
        screens.count > 1
    }

    var title: String {
        switch screen {
        case .search: return "PlaceAddTitle".localized()
        case .country: return "Country".localized()

        case .form:
            switch form {
            case .selected: return "PlaceAddTitle".localized()
            case .custom: return "PlaceCustomTitle".localized()
            case .edit: return "PlaceEditTitle".localized()
            }
        }
    }

    /// The picked place's name shows as a chip until the member removes it or types in a field.
    var showsNameChip: Bool {
        form == .selected && !place.name.isEmpty
    }

    /// "Search a place..." shows on the form of a saved place, which has no search behind it.
    /// An unknown place has nothing to search.
    var showsSearchRow: Bool {
        screens.first == .form && !place.isUnknown
    }

    var showsClear: Bool {
        !place.isEmpty
    }

    /// Save is on for a form that differs from the saved place; a new place also needs text in a field.
    var canSave: Bool {
        losesChangesOnClose && !(saved.isEmpty && place.isEmpty) && !isSaving
    }

    /// Texts that an unknown place hides are not a change: the save drops them.
    var losesChangesOnClose: Bool {
        place.toSave != saved.toSave
    }

    /// Unknown shows the other two switches as off; their values come back when it goes off.
    func isOn(_ option: Option) -> Bool {
        switch option {
        case .approximate: return place.isApproximate && !place.isUnknown
        case .uncertain: return place.isUncertain && !place.isUnknown
        case .unknown: return place.isUnknown
        }
    }

    func isEnabled(_ option: Option) -> Bool {
        !isSaving && (option == .unknown || !place.isUnknown)
    }

    func text(of field: Field) -> String {
        switch field {
        case .name: return place.name
        case .address: return place.address
        case .city: return place.city
        case .state: return place.state
        case .postalCode: return place.postalCode
        }
    }

    // MARK: - Search

    /// Each new text starts a new search after the typing pause; empty text shows no matches.
    func typeSearch(_ text: String) {
        guard text != searchText else { return }
        searchText = text
        dropPick()
        cancelWait?()
        searchRound += 1
        let round = searchRound
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            matches = .none
            return
        }
        if matches != .loading { announce("PlaceSearching".localized()) }
        matches = .loading
        cancelWait = wait { [weak self] in self?.find(query, round: round) }
    }

    private func find(_ query: String, round: Int) {
        guard isConnected() else {
            showNoInternet()
            return
        }
        search.find(query) { [weak self] result in
            Self.onMain {
                // An answer to text the member has typed over is dropped.
                guard let self, round == self.searchRound else { return }
                switch result {
                case .success(let found) where found.isEmpty:
                    self.matches = .empty
                    self.announce("PlaceNoResultsTitle".localized())

                case .success(let found):
                    self.matches = .found(found)

                case .failure where self.isConnected():
                    self.matches = .none
                    // A member who left the search for the form gets no alert about it.
                    if self.screen == .search { self.message = .searchFailed }

                case .failure:
                    self.showNoInternet()
                }
            }
        }
    }

    private func showNoInternet() {
        matches = .none
        message = .noInternet
    }

    /// A tapped match fills the form with its address; when the address cannot be read, with its name alone.
    /// A second tap during the read does nothing, and an answer that comes after the member moved on is dropped.
    func pick(_ match: PlaceSearch.Match) {
        guard !isPicking else { return }
        guard isConnected() else {
            message = .noInternet
            return
        }
        isPicking = true
        announce("PlaceSearching".localized())
        let round = pickRound
        search.fetch(match.id) { [weak self] fetched in
            Self.onMain {
                guard let self, round == self.pickRound else { return }
                self.isPicking = false
                self.place = fetched ?? PlaceAddress(name: match.name)
                self.form = .selected
                self.showForm()
            }
        }
    }

    private func dropPick() {
        pickRound += 1
        isPicking = false
    }

    /// "Add custom place or address" opens the empty form.
    func addCustom() {
        dropPick()
        place = PlaceAddress()
        form = .custom
        showForm()
    }

    private func showForm() {
        screens = screens.first == .form ? [.form] : [.search, .form]
    }

    // MARK: - Form

    /// A typed change makes the place a custom one.
    func type(_ text: String, in field: Field) {
        guard !isSaving, text != self.text(of: field) else { return }
        switch field {
        case .name: place.name = text
        case .address: place.address = text
        case .city: place.city = text
        case .state: place.state = text
        case .postalCode: place.postalCode = text
        }
        form = .custom
    }

    /// The chip's × removes only the name; the address stays.
    func removeName() {
        guard !isSaving else { return }
        place.name = ""
    }

    /// A switch does not make the place a custom one, so the title stays.
    func setOption(_ option: Option, on: Bool) {
        guard isEnabled(option) else { return }
        switch option {
        case .approximate: place.isApproximate = on
        case .uncertain: place.isUncertain = on
        case .unknown: place.isUnknown = on
        }
    }

    func openCountry() {
        guard !isSaving else { return }
        screens.append(.country)
    }

    func chooseCountry(_ name: String) {
        if name != place.country {
            place.country = name
            form = .custom
        }
        back()
    }

    func openSearch() {
        guard !isSaving else { return }
        screens.append(.search)
    }

    func back() {
        guard screens.count > 1 else { return }
        dropPick()
        screens.removeLast()
    }

    /// Empties the six texts and the three switches; Save then clears them on the server. The coordinates are not touched.
    func clear() {
        guard !isSaving else { return }
        place = PlaceAddress()
    }

    // MARK: - Close and save

    /// The X and Cancel: asks first when changes would be lost, else answers true. It waits for a running save.
    func canCloseNow() -> Bool {
        guard !isSaving else { return false }
        guard losesChangesOnClose else { return true }
        message = .discardChanges
        return false
    }

    func saveChanges() {
        guard canSave else { return }
        guard isConnected() else {
            message = .noInternet
            return
        }
        isSaving = true
        save(place.toSave) { [weak self] saved in
            Self.onMain {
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
