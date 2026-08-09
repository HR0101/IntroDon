import Foundation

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

