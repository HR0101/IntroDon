//
//  IntroQuizViewModel.swift
//  IntroDon
//
//  Created by hara ryuto   on 2025/11/18.
//

import SwiftUI
import MusicKit
import Combine
import AVFoundation

// MARK: - Game State
enum GameState: Equatable {
    case idle           // 待機中
    case loading        // 曲データ読み込み中
    case ready          // 出題準備完了
    case playing        // イントロ再生中
    case answering      // 回答待ち
    case result(Bool)   // 結果表示（正解/不正解）
    case gameOver       // 全問終了（総合結果）
    case noSongs        // 曲がライブラリにない
    case permissionDenied // 権限が拒否された
    
    static func == (lhs: GameState, rhs: GameState) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle),
             (.loading, .loading),
             (.ready, .ready),
             (.playing, .playing),
             (.answering, .answering),
             (.gameOver, .gameOver),
             (.noSongs, .noSongs),
             (.permissionDenied, .permissionDenied):
            return true
            
        case (.result(let lhsBool), .result(let rhsBool)):
            return lhsBool == rhsBool
            
        default:
            return false
        }
    }
}

extension GameState {
    var isResult: Bool {
        if case .result = self { return true }
        return false
    }
}

// MARK: - Enums
enum SearchMode: String, CaseIterable, Identifiable {
    case artist = "アーティスト"
    case playlist = "プレイリスト"
    
    var id: String { self.rawValue }
}

enum PlayMode: String, CaseIterable, Hashable, Identifiable {
    case manual = "手動停止"
    case auto = "自動停止"
    
    var id: String { self.rawValue }
}

enum Difficulty: String, CaseIterable, Identifiable {
    case easy = "選択肢"
    case hard = "テキスト入力"

    var id: String { self.rawValue }
}

enum ActivePlayer {
    case player1
    case player2
    case none
}

// MARK: - ViewModel
@MainActor
class IntroQuizViewModel: ObservableObject {
    @Published var gameState: GameState = .idle
    @Published var choices: [Song] = []
    @Published var correctSong: Song?
    
    // スコア関連
    @Published var score: Int = 0
    @Published var score2: Int = 0
    
    // ゲーム進行・計測プロパティ
    @Published var questionLimit: Int = 10
    @Published var currentQuestionNumber: Int = 0
    @Published var lastAnswerTime: TimeInterval = 0.0
    @Published var totalAnswerTime1: TimeInterval = 0.0
    @Published var totalAnswerTime2: TimeInterval = 0.0
    @Published var attemptCount1: Int = 0
    @Published var attemptCount2: Int = 0
    
    private var introStartTime: Date?
    let questionLimitOptions = [5, 10, 15, 20]
    
    @Published var isMultiplayer: Bool = false
    @Published var answeringPlayer: ActivePlayer = .player1
    
    @Published var searchMode: SearchMode = .artist
    
    @Published var availableArtists: [String] = []
    @Published var availableAlbums: [Album] = []
    @Published var availablePlaylists: [Playlist] = []
    
    @Published var backgroundAlbums: [Album] = []
    
    @Published var selectedArtistName: String = ""
    @Published var selectedAlbumID: Album.ID?
    @Published var selectedPlaylistID: Playlist.ID?
    
    @Published var albumsForSelectedArtist: [Album] = []
    
    @Published var choiceCount: Int = 4
    let choiceCountOptions = [4, 6, 8]

    @Published var playMode: PlayMode = .manual
    @Published var autoPlayEnabled: Bool = true
    
    @Published var settingsSheetIsPresented: Bool = false
    
    @Published var difficulty: Difficulty = .hard
    @Published var currentInput: String = ""
    @Published var suggestions: [Song] = []
    
    @Published var showRotatingArtwork: Bool = true
    
    // iOS版: SystemMusicPlayerを使用
    private let player = SystemMusicPlayer.shared
    private var usedSongIDs: Set<Song.ID> = []
    private var currentSongPool: [Song] = []
    
    // ダイナミックアイランド対策用のオーディオエンジン (iOS版復活)
    private let audioFlusherEngine = AVAudioEngine()
    private let audioFlusherPlayer = AVAudioPlayerNode()
    private var isFlusherSetup = false

    init() {
        setupAudioFlusher()
    }
    
    private func setupAudioFlusher() {
        guard !isFlusherSetup else { return }
        
        audioFlusherEngine.attach(audioFlusherPlayer)
        
        let format = audioFlusherEngine.mainMixerNode.outputFormat(forBus: 0)
        audioFlusherEngine.connect(audioFlusherPlayer, to: audioFlusherEngine.mainMixerNode, format: format)
        
        do {
            try audioFlusherEngine.start()
            isFlusherSetup = true
        } catch {
            print("Audio Flusher Engine setup failed: \(error)")
        }
    }
    
    private func flushNowPlayingInfo() {
        guard isFlusherSetup else { return }

        let audioSession = AVAudioSession.sharedInstance()
        
        Task {
            do {
                try audioSession.setCategory(.playback, mode: .default, options: [])
                try audioSession.setActive(true)
                
                let format = audioFlusherEngine.mainMixerNode.outputFormat(forBus: 0)
                let frameCount: AVAudioFrameCount = 1024
                guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return }
                buffer.frameLength = frameCount
                
                if let floatChannelData = buffer.floatChannelData {
                    for channel in 0..<Int(buffer.format.channelCount) {
                        memset(floatChannelData[channel], 0, Int(buffer.frameLength) * MemoryLayout<Float>.size)
                    }
                } else if let int16ChannelData = buffer.int16ChannelData {
                     for channel in 0..<Int(buffer.format.channelCount) {
                        memset(int16ChannelData[channel], 0, Int(buffer.frameLength) * MemoryLayout<Int16>.size)
                    }
                }
                
                audioFlusherPlayer.play()
                audioFlusherPlayer.scheduleBuffer(buffer) { [weak self] in
                    self?.audioFlusherPlayer.stop()
                    
                    Task {
                        do {
                            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
                        } catch {
                            print("Failed to deactivate audio session: \(error)")
                        }
                    }
                }
                
            } catch {
                print("Failed to flush 'now playing' info: \(error)")
            }
        }
    }
    
    func requestMusicAuthorization() async {
        let status = await MusicAuthorization.request()
        
        switch status {
        case .authorized:
            await loadSongsFromLibrary()
        case .denied, .restricted, .notDetermined:
            print("Music access denied")
            gameState = .permissionDenied
        @unknown default:
            gameState = .permissionDenied
        }
    }
    
    func loadSongsFromLibrary() async {
        gameState = .loading
        do {
            let albumRequest = MusicLibraryRequest<Album>()
            let albumResponse = try await albumRequest.response()
            
            let filteredAlbums = albumResponse.items.filter { album in
                album.trackCount > 3
            }
            self.availableAlbums = filteredAlbums.sorted(by: { $0.title < $1.title })
            
            let albumsWithArtwork = self.availableAlbums.filter { $0.artwork != nil }
            self.backgroundAlbums = Array(albumsWithArtwork.shuffled().prefix(30))
            
            let playlistRequest = MusicLibraryRequest<Playlist>()
            let playlistResponse = try await playlistRequest.response()
            self.availablePlaylists = playlistResponse.items.sorted(by: { $0.name < $1.name })
            self.selectedPlaylistID = availablePlaylists.first?.id
            
            if self.availableAlbums.isEmpty && self.availablePlaylists.isEmpty {
                print("ライブラリにアルバムもプレイリストもありません．")
                gameState = .noSongs
                return
            }
            
            let artistNamesFromAlbums = Set(self.availableAlbums.map { $0.artistName })
            self.availableArtists = Array(artistNamesFromAlbums).sorted()
            
            if let firstArtist = self.availableArtists.first {
                self.selectedArtistName = firstArtist
                self.updateÁlbums(for: firstArtist)
            }
            
            gameState = .idle
            
        } catch {
            print("ライブラリの読み込みに失敗しました: \(error)")
            gameState = .idle
        }
    }
    
    func updateÁlbums(for artistName: String) {
        albumsForSelectedArtist = availableAlbums.filter { $0.artistName == artistName }
                                                 .sorted(by: { $0.title < $1.title })
        selectedAlbumID = albumsForSelectedArtist.first?.id
    }
    
    func startNewRound() async {
        if currentQuestionNumber >= questionLimit {
            gameState = .gameOver
            return
        }
        
        gameState = .loading
        
        player.stop()
        
        var songPool: [Song] = []
        
        do {
            switch searchMode {
            case .artist:
                guard let albumID = selectedAlbumID,
                      let album = availableAlbums.first(where: { $0.id == albumID }) else {
                    throw NSError(domain: "AppError", code: 2, userInfo: [NSLocalizedDescriptionKey: "アルバムが選択されていません"])
                }
                print("アーティスト->アルバムモードで出題: \(album.title)")
                let detailedAlbum = try await album.with(.tracks)
                songPool = detailedAlbum.tracks?.compactMap { track in
                    if case .song(let song) = track { return song }
                    return nil
                } ?? []
            
            case .playlist:
                guard let playlistID = selectedPlaylistID,
                      let playlist = availablePlaylists.first(where: { $0.id == playlistID }) else {
                    throw NSError(domain: "AppError", code: 3, userInfo: [NSLocalizedDescriptionKey: "プレイリストが選択されていません"])
                }
                print("プレイリストモードで出題: \(playlist.name)")
                let detailedPlaylist = try await playlist.with(.tracks)
                songPool = detailedPlaylist.tracks?.compactMap { track in
                    if case .song(let song) = track { return song }
                    return nil
                } ?? []
            }
            
        } catch {
            print("出題プールの作成に失敗しました: \(error)")
            gameState = .idle
            return
        }
        
        self.currentSongPool = songPool
        
        var availableSongPool = songPool.filter { !usedSongIDs.contains($0.id) }
        
        let countNeeded = (difficulty == .easy) ? choiceCount : 1
        
        if availableSongPool.count < countNeeded {
            print("このアルバム/プレイリストの曲をすべて出題しました．履歴をリセットします．")
            usedSongIDs.removeAll()
            availableSongPool = songPool
        }
        
        guard songPool.count >= countNeeded else {
            print("曲数が足りません．必要な数（\(countNeeded)曲）です．")
            gameState = .idle
            return
        }
        
        let pool = availableSongPool.shuffled()
        let quizChoices = Array(pool.prefix(choiceCount))
        
        guard let target = (difficulty == .easy) ? quizChoices.randomElement() : pool.first else {
            gameState = .idle
            return
        }
        
        self.choices = quizChoices
        self.correctSong = target
        self.usedSongIDs.insert(target.id)
        self.currentInput = ""
        self.suggestions = []
        
        self.currentQuestionNumber += 1

        self.gameState = .ready
    }
    
    func playBackgroundMusic(for album: Album) {
        Task {
            do {
                let detailedAlbum = try await album.with(.tracks)
                
                if let tracks = detailedAlbum.tracks, let randomTrack = tracks.randomElement() {
                    if case .song(let song) = randomTrack {
                        player.queue = [song]
                        try await player.play()
                        print("背景再生開始: \(song.title) / \(album.title)")
                    }
                }
            } catch {
                print("背景再生エラー: \(error)")
            }
        }
    }
    
    func updateSuggestions() {
        if currentInput.isEmpty {
            suggestions = []
            return
        }
        
        suggestions = currentSongPool.filter { song in
            let normalizedTitle = song.title.lowercased().folding(options: .diacriticInsensitive, locale: .current)
            let normalizedInput = currentInput.lowercased().folding(options: .diacriticInsensitive, locale: .current)
            
            return normalizedTitle.hasPrefix(normalizedInput)
        }
        .prefix(5)
        .sorted { $0.title.count < $1.title.count }
    }

    func playIntro() {
        guard let song = correctSong else { return }
        
        Task {
            let startTime: TimeInterval = 0.0
            
            gameState = .playing
            do {
                player.queue = [song]
                player.playbackTime = startTime
                
                try await player.play()
                
                self.introStartTime = Date()
                
                if playMode == .auto {
                    let playDuration: TimeInterval = 3.0
                    try await Task.sleep(nanoseconds: UInt64(playDuration * 1_000_000_000))

                    if gameState == GameState.playing {
                        print("自動モード: 3秒経過したため停止します．")
                        stopIntroAndShowChoices(for: .none)
                    }
                } else {
                    print("手動モード: ユーザーの操作を待機します．")
                }
                
            } catch {
                print("再生エラー: \(error)")
                player.pause()
                gameState = .idle
            }
        }
    }
    
    func stopIntroAndShowChoices(for player: ActivePlayer = .player1) {
        if let start = introStartTime {
            let elapsed = Date().timeIntervalSince(start)
            self.lastAnswerTime = elapsed
            
            if player == .player2 {
                self.totalAnswerTime2 += elapsed
                self.attemptCount2 += 1
            } else {
                self.totalAnswerTime1 += elapsed
                self.attemptCount1 += 1
            }
            
            self.introStartTime = nil
        } else {
            self.lastAnswerTime = 0
        }

        self.player.pause()
        self.answeringPlayer = player
        self.gameState = .answering
        
        if difficulty == .hard {
            updateSuggestions()
        }
    }
    
    func selectAnswer(_ song: Song) {
        guard let correct = correctSong else { return }
        
        if difficulty == .hard {
            currentInput = ""
            suggestions = []
        }
        
        let isCorrect = (song.id == correct.id)
        
        if isCorrect {
            if isMultiplayer {
                if answeringPlayer == .player1 {
                    score += 1
                } else if answeringPlayer == .player2 {
                    score2 += 1
                }
            } else {
                score += 1
            }
        }
        
        gameState = .result(isCorrect)
        
        flushNowPlayingInfo()
    }
    
    func skipQuestion() {
        guard correctSong != nil else { return }
        
        if difficulty == .hard {
            currentInput = ""
            suggestions = []
        }
        
        gameState = .result(false)
        
        flushNowPlayingInfo()
    }
    
    func returnToSettings() {
        gameState = .idle
        player.stop()
        flushNowPlayingInfo()
    }
    
    func startQuiz() async {
        usedSongIDs.removeAll()
        score = 0
        score2 = 0
        
        currentQuestionNumber = 0
        totalAnswerTime1 = 0.0
        totalAnswerTime2 = 0.0
        attemptCount1 = 0
        attemptCount2 = 0
        lastAnswerTime = 0.0
        
        await startNewRound()
        
        if autoPlayEnabled && gameState == GameState.ready {
            playIntro()
        }
    }
    
    func nextQuestion() async {
        await startNewRound()
        
        if autoPlayEnabled && gameState == GameState.ready {
            playIntro()
        }
    }
}


