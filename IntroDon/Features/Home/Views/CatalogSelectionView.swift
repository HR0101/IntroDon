import MusicKit
import SwiftUI

struct CatalogSelectionView: View {
    @ObservedObject var viewModel: IntroQuizViewModel
    @FocusState private var isSearchFieldFocused: Bool

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                header
                modePicker
                searchBar
                searchStatus
                resultContent
            }
        }
        .frame(maxWidth: 520)
        .padding(.horizontal)
        .onChange(of: viewModel.searchMode) { _, _ in
            viewModel.searchModeDidChange()
        }
    }

    private var header: some View {
        HStack {
            Label("Apple Musicから出題", systemImage: "apple.logo")
                .font(.headline)
                .foregroundStyle(.cyan)

            Spacer()

            Text("プレビュー音源・曲名は外部表示しません")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }

    private var modePicker: some View {
        Picker("検索対象", selection: $viewModel.searchMode) {
            ForEach(SearchMode.allCases) { mode in
                Text(mode.rawValue).tag(mode)
            }
        }
        .pickerStyle(.segmented)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)

            TextField(searchPlaceholder, text: $viewModel.catalogSearchText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($isSearchFieldFocused)
                .submitLabel(.search)
                .onSubmit(performSearch)

            if !viewModel.catalogSearchText.isEmpty {
                Button {
                    viewModel.catalogSearchText = ""
                    isSearchFieldFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            Button(action: performSearch) {
                Image(systemName: "arrow.right.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.cyan)
            }
            .buttonStyle(.plain)
            .disabled(
                viewModel.catalogSearchText
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .isEmpty || viewModel.isSearchingCatalog
            )
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private var searchStatus: some View {
        if viewModel.isSearchingCatalog {
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text("検索中...")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } else if let message = viewModel.catalogErrorMessage {
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(.orange)
        }
    }

    @ViewBuilder
    private var resultContent: some View {
        switch viewModel.searchMode {
        case .artist:
            if !viewModel.artistResults.isEmpty {
                Text("アーティスト")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ArtistSelectionList(
                    artists: viewModel.artistResults,
                    selectedID: viewModel.selectedArtistID
                ) { artist in
                    viewModel.selectArtist(artist)
                }
            }

        case .album:
            if !viewModel.albumResults.isEmpty {
                Text("出題するアルバム")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                AlbumSelectionList(
                    albums: viewModel.albumResults,
                    selectedID: $viewModel.selectedAlbumID
                )
            }
        }
    }

    private var searchPlaceholder: String {
        switch viewModel.searchMode {
        case .artist:
            return "アーティスト名を検索"
        case .album:
            return "アルバム名を検索"
        }
    }

    private func performSearch() {
        isSearchFieldFocused = false
        Task { await viewModel.searchCatalog() }
    }
}

private struct ArtistSelectionList: View {
    let artists: [Artist]
    let selectedID: Artist.ID?
    let onSelect: (Artist) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 12) {
                ForEach(artists, id: \.id) { artist in
                    Button {
                        onSelect(artist)
                    } label: {
                        VStack(spacing: 6) {
                            Group {
                                if let artwork = artist.artwork {
                                    ArtworkImage(artwork, width: 64, height: 64)
                                } else {
                                    Image(systemName: "person.crop.circle.fill")
                                        .resizable()
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .frame(width: 64, height: 64)
                            .clipShape(Circle())
                            .overlay {
                                Circle()
                                    .stroke(
                                        selectedID == artist.id ? Color.cyan : Color.clear,
                                        lineWidth: 3
                                    )
                            }

                            Text(artist.name)
                                .font(.caption2)
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .frame(width: 82)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(height: 94)
    }
}
