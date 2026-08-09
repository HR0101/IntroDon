import SwiftUI
import MusicKit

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


