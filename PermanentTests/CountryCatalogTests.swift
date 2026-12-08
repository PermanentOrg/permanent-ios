//
//  CountryCatalogTests.swift
//  PermanentTests
//
//  Created by Lucian Cerbu on 07.12.2026.
//

import Foundation
import Testing
@testable import Permanent

/// The country list of the address form: its order, its search, and the name it gives a code.
struct CountryCatalogTests {
    @Test("The list is A to Z, with no name and no code twice")
    func listIsInOrder() {
        let names = CountryCatalog.all.map(\.name)
        let plain = names.map { $0.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX")) }

        #expect(names.count > 240)
        #expect(plain == plain.sorted())
        #expect(Set(names).count == names.count)
        #expect(Set(CountryCatalog.all.map(\.code)).count == names.count)
        #expect(names.first == "Afghanistan")
        #expect(names.last == "Zimbabwe")
        #expect(names.prefix(4) == ["Afghanistan", "Åland Islands", "Albania", "Algeria"])
    }

    @Test("A code gives the list's long name, in any letter case", arguments: [
        ("US", "United States of America"), ("us", "United States of America"), ("RO", "Romania"), ("GB", "United Kingdom")
    ])
    func codeGivesName(code: String, name: String) {
        #expect(CountryCatalog.name(forCode: code) == name)
    }

    @Test("A code the list does not carry gives no name")
    func unknownCodeGivesNoName() {
        #expect(CountryCatalog.name(forCode: "ZZ") == nil)
        #expect(CountryCatalog.name(forCode: "") == nil)
    }

    @Test("The search finds a part of a name with no regard to case or accents", arguments: [
        ("rom", ["Romania"]), ("ROMANIA", ["Romania"]), ("aland", ["Åland Islands", "New Zealand"]),
        ("  rom ", ["Romania"]), ("Walhalla", [])
    ] as [(String, [String])])
    func searchFindsNames(text: String, expected: [String]) {
        #expect(CountryCatalog.search(text).map(\.name) == expected)
    }

    @Test("The search also finds a country by its whole code")
    func searchFindsCode() {
        let found = CountryCatalog.search("us").map(\.name)

        #expect(found.contains("United States of America"))
        #expect(found.contains("Russia"))
        #expect(!found.contains("Romania"))
    }

    @Test("An empty search gives the whole list")
    func emptySearchGivesAll() {
        #expect(CountryCatalog.search("") == CountryCatalog.all)
        #expect(CountryCatalog.search("   ") == CountryCatalog.all)
    }
}
