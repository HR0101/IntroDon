import SwiftUI
import MusicKit

struct PlayingView: View {
    @ObservedObject var viewModel: IntroQuizViewModel
    @State private var rotationAngle: Angle = .degrees(0)
    @State private var recordColor: Color = .black
    
    var onStop: (ActivePlayer) -> Void
    
    var body: some View {
        GeometryReader { geo in
            let vinylSize = geo.size.width * (viewModel.isMultiplayer ? 0.5 : 0.7)

            VStack(spacing: 0) {
                
                if viewModel.isMultiplayer {
                    Button(action: { onStop(.player2) }) {
                        ZStack {
                            Rectangle().fill(Color.red.opacity(0.2))
                            VStack {
                                Image(systemName: "hand.tap.fill").font(.largeTitle)
                                Text("TAP!").font(.headline)
                            }
                            .rotationEffect(.degrees(180))
                            .foregroundStyle(.red)
                        }
                        .overlay(Rectangle().frame(height: 1).foregroundStyle(Color.white.opacity(0.2)), alignment: .bottom)
                    }
                    .buttonStyle(PlainButtonStyle())
                    .frame(maxHeight: .infinity)
                } else {
                    Spacer()
                }
                
                // 中央レコードエリア
                ZStack {
                    if viewModel.showRotatingArtwork {
                        // --- リアルなレコード盤デザイン ---
                        RecordView(
                            size: vinylSize,
                            artwork: viewModel.correctSong?.artwork,
                            recordColor: recordColor,
                            rotationAngle: rotationAngle
                        )
                    } else {
                        Image(systemName: "music.note")
                            .font(.system(size: vinylSize * 0.4))
                            .foregroundStyle(.cyan)
                            .symbolEffect(.bounce, value: true)
                    }
                    
                    Text("PLAYING...")
                        .font(.title3)
                        .fontWeight(.black)
                        .foregroundStyle(.white)
                        .tracking(4)
                        .shadow(radius: 10)
                        .offset(y: vinylSize * 0.65)
                }
                .frame(height: vinylSize * 1.5)
                .padding(.vertical, 20)
                
                if viewModel.isMultiplayer {
                    Button(action: { onStop(.player1) }) {
                        ZStack {
                            Rectangle().fill(Color.cyan.opacity(0.2))
                            VStack {
                                Image(systemName: "hand.tap.fill").font(.largeTitle)
                                Text("TAP!").font(.headline)
                            }
                            .foregroundStyle(.cyan)
                        }
                        .overlay(Rectangle().frame(height: 1).foregroundStyle(Color.white.opacity(0.2)), alignment: .top)
                    }
                    .buttonStyle(PlainButtonStyle())
                    .frame(maxHeight: .infinity)
                } else {
                    Spacer()
                    Button(action: { onStop(.player1) }) {
                        Text("回答する！")
                    }
                    .buttonStyle(NeonButtonStyle(color: .cyan))
                    .frame(maxWidth: 300)
                    .padding(.bottom, 40)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height) // 左寄せ防止
        }
        .onAppear {
            // --- 🔻 色決定ロジックの修正 🔻 ---
            // ジャケット色があれば50%で採用、なければ黒
            var nextColor: Color = .black
            if let cgColor = viewModel.correctSong?.artwork?.backgroundColor {
                if Bool.random() {
                    nextColor = Color(cgColor: cgColor)
                }
            }
            recordColor = nextColor
            // --- 🔺 ここまで 🔺 ---
            
            rotationAngle = .degrees(0)
            withAnimation(
                .linear(duration: 3).repeatForever(autoreverses: false)
            ) {
                rotationAngle = .degrees(360)
            }
        }
        .ignoresSafeArea(edges: viewModel.isMultiplayer ? .all : [])
    }
}

struct RecordView: View {
    let size: CGFloat
    let artwork: Artwork?
    let recordColor: Color
    let rotationAngle: Angle
    
    var body: some View {
        ZStack {
            Circle()
                .fill(recordColor)
                .frame(width: size, height: size)
                .shadow(color: .black.opacity(0.5), radius: 15, x: 0, y: 10)
            
            Circle()
                .fill(AngularGradient(gradient: Gradient(colors: [.black.opacity(0.8), .white.opacity(0.1), .black.opacity(0.8), .white.opacity(0.1), .black.opacity(0.8)]), center: .center))
                .frame(width: size * 0.96, height: size * 0.96)
            
            ForEach(0..<5) { i in
                Circle()
                    .stroke(Color.white.opacity(0.05), lineWidth: 1)
                    .frame(width: size * (0.6 + CGFloat(i) * 0.08))
            }
            
            if let artwork = artwork {
                ArtworkImage(artwork, width: size * 0.45)
                    .clipShape(Circle())
                    .frame(width: size * 0.45, height: size * 0.45)
                    .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
            } else {
                Circle().fill(Color.gray).frame(width: size * 0.45, height: size * 0.45)
            }
            
            Circle()
                .fill(Color.black)
                .frame(width: size * 0.05, height: size * 0.05)
                .overlay(Circle().stroke(Color.gray.opacity(0.5), lineWidth: 2))
        }
        .rotationEffect(rotationAngle)
    }
}

