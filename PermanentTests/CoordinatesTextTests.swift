//
//  CoordinatesTextTests.swift
//  PermanentTests
//
//  Created by Lucian Cerbu on 02.12.2026.
//

import CoreLocation
import Foundation
import Testing
@testable import Permanent

/// Typed coordinates are read, and coordinates are written, by the web app's rules.
struct CoordinatesTextTests {
    // MARK: - Reading

    @Test("Degrees, minutes and seconds, decimal degrees, letters, signs and either order name the same place", arguments: [
        #"38°42'28.3" N   9°24'00.5" W"#,
        #"38°42'28.3"N, 9°24'00.5"W"#,
        #"9°24'00.5" W 38°42'28.3" N"#,
        "38°42′28.3″ N 9°24′00.5″ W",
        "38°42’28.3” N 9°24’00.5” W",
        "38°42'28.3'' n; 9°24'00.5'' w",
        "38.707861, -9.400139",
        "38.707861 N 9.400139 W",
        "+38.707861 -9.400139",
        "  38.707861;-9.400139  "
    ])
    func readsAPlace(text: String) throws {
        let place = try #require(CoordinatesText.parse(text))
        #expect(abs(place.latitude - 38.707861) < 0.000001)
        #expect(abs(place.longitude + 9.400139) < 0.000001)
    }

    @Test("Degrees with minutes and no seconds are read")
    func readsMinutesOnly() throws {
        let place = try #require(CoordinatesText.parse("38°30' S 9°15' E"))
        #expect(place.latitude == -38.5)
        #expect(place.longitude == 9.25)
    }

    @Test("A minus sign before zero degrees is kept")
    func readsMinusZeroDegrees() throws {
        let place = try #require(CoordinatesText.parse("-0°30' 0°15'"))
        #expect(place.latitude == -0.5)
        #expect(place.longitude == 0.25)
        let decimal = try #require(CoordinatesText.parse("0.5, -0.25"))
        #expect(decimal.longitude == -0.25)
    }

    @Test("Text that names no place on Earth is not read", arguments: [
        "", "abc", "38.70", "38.70786", "95 N 10 E", "10 N 181 E", "91, 10", "10, -180.5",
        "38°60' N 9° W", #"38°10'60" N 9° W"#, "-38 N 9 W", "-0 N 9 W", "38 N 9 S", "38 E 9 W", "38 N 9 W 3", "38,7 9,4 1"
    ])
    func rejects(text: String) {
        #expect(CoordinatesText.parse(text) == nil)
    }

    @Test("The limits of the Earth are places")
    func readsLimits() throws {
        let corner = try #require(CoordinatesText.parse("90 S 180 W"))
        #expect(corner.latitude == -90)
        #expect(corner.longitude == -180)
    }

    // MARK: - Writing

    @Test("The written text has six decimals, a point, a minus sign for south and west, and no letters")
    func writesDecimalDegrees() {
        let paris = CLLocationCoordinate2D(latitude: 48.85837, longitude: 2.294481)
        #expect(CoordinatesText.decimalDegrees(paris) == "48.858370, 2.294481")

        let lisbon = CLLocationCoordinate2D(latitude: 38.7078614, longitude: -9.4001392)
        #expect(CoordinatesText.decimalDegrees(lisbon) == "38.707861, -9.400139")

        let far = CLLocationCoordinate2D(latitude: -35.41, longitude: 138.87)
        #expect(CoordinatesText.decimalDegrees(far) == "-35.410000, 138.870000")
    }

    @Test("A small number that rounds to zero has no minus sign")
    func writesZeroWithNoSign() {
        let nearZero = CLLocationCoordinate2D(latitude: -0.0000001, longitude: -0.0000004)
        #expect(CoordinatesText.decimalDegrees(nearZero) == "0.000000, 0.000000")
    }

    @Test("The written text reads back as the same place, to the sixth decimal", arguments: [
        (38.707861, -9.400139), (-33.8688, 151.2093), (0.0, 0.0), (89.99999, -179.99999), (35.41, 138.87), (-90.0, 180.0)
    ])
    func roundTrips(latitude: Double, longitude: Double) throws {
        let text = CoordinatesText.decimalDegrees(CLLocationCoordinate2D(latitude: latitude, longitude: longitude))
        let place = try #require(CoordinatesText.parse(text))
        #expect(abs(place.latitude - latitude) <= 0.0000005 + 1e-12)
        #expect(abs(place.longitude - longitude) <= 0.0000005 + 1e-12)
    }

    // MARK: - Comparing

    @Test("Two places are the same only when both numbers match, and no place matches no place")
    func comparesPlaces() {
        let place = CLLocationCoordinate2D(latitude: 1, longitude: 2)
        #expect(CoordinatesText.isSamePlace(place, CLLocationCoordinate2D(latitude: 1, longitude: 2)))
        #expect(!CoordinatesText.isSamePlace(place, CLLocationCoordinate2D(latitude: 1, longitude: 3)))
        #expect(!CoordinatesText.isSamePlace(place, nil))
        #expect(CoordinatesText.isSamePlace(nil, nil))
    }
}
