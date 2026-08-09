import SwiftUI
import MusicKit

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


