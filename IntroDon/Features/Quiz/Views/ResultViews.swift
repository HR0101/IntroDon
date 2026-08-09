import SwiftUI
import MusicKit

struct ResultView: View {
    @ObservedObject var viewModel: IntroQuizViewModel
    let isCorrect: Bool
    
    var body: some View {
        VStack(spacing: 12) {
            if viewModel.isMultiplayer {
                 let playerStr = viewModel.answeringPlayer == .player1 ? "Player 1" : "Player 2"
                 Text("\(playerStr): \(isCorrect ? "正解！" : "不正解...")").font(.title).foregroundStyle(isCorrect ? .green : .red).padding(.top)
            } else {
                 Text(isCorrect ? "正解！" : "不正解...").font(.title).foregroundStyle(isCorrect ? .green : .red).padding(.top)
            }
            
            Text(String(format: "回答時間: %.2f秒", viewModel.lastAnswerTime)).font(.headline).foregroundStyle(.cyan)

            if !isCorrect, let song = viewModel.correctSong {
                Text("正解は...").font(.subheadline).foregroundStyle(.secondary).padding(.top, 5)
                HStack {
                    if let artwork = song.artwork { ArtworkImage(artwork, width: 60).cornerRadius(8) }
                    VStack(alignment: .leading) {
                        Text(song.title).font(.headline)
                        Text(song.artistName).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .padding().background(Color.white.opacity(0.1)).cornerRadius(10)
            }

            if viewModel.difficulty == .easy {
                Text("選択肢").font(.caption).padding(.top, 15)
                ForEach(viewModel.choices, id: \.id) { song in
                    HStack {
                        Text(song.title).font(.body).lineLimit(1).foregroundStyle(song.id == viewModel.correctSong?.id ? .green : .gray)
                        Spacer()
                        if song.id == viewModel.correctSong?.id { Image(systemName: "checkmark").foregroundStyle(.green) }
                    }
                    .padding(12).background(RoundedRectangle(cornerRadius: 8).fill(song.id == viewModel.correctSong?.id ? Color.green.opacity(0.1) : Color.clear))
                }
            }
            
            Spacer()

            HStack(spacing: 20) {
                Button(action: { viewModel.returnToSettings() }) {
                    Image(systemName: "house.fill").font(.title2).frame(width: 60, height: 60).background(Color.white.opacity(0.1)).clipShape(Circle())
                }
                Button(action: { Task { await viewModel.nextQuestion() } }) {
                    HStack { Text("NEXT"); Image(systemName: "chevron.right") }
                }
                .buttonStyle(NeonButtonStyle(color: .blue))
            }
            .padding(.bottom, 40)
        }
        .padding(.horizontal)
    }
    
    private func getResultColor(for song: Song) -> Color {
        return (song.id == viewModel.correctSong?.id) ? .green : .clear
    }
}

struct GameOverView: View {
    @ObservedObject var viewModel: IntroQuizViewModel
    
    var body: some View {
        VStack(spacing: 30) {
            Spacer()
            Text("FINISH!").font(.system(size: 60, weight: .black, design: .rounded)).foregroundStyle(.white).shadow(color: .cyan.opacity(0.8), radius: 20)
            
            GlassCard {
                VStack(spacing: 20) {
                    Text("RESULT").font(.headline).foregroundStyle(.secondary).tracking(4)
                    if viewModel.isMultiplayer {
                        HStack(spacing: 20) {
                            ResultColumn(player: "Player 1", score: viewModel.score, totalTime: viewModel.totalAnswerTime1, count: viewModel.attemptCount1, limit: viewModel.questionLimit, color: .cyan)
                            Divider().frame(height: 100)
                            ResultColumn(player: "Player 2", score: viewModel.score2, totalTime: viewModel.totalAnswerTime2, count: viewModel.attemptCount2, limit: viewModel.questionLimit, color: .red)
                        }
                    } else {
                        ResultColumn(player: nil, score: viewModel.score, totalTime: viewModel.totalAnswerTime1, count: viewModel.attemptCount1, limit: viewModel.questionLimit, color: .white)
                    }
                }
                .padding()
            }
            .padding(.horizontal)
            
            Spacer()
            Button(action: { viewModel.returnToSettings() }) {
                HStack { Image(systemName: "house.fill"); Text("ホームに戻る") }
            }
            .buttonStyle(NeonButtonStyle(color: .cyan))
            .padding(.bottom, 50)
        }
    }
    
    struct ResultColumn: View {
        let player: String?
        let score: Int
        let totalTime: TimeInterval
        let count: Int
        let limit: Int
        let color: Color
        
        var body: some View {
            VStack(spacing: 5) {
                if let p = player { Text(p).font(.headline).foregroundStyle(color) }
                Text("正解: \(score) / \(limit)").font(.title2).bold()
                let avg = count > 0 ? totalTime / Double(count) : 0.0
                Text(String(format: "平均: %.2f秒", avg)).font(.caption).foregroundStyle(.secondary)
                Text(String(format: "合計: %.1f秒", totalTime)).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

// --- 🔻 修正: SettingsView をアイコン付きカスタムデザインに戻す 🔻 ---

