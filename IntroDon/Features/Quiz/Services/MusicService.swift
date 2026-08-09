import AVFoundation
import MusicKit

struct CatalogSearchResults {
    let artists: [Artist]
    let albums: [Album]
}

enum MusicServiceError: LocalizedError {
    case previewUnavailable
    case artistUnavailable
    case albumUnavailable

    var errorDescription: String? {
        switch self {
        case .previewUnavailable:
            return "この曲には再生可能なプレビューがありません"
        case .artistUnavailable:
            return "選択したアーティストの曲情報を取得できませんでした"
        case .albumUnavailable:
            return "選択したアルバムの曲情報を取得できませんでした"
        }
    }
}

@MainActor
protocol MusicServiceProtocol: AnyObject {
    func requestAuthorization() async -> Bool
    func chartAlbums() async throws -> [Album]
    func searchCatalog(for term: String) async throws -> CatalogSearchResults
    func songs(for artist: Artist) async throws -> [Song]
    func songs(in album: Album) async throws -> [Song]
    func playPreview(_ song: Song) async throws
    func pause()
    func stop()
}

@MainActor
final class MusicService: MusicServiceProtocol {
    private var previewPlayer: AVPlayer?

    func requestAuthorization() async -> Bool {
        await MusicAuthorization.request() == .authorized
    }

    func chartAlbums() async throws -> [Album] {
        var request = MusicCatalogChartsRequest(types: [Album.self])
        request.limit = 30

        let response = try await request.response()
        var seenIDs = Set<Album.ID>()

        return response.albumCharts
            .flatMap { Array($0.items) }
            .filter { album in
                album.artwork != nil && seenIDs.insert(album.id).inserted
            }
    }

    func searchCatalog(for term: String) async throws -> CatalogSearchResults {
        var request = MusicCatalogSearchRequest(
            term: term,
            types: [Artist.self, Album.self]
        )
        request.limit = 20

        let response = try await request.response()
        let artists = Array(response.artists)
        let albums = response.albums
            .filter { $0.trackCount > 1 }
            .sorted {
                if $0.artistName == $1.artistName {
                    return $0.title < $1.title
                }
                return $0.artistName < $1.artistName
            }

        return CatalogSearchResults(
            artists: artists,
            albums: Array(albums)
        )
    }

    func songs(for artist: Artist) async throws -> [Song] {
        var request = MusicCatalogResourceRequest<Artist>(
            matching: \.id,
            equalTo: artist.id
        )
        request.limit = 1
        request.properties = [.topSongs]

        let response = try await request.response()
        guard let topSongs = response.items.first?.topSongs else {
            throw MusicServiceError.artistUnavailable
        }

        return topSongs.filter(hasPlayablePreview)
    }

    func songs(in album: Album) async throws -> [Song] {
        var request = MusicCatalogResourceRequest<Album>(
            matching: \.id,
            equalTo: album.id
        )
        request.limit = 1
        request.properties = [.tracks]

        let response = try await request.response()
        guard let tracks = response.items.first?.tracks else {
            throw MusicServiceError.albumUnavailable
        }

        return tracks.compactMap { track in
            guard case .song(let song) = track, hasPlayablePreview(song) else { return nil }
            return song
        }
    }

    func playPreview(_ song: Song) async throws {
        guard let asset = song.previewAssets?.first(where: {
            $0.url != nil || $0.hlsURL != nil
        }),
        let previewURL = asset.url ?? asset.hlsURL else {
            throw MusicServiceError.previewUnavailable
        }

        stop()

        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.playback, mode: .default, options: [])
        try audioSession.setActive(true)

        let player = AVPlayer(url: previewURL)
        previewPlayer = player
        player.play()
    }

    func pause() {
        previewPlayer?.pause()
    }

    func stop() {
        previewPlayer?.pause()
        previewPlayer = nil

        do {
            try AVAudioSession.sharedInstance().setActive(
                false,
                options: .notifyOthersOnDeactivation
            )
        } catch {
            print("オーディオセッションの終了に失敗しました: \(error)")
        }
    }

    private func hasPlayablePreview(_ song: Song) -> Bool {
        song.previewAssets?.contains { $0.url != nil || $0.hlsURL != nil } == true
    }
}
