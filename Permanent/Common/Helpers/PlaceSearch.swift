//
//  PlaceSearch.swift
//  Permanent
//
//  Created by Lucian Cerbu on 07.12.2026.
//

import Foundation
import GooglePlaces

/// The Google Places search behind the place sheet: matches for typed text, then the address of a picked match.
struct PlaceSearch {
    /// One search match: the place name over its one-line address.
    struct Match: Equatable, Identifiable {
        let id: String
        let name: String
        let address: String
    }

    typealias Find = (_ text: String, _ completion: @escaping (Result<[Match], Error>) -> Void) -> Void
    typealias Fetch = (_ id: String, _ completion: @escaping (PlaceAddress?) -> Void) -> Void

    /// One token ties the typed searches to the fetch that ends them, as Google bills them together.
    private static var token = GMSAutocompleteSessionToken()

    var find: Find = { text, completion in
        let client = GMSPlacesClient.shared()
        client.findAutocompletePredictions(fromQuery: text, filter: GMSAutocompleteFilter(), sessionToken: Self.token) { predictions, error in
            if let error {
                completion(.failure(error))
                return
            }
            let matches = (predictions ?? []).map {
                Match(id: $0.placeID, name: $0.attributedPrimaryText.string, address: $0.attributedSecondaryText?.string ?? "")
            }
            completion(.success(matches))
        }
    }

    /// Nil when the place cannot be read.
    var fetch: Fetch = { id, completion in
        GMSPlacesClient.shared().fetchPlace(fromPlaceID: id, placeFields: [.name, .addressComponents], sessionToken: Self.token) { place, _ in
            Self.token = GMSAutocompleteSessionToken()
            guard let place else {
                completion(nil)
                return
            }
            let parts = (place.addressComponents ?? []).map {
                PinAddressLookup.AddressPart(types: $0.types, name: $0.name, shortName: $0.shortName)
            }
            completion(PlaceAddress(placeName: place.name, parts: parts))
        }
    }
}

extension PlaceAddress {
    /// A place picked from the search. The country reads as the app's list names it, found by its code.
    init(placeName: String?, parts: [PinAddressLookup.AddressPart]) {
        func part(_ type: String) -> PinAddressLookup.AddressPart? {
            parts.first { $0.types.contains(type) }
        }

        let country = part("country")
        name = placeName ?? ""
        address = [part("street_number")?.name, part("route")?.name].compactMap(Self.text).joined(separator: " ")
        city = part("locality")?.name ?? part("postal_town")?.name ?? ""
        state = part("administrative_area_level_1")?.name ?? ""
        postalCode = part("postal_code")?.name ?? ""
        self.country = country?.shortName.flatMap(CountryCatalog.name(forCode:)) ?? country?.name ?? ""
    }
}
