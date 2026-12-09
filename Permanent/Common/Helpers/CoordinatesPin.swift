//
//  CoordinatesPin.swift
//  Permanent
//
//  Created by Lucian Cerbu on 02.12.2026.
//

import GoogleMaps
import UIKit

/// The dark-blue map pin with its shadow: the large one of the "Choose coordinates" sheet, the small one of the Info tab.
enum CoordinatesPin {
    case sheet, infoTab

    private var image: UIImage? {
        UIImage(named: self == .sheet ? "coordinates_pin" : "coordinates_pin_small")
    }

    /// Where the pin's tip is in its picture; the shadow hangs below the tip.
    private var tip: CGPoint {
        CGPoint(x: 0.5, y: self == .sheet ? 52.0 / 84.0 : 0.5)
    }

    /// Gives the marker this pin; with no picture the marker keeps the map's own pin.
    func apply(to marker: GMSMarker) {
        guard let image else { return }
        marker.icon = image
        marker.groundAnchor = tip
    }
}
