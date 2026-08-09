import SwiftUI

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

