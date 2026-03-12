import SwiftUI

// MARK: - Menu Bar View

struct MenuBarView: View {
    @State private var viewModel: StatusViewModel

    init(coordinator: AppCoordinator) {
        _viewModel = State(initialValue: StatusViewModel(coordinator: coordinator))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header: Status indicator + state text
            headerSection

            Divider()

            // Recording duration (when recording)
            if viewModel.isRecording {
                recordingSection
            }

            // Processing indicator
            if viewModel.isProcessing {
                processingSection
            }

            // Last result
            if let result = viewModel.truncatedResult {
                resultSection(result)
            }

            // Error message
            if let error = viewModel.errorMessage {
                errorSection(error)
            }

            Divider()

            // Language toggle
            languageSection

            Divider()

            // Recording control button (fallback when hotkey unavailable)
            if !viewModel.isRecording && !viewModel.isProcessing {
                Button(action: viewModel.toggleRecording) {
                    HStack {
                        Image(systemName: "mic.fill")
                        Text("녹음 시작")
                    }
                }
            }

            // Hotkey hint
            if viewModel.hotkeyAvailable {
                Text("Control + Option + Space")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Text("단축키 등록 실패 - 위 버튼을 사용하세요")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }

            // Quit button
            Button(action: viewModel.quitApp) {
                HStack {
                    Text("종료")
                    Spacer()
                    Text("Cmd+Q")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .keyboardShortcut("q", modifiers: .command)
        }
        .padding(12)
        .frame(width: 280)
    }

    // MARK: - Sections

    private var headerSection: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(viewModel.statusColor)
                .frame(width: 10, height: 10)
                .overlay {
                    if viewModel.isRecording {
                        Circle()
                            .stroke(viewModel.statusColor.opacity(0.5), lineWidth: 2)
                            .frame(width: 16, height: 16)
                    }
                }

            Text(viewModel.statusText)
                .font(.headline)

            Spacer()

            Text("SST")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var recordingSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "waveform")
                    .foregroundStyle(.red)
                    .symbolEffect(.variableColor.iterative, isActive: true)

                Text(viewModel.formattedDuration)
                    .font(.system(.title2, design: .monospaced))
                    .foregroundStyle(.red)

                Spacer()

                Button("중지") {
                    viewModel.toggleRecording()
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .controlSize(.small)
            }

            // Audio level indicator
            GeometryReader { geometry in
                RoundedRectangle(cornerRadius: 2)
                    .fill(.red.opacity(0.3))
                    .frame(width: geometry.size.width * CGFloat(viewModel.audioLevel), height: 4)
                    .animation(.easeOut(duration: 0.1), value: viewModel.audioLevel)
            }
            .frame(height: 4)
        }
    }

    private var processingSection: some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
            Text("전사 처리 중...")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func resultSection(_ result: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("마지막 결과")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Button("복사") {
                    viewModel.copyLastResult()
                }
                .buttonStyle(.borderless)
                .font(.caption)
            }

            Text(result)
                .font(.callout)
                .lineLimit(3)
                .textSelection(.enabled)
        }
        .padding(8)
        .background(.quaternary.opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private func errorSection(_ error: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .font(.caption)

                Text(error)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .lineLimit(2)
            }

            HStack(spacing: 8) {
                Button("다시 시도") {
                    viewModel.toggleRecording()
                }
                .font(.caption)
                .buttonStyle(.borderless)

                Button("닫기") {
                    viewModel.dismissError()
                }
                .font(.caption)
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)

                if error.contains("마이크") || error.contains("권한") {
                    Button("시스템 설정") {
                        viewModel.openSystemPreferences()
                    }
                    .font(.caption)
                    .buttonStyle(.borderless)
                }
            }
        }
        .padding(8)
        .background(.orange.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private var languageSection: some View {
        HStack {
            Text("언어")
                .font(.subheadline)

            Spacer()

            Button(action: viewModel.toggleLanguage) {
                HStack(spacing: 4) {
                    Text(viewModel.selectedLanguage.displayName)
                        .font(.subheadline)
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.caption2)
                }
            }
            .buttonStyle(.borderless)
        }
    }
}
