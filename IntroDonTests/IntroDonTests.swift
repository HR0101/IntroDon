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

    init(isAuthorized: Bool) {
        self.isAuthorized = isAuthorized
    }

    func requestAuthorization() async -> Bool {
        authorizationRequestCount += 1
        return isAuthorized
    }

    func loadLibrary() async throws -> MusicLibrarySnapshot {
        MusicLibrarySnapshot(albums: [], playlists: [])
    }

    func songs(in album: Album) async throws -> [Song] { [] }

    func songs(in playlist: Playlist) async throws -> [Song] { [] }

    func play(_ song: Song, from playbackTime: TimeInterval) async throws {}

    func pause() {}

    func stop() {}

    func flushNowPlayingInfo() {}
}
