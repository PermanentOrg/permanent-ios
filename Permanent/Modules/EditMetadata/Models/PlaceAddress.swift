//
//  PlaceAddress.swift
//  Permanent
//
//  Created by Lucian Cerbu on 07.12.2026.
//

import Foundation

/// The place name and the five address texts of an item's location, as the member typed them, and how sure
/// the member is of them: approximate, uncertain, or not known at all.
struct PlaceAddress: Equatable {
    var name = ""
    var address = ""
    var city = ""
    var state = ""
    var postalCode = ""
    var country = ""
    var isApproximate = false
    var isUncertain = false
    var isUnknown = false

    init(
        name: String = "", address: String = "", city: String = "", state: String = "", postalCode: String = "", country: String = "",
        isApproximate: Bool = false, isUncertain: Bool = false, isUnknown: Bool = false
    ) {
        self.isApproximate = isApproximate
        self.isUncertain = isUncertain
        self.isUnknown = isUnknown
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
        let saved = Precision(rawValue: location?.precision ?? "")
        isApproximate = saved == .approximate || saved == .approximateUncertain
        isUncertain = saved == .uncertain || saved == .approximateUncertain
        isUnknown = saved == .unknown
    }

    /// The values Stela takes for a location's `precision`.
    enum Precision: String {
        case unknown, approximate, uncertain
        case approximateUncertain = "approximate-uncertain"
    }

    /// The three switches as the one value Stela saves; nil when all are off. Unknown wins over the other two.
    var precision: Precision? {
        if isUnknown { return .unknown }
        if isApproximate { return isUncertain ? .approximateUncertain : .approximate }
        return isUncertain ? .uncertain : nil
    }

    /// What a save keeps: an unknown place has no texts and no other switch.
    var toSave: Self {
        isUnknown ? Self(isUnknown: true) : self
    }

    /// True when no field holds text and no switch is on.
    var isEmpty: Bool {
        precision == nil && [name, address, city, state, postalCode, country].allSatisfy { Self.text($0) == nil }
    }

    /// The Stela `location` body: all seven keys every time, so an emptied field is cleared on the server.
    var stelaFields: [String: Any] {
        let kept = toSave
        let texts = [
            "name": kept.name, "sublocation": kept.address, "city": kept.city, "state": kept.state,
            "postalCode": kept.postalCode, "country": kept.country
        ]
        var fields = texts.mapValues { Self.text($0) == nil ? NSNull() : $0 as Any }
        fields["precision"] = kept.precision?.rawValue ?? NSNull()
        return fields
    }

    /// The first line of the Info row: the place name, with "Near" before it for an approximate place, and
    /// "(?)" after it for an uncertain place that has no address. An unknown place has no name line.
    var rowName: String? {
        guard !isUnknown, var line = Self.text(name) else { return nil }
        if isApproximate { line = String(format: "PlaceNear".localized(), line) }
        if isUncertain, addressLine == nil { line = String(format: "PlaceUncertain".localized(), line) }
        return line
    }

    /// The second line of the Info row: address, city, state with postal code, country; empty parts are left out.
    /// "Near" goes before it when there is no name, and "(?)" after it. An unknown place says so here, in grey.
    var rowAddress: String? {
        guard !isUnknown else { return "PlaceUnknown".localized() }
        guard var line = addressLine else { return nil }
        if isApproximate, Self.text(name) == nil { line = String(format: "PlaceNear".localized(), line) }
        if isUncertain { line = String(format: "PlaceUncertain".localized(), line) }
        return line
    }

    /// The name as the member typed it; the Info row draws the marks around it in grey.
    var typedName: String? {
        isUnknown ? nil : Self.text(name)
    }

    private var addressLine: String? {
        let region = [state, postalCode].compactMap(Self.text).joined(separator: " ")
        let parts = [address, city, region, country].compactMap(Self.text)
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    static func text(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }
}
