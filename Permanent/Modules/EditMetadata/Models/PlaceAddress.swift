//
//  PlaceAddress.swift
//  Permanent
//
//  Created by Lucian Cerbu on 07.12.2026.
//

import Foundation

/// The place name and the five address texts of an item's location, as the member typed them.
struct PlaceAddress: Equatable {
    var name = ""
    var address = ""
    var city = ""
    var state = ""
    var postalCode = ""
    var country = ""

    init(name: String = "", address: String = "", city: String = "", state: String = "", postalCode: String = "", country: String = "") {
        self.name = name
        self.address = address
        self.city = city
        self.state = state
        self.postalCode = postalCode
        self.country = country
    }

    /// Reads a saved location, the new Stela field first, else the old one, as the web does.
    init(location: LocnVO?) {
        let oldStreet = [location?.streetNumber, location?.streetName].compactMap(Self.text).joined(separator: " ")
        name = Self.text(location?.name) ?? Self.text(location?.displayName) ?? ""
        address = Self.text(location?.sublocation) ?? oldStreet
        city = Self.text(location?.city) ?? Self.text(location?.locality) ?? ""
        state = Self.text(location?.adminOneName) ?? ""
        let code = location?.postalCode?.value
        postalCode = (code as? String) ?? (code as? Int).map(String.init) ?? ""
        country = Self.text(location?.country) ?? ""
    }

    /// True when no field holds text.
    var isEmpty: Bool {
        [name, address, city, state, postalCode, country].allSatisfy { Self.text($0) == nil }
    }

    /// The Stela `location` body: all six keys every time, so an emptied field is cleared on the server.
    var stelaFields: [String: Any] {
        let fields = ["name": name, "sublocation": address, "city": city, "state": state, "postalCode": postalCode, "country": country]
        return fields.mapValues { Self.text($0) == nil ? NSNull() : $0 as Any }
    }

    /// The first line of the Info row: the place name, when there is one.
    var rowName: String? {
        Self.text(name)
    }

    /// The second line of the Info row: address, city, state with postal code, country; empty parts are left out.
    var rowAddress: String? {
        let region = [state, postalCode].compactMap(Self.text).joined(separator: " ")
        let parts = [address, city, region, country].compactMap(Self.text)
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    static func text(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }
}
