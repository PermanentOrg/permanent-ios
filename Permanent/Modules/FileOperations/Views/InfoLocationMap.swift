//
//  InfoLocationMap.swift
//  Permanent
//
//  Created by Lucian Cerbu on 02.12.2026.
//

import GoogleMaps
import SwiftUI

/// The still map in the Info tab's Location row: the saved place under the small pin. It takes no touches.
struct InfoLocationMap: UIViewRepresentable {
    let coordinates: CLLocationCoordinate2D

    func makeUIView(context: Context) -> GMSMapView {
        let camera = GMSCameraPosition(target: coordinates, zoom: MapView.placeZoom)
        let mapView = GMSMapView.map(withFrame: .zero, camera: camera)
        // A 32pt top cover puts the pin tip 16pt under the map's middle, as the design has it.
        mapView.padding = UIEdgeInsets(top: 32, left: 0, bottom: 0, right: 0)
        mapView.isUserInteractionEnabled = false
        mapView.accessibilityElementsHidden = true
        CoordinatesPin.infoTab.apply(to: context.coordinator.marker)
        context.coordinator.marker.map = mapView
        return mapView
    }

    func updateUIView(_ uiView: GMSMapView, context: Context) {
        context.coordinator.marker.position = coordinates
        uiView.moveCamera(GMSCameraUpdate.setTarget(coordinates, zoom: MapView.placeZoom))
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator {
        let marker = GMSMarker()
    }
}
