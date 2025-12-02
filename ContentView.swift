//
//  ContentView.swift
//  IntroDon
//
//  Created      by hara ryuto   on 2025/11/18.
//
import SwiftUI
import MusicKit
import Combine

// MARK: - デザインコンポーネント

struct AnimatedGradientBackground: View {
    @State private var start = UnitPoint(x: 0, y: -2)
    @State private var end = UnitPoint(x: 4, y: 0)
    
    let timer = Timer.publish(every: 1, on: .main, in: .default).autoconnect()
    let colors: [Color] = [
        Color(red: 0.1, green: 0.05, blue: 0.2),
        Color(red: 0.2, green: 0.1, blue: 0.4),
        Color(red: 0.05, green: 0.2, blue: 0.4),
        Color(red: 0.4, green: 0.0, blue: 0.2)
    ]
    
    var body: some View {
        LinearGradient(gradient: Gradient(colors: colors), startPoint: start, endPoint: end)
            .ignoresSafeArea()
            .onReceive(timer) { _ in
                withAnimation(.easeInOut(duration: 6).repeatForever(autoreverses: true)) {
                    self.start = UnitPoint(x: 4, y: 0)
                    self.end = UnitPoint(x: 0, y: 2)
                }
            }
            .overlay(Color.black.opacity(0.3))
    }
}

struct BlurryArtworkBackground: View {
    let artwork: Artwork
    
    var body: some View {
        GeometryReader { proxy in
            ArtworkImage(artwork, width: proxy.size.width, height: proxy.size.height)
                .overlay(Color.black.opacity(0.4))
                .blur(radius: 60)
                .scaleEffect(1.2)
        }
        .ignoresSafeArea()
    }
}

struct FallingItem: Identifiable {
    let id = UUID()
    let album: Album
    let x: CGFloat
    let size: CGFloat
    let duration: Double
    let delay: Double
    let opacity: Double
}

struct FallingArtworksView: View {
    let albums: [Album]
    let onTapAlbum: (Album) -> Void
    @State private var items: [FallingItem] = []
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(items) { item in
                    FallingArtworkCell(item: item, containerHeight: geometry.size.height, onTap: onTapAlbum)
                }
            }
            .onChange(of: albums) { _, newAlbums in
                createItems(in: geometry.size, from: newAlbums)
            }
            .onAppear {
                if items.isEmpty && !albums.isEmpty {
                    createItems(in: geometry.size, from: albums)
                }
            }
        }
        .ignoresSafeArea()
    }
    
    private func createItems(in size: CGSize, from albums: [Album]) {
        guard !albums.isEmpty else { return }
        
        let count = min(albums.count, 20)
        let shuffled = albums.shuffled()
        
        var newItems: [FallingItem] = []
        for i in 0..<count {
            let item = FallingItem(
                album: shuffled[i],
                x: CGFloat.random(in: 0...size.width),
                size: CGFloat.random(in: 40...80),
                duration: Double.random(in: 10...20),
                delay: Double.random(in: 0...10),
                opacity: Double.random(in: 0.2...0.6)
            )
            newItems.append(item)
        }
        self.items = newItems
    }
}

struct FallingArtworkCell: View {
    let item: FallingItem
    let containerHeight: CGFloat
    let onTap: (Album) -> Void
    @State private var yPosition: CGFloat = -100
    
    var body: some View {
        Group {
            if let artwork = item.album.artwork {
                ArtworkImage(artwork, width: item.size)
            } else {
                Color.gray.frame(width: item.size, height: item.size)
            }
        }
        .cornerRadius(8)
        .opacity(item.opacity)
        .position(x: item.x, y: yPosition)
        .onAppear {
            yPosition = -item.size
            withAnimation(
                .linear(duration: item.duration)
                .repeatForever(autoreverses: false)
                .delay(item.delay)
            ) {
                yPosition = containerHeight + item.size
            }
        }
        .onTapGesture {
            onTap(item.album)
        }
    }
}

struct GlassCard<Content: View>: View {
    let content: Content
    
    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }
    
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 25)
                .fill(.ultraThinMaterial)
                .opacity(0.7)
            
            RoundedRectangle(cornerRadius: 25)
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.5), .white.opacity(0.1)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            
            content
                .padding(12)
        }
    }
}

struct NeonButtonStyle: ButtonStyle {
    var color: Color = .cyan
    var isSmall: Bool = false
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: isSmall ? 16 : 20, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .padding(.vertical, isSmall ? 10 : 16)
            .padding(.horizontal, isSmall ? 20 : 30)
            .frame(maxWidth: isSmall ? nil : .infinity)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 15)
                        .fill(color.opacity(0.8))
                    
                    RoundedRectangle(cornerRadius: 15)
                        .fill(color)
                        .blur(radius: configuration.isPressed ? 0 : 10)
                        .opacity(configuration.isPressed ? 0.5 : 0.6)
                }
            )
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.spring(response: 0.3), value: configuration.isPressed)
    }
}

// MARK: - メインビュー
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
                                viewModel.updateÁlbums(for: newArtist)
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

struct StatusMessageView: View {
    let icon: String
    let title: String
    let message: String
    let color: Color
    
    var body: some View {
        GlassCard {
            VStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 50))
                    .foregroundStyle(color)
                Text(title)
                    .font(.title3)
                    .bold()
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
        .padding()
    }
}

struct AlbumSelectionList: View {
    let albums: [Album]
    @Binding var selectedID: Album.ID?
    
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(albums, id: \.id) { album in
                    Button(action: { selectedID = album.id }) {
                        HStack {
                            if let artwork = album.artwork {
                                ArtworkImage(artwork, width: 40)
                                    .cornerRadius(6)
                            } else {
                                Color.gray.opacity(0.3)
                                    .frame(width: 40, height: 40)
                                    .cornerRadius(6)
                            }
                            
                            VStack(alignment: .leading) {
                                Text(album.title)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text(album.artistName)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            
                            if selectedID == album.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.cyan)
                                    .font(.caption)
                            }
                        }
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(selectedID == album.id ? Color.cyan.opacity(0.2) : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(height: 110)
    }
}

struct PlayingView: View {
    @ObservedObject var viewModel: IntroQuizViewModel
    @State private var rotationAngle: Angle = .degrees(0)
    @State private var recordColor: Color = .black
    
    var onStop: (ActivePlayer) -> Void
    
    private var vinylSize: CGFloat {
        // iOS: 画面幅に合わせて調整
        UIScreen.main.bounds.width * (viewModel.isMultiplayer ? 0.5 : 0.7)
    }
    private var labelSize: CGFloat {
        vinylSize * 0.45
    }
    
    var body: some View {
        GeometryReader { geo in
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

struct AnsweringView: View {
    @ObservedObject var viewModel: IntroQuizViewModel
    @FocusState var isTextFieldFocused: Bool
    
    var body: some View {
        VStack(spacing: 12) {
            if viewModel.isMultiplayer {
                Text(viewModel.answeringPlayer == .player1 ? "PLAYER 1" : "PLAYER 2")
                    .font(.title).fontWeight(.black).foregroundStyle(viewModel.answeringPlayer == .player1 ? .cyan : .red)
                    .padding(.bottom, 5)
            }
            
            Text("この曲は？").font(.headline).padding(.bottom, 10)
            
            switch viewModel.difficulty {
            case .easy:
                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(viewModel.choices, id: \.id) { song in
                            Button(action: { viewModel.selectAnswer(song) }) {
                                HStack {
                                    Image(systemName: "music.note").foregroundStyle(.cyan)
                                    VStack(alignment: .leading) {
                                        Text(song.title).lineLimit(1).foregroundStyle(.primary)
                                        Text(song.artistName).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                }
                                .padding().background(Color.white.opacity(0.1)).cornerRadius(15)
                            }
                        }
                    }
                    .padding()
                }
            case .hard:
                Text("曲名を入力してください").font(.subheadline).foregroundStyle(.secondary)
                HStack {
                    TextField("曲名を入力...", text: $viewModel.currentInput)
                        .textFieldStyle(.roundedBorder)
                        .focused($isTextFieldFocused)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .onChange(of: viewModel.currentInput) { _, _ in viewModel.updateSuggestions() }
                    
                    if !viewModel.currentInput.isEmpty {
                        Button(action: { viewModel.currentInput = ""; isTextFieldFocused = true }) {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.horizontal)
                
                if !viewModel.suggestions.isEmpty {
                    List(viewModel.suggestions, id: \.id) { suggestion in
                        Button(action: { isTextFieldFocused = false; viewModel.selectAnswer(suggestion) }) {
                            VStack(alignment: .leading) {
                                Text(suggestion.title).foregroundStyle(.primary)
                                Text(suggestion.artistName).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .listStyle(.plain).frame(maxHeight: 200).background(Material.ultraThin).cornerRadius(10).padding(.horizontal)
                }
            }
            
            Button(action: { viewModel.skipQuestion() }) {
                Text("スキップ").font(.subheadline).foregroundStyle(.white.opacity(0.7)).padding().frame(maxWidth: .infinity).background(Color.white.opacity(0.1)).cornerRadius(10)
            }
            .padding(.top, 10).padding(.horizontal)
            
            Spacer()
        }
        .padding(.horizontal)
        .onAppear { if viewModel.difficulty == .hard { isTextFieldFocused = true } }
    }
}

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
struct SettingsView: View {
    @ObservedObject var viewModel: IntroQuizViewModel
    @Environment(\.dismiss) var dismiss

    var body: some View {
        ZStack {
            AnimatedGradientBackground()
            
            VStack(spacing: 0) {
                HStack {
                    Text("SETTINGS")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                    Spacer()
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    .buttonStyle(.plain)
                }
                .padding(20)
                .background(.ultraThinMaterial)
                
                ScrollView {
                    VStack(spacing: 30) {
                        GlassCard {
                            VStack(alignment: .leading, spacing: 25) {
                                Text("GAME SETTINGS")
                                    .font(.headline)
                                    .bold()
                                    .foregroundStyle(.cyan)
                                
                                ToggleRow(icon: "person.2.fill", title: "対戦モード (2人)", isOn: $viewModel.isMultiplayer, tint: .red)
                                
                                Divider().background(Color.white.opacity(0.2))
                                
                                VStack(alignment: .leading, spacing: 10) {
                                    LabelRow(icon: "graduationcap.fill", title: "難易度")
                                    Picker("難易度", selection: $viewModel.difficulty) {
                                        ForEach(Difficulty.allCases) { diff in
                                            Text(diff.rawValue).tag(diff)
                                        }
                                    }
                                    .pickerStyle(.segmented)
                                }
                                
                                VStack(alignment: .leading, spacing: 10) {
                                    LabelRow(icon: "number", title: "出題数")
                                    Picker("出題数", selection: $viewModel.questionLimit) {
                                        ForEach(viewModel.questionLimitOptions, id: \.self) { count in
                                            Text("\(count)問").tag(count)
                                        }
                                    }
                                    .pickerStyle(.segmented)
                                }
                                
                                VStack(alignment: .leading, spacing: 10) {
                                    LabelRow(icon: "list.number", title: "選択肢の数 (Easyのみ)")
                                    Picker("選択肢の数", selection: $viewModel.choiceCount) {
                                        ForEach(viewModel.choiceCountOptions, id: \.self) { count in
                                            Text("\(count)択").tag(count)
                                        }
                                    }
                                    .pickerStyle(.segmented)
                                    .disabled(viewModel.difficulty == .hard)
                                    .opacity(viewModel.difficulty == .hard ? 0.5 : 1)
                                }
                                
                                Divider().background(Color.white.opacity(0.2))
                                
                                VStack(alignment: .leading, spacing: 10) {
                                    LabelRow(icon: "stopwatch.fill", title: "停止モード")
                                    Picker("停止モード", selection: $viewModel.playMode) {
                                        ForEach(PlayMode.allCases) { mode in
                                            Text(mode.rawValue).tag(mode)
                                        }
                                    }
                                    .pickerStyle(.segmented)
                                }
                                
                                ToggleRow(icon: "infinity", title: "自動再生", isOn: $viewModel.autoPlayEnabled, tint: .blue)
                            }
                        }
                        
                        GlassCard {
                            VStack(alignment: .leading, spacing: 20) {
                                Text("DISPLAY")
                                    .font(.headline)
                                    .bold()
                                    .foregroundStyle(.cyan)
                                
                                ToggleRow(icon: "record.circle", title: "ジャケット回転アニメーション", isOn: $viewModel.showRotatingArtwork, tint: .purple)
                            }
                        }
                    }
                    .padding(30)
                }
            }
        }
    }
    
    struct ToggleRow: View {
        let icon: String
        let title: String
        @Binding var isOn: Bool
        let tint: Color
        
        var body: some View {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(.white)
                    .font(.title2)
                    .frame(width: 30)
                Text(title)
                    .font(.body)
                    .foregroundStyle(.white)
                Spacer()
                Toggle("", isOn: $isOn)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(tint)
            }
        }
    }
    
    struct LabelRow: View {
        let icon: String
        let title: String
        
        var body: some View {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(.white)
                    .font(.title2)
                    .frame(width: 30)
                Text(title)
                    .font(.body)
                    .foregroundStyle(.white)
            }
        }
    }
}
// --- 🔺 修正ここまで 🔺 ---

#Preview {
    ContentView()
}
