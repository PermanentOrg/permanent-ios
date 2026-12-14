//
//  ItemLocationServiceTests.swift
//  PermanentTests
//
//  Created by Lucian Cerbu on 19.10.2026.
//

import CoreLocation
import Foundation
import Testing
@testable import Permanent

/// The one Stela V2 location writer and folder reader that both item screens call.
struct ItemLocationServiceTests {
    private let expectedBody: [String: Any] = [
        "sublocation": "1 Main St", "city": "New York", "state": "NY", "postalCode": "10001",
        "country": "United States", "latitude": 40.7128, "longitude": -74.006
    ]

    // MARK: - Saving

    @Test("A record save sends the location body to the record PATCH")
    func recordSaveUsesRecordPatch() async throws {
        let server = FakeServer()
        let outcome = await save(try location(), to: [try item(#""recordId": "301""#)], server: server)

        #expect(outcome)
        #expect(server.calls.map(\.route) == ["record 301"])
        let body = try #require(server.calls.first?.fields["location"] as? [String: Any])
        #expect(NSDictionary(dictionary: body) == NSDictionary(dictionary: expectedBody))
        #expect(server.calls.first?.fields.count == 1, "the server rejects any other key")
    }

    @Test("A folder save sends the same body to the folder PATCH")
    func folderSaveUsesFolderPatch() async throws {
        let server = FakeServer()
        let outcome = await save(try location(), to: [try item(#""folderId": "55", "type": "type.folder.private""#)], server: server)

        #expect(outcome)
        #expect(server.calls.map(\.route) == ["folder 55"])
        let body = try #require(server.calls.first?.fields["location"] as? [String: Any])
        #expect(NSDictionary(dictionary: body) == NSDictionary(dictionary: expectedBody))
    }

    @Test("A mixed list is saved one item at a time, in order")
    func mixedListSavesInOrder() async throws {
        let server = FakeServer()
        let files = try [item(#""recordId": "301""#), item(#""folderId": "55", "type": "type.folder.private""#), item(#""recordId": "302""#)]

        let outcome = await save(try location(), to: files, server: server)

        #expect(outcome)
        #expect(server.calls.map(\.route) == ["record 301", "folder 55", "record 302"])
    }

    @Test("The first failed PATCH stops the save and answers false")
    func firstFailureStops() async throws {
        let server = FakeServer(failingRoute: "folder 55")
        let files = try [item(#""recordId": "301""#), item(#""folderId": "55", "type": "type.folder.private""#), item(#""recordId": "302""#)]

        let outcome = await save(try location(), to: files, server: server)

        #expect(!outcome)
        #expect(server.calls.map(\.route) == ["record 301", "folder 55"])
    }

    @Test("A location with no field, or an item with no Stela id, sends nothing and answers false")
    func nothingToSendAnswersFalse() async throws {
        let server = FakeServer()
        let empty = await save(try location(#"{ "streetName": "" }"#), to: [try item(#""recordId": "301""#)], server: server)
        let unsaved = await save(try location(), to: [try item(#""recordId": "301""#), try item(#""recordId": "-1""#)], server: server)

        #expect(!empty)
        #expect(!unsaved)
        #expect(server.calls.isEmpty)
    }

    // MARK: - Saving coordinates

    @Test("A coordinates save sends only latitude and longitude, to the record or the folder PATCH", arguments: [
        (#""recordId": "301""#, "record 301"), (#""folderId": "55", "type": "type.folder.private""#, "folder 55")
    ])
    func coordinatesSaveSendsOnlyTheTwoNumbers(fields: String, route: String) async throws {
        let server = FakeServer()
        let outcome = await saveCoordinates(CLLocationCoordinate2D(latitude: 38.5, longitude: -9.25), to: try item(fields), server: server)

        #expect(outcome)
        #expect(server.calls.map(\.route) == [route])
        let body = try #require(server.calls.first?.fields["location"] as? [String: Any])
        #expect(NSDictionary(dictionary: body) == NSDictionary(dictionary: ["latitude": 38.5, "longitude": -9.25]))
        #expect(server.calls.first?.fields.count == 1)
    }

    @Test("A clear sends null for both numbers, and the body is valid JSON")
    func coordinatesClearSendsNulls() async throws {
        let server = FakeServer()
        let outcome = await saveCoordinates(nil, to: try item(#""recordId": "301""#), server: server)

        #expect(outcome)
        let fields = try #require(server.calls.first?.fields)
        let body = try #require(fields["location"] as? [String: Any])
        #expect(body.count == 2)
        #expect(body["latitude"] is NSNull)
        #expect(body["longitude"] is NSNull)
        let sent = String(data: try JSONSerialization.data(withJSONObject: fields, options: .sortedKeys), encoding: .utf8)
        #expect(sent == #"{"location":{"latitude":null,"longitude":null}}"#)
    }

    @Test("A failed coordinates PATCH answers false, and an item with no Stela id sends nothing")
    func coordinatesSaveFailures() async throws {
        let failing = FakeServer(failingRoute: "record 301")
        let place = CLLocationCoordinate2D(latitude: 1, longitude: 2)
        #expect(await saveCoordinates(place, to: try item(#""recordId": "301""#), server: failing) == false)
        #expect(failing.calls.count == 1)

        let unused = FakeServer()
        #expect(await saveCoordinates(place, to: try item(#""recordId": "-1""#), server: unused) == false)
        #expect(unused.calls.isEmpty)
    }

    // MARK: - Saving a place

    @Test("A place save sends the six place keys and no coordinates, to the record or the folder PATCH", arguments: [
        (#""recordId": "301""#, "record 301"), (#""folderId": "55", "type": "type.folder.private""#, "folder 55")
    ])
    func placeSaveSendsOnlyThePlace(fields: String, route: String) async throws {
        let server = FakeServer()
        let place = PlaceAddress(name: "Old family farm", address: "1520 Texas Ave", city: "Houston", state: "Texas", postalCode: "77002", country: "Romania", isUncertain: true)

        let outcome = await savePlace(place, to: try item(fields), server: server)

        #expect(outcome)
        #expect(server.calls.map(\.route) == [route])
        let body = try #require(server.calls.first?.fields["location"] as? [String: Any])
        #expect(NSDictionary(dictionary: body) == NSDictionary(dictionary: [
            "name": "Old family farm", "sublocation": "1520 Texas Ave", "city": "Houston", "state": "Texas",
            "postalCode": "77002", "country": "Romania", "precision": "uncertain"
        ]))
        #expect(server.calls.first?.fields.count == 1)
    }

    @Test("An unknown place sends null for the six texts and unknown, to the record or the folder PATCH", arguments: [
        (#""recordId": "301""#, "record 301"), (#""folderId": "55", "type": "type.folder.private""#, "folder 55")
    ])
    func unknownPlaceSendsNoText(fields: String, route: String) async throws {
        let server = FakeServer()
        let place = PlaceAddress(name: "Old family farm", city: "Houston", isApproximate: true, isUnknown: true)

        let outcome = await savePlace(place, to: try item(fields), server: server)

        #expect(outcome)
        #expect(server.calls.map(\.route) == [route])
        let sent = try #require(server.calls.first?.fields)
        let body = String(data: try JSONSerialization.data(withJSONObject: sent, options: .sortedKeys), encoding: .utf8)
        #expect(body == #"{"location":{"city":null,"country":null,"name":null,"postalCode":null,"precision":"unknown","state":null,"sublocation":null}}"#)
    }

    @Test("A cleared place sends null for all six keys, and the body is valid JSON")
    func placeClearSendsNulls() async throws {
        let server = FakeServer()
        let outcome = await savePlace(PlaceAddress(), to: try item(#""recordId": "301""#), server: server)

        #expect(outcome)
        let fields = try #require(server.calls.first?.fields)
        let sent = String(data: try JSONSerialization.data(withJSONObject: fields, options: .sortedKeys), encoding: .utf8)
        #expect(sent == #"{"location":{"city":null,"country":null,"name":null,"postalCode":null,"precision":null,"state":null,"sublocation":null}}"#)
    }

    @Test("A failed place PATCH answers false, and an item with no Stela id sends nothing")
    func placeSaveFailures() async throws {
        let failing = FakeServer(failingRoute: "record 301")
        let place = PlaceAddress(name: "Old family farm")
        #expect(await savePlace(place, to: try item(#""recordId": "301""#), server: failing) == false)
        #expect(failing.calls.count == 1)

        let unused = FakeServer()
        #expect(await savePlace(place, to: try item(#""recordId": "-1""#), server: unused) == false)
        #expect(unused.calls.isEmpty)
    }

    @Test("A place save for an item of the member's own archive sends the PATCH", arguments: [
        (#""recordId": "301""#, "record 301"), (#""folderId": "55", "type": "type.folder.private""#, "folder 55")
    ])
    func ownArchivePlaceSaves(fields: String, route: String) async throws {
        let server = FakeServer()

        let outcome = await savePlace(PlaceAddress(name: "Old family farm"), to: try item(fields, archiveId: "5"), server: server, sessionArchiveId: 5)

        #expect(outcome)
        #expect(server.calls.map(\.route) == [route])
    }

    @Test("A place save for an item of another archive, or with no archive, sends nothing and answers false", arguments: [
        (#""recordId": "301""#, "9", 5), (#""folderId": "55", "type": "type.folder.private""#, "9", 5),
        (#""recordId": "301""#, "0", 0), (#""recordId": "301""#, "5", nil)
    ] as [(String, String, Int?)])
    func otherArchivePlaceSendsNothing(fields: String, archiveId: String, sessionArchiveId: Int?) async throws {
        let server = FakeServer()

        let outcome = await savePlace(PlaceAddress(name: "Old family farm"), to: try item(fields, archiveId: archiveId), server: server, sessionArchiveId: sessionArchiveId)

        #expect(!outcome)
        #expect(server.calls.isEmpty)
    }

    @Test("A coordinates save for a record of another archive still sends the PATCH")
    func otherArchiveCoordinatesStillSave() async throws {
        let server = FakeServer()
        let place = CLLocationCoordinate2D(latitude: 1, longitude: 2)

        let outcome = await saveCoordinates(place, to: try item(#""recordId": "301""#, archiveId: "9"), server: server)

        #expect(outcome)
        #expect(server.calls.map(\.route) == ["record 301"])
    }

    // MARK: - Reading a folder

    @Test("A folder's location is read from Stela V2, and an empty one is nil", arguments: [
        (#"{ "items": [ { "folderId": "55", "location": { "id": "3", "city": "Paris", "country": "France" } } ] }"#, "Paris"),
        (#"{ "items": [ { "folderId": "55", "location": { "id": null, "city": null, "latitude": null } } ] }"#, nil),
        ("", nil)
    ] as [(String, String?)])
    func folderLocationReadsStela(response: String, expectedCity: String?) async throws {
        var askedFor: [String] = []
        var service = ItemLocationService()
        service.fetchFolder = { folderId, completion in
            askedFor.append(folderId)
            let json = try? JSONSerialization.jsonObject(with: Data(response.utf8))
            completion(json == nil ? .error(nil, nil) : .json(json, nil))
        }

        let location = await withCheckedContinuation { continuation in
            service.folderLocation(folderId: 55) { continuation.resume(returning: $0) }
        }

        #expect(askedFor == ["55"])
        #expect(location?.locality == expectedCity)
        #expect((location == nil) == (expectedCity == nil))
    }

    // MARK: - Helpers

    /// Records each PATCH and answers it at once.
    private final class FakeServer {
        let failingRoute: String?
        var calls: [(route: String, fields: [String: Any])] = []

        init(failingRoute: String? = nil) {
            self.failingRoute = failingRoute
        }

        func patch(_ route: String, _ fields: [String: Any], _ completion: (Bool) -> Void) {
            calls.append((route, fields))
            completion(route != failingRoute)
        }
    }

    private func save(_ location: LocnVO, to files: [FileModel], server: FakeServer) async -> Bool {
        var service = ItemLocationService()
        service.patchRecord = { file, fields, completion in server.patch("record \(file.recordId)", fields, completion) }
        service.patchFolder = { file, fields, completion in server.patch("folder \(file.folderId)", fields, completion) }
        return await withCheckedContinuation { continuation in
            service.save(location, to: files) { continuation.resume(returning: $0) }
        }
    }

    private func saveCoordinates(_ coordinates: CLLocationCoordinate2D?, to file: FileModel, server: FakeServer) async -> Bool {
        var service = ItemLocationService()
        service.patchRecord = { file, fields, completion in server.patch("record \(file.recordId)", fields, completion) }
        service.patchFolder = { file, fields, completion in server.patch("folder \(file.folderId)", fields, completion) }
        return await withCheckedContinuation { continuation in
            service.saveCoordinates(coordinates, to: file) { continuation.resume(returning: $0) }
        }
    }

    private func savePlace(_ place: PlaceAddress, to file: FileModel, server: FakeServer, sessionArchiveId: Int? = 5) async -> Bool {
        var service = ItemLocationService()
        service.sessionArchiveId = { sessionArchiveId }
        service.patchRecord = { file, fields, completion in server.patch("record \(file.recordId)", fields, completion) }
        service.patchFolder = { file, fields, completion in server.patch("folder \(file.folderId)", fields, completion) }
        return await withCheckedContinuation { continuation in
            service.savePlace(place, to: file) { continuation.resume(returning: $0) }
        }
    }

    private func location(_ json: String? = nil) throws -> LocnVO {
        let fields = json ?? """
        { "streetName": "1 Main St", "locality": "New York", "adminOneName": "NY", "postalCode": "10001",
        "country": "United States", "latitude": 40.7128, "longitude": -74.006 }
        """
        return try LocnVO.decoder.decode(LocnVO.self, from: Data(fields.utf8))
    }

    private func item(_ fields: String, archiveId: String = "5") throws -> FileModel {
        let json = #"{ "items": [ { "type": "type.record.image", "archiveId": "\#(archiveId)", "folderLinkId": "900", \#(fields) } ] }"#
        let response = try FolderChildrenV2Response.decoder.decode(FolderChildrenV2Response.self, from: Data(json.utf8))
        let item = try #require(response.items?.first)
        return FileModel(model: item, permissions: [.read, .edit], accessRole: .editor)
    }
}
