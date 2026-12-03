//
//  MapViewLongPressTests.swift
//  PermanentTests
//
//  Created by Lucian Cerbu on 03.12.2026.
//

import CoreLocation
import SwiftUI
import Testing
@testable import Permanent

/// The haptic of the map: one for each long press that moves the pin, and none in other cases.
@MainActor
struct MapViewLongPressTests {
    private let lisbon = CLLocationCoordinate2D(latitude: 38.7078614, longitude: -9.4001392)
    private let paris = CLLocationCoordinate2D(latitude: 48.85837, longitude: 2.294481)

    private final class Counter {
        var count = 0
    }

    private func coordinator(keepsMapStill: Bool, haptics: Counter?) -> MapView.Coordinator {
        var picked: CLLocationCoordinate2D?
        let pin = Binding(get: { picked }, set: { picked = $0 })
        var map = MapView(coordinates: pin, keepsMapStill: keepsMapStill)
        if let haptics {
            map.pinMoveHaptic = { haptics.count += 1 }
        }
        return MapView.Coordinator(map)
    }

    @Test("Each long press that moves the pin gives one haptic")
    func longPressGivesOneHaptic() {
        let haptics = Counter()
        let map = coordinator(keepsMapStill: true, haptics: haptics)

        map.longPressed(at: lisbon)
        #expect(haptics.count == 1)

        map.longPressed(at: paris)
        #expect(haptics.count == 2)
    }

    @Test("A long press on the place that the pin shows gives no haptic")
    func longPressOnTheShownPlaceGivesNoHaptic() {
        let haptics = Counter()
        let map = coordinator(keepsMapStill: true, haptics: haptics)
        map.shown = lisbon
        map.hasShownAPlace = true

        map.longPressed(at: lisbon)

        #expect(haptics.count == 0)
    }

    @Test("A map with no haptic set still picks the place")
    func mapWithNoHapticStillPicks() {
        var picked: CLLocationCoordinate2D?
        let pin = Binding(get: { picked }, set: { picked = $0 })
        let map = MapView.Coordinator(MapView(coordinates: pin))

        map.longPressed(at: lisbon)

        #expect(picked?.latitude == lisbon.latitude)
        #expect(picked?.longitude == lisbon.longitude)
    }
}
