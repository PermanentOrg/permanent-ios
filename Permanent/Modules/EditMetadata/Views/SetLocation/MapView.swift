//
//  MapView.swift
//  Permanent
//
//  Created by Flaviu Silaghi on 24.08.2023.
//

import SwiftUI
import GoogleMaps

struct MapView: UIViewRepresentable {
    /// The zoom that shows a place with its town around it, as the web app uses.
    static let placeZoom: Float = 12

    @Binding var coordinates: CLLocationCoordinate2D?
    /// True leaves the map where the member put it when a long press picks a place; the default centres on the place.
    var keepsMapStill = false
    /// Where the map opens; the default is zoom 6 on the zero point.
    var start: GMSCameraPosition?
    /// The pin's look; the default is the map's own pin.
    var pin: CoordinatesPin?
    /// The height at the bottom that the keyboard and bars cover; a place the map centres on shows above it.
    var coveredBottom: CGFloat = 0
    /// The height at the top that the map leaves out when it centres on a place, so the pin sits lower.
    var coveredTop: CGFloat = 0
    /// Runs one time when a long press moves the pin; the default gives no haptic.
    var pinMoveHaptic: (() -> Void)?
    let marker: GMSMarker = GMSMarker(position: CLLocationCoordinate2D(latitude: 0, longitude: 0))

    func makeUIView(context: Context) -> GMSMapView {
        let camera = start ?? GMSCameraPosition.camera(withLatitude: 0, longitude: 0, zoom: 6.0)
        let mapView = GMSMapView.map(withFrame: CGRect.zero, camera: camera)
        mapView.delegate = context.coordinator
        // The sheet gives the whole covered height itself, the safe area with it.
        if keepsMapStill {
            mapView.paddingAdjustmentBehavior = .never
            mapView.padding = coveredEdges
        }
        context.coordinator.hasCentredOnAPlace = start != nil && coordinates != nil

        return mapView
    }

    func updateUIView(_ uiView: GMSMapView, context: Context) {
        if keepsMapStill {
            showCoveredEdges(on: uiView)
            showPickedOrTypedPlace(on: uiView, coordinator: context.coordinator)
        } else if let coordinates = coordinates {
            let cameraUpdate = GMSCameraUpdate.setTarget(coordinates, zoom: uiView.camera.zoom)
            uiView.animate(with: cameraUpdate)
            uiView.clear()
            show(marker, at: coordinates, on: uiView)
        } else {
            uiView.clear()
        }
    }

    private var coveredEdges: UIEdgeInsets {
        UIEdgeInsets(top: coveredTop, left: 0, bottom: coveredBottom, right: 0)
    }

    /// Slides the map to its new covered height, so a bar that shows does not make it jump.
    private func showCoveredEdges(on uiView: GMSMapView) {
        let edges = coveredEdges
        guard uiView.padding != edges else { return }
        if UIAccessibility.isReduceMotionEnabled {
            uiView.padding = edges
        } else {
            UIView.animate(withDuration: 0.25) { uiView.padding = edges }
        }
    }

    /// Moves the pin only when the place changed. A place picked on the map keeps the camera still; a typed place
    /// brings the camera to it, zoomed in the first time.
    private func showPickedOrTypedPlace(on uiView: GMSMapView, coordinator: Coordinator) {
        guard !coordinator.isShowing(coordinates) else { return }
        coordinator.shown = coordinates
        coordinator.hasShownAPlace = true
        uiView.clear()
        guard let coordinates else { return }
        show(marker, at: coordinates, on: uiView)
        if coordinator.pickedOnMap {
            coordinator.pickedOnMap = false
            return
        }
        let zoom = coordinator.hasCentredOnAPlace ? uiView.camera.zoom : Self.placeZoom
        coordinator.hasCentredOnAPlace = true
        let cameraUpdate = GMSCameraUpdate.setTarget(coordinates, zoom: zoom)
        if UIAccessibility.isReduceMotionEnabled {
            uiView.moveCamera(cameraUpdate)
        } else {
            uiView.animate(with: cameraUpdate)
        }
    }

    private func show(_ marker: GMSMarker, at coordinates: CLLocationCoordinate2D, on uiView: GMSMapView) {
        marker.position = coordinates
        pin?.apply(to: marker)
        marker.map = uiView
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, GMSMapViewDelegate {
        var parent: MapView
        var shown: CLLocationCoordinate2D?
        var hasShownAPlace = false
        var pickedOnMap = false
        var hasCentredOnAPlace = false

        init(_ parent: MapView) {
            self.parent = parent
        }

        func isShowing(_ coordinates: CLLocationCoordinate2D?) -> Bool {
            hasShownAPlace && shown?.latitude == coordinates?.latitude && shown?.longitude == coordinates?.longitude
        }

        func mapView(_ mapView: GMSMapView, didLongPressAt coordinate: CLLocationCoordinate2D) {
            longPressed(at: coordinate)
        }

        func longPressed(at coordinate: CLLocationCoordinate2D) {
            if parent.keepsMapStill {
                guard !isShowing(coordinate) else { return }
                pickedOnMap = true
                hasCentredOnAPlace = true
            }
            parent.coordinates = coordinate
            parent.pinMoveHaptic?()
        }
    }
}
