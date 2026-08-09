import SwiftUI
import MusicKit
import Combine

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

