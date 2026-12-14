//
//  PlaceAddressTests.swift
//  PermanentTests
//
//  Created by Lucian Cerbu on 07.12.2026.
//

import Foundation
import Testing
@testable import Permanent

/// The place and address of a location: how it reads a saved location and a search match, what it sends to
/// Stela, and the two lines it gives the Info row.
struct PlaceAddressTests {
    private let westin = PlaceAddress(
        name: "The Westin Houston Downtown", address: "1520 Texas Ave", city: "Houston", state: "Texas",
        postalCode: "77002", country: "United States of America"
    )

    // MARK: - Reading

    @Test("A saved location reads the new Stela fields first")
    func readsNewFieldsFirst() throws {
        let location = try locn("""
        { "name": "Old family farm", "displayName": "Farm", "sublocation": "1520 Texas Ave", "streetNumber": "8", "streetName": "M-100",
        "city": "Houston", "locality": "Madrid", "adminOneName": "Texas", "postalCode": "77002", "country": "United States of America",
        "latitude": 48.85837, "longitude": 2.294481 }
        """)

        let place = PlaceAddress(location: location)

        #expect(place == PlaceAddress(
            name: "Old family farm", address: "1520 Texas Ave", city: "Houston", state: "Texas",
            postalCode: "77002", country: "United States of America"
        ))
    }

    @Test("A location saved the old way reads its display name, street parts and locality")
    func readsOldFields() throws {
        let location = try locn(#"{ "displayName": "Farm", "streetNumber": "8", "streetName": "M-100", "locality": "Madrid", "postalCode": 28806 }"#)

        let place = PlaceAddress(location: location)

        #expect(place == PlaceAddress(name: "Farm", address: "8 M-100", city: "Madrid", postalCode: "28806"))
    }

    @Test("No location, or one with only coordinates, reads as empty")
    func readsEmpty() throws {
        #expect(PlaceAddress(location: nil).isEmpty)
        #expect(PlaceAddress(location: try locn(#"{ "latitude": 1, "longitude": 2 }"#)).isEmpty)
        #expect(PlaceAddress(name: "  ").isEmpty)
        #expect(!PlaceAddress(city: "Houston").isEmpty)
    }

    @Test("A saved location reads the three switches from its precision", arguments: [
        ("approximate", true, false, false), ("uncertain", false, true, false), ("approximate-uncertain", true, true, false),
        ("unknown", false, false, true), ("something else", false, false, false)
    ])
    func readsTheSwitches(precision: String, isApproximate: Bool, isUncertain: Bool, isUnknown: Bool) throws {
        let place = PlaceAddress(location: try locn(#"{ "name": "Old family farm", "precision": "\#(precision)" }"#))

        #expect(place == PlaceAddress(name: "Old family farm", isApproximate: isApproximate, isUncertain: isUncertain, isUnknown: isUnknown))
    }

    @Test("A place with a switch on is not empty, also with no text")
    func switchAloneIsNotEmpty() throws {
        #expect(!PlaceAddress(isApproximate: true).isEmpty)
        #expect(!PlaceAddress(isUncertain: true).isEmpty)
        #expect(!PlaceAddress(isUnknown: true).isEmpty)
        #expect(!PlaceAddress(location: try locn(#"{ "precision": "unknown" }"#)).isEmpty)
        #expect(PlaceAddress(location: try locn(#"{ "latitude": 1, "longitude": 2, "precision": null }"#)).isEmpty)
    }

    // MARK: - A search match

    @Test("A search match fills the six texts, and its country reads as the app's list names it")
    func matchFillsTheForm() {
        let parts: [PinAddressLookup.AddressPart] = [
            (["street_number"], "1520", "1520"), (["route"], "Texas Avenue", "Texas Ave"),
            (["locality", "political"], "Houston", "Houston"), (["administrative_area_level_1", "political"], "Texas", "TX"),
            (["country", "political"], "United States", "US"), (["postal_code"], "77002", "77002")
        ]

        let place = PlaceAddress(placeName: "The Westin Houston Downtown", parts: parts)

        #expect(place == PlaceAddress(
            name: "The Westin Houston Downtown", address: "1520 Texas Avenue", city: "Houston", state: "Texas",
            postalCode: "77002", country: "United States of America"
        ))
    }

    @Test("A country code the list does not carry, or no code, keeps the search's own country text", arguments: ["ZZ", nil] as [String?])
    func unknownCountryCodeKeepsTheText(code: String?) {
        let place = PlaceAddress(placeName: nil, parts: [(["country"], "Atlantis", code), (["postal_town"], "Poseidonis", nil)])

        #expect(place.country == "Atlantis")
        #expect(place.city == "Poseidonis")
        #expect(place.name.isEmpty)
    }

    // MARK: - Saving

    @Test("The Stela body carries the six place keys and no coordinates")
    func stelaBodyHasSixKeys() {
        let body = westin.stelaFields

        #expect(Set(body.keys) == ["name", "sublocation", "city", "state", "postalCode", "country", "precision"])
        #expect(body["precision"] is NSNull)
        #expect(body["name"] as? String == "The Westin Houston Downtown")
        #expect(body["sublocation"] as? String == "1520 Texas Ave")
        #expect(body["city"] as? String == "Houston")
        #expect(body["state"] as? String == "Texas")
        #expect(body["postalCode"] as? String == "77002")
        #expect(body["country"] as? String == "United States of America")
    }

    @Test("An empty text goes out as null, so the server clears the field, and the body is valid JSON")
    func emptyTextIsNull() throws {
        let body = PlaceAddress(name: "Old family farm", city: " ").stelaFields

        #expect(body.count == 7)
        #expect(body["name"] as? String == "Old family farm")
        for key in ["sublocation", "city", "state", "postalCode", "country", "precision"] {
            #expect(body[key] is NSNull, "\(key)")
        }
        let sent = String(data: try JSONSerialization.data(withJSONObject: PlaceAddress().stelaFields, options: .sortedKeys), encoding: .utf8)
        #expect(sent == #"{"city":null,"country":null,"name":null,"postalCode":null,"precision":null,"state":null,"sublocation":null}"#)
    }

    @Test("The switches go out as one precision value", arguments: [
        (false, false, nil), (true, false, "approximate"), (false, true, "uncertain"), (true, true, "approximate-uncertain")
    ] as [(Bool, Bool, String?)])
    func switchesAreOnePrecision(isApproximate: Bool, isUncertain: Bool, precision: String?) {
        var place = westin
        place.isApproximate = isApproximate
        place.isUncertain = isUncertain

        #expect(place.precision?.rawValue == precision)
        #expect(place.stelaFields["precision"] as? String == precision)
        #expect(place.stelaFields["name"] as? String == "The Westin Houston Downtown")
    }

    @Test("An unknown place sends null for the six texts and unknown, whatever else is set")
    func unknownSendsNoText() throws {
        var place = westin
        place.isApproximate = true
        place.isUnknown = true

        #expect(place.toSave == PlaceAddress(isUnknown: true))
        let sent = String(data: try JSONSerialization.data(withJSONObject: place.stelaFields, options: .sortedKeys), encoding: .utf8)
        #expect(sent == #"{"city":null,"country":null,"name":null,"postalCode":null,"precision":"unknown","state":null,"sublocation":null}"#)
    }

    @Test("Text is sent as typed")
    func textIsSentAsTyped() {
        #expect(PlaceAddress(name: " Farm ").stelaFields["name"] as? String == " Farm ")
    }

    // MARK: - The Info row

    @Test("The row shows the name, then address, city, state with postal code, and country")
    func rowLines() {
        #expect(westin.rowName == "The Westin Houston Downtown")
        #expect(westin.rowAddress == "1520 Texas Ave, Houston, Texas 77002, United States of America")
    }

    @Test("Empty parts are left out of the row", arguments: [
        (PlaceAddress(name: "Old family farm"), "Old family farm", nil),
        (PlaceAddress(city: "Houston", country: "Romania"), nil, "Houston, Romania"),
        (PlaceAddress(address: "1 Main St", postalCode: "10001"), nil, "1 Main St, 10001"),
        (PlaceAddress(state: "Texas"), nil, "Texas"),
        (PlaceAddress(), nil, nil)
    ] as [(PlaceAddress, String?, String?)])
    func rowLeavesEmptyPartsOut(place: PlaceAddress, name: String?, address: String?) {
        #expect(place.rowName == name)
        #expect(place.rowAddress == address)
    }

    @Test("Approximate puts Near before the name, or before the address when there is no name")
    func approximateRow() {
        var place = westin
        place.isApproximate = true
        #expect(place.rowName == "Near The Westin Houston Downtown")
        #expect(place.rowAddress == "1520 Texas Ave, Houston, Texas 77002, United States of America")

        place.name = ""
        #expect(place.rowName == nil)
        #expect(place.rowAddress == "Near 1520 Texas Ave, Houston, Texas 77002, United States of America")
    }

    @Test("Uncertain puts (?) after the address, or after the name when there is no address")
    func uncertainRow() {
        var place = westin
        place.isUncertain = true
        #expect(place.rowName == "The Westin Houston Downtown")
        #expect(place.rowAddress == "1520 Texas Ave, Houston, Texas 77002, United States of America (?)")

        #expect(PlaceAddress(name: "Old family farm", isUncertain: true).rowName == "Old family farm (?)")
        #expect(PlaceAddress(name: "Old family farm", isUncertain: true).rowAddress == nil)
    }

    @Test("Approximate and uncertain together put Near first and (?) last")
    func approximateAndUncertainRow() {
        var place = westin
        place.isApproximate = true
        place.isUncertain = true
        #expect(place.rowName == "Near The Westin Houston Downtown")
        #expect(place.rowAddress == "1520 Texas Ave, Houston, Texas 77002, United States of America (?)")

        #expect(PlaceAddress(name: "Old family farm", isApproximate: true, isUncertain: true).rowName == "Near Old family farm (?)")
        #expect(PlaceAddress(city: "Timisoara", isApproximate: true, isUncertain: true).rowAddress == "Near Timisoara (?)")
        #expect(PlaceAddress(isApproximate: true, isUncertain: true).rowName == nil)
        #expect(PlaceAddress(isApproximate: true, isUncertain: true).rowAddress == nil)
    }

    @Test("An unknown place shows Unknown place or address on the address line and no name")
    func unknownRow() {
        var place = westin
        place.isUncertain = true
        place.isUnknown = true

        #expect(place.rowName == nil)
        #expect(place.typedName == nil)
        #expect(place.rowAddress == "Unknown place or address")
    }

    // MARK: - Helpers

    private func locn(_ json: String) throws -> LocnVO {
        try LocnVO.decoder.decode(LocnVO.self, from: Data(json.utf8))
    }
}
