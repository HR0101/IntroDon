//
//  IntroDonTests.swift
//  IntroDonTests
//
//  Created by hara ryuto   on 2025/11/18.
//

import Testing
import Foundation
import MusicKit
@testable import IntroDon

struct IntroDonTests {
    @Test
    @MainActor
    func grantedAuthorizationShowsCatalogHome() async {
        let service = MockMusicService(isAuthorized: true)
        let viewModel = IntroQuizViewModel(musicService: service)

        await viewModel.requestMusicAuthorization()

        #expect(viewModel.gameState == .idle)
        #expect(service.authorizationRequestCount == 1)
        #expect(service.chartRequestCount == 1)
    }

    @Test
    @MainActor
    func deniedAuthorizationUpdatesViewState() async {
        let service = MockMusicService(isAuthorized: false)
        let viewModel = IntroQuizViewModel(musicService: service)

        await viewModel.requestMusicAuthorization()

        #expect(viewModel.gameState == .permissionDenied)
        #expect(service.authorizationRequestCount == 1)
    }
}

@MainActor
private final class MockMusicService: MusicServiceProtocol {
    private let isAuthorized: Bool
    private(set) var authorizationRequestCount = 0
    private(set) var chartRequestCount = 0

    init(isAuthorized: Bool) {
        self.isAuthorized = isAuthorized
    }

    func requestAuthorization() async -> Bool {
        authorizationRequestCount += 1
        return isAuthorized
    }

    func chartAlbums() async throws -> [Album] {
        chartRequestCount += 1
        return []
    }

    func searchCatalog(for term: String) async throws -> CatalogSearchResults {
        CatalogSearchResults(artists: [], albums: [])
    }

    func songs(for artist: Artist) async throws -> [Song] { [] }

    func songs(in album: Album) async throws -> [Song] { [] }

    func playPreview(_ song: Song) async throws {}

    func pause() {}

    func stop() {}
}
