import SwiftUI

// MARK: - Menu Bar View

struct MenuBarView: View {
    @State private var viewModel: StatusViewModel

    init(coordinator: AppCoordinator) {
        _viewModel = State(initialValue: StatusViewModel(coordinator: coordinator))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 상태 헤더
            headerSection

            Divider()

            // 녹음 중
            if viewModel.isRecording {
                recordingSection
            }

            // 전사 중
            if viewModel.isTranscribing {
                transcribingSection
            }

            // 성공 피드백
            if viewModel.isSuccess {
                successSection
            }

            // 마지막 결과
            if let result = viewModel.truncatedResult {
                resultSection(result)
            }

            // 에러 메시지
            if let error = viewModel.errorMessage {
                errorSection(error)
            }

            Divider()

            // 모델 없음 경고
            if viewModel.modelMissing {
                modelMissingSection
            }

            // 모델 정보
            modelInfoSection

            Divider()

            // 언어 선택
            languageSection

            Divider()

            // 녹음 버튼
            if !viewModel.isRecording && !viewModel.isTranscribing {
                Button(action: viewModel.toggleRecording) {
                    HStack {
                        Image(systemName: "mic.fill")
                        Text("녹음 시작")
                    }
                }
            }

            // 단축키 표시
            if viewModel.hotkeyAvailable {
                Text("Command + Option + S")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Text("단축키 등록 실패 - 위 버튼을 사용하세요")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }

            // 종료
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

    // MARK: - 상태 헤더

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

    // MARK: - 녹음 중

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

            GeometryReader { geometry in
                RoundedRectangle(cornerRadius: 2)
                    .fill(.red.opacity(0.3))
                    .frame(width: geometry.size.width * CGFloat(viewModel.audioLevel), height: 4)
                    .animation(.easeOut(duration: 0.1), value: viewModel.audioLevel)
            }
            .frame(height: 4)
        }
    }

    // MARK: - 전사 중

    private var transcribingSection: some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
            Text("전사 중...")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - 성공 피드백

    private var successSection: some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .font(.caption)
            Text("클립보드에 복사됨")
                .font(.caption)
                .foregroundStyle(.green)
        }
    }

    // MARK: - 마지막 결과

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

    // MARK: - 에러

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

    // MARK: - 모델 없음

    private var modelMissingSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.yellow)
                    .font(.caption)
                Text("모델이 없습니다")
                    .font(.caption)
                    .foregroundStyle(.yellow)
            }
            Text("Mock 모드로 동작 중입니다. 모델을 다운로드하거나 직접 선택하세요.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(2)

            HStack(spacing: 8) {
                Button("다운로드 (Base, 141MB)") {
                    viewModel.downloadModel()
                }
                .font(.caption)
                .buttonStyle(.borderless)

                Button("파일 선택...") {
                    viewModel.selectModelFile()
                }
                .font(.caption)
                .buttonStyle(.borderless)
            }
        }
        .padding(8)
        .background(.yellow.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    // MARK: - 모델 정보

    private var modelInfoSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("모델")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if let name = viewModel.currentModelName {
                    Text(name)
                        .font(.caption)
                } else {
                    Text("없음")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }

            if let path = viewModel.currentModelPath {
                Text(path)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            if !viewModel.modelMissing {
                Button("모델 다시 선택...") {
                    viewModel.selectModelFile()
                }
                .font(.caption2)
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - 언어 선택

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
