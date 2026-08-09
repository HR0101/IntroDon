import Combine
import Foundation
import MusicKit

@MainActor
final class IntroQuizViewModel: ObservableObject {
    @Published var gameState: GameState = .idle
    @Published var choices: [Song] = []
    @Published var correctSong: Song?

    @Published var score = 0
    @Published var score2 = 0

    @Published var questionLimit = 10
    @Published var currentQuestionNumber = 0
    @Published var lastAnswerTime: TimeInterval = 0
    @Published var totalAnswerTime1: TimeInterval = 0
    @Published var totalAnswerTime2: TimeInterval = 0
    @Published var attemptCount1 = 0
    @Published var attemptCount2 = 0

    let questionLimitOptions = [5, 10, 15, 20]

    @Published var isMultiplayer = false
    @Published var answeringPlayer: ActivePlayer = .player1

    @Published var searchMode: SearchMode = .artist
    @Published var catalogSearchText = ""
    @Published var artistResults: [Artist] = []
    @Published var albumResults: [Album] = []
    @Published var selectedArtistID: Artist.ID?
    @Published var selectedAlbumID: Album.ID?
    @Published var backgroundAlbums: [Album] = []
    @Published var isSearchingCatalog = false
    @Published var hasSearchedCatalog = false
    @Published var catalogErrorMessage: String?

    @Published var choiceCount = 4
    let choiceCountOptions = [4, 6, 8]

    @Published var playMode: PlayMode = .manual
    @Published var autoPlayEnabled = true
    @Published var settingsSheetIsPresented = false

    @Published var difficulty: Difficulty = .hard
    @Published var currentInput = ""
    @Published var suggestions: [Song] = []
    @Published var showRotatingArtwork = true

    private let musicService: MusicServiceProtocol
    private var usedSongIDs: Set<Song.ID> = []
    private var currentSongPool: [Song] = []
    private var introStartTime: Date?

    var canStartQuiz: Bool {
        gameState == .idle && selectedSourceIsReady && !isSearchingCatalog
    }

    var selectedAlbum: Album? {
        albumResults.first { $0.id == selectedAlbumID }
    }

    var selectedArtist: Artist? {
        artistResults.first { $0.id == selectedArtistID }
    }

    init() {
        self.musicService = MusicService()
    }

    init(musicService: MusicServiceProtocol) {
        self.musicService = musicService
    }

    func requestMusicAuthorization() async {
        gameState = .loading

        if await musicService.requestAuthorization() {
            do {
                backgroundAlbums = try await musicService.chartAlbums()
            } catch {
                // 背景の取得失敗はクイズ本体をブロックしない
                print("背景用ジャケットの取得に失敗しました: \(error)")
            }
            gameState = .idle
        } else {
            catalogErrorMessage = "設定アプリでApple Musicへのアクセスを許可してください"
            gameState = .permissionDenied
        }
    }

    func searchCatalog() async {
        let term = catalogSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else {
            catalogErrorMessage = "アーティスト名またはアルバム名を入力してください"
            return
        }

        musicService.stop()
        isSearchingCatalog = true
        hasSearchedCatalog = true
        catalogErrorMessage = nil
        selectedArtistID = nil
        selectedAlbumID = nil

        defer { isSearchingCatalog = false }

        do {
            let results = try await musicService.searchCatalog(for: term)
            artistResults = results.artists
            albumResults = results.albums
            updateBackgroundAlbums(with: results.albums)

            let isEmpty = searchMode == .artist
                ? artistResults.isEmpty
                : albumResults.isEmpty
            if isEmpty {
                catalogErrorMessage = "「\(term)」の検索結果がありません"
            }
        } catch {
            print("Apple Music検索エラー: \(String(reflecting: error))")
            catalogErrorMessage = catalogErrorDescription(for: error)
        }
    }

    func selectArtist(_ artist: Artist) {
        selectedArtistID = artist.id
        selectedAlbumID = nil
        catalogErrorMessage = nil
    }

    func searchModeDidChange() {
        musicService.stop()
        selectedArtistID = nil
        selectedAlbumID = nil
        catalogErrorMessage = nil
    }

    func startNewRound() async {
        if currentQuestionNumber >= questionLimit {
            gameState = .gameOver
            return
        }

        gameState = .loading
        musicService.stop()

        let songPool: [Song]
        do {
            switch searchMode {
            case .artist:
                guard let artist = selectedArtist else {
                    throw QuizSelectionError.artistNotSelected
                }
                songPool = try await musicService.songs(for: artist)
            case .album:
                guard let album = selectedAlbum else {
                    throw QuizSelectionError.albumNotSelected
                }
                songPool = try await musicService.songs(in: album)
            }
        } catch {
            print("Apple Music曲取得エラー: \(String(reflecting: error))")
            catalogErrorMessage = catalogErrorDescription(for: error)
            gameState = .idle
            return
        }

        currentSongPool = songPool
        var availableSongPool = songPool.filter { !usedSongIDs.contains($0.id) }
        let countNeeded = difficulty == .easy ? choiceCount : 1

        if availableSongPool.count < countNeeded {
            usedSongIDs.removeAll()
            availableSongPool = songPool
        }

        guard songPool.count >= countNeeded else {
            catalogErrorMessage = difficulty == .easy
                ? "プレビューを再生できる曲が\(choiceCount)曲以上ある候補を選んでください"
                : "選択した候補には再生できるプレビューがありません"
            gameState = .idle
            return
        }

        let pool = availableSongPool.shuffled()
        let quizChoices = Array(pool.prefix(choiceCount))

        guard let target = difficulty == .easy
            ? quizChoices.randomElement()
            : pool.first else {
            catalogErrorMessage = "出題する曲を選べませんでした"
            gameState = .idle
            return
        }

        choices = quizChoices
        correctSong = target
        usedSongIDs.insert(target.id)
        currentInput = ""
        suggestions = []
        currentQuestionNumber += 1
        gameState = .ready
    }

    func playBackgroundMusic(for album: Album) {
        Task {
            do {
                let songs = try await musicService.songs(in: album)
                if let song = songs.randomElement() {
                    try await musicService.playPreview(song)
                }
            } catch {
                catalogErrorMessage = catalogErrorDescription(for: error)
            }
        }
    }

    func updateSuggestions() {
        guard !currentInput.isEmpty else {
            suggestions = []
            return
        }

        let normalizedInput = normalized(currentInput)
        suggestions = currentSongPool
            .filter { normalized($0.title).hasPrefix(normalizedInput) }
            .prefix(5)
            .sorted { $0.title.count < $1.title.count }
    }

    func playIntro() {
        guard let song = correctSong else { return }

        gameState = .playing

        Task {
            do {
                try await musicService.playPreview(song)
                introStartTime = Date()

                if playMode == .auto {
                    try await Task.sleep(for: .seconds(3))

                    if gameState == .playing {
                        stopIntroAndShowChoices(for: .none)
                    }
                }
            } catch {
                catalogErrorMessage = catalogErrorDescription(for: error)
                musicService.stop()
                gameState = .idle
            }
        }
    }

    func stopIntroAndShowChoices(for player: ActivePlayer = .player1) {
        if let start = introStartTime {
            let elapsed = Date().timeIntervalSince(start)
            lastAnswerTime = elapsed

            if player == .player2 {
                totalAnswerTime2 += elapsed
                attemptCount2 += 1
            } else {
                totalAnswerTime1 += elapsed
                attemptCount1 += 1
            }

            introStartTime = nil
        } else {
            lastAnswerTime = 0
        }

        musicService.pause()
        answeringPlayer = player
        gameState = .answering

        if difficulty == .hard {
            updateSuggestions()
        }
    }

    func selectAnswer(_ song: Song) {
        guard let correct = correctSong else { return }

        clearTextAnswer()
        let isCorrect = song.id == correct.id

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

        musicService.stop()
        gameState = .result(isCorrect)
    }

    func skipQuestion() {
        guard correctSong != nil else { return }

        clearTextAnswer()
        musicService.stop()
        gameState = .result(false)
    }

    func returnToSettings() {
        musicService.stop()
        gameState = .idle
    }

    func startQuiz() async {
        usedSongIDs.removeAll()
        score = 0
        score2 = 0
        currentQuestionNumber = 0
        totalAnswerTime1 = 0
        totalAnswerTime2 = 0
        attemptCount1 = 0
        attemptCount2 = 0
        lastAnswerTime = 0
        catalogErrorMessage = nil

        await startNewRound()

        if autoPlayEnabled && gameState == .ready {
            playIntro()
        }
    }

    func nextQuestion() async {
        await startNewRound()

        if autoPlayEnabled && gameState == .ready {
            playIntro()
        }
    }

    private func clearTextAnswer() {
        guard difficulty == .hard else { return }
        currentInput = ""
        suggestions = []
    }

    private func updateBackgroundAlbums(with albums: [Album]) {
        let artworkAlbums = albums.filter { $0.artwork != nil }
        backgroundAlbums = Array(artworkAlbums.shuffled().prefix(30))
    }

    private var selectedSourceIsReady: Bool {
        switch searchMode {
        case .artist:
            return selectedArtist != nil
        case .album:
            return selectedAlbum != nil
        }
    }

    private func normalized(_ value: String) -> String {
        value
            .lowercased()
            .folding(options: [.diacriticInsensitive, .widthInsensitive], locale: .current)
    }

    private func catalogErrorDescription(for error: Error) -> String {
        if let localizedError = error as? LocalizedError,
           error is MusicServiceError,
           let description = localizedError.errorDescription {
            return description
        }

        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain {
            switch nsError.code {
            case NSURLErrorNotConnectedToInternet:
                return "インターネットに接続されていません"
            case NSURLErrorTimedOut:
                return "Apple Musicとの通信がタイムアウトしました。もう一度お試しください"
            default:
                break
            }
        }

        let diagnosticText = [
            nsError.domain,
            nsError.localizedDescription,
            String(describing: nsError.userInfo)
        ]
        .joined(separator: " ")
        .lowercased()

        if diagnosticText.contains("developer token")
            || diagnosticText.contains("unauthorized")
            || diagnosticText.contains("forbidden")
            || diagnosticText.contains("401")
            || diagnosticText.contains("403") {
            return "MusicKitの認証に失敗しました。Developer PortalでApp ID「com.HR.IntroDon」のMusicKitを有効にしてください"
        }

        return "Apple Musicとの通信に失敗しました（\(nsError.localizedDescription)）"
    }
}

private enum QuizSelectionError: LocalizedError {
    case artistNotSelected
    case albumNotSelected

    var errorDescription: String? {
        switch self {
        case .artistNotSelected:
            return "アーティストを選択してください"
        case .albumNotSelected:
            return "アルバムを選択してください"
        }
    }
}
