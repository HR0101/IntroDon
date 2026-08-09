import SwiftUI
import MusicKit

struct ContentView: View {
    @StateObject private var viewModel = IntroQuizViewModel()
    @State private var rotationAngle: Angle = .degrees(0)
    @FocusState private var isTextFieldFocused: Bool
    
    var body: some View {
        ZStack {
            // 背景切り替え
            Group {
                if viewModel.gameState == .playing, let artwork = viewModel.correctSong?.artwork {
                    BlurryArtworkBackground(artwork: artwork)
                        .transition(.opacity.animation(.easeInOut(duration: 0.5)))
                } else {
                    AnimatedGradientBackground()
                        .transition(.opacity.animation(.easeInOut(duration: 0.5)))
                }
            }
            
            if isHomeState {
                FallingArtworksView(
                    albums: viewModel.backgroundAlbums,
                    onTapAlbum: { album in
                        viewModel.playBackgroundMusic(for: album)
                    }
                )
                .transition(.opacity)
            }
            
            VStack(spacing: 0) {
                headerView
                    .padding(.horizontal, 40)
                    .padding(.top, 20)
                    .padding(.bottom, 20)
                
                mainContentArea
                    .frame(maxWidth: 1000)
                
                if isHomeState {
                    homeFooter
                }
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $viewModel.settingsSheetIsPresented) {
            SettingsView(viewModel: viewModel)
                .preferredColorScheme(.dark)
        }
        .onAppear {
            if viewModel.availableAlbums.isEmpty && viewModel.availablePlaylists.isEmpty {
                Task { await viewModel.requestMusicAuthorization() }
            }
        }
    }
    
    private var isHomeState: Bool {
        viewModel.gameState == .idle || viewModel.gameState == .permissionDenied || viewModel.gameState == .noSongs
    }
    
    private var headerView: some View {
        HStack(alignment: .top) {
            if viewModel.isMultiplayer {
                VStack(alignment: .leading) {
                    Text("PLAYER 2")
                        .font(.caption)
                        .fontWeight(.black)
                        .foregroundStyle(.red.mix(with: .white, by: 0.3))
                        .rotationEffect(.degrees(180))
                    Text("\(viewModel.score2)")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .rotationEffect(.degrees(180))
                }
                
                Spacer()
                
                VStack {
                    Image(systemName: "bolt.fill")
                        .font(.title)
                        .foregroundStyle(.yellow)
                        .shadow(color: .yellow, radius: 5)
                }
                .padding(.top, 10)
                
                Spacer()
                
                VStack(alignment: .trailing) {
                    Text("PLAYER 1")
                        .font(.caption)
                        .fontWeight(.black)
                        .foregroundStyle(.cyan.mix(with: .white, by: 0.3))
                    Text("\(viewModel.score)")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
            } else {
                // シングルプレイ
                VStack(alignment: .leading) {
                    if viewModel.gameState == .idle || viewModel.gameState == .noSongs {
                        Text("INTRO QUIZ")
                            .font(.caption)
                            .fontWeight(.black)
                            .foregroundStyle(.secondary)
                            .tracking(2)
                    } else {
                        Text("QUESTION \(viewModel.currentQuestionNumber) / \(viewModel.questionLimit)")
                            .font(.caption)
                            .fontWeight(.black)
                            .foregroundStyle(.secondary)
                            .tracking(1)
                    }
                    
                    Text("IntroDon!")
                        .font(.system(.title, design: .rounded))
                        .fontWeight(.heavy)
                        .foregroundStyle(
                            LinearGradient(colors: [.cyan, .blue], startPoint: .leading, endPoint: .trailing)
                        )
                }
                
                Spacer()
                
                VStack(alignment: .trailing) {
                    Text("SCORE")
                        .font(.caption)
                        .fontWeight(.black)
                        .foregroundStyle(.secondary)
                    Text("\(viewModel.score)")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
            }
        }
    }
    
    @ViewBuilder
    private var mainContentArea: some View {
        if isHomeState {
            homeView
        } else {
            quizView
        }
    }
    
    private var homeView: some View {
        VStack(spacing: 20) {
            Spacer()
            
            if viewModel.gameState == .permissionDenied {
                StatusMessageView(icon: "lock.shield.fill", title: "アクセス許可が必要", message: "設定アプリでメディアライブラリへの\nアクセスを許可してください", color: .red)
            } else if viewModel.gameState == .noSongs {
                StatusMessageView(icon: "music.note.list", title: "曲が見つかりません", message: "ライブラリに4曲以上のアルバムか\nプレイリストを追加してください", color: .orange)
            } else {
                // 選択パネル (コンパクト)
                GlassCard {
                    VStack(alignment: .leading, spacing: 6) {
                        
                        Picker("Mode", selection: $viewModel.searchMode) {
                            ForEach(SearchMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .scaleEffect(0.9)
                        
                        switch viewModel.searchMode {
                        case .artist:
                            HStack {
                                Image(systemName: "person.fill")
                                    .font(.caption)
                                Picker("Artist", selection: $viewModel.selectedArtistName) {
                                    ForEach(viewModel.availableArtists, id: \.self) { artist in
                                        Text(artist).tag(artist)
                                    }
                                }
                                .tint(.white)
                                .labelsHidden()
                                .scaleEffect(0.9)
                            }
                            .padding(.vertical, 0)
                            .onChange(of: viewModel.selectedArtistName) { _, newArtist in
                                viewModel.updateAlbums(for: newArtist)
                            }
                            
                            if viewModel.albumsForSelectedArtist.isEmpty {
                                Text("アルバムなし").font(.caption).foregroundStyle(.secondary)
                                    .padding(4)
                            } else {
                                AlbumSelectionList(albums: viewModel.albumsForSelectedArtist, selectedID: $viewModel.selectedAlbumID)
                            }
                            
                        case .playlist:
                            if viewModel.availablePlaylists.isEmpty {
                                Text("リストなし").font(.caption).foregroundStyle(.secondary)
                                    .padding(4)
                            } else {
                                HStack {
                                    Image(systemName: "music.note.list")
                                        .font(.caption)
                                    Picker("Playlist", selection: $viewModel.selectedPlaylistID) {
                                        ForEach(viewModel.availablePlaylists, id: \.id) { playlist in
                                            Text(playlist.name).tag(playlist.id as Playlist.ID?)
                                        }
                                    }
                                    .tint(.white)
                                    .labelsHidden()
                                    .scaleEffect(0.9)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }
                .frame(maxWidth: 300)
                .padding(.horizontal)
            }
            
            Spacer()
        }
    }
    
    private var homeFooter: some View {
        VStack(spacing: 15) {
            Button(action: {
                Task { await viewModel.startQuiz() }
            }) {
                Text("GAME START")
            }
            .buttonStyle(NeonButtonStyle(color: .cyan))
            .frame(maxWidth: 400)
            .disabled(viewModel.gameState != .idle)
            .opacity(viewModel.gameState != .idle ? 0.5 : 1)
            
            Button(action: {
                viewModel.settingsSheetIsPresented = true
            }) {
                HStack {
                    Image(systemName: "gearshape.fill")
                    Text("設定 / Settings")
                }
                .font(.caption)
                .foregroundStyle(.white.opacity(0.7))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 40)
        .padding(.bottom, 30)
        .padding(.top, 10)
    }
    
    @ViewBuilder
    private var quizView: some View {
        switch viewModel.gameState {
        case .loading:
            VStack {
                Spacer()
                ProgressView()
                    .scaleEffect(1.5)
                    .tint(.cyan)
                Text("LOADING...")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .padding(.top)
                Spacer()
            }
            
        case .ready:
            VStack {
                Spacer()
                if viewModel.autoPlayEnabled {
                    Text("NEXT SONG COMING UP...")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    ProgressView().padding()
                } else {
                    GlassCard {
                        VStack(spacing: 30) {
                            Text("READY?")
                                .font(.system(size: 60, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                            
                            if let song = viewModel.correctSong {
                                Text("TARGET: \(song.artistName)")
                                    .font(.title3)
                                    .foregroundStyle(.cyan)
                            }
                            
                            Button(action: { viewModel.playIntro() }) {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 50))
                                    .padding()
                            }
                            .buttonStyle(NeonButtonStyle(color: .blue, isSmall: true))
                        }
                        .padding(40)
                    }
                }
                Spacer()
            }
            
        case .playing:
            PlayingView(
                viewModel: viewModel,
                onStop: { player in
                    viewModel.stopIntroAndShowChoices(for: player)
                }
            )
            
        case .answering:
            AnsweringView(
                viewModel: viewModel,
                isTextFieldFocused: _isTextFieldFocused
            )
            
        case .result(let isCorrect):
            ResultView(
                viewModel: viewModel,
                isCorrect: isCorrect
            )
            
        case .gameOver:
            GameOverView(viewModel: viewModel)
            
        default:
            EmptyView()
        }
    }
}

// MARK: - サブコンポーネント


#Preview {
    ContentView()
}
