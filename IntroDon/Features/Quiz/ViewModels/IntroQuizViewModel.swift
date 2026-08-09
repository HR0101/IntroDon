import Foundation
import MusicKit
import Combine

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
    
    private let musicService: MusicServiceProtocol
    private var usedSongIDs: Set<Song.ID> = []
    private var currentSongPool: [Song] = []

    init() {
        self.musicService = MusicService()
    }

    init(musicService: MusicServiceProtocol) {
        self.musicService = musicService
    }
    
    func requestMusicAuthorization() async {
        if await musicService.requestAuthorization() {
            await loadSongsFromLibrary()
        } else {
            print("Music access denied")
            gameState = .permissionDenied
        }
    }
    
    func loadSongsFromLibrary() async {
        gameState = .loading
        do {
            let library = try await musicService.loadLibrary()
            self.availableAlbums = library.albums
            
            let albumsWithArtwork = self.availableAlbums.filter { $0.artwork != nil }
            self.backgroundAlbums = Array(albumsWithArtwork.shuffled().prefix(30))
            
            self.availablePlaylists = library.playlists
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
                self.updateAlbums(for: firstArtist)
            }
            
            gameState = .idle
            
        } catch {
            print("ライブラリの読み込みに失敗しました: \(error)")
            gameState = .idle
        }
    }
    
    func updateAlbums(for artistName: String) {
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
        
        musicService.stop()
        
        var songPool: [Song] = []
        
        do {
            switch searchMode {
            case .artist:
                guard let albumID = selectedAlbumID,
                      let album = availableAlbums.first(where: { $0.id == albumID }) else {
                    throw NSError(domain: "AppError", code: 2, userInfo: [NSLocalizedDescriptionKey: "アルバムが選択されていません"])
                }
                print("アーティスト->アルバムモードで出題: \(album.title)")
                songPool = try await musicService.songs(in: album)
            
            case .playlist:
                guard let playlistID = selectedPlaylistID,
                      let playlist = availablePlaylists.first(where: { $0.id == playlistID }) else {
                    throw NSError(domain: "AppError", code: 3, userInfo: [NSLocalizedDescriptionKey: "プレイリストが選択されていません"])
                }
                print("プレイリストモードで出題: \(playlist.name)")
                songPool = try await musicService.songs(in: playlist)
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
                let songs = try await musicService.songs(in: album)
                if let song = songs.randomElement() {
                    try await musicService.play(song, from: 0)
                    print("背景再生開始: \(song.title) / \(album.title)")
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
                try await musicService.play(song, from: startTime)
                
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
                musicService.pause()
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

        self.musicService.pause()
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
        
        musicService.flushNowPlayingInfo()
    }
    
    func skipQuestion() {
        guard correctSong != nil else { return }
        
        if difficulty == .hard {
            currentInput = ""
            suggestions = []
        }
        
        gameState = .result(false)
        
        musicService.flushNowPlayingInfo()
    }
    
    func returnToSettings() {
        gameState = .idle
        musicService.stop()
        musicService.flushNowPlayingInfo()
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
