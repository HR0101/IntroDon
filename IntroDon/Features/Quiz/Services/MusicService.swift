import AVFoundation
import MusicKit

struct MusicLibrarySnapshot {
    let albums: [Album]
    let playlists: [Playlist]
}

@MainActor
protocol MusicServiceProtocol: AnyObject {
    func requestAuthorization() async -> Bool
    func loadLibrary() async throws -> MusicLibrarySnapshot
    func songs(in album: Album) async throws -> [Song]
    func songs(in playlist: Playlist) async throws -> [Song]
    func play(_ song: Song, from playbackTime: TimeInterval) async throws
    func pause()
    func stop()
    func flushNowPlayingInfo()
}

@MainActor
final class MusicService: MusicServiceProtocol {
    private let player = SystemMusicPlayer.shared
    private let audioFlusherEngine = AVAudioEngine()
    private let audioFlusherPlayer = AVAudioPlayerNode()
    private var isFlusherSetup = false

    init() {
        setupAudioFlusher()
    }

    func requestAuthorization() async -> Bool {
        await MusicAuthorization.request() == .authorized
    }

    func loadLibrary() async throws -> MusicLibrarySnapshot {
        let albumResponse = try await MusicLibraryRequest<Album>().response()
        let albums = albumResponse.items
            .filter { $0.trackCount > 3 }
            .sorted { $0.title < $1.title }

        let playlistResponse = try await MusicLibraryRequest<Playlist>().response()
        let playlists = playlistResponse.items.sorted { $0.name < $1.name }

        return MusicLibrarySnapshot(albums: albums, playlists: playlists)
    }

    func songs(in album: Album) async throws -> [Song] {
        let detailedAlbum = try await album.with(.tracks)
        return detailedAlbum.tracks?.compactMap { track in
            if case .song(let song) = track { return song }
            return nil
        } ?? []
    }

    func songs(in playlist: Playlist) async throws -> [Song] {
        let detailedPlaylist = try await playlist.with(.tracks)
        return detailedPlaylist.tracks?.compactMap { track in
            if case .song(let song) = track { return song }
            return nil
        } ?? []
    }

    func play(_ song: Song, from playbackTime: TimeInterval = 0) async throws {
        player.queue = [song]
        player.playbackTime = playbackTime
        try await player.play()
    }

    func pause() {
        player.pause()
    }

    func stop() {
        player.stop()
    }

    func flushNowPlayingInfo() {
        guard isFlusherSetup else { return }

        Task {
            do {
                let audioSession = AVAudioSession.sharedInstance()
                try audioSession.setCategory(.playback, mode: .default, options: [])
                try audioSession.setActive(true)

                let format = audioFlusherEngine.mainMixerNode.outputFormat(forBus: 0)
                let frameCount: AVAudioFrameCount = 1024
                guard let buffer = AVAudioPCMBuffer(
                    pcmFormat: format,
                    frameCapacity: frameCount
                ) else { return }
                buffer.frameLength = frameCount

                if let floatChannelData = buffer.floatChannelData {
                    for channel in 0..<Int(buffer.format.channelCount) {
                        memset(
                            floatChannelData[channel],
                            0,
                            Int(buffer.frameLength) * MemoryLayout<Float>.size
                        )
                    }
                } else if let int16ChannelData = buffer.int16ChannelData {
                    for channel in 0..<Int(buffer.format.channelCount) {
                        memset(
                            int16ChannelData[channel],
                            0,
                            Int(buffer.frameLength) * MemoryLayout<Int16>.size
                        )
                    }
                }

                audioFlusherPlayer.play()
                await audioFlusherPlayer.scheduleBuffer(buffer)
                audioFlusherPlayer.stop()
                try audioSession.setActive(false, options: .notifyOthersOnDeactivation)
            } catch {
                print("Failed to flush 'now playing' info: \(error)")
            }
        }
    }

    private func setupAudioFlusher() {
        guard !isFlusherSetup else { return }

        audioFlusherEngine.attach(audioFlusherPlayer)
        let format = audioFlusherEngine.mainMixerNode.outputFormat(forBus: 0)
        audioFlusherEngine.connect(
            audioFlusherPlayer,
            to: audioFlusherEngine.mainMixerNode,
            format: format
        )

        do {
            try audioFlusherEngine.start()
            isFlusherSetup = true
        } catch {
            print("Audio Flusher Engine setup failed: \(error)")
        }
    }
}
