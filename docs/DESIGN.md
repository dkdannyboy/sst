# SST - macOS 메뉴바 음성-텍스트 변환 앱 설계 문서

> 버전: 2.1.0
> 작성일: 2026-03-12
> 상태: 확정(Finalized) — Phase 0.5

---

## 목차

1. [PRD (제품 요구사항 문서)](#1-prd-제품-요구사항-문서)
2. [엔진 비교 분석](#2-엔진-비교-분석)
3. [폴더 구조](#3-폴더-구조)
4. [핵심 클래스 설계](#4-핵심-클래스-설계)
5. [AppState 상태 머신](#5-appstate-상태-머신)
6. [OutputHandler 계층](#6-outputhandler-계층)
7. [권한 흐름](#7-권한-흐름)
8. [비기능 요구사항](#8-비기능-요구사항)
9. [개발 순서](#9-개발-순서)
10. [리스크 목록](#10-리스크-목록)
11. [Phase 0.5 체크리스트](#11-phase-05-체크리스트)

---

## 1. PRD (제품 요구사항 문서)

### 1.1 제품 개요

**제품명**: SST (Speech-to-Text)

**MVP 한 줄 정의**: 글로벌 단축키로 3~20초 짧은 음성을 받아 현재 커서 위치에 빠르게 텍스트를 입력하는 macOS 메뉴바 앱

**핵심 가치**:
- **로컬 처리**: 인터넷 없이 동작, 개인정보 보호
- **즉시 사용**: 메뉴바 상주, 단축키로 즉시 녹음 시작/종료
- **자연스러운 입력**: 텍스트 에디터, 채팅, 검색창 등 어디서나 음성으로 타이핑 대체

**타겟 사용자**:
- 장시간 타이핑으로 인한 손목 피로를 줄이고 싶은 개발자/작가
- 빠른 메모와 아이디어 캡처가 필요한 지식 노동자
- 한국어/영어를 혼용하는 macOS 사용자

**경쟁 제품 참고**: Mallo (mallo.so), Whisper Transcription, macOS 기본 받아쓰기

**MVP 명시적 제외 사항**:
- 긴 회의 녹음 변환 (1분 이상 연속 발화)
- 화자 분리 (speaker diarization)
- 녹음 이력/데이터베이스
- 복잡한 편집 UI

### 1.2 성공 지표

| 지표 | 목표값 | 측정 방법 |
|------|--------|-----------|
| 녹음 시작 지연 | < 200ms | 단축키 입력 ~ 녹음 시작 시간 |
| 변환 지연 | < 2초 (10초 발화 기준) | 녹음 종료 ~ 텍스트 출력 시간 |
| 한국어 인식률 | > 90% (일반 대화) | whisper.cpp base 모델 기준 |
| 영어 인식률 | > 95% (일반 대화) | whisper.cpp base 모델 기준 |
| 유휴 메모리 사용량 | < 50MB | Activity Monitor 기준 |
| 녹음+변환 메모리 | < 500MB (모델 로드 포함) | Activity Monitor 기준 |
| 앱 크기 (모델 제외) | < 10MB | 빌드 결과물 기준 |
| 앱 크기 (base 모델 포함) | ~150MB | whisper base 모델 포함 |

### 1.3 기능 목록 및 우선순위

#### P0 (MVP 필수)

| ID | 기능 | 설명 |
|----|------|------|
| F-001 | 메뉴바 상주 | NSStatusItem으로 메뉴바 아이콘 표시, 좌클릭으로 팝오버/메뉴 표시 |
| F-002 | 글로벌 단축키 | 시스템 전역 단축키로 녹음 시작/종료 토글 (기본: Cmd+Shift+Space) |
| F-003 | 오디오 녹음 | AVAudioEngine으로 마이크 입력 캡처 |
| F-004 | STT 엔진 추상화 | TranscriptionEngine protocol로 엔진 교체 가능한 구조 |
| F-005 | whisper.cpp 엔진 | whisper.cpp 기반 로컬 STT (MVP 기본 엔진) |
| F-006 | 결과 미리보기 | 변환된 텍스트를 플로팅 윈도우로 표시 |
| F-007 | 클립보드 복사 | 변환 결과를 NSPasteboard에 자동 복사 (copy-only) |
| F-008 | 마이크 권한 안내 | 마이크 권한 요청 및 미허용 시 안내 UI |
| F-009 | 한/영 언어 토글 | 인식 언어를 한국어/영어 간 전환 |
| F-010 | 모델 다운로드/관리 | whisper.cpp 모델 다운로드, 저장, 로딩 관리 |

#### P1 (MVP 이후 우선)

| ID | 기능 | 설명 |
|----|------|------|
| F-011 | Auto-paste | 변환 후 자동으로 Cmd+V 시뮬레이션하여 현재 커서 위치에 붙여넣기 |
| F-012 | Simulated typing | CGEvent를 이용한 문자 단위 키보드 시뮬레이션 입력 |
| F-013 | Accessibility 권한 안내 | 접근성 권한 요청 및 미허용 시 안내 UI (F-011, F-012 전제조건) |
| F-014 | 출력 모드 선택 | copy-only / auto-paste / simulated-typing 3가지 모드 전환 UI |
| F-015 | 실시간 파형 표시 | 녹음 중 오디오 레벨 시각화 |

#### P2 (향후 확장)

| ID | 기능 | 설명 |
|----|------|------|
| F-020 | Apple Speech 엔진 | SFSpeechRecognizer 기반 대체 엔진 (폴백/비교용) |
| F-021 | Qwen3-ASR 엔진 | Qwen3-ASR 모델 기반 STT 엔진 |
| F-022 | 엔진 전환 UI | 엔진 선택 및 A/B 비교 도구 |
| F-023 | 텍스트 후처리 | 자동 띄어쓰기, 문장부호 교정, 포맷팅 |
| F-024 | 다국어 확장 | 일본어, 중국어 등 추가 언어 지원 |
| F-025 | 런치 시 자동 시작 | Login Items에 등록하여 macOS 부팅 시 자동 실행 |
| F-026 | 설정 화면 | 단축키 커스터마이즈, 엔진 선택, 출력 모드 기본값 등 |

### 1.4 MVP 범위 정의

**포함**: F-001 ~ F-010
**제외**: F-011 이후 (auto-paste, simulated typing, Apple Speech 대체 엔진 등)

**MVP 완료 기준**:
- 메뉴바에 앱 아이콘이 표시된다
- 글로벌 단축키로 녹음을 시작/종료할 수 있다
- 녹음된 음성이 whisper.cpp를 통해 텍스트로 변환된다
- 변환된 텍스트가 플로팅 윈도우에 표시된다
- 변환된 텍스트가 클립보드에 자동 복사된다 (copy-only)
- 한국어/영어 인식 언어를 전환할 수 있다
- 마이크 권한이 없을 때 안내 UI가 표시된다
- whisper.cpp 모델이 자동으로 다운로드/관리된다

---

## 2. 엔진 비교 분석

### 2.1 STT 엔진 비교 테이블

| 기준 | Apple Speech (SFSpeechRecognizer) | whisper.cpp (base 모델) | Qwen3-ASR (0.6B) |
|------|-----------------------------------|------------------------|-------------------|
| **10초 오디오 지연** | ~0.5초 (스트리밍) | ~1초 (배치), ~0.3초 (스트리밍) | ~0.5초 (서버), 로컬 미확인 |
| **한국어 정확도** | 중간 (오프라인 시 하락) | 높음 (다국어 학습) | 매우 높음 (52개 언어) |
| **영어 정확도** | 높음 | 매우 높음 | 매우 높음 |
| **오프라인 지원** | 부분적 (언어별 상이, 불안정) | 완전 오프라인 | 로컬 추론 가능하나 최적화 필요 |
| **한영 혼용 발화** | 미지원 (단일 언어만) | 제한적 (language hint 필요) | 양호 (자동 언어 감지) |
| **통합 난이도** | 낮음 (네이티브 API) | 중간 (SPM/xcframework, C++ 브릿지) | 높음 (Python/ONNX 변환 필요) |
| **메모리 사용량** | ~50MB | ~200MB (base 모델 로드 시) | ~1GB+ (0.6B 모델) |
| **모델 크기** | 0 (시스템 내장) | ~150MB (base), ~500MB (small) | ~1.2GB (0.6B) |
| **스트리밍 지원** | 네이티브 지원 | 지원 (VAD + 청크 처리) | 지원 (TTFT 92ms) |
| **라이선스** | 독점 (Apple 전용) | MIT | Apache 2.0 |
| **1분 제한** | 있음 (기기 내 인식 시) | 없음 | 없음 |

### 2.2 MVP 엔진 결정: whisper.cpp

**whisper.cpp를 MVP 기본 엔진으로 선택하는 이유**:

1. **완전한 오프라인 동작**: Apple Speech와 달리 오프라인 지원이 일관적이고 예측 가능하다
2. **1분 제한 없음**: Apple Speech의 SFSpeechRecognizer는 기기 내 인식 시 약 1분 제한이 있어 MVP 사용성에 직접적 영향
3. **검증된 한국어 지원**: Whisper 모델은 다국어 학습 데이터로 훈련되어 한국어 인식률이 안정적
4. **활발한 커뮤니티**: GitHub 38K+ 스타, SPM 통합 패키지(whisper.spm, SwiftWhisper, WhisperKit) 다수 존재
5. **예측 가능한 지연**: 동일 하드웨어에서 일관된 성능. Apple Speech는 네트워크 상태에 따라 품질 변동
6. **제품 방향 보호**: "Mallo 스타일 로컬 STT 앱" 정체성을 Apple Speech의 제약이 오염하지 않음

**통합 방식: ggml-org/whisper.spm 또는 공식 XCFramework 직결**:
- SwiftWhisper, WhisperKit이 아닌 whisper.cpp 공식 SPM 패키지(`ggml-org/whisper.spm`)를 사용한다
- whisper.spm은 활발히 유지보수 중 (v1.8.3, 2026-01-15), whisper.cpp README에서 공식 권장
- SwiftWhisper 리스크: 내부 whisper.cpp 의존성이 오래되어 최신 모델에서 `whisper_model_load` 크래시 발생
- WhisperKit: CoreML 기반으로 매력적이나 MVP에는 과도, macOS에서 coreaudiod CPU 이슈가 알려져 있음
- XCFramework 사전 빌드 방식은 whisper.spm 통합이 문제될 경우 대안으로 사용

**Apple Speech는 P2에서 대체/폴백 엔진으로 편입**:
- 모델 다운로드 없이 즉시 사용 가능한 경량 폴백
- whisper.cpp 모델 로딩 전 빠른 초기 경험 제공 가능

**Qwen3-ASR는 P2에서 고정밀 엔진으로 검토**:
- 0.6B 모델도 1.2GB+로 MVP에는 과도한 크기
- 로컬 추론 최적화 (ONNX/CoreML 변환)가 아직 성숙하지 않음
- 한영 혼용 발화 자동 감지 등 차별화 기능이 매력적

---

## 3. 폴더 구조

```
SST/
├── SST.xcodeproj/
├── SST/
│   ├── App/
│   │   ├── SSTApp.swift                # @main 진입점, MenuBarExtra 설정
│   │   └── AppCoordinator.swift        # 전체 흐름 조율 (단축키 → 녹음 → 변환 → 출력)
│   ├── Core/
│   │   ├── AppState.swift              # 상태 머신 (idle/recording/transcribing 등)
│   │   ├── AppError.swift              # 앱 에러 타입 정의
│   │   └── Types.swift                 # 공통 타입 (SupportedLanguage 등)
│   ├── Permissions/
│   │   └── PermissionManager.swift     # 마이크 + 접근성 권한 통합 관리
│   ├── Audio/
│   │   └── AudioRecorder.swift         # AVAudioEngine 기반 파일 녹음
│   ├── Hotkey/
│   │   └── HotkeyManager.swift         # Carbon API 글로벌 단축키
│   ├── Transcription/
│   │   ├── TranscriptionEngine.swift   # STT 엔진 protocol 정의
│   │   ├── MockTranscriptionEngine.swift # Phase 1용 더미 엔진
│   │   └── TranscriptionResult.swift   # 변환 결과 모델
│   ├── Output/
│   │   ├── OutputHandler.swift         # OutputHandler protocol + fallback chain
│   │   ├── ClipboardOutputHandler.swift # NSPasteboard 복사 (MVP)
│   │   └── OutputResult.swift          # 출력 결과 모델
│   ├── Model/
│   │   ├── ModelManager.swift          # 모델 다운로드/관리
│   │   └── ModelSpec.swift             # 모델 메타데이터 정의
│   ├── UI/
│   │   ├── MenuBarView.swift           # 메뉴바 팝오버 메인 뷰
│   │   └── StatusViewModel.swift       # UI 상태 바인딩
│   └── Resources/
│       ├── Assets.xcassets/            # 앱 아이콘, 메뉴바 아이콘
│       └── Info.plist                  # 앱 설정 (마이크 사용 설명 등)
├── SSTTests/
└── docs/
    └── DESIGN.md                       # 이 문서
```

### 파일별 책임

| 파일 | 핵심 책임 |
|------|-----------|
| `SSTApp.swift` | 앱 라이프사이클, MenuBarExtra 선언, 의존성 주입 |
| `AppCoordinator.swift` | 전체 흐름 조율 (단축키 → 녹음 → 변환 → 출력) |
| `AppState.swift` | 상태 머신 기반 전역 앱 상태 관리 (idle/recording/transcribing 등) |
| `AppError.swift` | 앱 에러 타입 정의 (EngineError 등) |
| `Types.swift` | 공통 타입 (SupportedLanguage, PermissionState 등) |
| `PermissionManager.swift` | 마이크+접근성 권한 상태 통합 조회, 변경 감지 |
| `AudioRecorder.swift` | AVAudioEngine 기반 파일 녹음 |
| `HotkeyManager.swift` | Carbon RegisterEventHotKey API로 전역 단축키 등록/해제 |
| `TranscriptionEngine.swift` | STT 엔진 추상화 protocol (교체 가능한 인터페이스) |
| `MockTranscriptionEngine.swift` | Phase 1용 더미 변환 엔진 |
| `TranscriptionResult.swift` | 변환 결과 모델 (세그먼트, 지연, 신뢰도 포함) |
| `OutputHandler.swift` | 출력 핸들러 protocol + fallback chain 관리 |
| `ClipboardOutputHandler.swift` | NSPasteboard 복사 (MVP copy-only) |
| `ModelManager.swift` | whisper.cpp 모델 다운로드, 검증, 경로 관리 |
| `ModelSpec.swift` | 모델 메타데이터 (ID, URL, 체크섬, 크기) |
| `MenuBarView.swift` | 메뉴바 팝오버 메인 뷰 |
| `StatusViewModel.swift` | UI 상태 바인딩 (AppState → View) |

---

## 4. 핵심 클래스 설계

### 4.1 TranscriptionEngine Protocol

```swift
/// STT 엔진 추상화 프로토콜
/// 모든 STT 엔진은 이 프로토콜을 준수해야 한다.
/// 엔진 간 A/B 비교가 가능하도록 풍부한 메타데이터를 포함한다.
protocol TranscriptionEngine: AnyObject {

    // MARK: - 필수 속성 (Required Properties)

    /// 엔진의 고유 식별자 (예: "whisper-cpp", "apple-speech", "qwen3-asr")
    var engineID: String { get }

    /// 사용자에게 표시할 엔진 이름 (예: "Whisper", "Apple Speech")
    var displayName: String { get }

    /// 엔진이 지원하는 언어 목록
    var supportedLanguages: [SupportedLanguage] { get }

    /// 오프라인 동작 지원 여부
    var supportsOffline: Bool { get }

    /// 실시간 스트리밍 변환 지원 여부
    var supportsStreaming: Bool { get }

    /// 권장 최대 녹음 시간 (초)
    /// Apple Speech는 60, whisper.cpp는 제한 없음 (예: 300)
    var maxRecommendedDuration: TimeInterval { get }

    // MARK: - 필수 메서드 (Required Methods)

    /// 엔진 워밍업 (모델 로딩, 리소스 할당 등)
    /// - Throws: EngineError 엔진 초기화 실패 시
    func warmup() async throws

    /// 배치 변환: 오디오 버퍼를 받아 한 번에 텍스트로 변환
    /// - Parameters:
    ///   - audioBuffer: 변환할 오디오 데이터
    ///   - languageHint: 인식 대상 언어 힌트
    /// - Returns: 변환 결과
    func transcribe(
        audioBuffer: AVAudioPCMBuffer,
        languageHint: SupportedLanguage?
    ) async throws -> TranscriptionResult

    /// 실시간 스트리밍 변환 시작
    /// - Parameters:
    ///   - audioStream: 오디오 버퍼의 AsyncStream
    ///   - language: 인식 대상 언어
    /// - Returns: 변환 결과의 AsyncStream (중간 결과 포함)
    func startStreaming(
        audioStream: AsyncStream<AVAudioPCMBuffer>,
        language: SupportedLanguage
    ) -> AsyncStream<TranscriptionResult>

    /// 스트리밍 중지 및 최종 결과 반환
    /// - Returns: 최종 변환 결과
    func stopAndFinalize() async throws -> TranscriptionResult

    /// 현재 진행 중인 변환 작업 취소
    func cancelCurrentTask()

    /// 엔진 리소스 해제 (모델 언로드, 메모리 반환)
    func teardown() async
}

/// 지원 언어
enum SupportedLanguage: String, CaseIterable {
    case korean = "ko-KR"
    case english = "en-US"

    var displayName: String {
        switch self {
        case .korean: return "한국어"
        case .english: return "English"
        }
    }
}

/// 변환 결과 (풍부한 메타데이터 포함)
struct TranscriptionResult {
    /// 변환된 텍스트
    let text: String

    /// 감지된 언어 (자동 감지 엔진의 경우)
    let languageDetected: SupportedLanguage?

    /// 변환에 소요된 시간 (밀리초)
    let latencyMs: Int

    /// 신뢰도 (0.0 ~ 1.0)
    let confidence: Float

    /// 구간별 세그먼트 (타이밍 정보 포함)
    let segments: [TranscriptionSegment]

    /// 중간 결과 여부 (스트리밍 시 true)
    let isPartial: Bool

    /// 엔진별 추가 메타데이터
    let engineMetadata: [String: Any]
}

/// 변환 세그먼트 (구간 정보)
struct TranscriptionSegment {
    let text: String
    let startTime: TimeInterval
    let endTime: TimeInterval
    let confidence: Float
}

/// 엔진 에러
enum EngineError: LocalizedError {
    case notAvailable
    case warmupFailed(underlying: Error)
    case recognitionFailed(underlying: Error)
    case languageNotSupported(SupportedLanguage)
    case audioFormatMismatch
    case modelNotFound(String)
    case modelDownloadFailed(underlying: Error)
}
```

### 4.2 주요 클래스 및 관계

```swift
/// 앱 상태 (상태 머신 기반 - 섹션 5 참조)
enum AppStateValue {
    case idle
    case preparingEngine
    case recording
    case transcribing
    case delivering
    case error(AppError)
}

/// 앱 상태 머신
@Observable
final class AppStateMachine {
    private(set) var state: AppStateValue = .idle
    var selectedLanguage: SupportedLanguage = .korean
    var currentResult: TranscriptionResult?
    var permissionStatus: PermissionStatus = .init()

    private let audioRecorder: AudioRecorder
    private let engineManager: EngineManager
    private let outputChain: OutputChain
    private let permissionManager: PermissionManager

    func handleHotkeyPressed() async { ... }
    func handleHotkeyReleased() async { ... }
    func changeLanguage(_ lang: SupportedLanguage) { ... }
    func dismissError() { ... }
}

/// 오디오 녹음 관리
final class AudioRecorder {
    private let engine: AVAudioEngine
    private let formatConverter: AudioFormatConverter

    func startRecording() throws -> AsyncStream<AVAudioPCMBuffer>
    func stopRecording() -> AVAudioPCMBuffer  // 전체 버퍼 반환
    func currentLevel() -> Float  // 0.0 ~ 1.0
}

/// 오디오 포맷 변환
final class AudioFormatConverter {
    /// whisper.cpp 요구: 16kHz, mono, Float32
    func convert(_ buffer: AVAudioPCMBuffer, to format: AVAudioFormat) throws -> AVAudioPCMBuffer
}

/// STT 엔진 관리자 (엔진 생성 및 교체)
final class EngineManager {
    private var currentEngine: TranscriptionEngine
    private let modelManager: ModelManager

    func warmupEngine() async throws
    func selectEngine(_ type: EngineType) async throws
    func transcribe(
        audioBuffer: AVAudioPCMBuffer,
        language: SupportedLanguage
    ) async throws -> TranscriptionResult
    func transcribeStream(
        audioStream: AsyncStream<AVAudioPCMBuffer>,
        language: SupportedLanguage
    ) -> AsyncStream<TranscriptionResult>
    func cancel()
}

/// 모델 관리자
final class ModelManager {
    func downloadModel(_ model: WhisperModel) async throws -> URL
    func isModelAvailable(_ model: WhisperModel) -> Bool
    func modelPath(_ model: WhisperModel) -> URL?
    func deleteModel(_ model: WhisperModel) throws
}

/// 권한 관리자
final class PermissionManager: ObservableObject {
    @Published var microphoneStatus: PermissionState
    @Published var accessibilityStatus: PermissionState

    func requestMicrophone() async -> Bool
    func checkAccessibility() -> Bool
    func openAccessibilitySettings()
}
```

### 4.3 모델 다운로드 매니저

```swift
/// 모델 다운로드 및 관리
final class ModelManager {
    /// Hugging Face에서 모델 다운로드
    func downloadModel(_ spec: ModelSpec) async throws -> URL
    /// 모델 체크섬 검증
    func verifyChecksum(at path: URL, expected: String) -> Bool
    /// 현재 모델 경로 조회 (다운로드 또는 수동 지정)
    func currentModelPath() -> URL?
    /// 수동 모델 경로 지정
    func setManualModelPath(_ path: URL) throws
    /// 사용 가능한 모델 목록
    func availableModels() -> [ModelSpec]
    /// 다운로드된 모델 삭제
    func deleteModel(_ spec: ModelSpec) throws
}

struct ModelSpec {
    let id: String           // 예: "ggml-base"
    let displayName: String  // 예: "Base (141MB)"
    let downloadURL: URL
    let fileSize: Int64
    let checksum: String     // SHA256
    let isRecommended: Bool
}
```

**모델 저장 경로**: `~/Library/Application Support/SST/Models/`

**다운로드 흐름**:
1. 앱 최초 실행 → 모델 없음 감지
2. 모델 선택 화면 표시 (base 모델 추천)
3. 진행률 인디케이터와 함께 다운로드
4. SHA256 체크섬 검증
5. 모델 디렉터리에 저장
6. 실패 시: 최대 3회 재시도, 이후 수동 경로 지정 제안

**설정 지원**:
- 현재 사용 중인 모델 표시
- 다른 모델로 전환
- 수동 파일 선택 (사용자가 직접 모델을 다운로드한 경우)
- 모델 손상 시 재다운로드

### 4.4 클래스 다이어그램 (텍스트 기반)

```
                        ┌─────────────────────┐
                        │      SSTApp          │
                        │  (@main entry)       │
                        └─────────┬───────────┘
                                  │ owns
                                  ▼
                        ┌─────────────────────┐
                        │  AppStateMachine     │
                        │  (state machine)     │
                        └──┬──┬──┬──┬────────┘
                           │  │  │  │
              ┌────────────┘  │  │  └────────────┐
              ▼               │  │               ▼
   ┌──────────────────┐      │  │    ┌──────────────────────┐
   │  AudioRecorder    │      │  │    │  PermissionManager    │
   │                   │      │  │    │                       │
   │ - AVAudioEngine   │      │  │    │ - MicrophonePermission│
   │ - FormatConverter │      │  │    │ - A11yPermission      │
   │ - audioStream     │      │  │    └──────────────────────┘
   └──────────────────┘      │  │
                              │  │
                    ┌─────────┘  └──────────┐
                    ▼                       ▼
         ┌──────────────────┐    ┌──────────────────────┐
         │  EngineManager    │    │  OutputChain          │
         │                   │    │  (fallback chain)     │
         │ - currentEngine   │    │                       │
         │ - ModelManager    │    │ - handlers: [Output   │
         └────────┬──────────┘    │    Handler]           │
                  │               └──────────┬────────────┘
                  │ uses                     │ uses
                  ▼                          ▼
    ┌──────────────────────────┐  ┌──────────────────────────┐
    │ <<protocol>>             │  │ <<protocol>>             │
    │ TranscriptionEngine      │  │ OutputHandler            │
    │                          │  │                          │
    │ + engineID: String       │  │ + deliver(text:)         │
    │ + displayName: String    │  │   -> OutputResult        │
    │ + supportedLanguages     │  └──────────┬───────────────┘
    │ + supportsOffline: Bool  │             │ conforms to
    │ + supportsStreaming      │   ┌─────────┼──────────┐
    │ + maxRecommendedDuration │   ▼         ▼          ▼
    │ + warmup()               │ ┌────────┐┌────────┐┌─────────┐
    │ + transcribe()           │ │Clipboard││AutoPaste││Simulated│
    │ + startStreaming()       │ │Output   ││Output   ││Typing   │
    │ + stopAndFinalize()      │ │Handler  ││Handler  ││Output   │
    │ + cancelCurrentTask()    │ │(MVP)    ││(P1)     ││Handler  │
    │ + teardown()             │ └────────┘└────────┘│(P1)     │
    └──────────┬───────────────┘                     └─────────┘
               │ conforms to
     ┌─────────┼──────────┐
     ▼         ▼          ▼
┌─────────┐ ┌─────────┐ ┌─────────┐
│ Whisper │ │ Apple   │ │ Qwen3   │
│ Engine  │ │ Speech  │ │ ASR     │
│ (MVP)   │ │ Engine  │ │ Engine  │
│         │ │ (P2)    │ │ (P2)    │
└─────────┘ └─────────┘ └─────────┘


    ┌─────────────────────────────────┐
    │         UI Layer                │
    │                                 │
    │  MenuBarView ◄─── AppState     │
    │  FloatingPanelController        │
    │  PermissionGuideView            │
    │  LanguageToggleView             │
    └─────────────────────────────────┘
```

### 4.5 데이터 흐름

```
[사용자 단축키 입력]
        │
        ▼
  GlobalHotkeyManager
        │ 이벤트 발생
        ▼
  AppStateMachine: idle → preparingEngine
        │
        ▼
  EngineManager.warmupEngine()
        │ 성공
        ▼
  AppStateMachine: preparingEngine → recording
        │
        ▼
  AudioRecorder.startRecording()
        │ AsyncStream<AVAudioPCMBuffer>
        │
[사용자 단축키 다시 입력 (녹음 종료)]
        │
        ▼
  AppStateMachine: recording → transcribing
        │
        ▼
  AudioRecorder.stopRecording() → fullBuffer
        │
        ▼
  EngineManager.transcribe(audioBuffer:language:)
        │
        ▼ TranscriptionResult
        │
  AppStateMachine: transcribing → delivering
        │
        ▼
  OutputChain.deliver(text:)
        │
        ├── SimulatedTypingOutputHandler (실패 시)
        │     ↓ fallback
        ├── AutoPasteOutputHandler (실패 시)
        │     ↓ fallback
        └── ClipboardOutputHandler (항상 성공)
        │
        ▼
  AppStateMachine: delivering → idle
```

---

## 5. AppState 상태 머신

### 5.1 상태 정의

| 상태 | 설명 | UI 표시 |
|------|------|---------|
| `idle` | 사용자 입력 대기 | 메뉴바 기본 아이콘 |
| `preparingEngine` | STT 엔진 워밍업 중 | 로딩 인디케이터 |
| `recording` | 오디오 캡처 중 | 녹음 아이콘 (빨간 점), 파형 표시 |
| `transcribing` | 오디오 → 텍스트 변환 중 | 처리 중 인디케이터 |
| `delivering` | OutputHandler로 텍스트 출력 중 | 완료 애니메이션 |
| `error` | 오류 발생 | 에러 메시지, 복구 옵션 |

### 5.2 상태 전이 다이어그램

```
                    ┌──────────────────────────────────────┐
                    │                                      │
                    ▼                                      │
              ┌──────────┐    hotkey pressed,        ┌─────┴─────┐
              │          │    permissions OK          │           │
              │   idle   │──────────────────────────▶│ preparing │
              │          │                           │  Engine   │
              └──────────┘                           └─────┬─────┘
                   ▲                                       │
                   │                              engine   │ engine
                   │                              warmup   │ ready
                   │                              failed   │
                   │                                │      ▼
                   │                                │ ┌──────────┐
                   │                                │ │          │
                   │                                └▶│ recording│
                   │                                  │          │
                   │                                  └────┬─────┘
                   │                                       │
                   │                              hotkey   │ audio
                   │                              pressed  │ capture
                   │                              (stop)   │ failed
                   │                                │      │
                   │                                ▼      │
                   │                          ┌──────────┐ │
                   │                          │          │ │
                   │                          │transcrib-│ │
                   │                          │  ing     │ │
                   │                          └────┬─────┘ │
                   │                               │       │
                   │                      result   │ trans- │
                   │                      received │ cript  │
                   │                               │ failed │
                   │                               ▼       │
                   │                          ┌──────────┐ │
                   │            output        │          │ │
                   │            successful    │delivering│ │
                   │◀─────────────────────────│          │ │
                   │                          └────┬─────┘ │
                   │                               │       │
                   │                        output │       │
                   │                        failed │       │
                   │                        (try   │       │
                   │                        fallback)      │
                   │                               │       │
                   │         user dismisses /      ▼       │
                   │         auto-recover    ┌──────────┐  │
                   │◀────────────────────────│          │◀─┘
                                             │  error   │
                                             │          │
                                             └──────────┘
```

### 5.3 전이 조건 및 실패 경로

| 전이 | 조건 | 실패 경로 |
|------|------|-----------|
| `idle` → `preparingEngine` | 단축키 입력 + 마이크 권한 OK | 권한 없음 → `error` (권한 안내 UI) |
| `preparingEngine` → `recording` | 엔진 warmup 완료 | warmup 실패 → `error` (모델 미존재, 메모리 부족) |
| `recording` → `transcribing` | 단축키 다시 입력 (녹음 중지) | 오디오 캡처 실패 → `error` |
| `transcribing` → `delivering` | 변환 결과 수신 | 변환 실패 → `error` (엔진 오류) |
| `delivering` → `idle` | 출력 성공 (fallback chain 포함) | 모든 출력 실패 → `error` (실질적으로 불가능 - clipboard는 항상 성공) |
| `error` → `idle` | 사용자 dismiss / 3초 자동 복구 | - |

---

## 6. OutputHandler 계층

### 6.1 OutputHandler Protocol

```swift
/// 출력 핸들러 프로토콜
/// 각 구현체는 하나의 출력 방식을 담당한다.
protocol OutputHandler {
    /// 텍스트를 출력한다
    /// - Parameter text: 출력할 텍스트
    /// - Returns: 출력 결과
    func deliver(text: String) async -> OutputResult
}

/// 출력 결과
struct OutputResult {
    /// 성공 여부
    let success: Bool

    /// 실패 사유 (성공 시 nil)
    let failureReason: OutputFailureReason?

    /// 폴백 가능 여부 (다음 핸들러로 시도 가능한지)
    let fallbackAvailable: Bool

    /// 필요한 권한 (권한 문제로 실패 시)
    let requiredPermission: PermissionType?
}

/// 출력 실패 사유
enum OutputFailureReason {
    case permissionDenied       // 접근성 권한 없음
    case targetAppUnresponsive  // 대상 앱이 응답하지 않음
    case clipboardLocked        // 클립보드가 잠겨있음
    case timeout                // 시간 초과
}

/// 필요 권한 타입
enum PermissionType {
    case accessibility
    case microphone
}
```

### 6.2 구현체 3종

| 구현체 | 동작 | 권한 요구 | 단계 |
|--------|------|-----------|------|
| `ClipboardOutputHandler` | NSPasteboard에 복사만 | 없음 | MVP |
| `AutoPasteOutputHandler` | clipboard 복사 + CGEvent로 Cmd+V 시뮬레이션 | Accessibility | P1 |
| `SimulatedTypingOutputHandler` | CGEvent로 문자 단위 키보드 입력 | Accessibility | P1 |

### 6.3 Fallback Chain

```
사용자 선택 모드에 따른 fallback chain:

[simulatedTyping 모드]
  SimulatedTypingOutputHandler
    │ 실패 (permissionDenied, targetAppUnresponsive)
    ▼
  AutoPasteOutputHandler
    │ 실패 (permissionDenied, timeout)
    ▼
  ClipboardOutputHandler  ← 최종 폴백 (항상 성공)

[autoPaste 모드]
  AutoPasteOutputHandler
    │ 실패
    ▼
  ClipboardOutputHandler  ← 최종 폴백

[copyOnly 모드]
  ClipboardOutputHandler  ← 직접 실행 (폴백 없음)
```

**핵심 원칙**: ClipboardOutputHandler는 절대 실패하지 않는 최종 폴백이다. 사용자는 어떤 상황에서도 텍스트를 잃지 않는다.

**앱별 실패 디버깅**: OutputResult에 failureReason이 포함되어 있어, 특정 앱에서 auto-paste가 실패하는 원인을 정확히 파악할 수 있다. 향후 앱별 호환성 목록 관리에 활용.

---

## 7. 권한 흐름

### 7.1 마이크 권한 (Microphone Permission)

```
앱 최초 실행 / 녹음 시도
        │
        ▼
  PermissionManager.microphoneStatus 확인
        │
        ├── .authorized ──▶ 정상 진행 (녹음 시작)
        │
        ├── .notDetermined ──▶ AVCaptureDevice.requestAccess(for: .audio)
        │                           │
        │                     ┌─────┴─────┐
        │                     ▼           ▼
        │                  허용        거부
        │                     │           │
        │                     ▼           ▼
        │              녹음 시작    PermissionGuideView 표시
        │                         "시스템 설정에서 마이크 권한을
        │                          허용해주세요" + 설정 열기 버튼
        │
        ├── .denied ──▶ PermissionGuideView 표시
        │                "시스템 설정 > 개인정보 보호 > 마이크에서
        │                 SST를 허용해주세요"
        │                [시스템 설정 열기] 버튼
        │
        └── .restricted ──▶ 제한 안내 메시지 표시
                           "이 기기에서 마이크 사용이 제한되어 있습니다"
```

**Info.plist 필수 항목**:
```
NSMicrophoneUsageDescription: "음성을 텍스트로 변환하기 위해 마이크 접근이 필요합니다."
```

### 7.2 접근성 권한 (Accessibility Permission)

접근성 권한은 auto-paste (Cmd+V 시뮬레이션)와 simulated-typing (CGEvent 키 입력)에 필요하다. copy-only 모드는 접근성 권한 없이 동작한다.

```
출력 모드를 autoPaste 또는 simulatedTyping으로 변경 시도
        │
        ▼
  PermissionManager.checkAccessibility()
  (AXIsProcessTrusted() 호출)
        │
        ├── true ──▶ 모드 변경 완료, 정상 동작
        │
        └── false ──▶ A11yPermissionView 표시
                       │
                       │  안내 내용:
                       │  "자동 붙여넣기/타이핑 시뮬레이션을 사용하려면
                       │   접근성 권한이 필요합니다.
                       │
                       │   1. 아래 버튼을 눌러 시스템 설정을 엽니다
                       │   2. '개인정보 보호 및 보안 > 접근성'을 찾습니다
                       │   3. SST 앱을 찾아 토글을 켭니다
                       │   4. SST를 다시 활성화합니다"
                       │
                       │  [시스템 설정 열기] 버튼
                       │    → 클릭 시:
                       │      let url = URL(string:
                       │        "x-apple.systempreferences:com.apple.preference
                       │         .security?Privacy_Accessibility")!
                       │      NSWorkspace.shared.open(url)
                       │
                       │  [복사만 모드로 계속] 버튼
                       │    → outputMode = .copyOnly 로 폴백
                       │
                       ▼
                  주기적으로 AXIsProcessTrusted() 재확인
                  (Timer, 2초 간격)
                       │
                       └── true 감지 ──▶ 안내 닫기, 모드 변경 완료
```

**주요 고려사항**:
- 접근성 권한은 프로그래밍 방식으로 요청할 수 없다 (사용자가 직접 시스템 설정에서 허용해야 함)
- `AXIsProcessTrusted()`는 동기 호출로 즉시 결과를 반환한다
- `AXIsProcessTrustedWithOptions`에 `kAXTrustedCheckOptionPrompt: true`를 전달하면 시스템 알림이 표시된다
- 접근성 권한 변경 후 앱 재시작이 필요할 수 있다

### 7.3 권한 상태 모델

```swift
enum PermissionState {
    case unknown        // 아직 확인하지 않음
    case notDetermined  // 사용자에게 아직 요청하지 않음
    case authorized     // 허용됨
    case denied         // 거부됨
    case restricted     // 시스템 제한

    var isGranted: Bool { self == .authorized }
}

struct PermissionStatus {
    var microphone: PermissionState = .unknown
    var accessibility: PermissionState = .unknown

    var canRecord: Bool {
        microphone.isGranted
    }

    var canAutoPaste: Bool {
        accessibility.isGranted
    }

    var canSimulateTyping: Bool {
        accessibility.isGranted
    }
}
```

---

## 8. 비기능 요구사항

### 8.1 성능 목표

| 카테고리 | 지표 | 목표값 |
|----------|------|--------|
| 지연 시간 | 단축키 → 녹음 시작 | < 200ms |
| 지연 시간 | 첫 부분 결과 (스트리밍) | < 1초 |
| 지연 시간 | 최종 결과 (10초 오디오) | < 2초 |
| 메모리 | 유휴 상태 | < 50MB |
| 메모리 | 녹음 + 변환 중 (모델 로드 포함) | < 500MB |
| CPU | 유휴 상태 | < 1% |
| CPU | 녹음 중 | < 10% |
| 앱 크기 | 모델 미포함 | < 10MB |
| 앱 크기 | whisper base 모델 포함 | ~150MB |
| 안정성 | crash-free rate | > 99.5% |
| UX | 에러 발생 → 사용자 피드백 | < 500ms (시각적 인디케이터) |

### 8.2 호환성

| 항목 | 요구사항 |
|------|----------|
| 최소 macOS 버전 | macOS 14.0 (Sonoma) |
| 아키텍처 | Universal Binary (Apple Silicon + Intel) |
| 배포 방식 | Direct distribution (공증), Mac App Store 선택적 |

---

## 9. 개발 순서

### Phase 0.5 -- Architecture Lock (문서만)

**목표**: MVP 구현 전 모든 인터페이스와 설계 결정을 확정

**산출물**:
- [x] MVP 한 줄 정의 확정
- [ ] TranscriptionEngine protocol 확정
- [ ] OutputHandler protocol 확정
- [ ] PermissionStatus 모델 확정
- [ ] AppState 상태 머신 확정
- [ ] 실패 케이스 테이블 작성
- [ ] 엔진 비교 테이블 작성 (이 문서에 포함됨)

**의존성**: 없음
**검증**: 모든 protocol과 데이터 모델이 코드 작성 없이 문서로 리뷰 완료.

### Phase 1 -- App Skeleton + Mock Engine

**목표**: Xcode 프로젝트 셋업, 메뉴바 앱 기본 골격, Mock 엔진으로 전체 파이프라인 검증

**작업 항목 (10단계)**:
1. Xcode macOS 메뉴바 앱 스켈레톤
   - `LSUIElement = YES` 설정 (Dock에 표시 안 함)
   - 최소 배포 타겟: macOS 14.0
2. AppState FSM 구현 (idle/recording/transcribing/delivering/error)
3. PermissionManager (마이크 권한 확인/요청)
4. MenuBarView 최소 UI (상태 표시, 언어 토글)
5. 글로벌 단축키로 녹음 토글 (HotkeyManager)
6. AudioRecorder 파일 녹음 (AVAudioEngine → 임시 WAV 파일)
7. ClipboardOutputHandler copy-only 출력
8. MockTranscriptionEngine 더미 변환 ("Mock transcription result" 반환)
9. AppCoordinator 전체 흐름 통합 (단축키 → 녹음 → Mock 변환 → 클립보드 복사)
10. 에러 처리 + QA 체크리스트

**Phase 1 완료 기준**:
- 메뉴바에 앱이 실행된다
- 글로벌 단축키가 동작한다
- 마이크 녹음이 동작한다
- AppState 전이가 안정적이다
- Mock 변환이 결과를 반환한다
- copy-only 출력이 동작한다

**Phase 1 명시적 제외**:
- whisper.cpp 실제 추론
- 모델 다운로드
- auto-paste / simulated typing
- 설정 UI

**의존성**: Phase 0.5 완료
**검증**: 단축키로 녹음 시작/종료 후 Mock 변환 결과가 클립보드에 복사되고, 상태 머신이 idle → recording → transcribing → delivering → idle로 정상 순환한다.

### Phase 2 -- Audio Pipeline

**목표**: AVAudioEngine 기반 마이크 입력 캡처 및 오디오 전처리

**작업 항목**:
1. `AudioRecorder.swift` - AVAudioEngine 기반 녹음
   - AsyncStream<AVAudioPCMBuffer>로 오디오 버퍼 전달
2. `AudioLevelMonitor.swift` - RMS 기반 레벨 계산
3. `AudioFormatConverter.swift` - whisper.cpp 요구 포맷 (16kHz, mono, Float32) 변환

**의존성**: Phase 1 완료 (상태 머신 + 마이크 권한)
**검증**: 녹음 시작/종료가 동작하고, 오디오 레벨이 실시간으로 변하며, 변환된 포맷이 16kHz mono Float32임을 테스트로 확인.

### Phase 3 -- STT Engine (whisper.cpp 기본)

**목표**: TranscriptionEngine protocol 및 whisper.cpp 구현

**작업 항목**:
1. `TranscriptionEngine.swift` - protocol 정의
2. `TranscriptionResult.swift` - 풍부한 결과 모델 (세그먼트, 지연, 신뢰도 포함)
3. `WhisperEngine.swift` - whisper.cpp 통합
   - SPM (whisper.spm) 또는 xcframework 방식
   - 배치 변환 + 스트리밍 변환
4. `ModelManager.swift` - 모델 다운로드/관리
   - base 모델 기본, small 모델 선택적
5. `LanguageToggleView.swift` - 한국어/영어 선택 UI

**의존성**: Phase 2 완료 (오디오 스트림 필요)
**검증**: 한국어/영어 음성을 whisper.cpp로 인식하고, TranscriptionResult에 지연시간과 신뢰도가 포함되며, 10초 오디오 변환이 2초 이내 완료.

### Phase 4 -- Output System

**목표**: 변환 결과 표시 및 클립보드 복사 (copy-only)

**작업 항목**:
1. `OutputHandler.swift` - OutputHandler protocol + OutputChain (fallback chain)
2. `OutputResult.swift` - 출력 결과 모델
3. `ClipboardOutputHandler.swift` - NSPasteboard 복사
4. `FloatingPanelController.swift` - NSPanel 기반 플로팅 윈도우
5. `TranscriptionResultView.swift` - 결과 표시 SwiftUI 뷰
6. **전체 파이프라인 통합**: 단축키 → 녹음 → 변환 → 출력

**의존성**: Phase 3 완료 (변환 결과 필요)
**검증**: Cmd+Shift+Space로 어디서든 녹음을 시작/종료하고, 변환 결과가 플로팅 윈도우에 표시되며, 클립보드에 복사된다. 상태 머신이 idle → preparingEngine → recording → transcribing → delivering → idle로 정상 순환한다.

### Phase 5 -- Advanced Output (P1)

**목표**: Auto-paste, Simulated typing 구현

**작업 항목**:
1. `AutoPasteOutputHandler.swift` - clipboard 복사 + CGEvent Cmd+V 시뮬레이션
2. `SimulatedTypingOutputHandler.swift` - CGEvent 문자 단위 키 입력
3. `A11yPermissionView.swift` - 접근성 권한 안내 UI
4. `OutputModePickerView.swift` - 3가지 출력 모드 선택 UI
5. OutputChain에 fallback chain 완성

**의존성**: Phase 4 완료 + 접근성 권한
**검증**: auto-paste 모드에서 변환 결과가 현재 커서 위치에 붙여넣어지고, simulated-typing 모드에서 문자가 하나씩 입력된다. 접근성 권한이 없을 때 copy-only로 자동 폴백.

### Phase 6 -- Engine Expansion (P2)

**목표**: 대체 엔진 추가 및 엔진 비교 도구

**작업 항목**:
1. `AppleSpeechEngine.swift` - SFSpeechRecognizer 기반 대체 엔진
2. `QwenASREngine.swift` - Qwen3-ASR 엔진 (ONNX/CoreML 변환)
3. 엔진 전환 UI
4. A/B 비교 도구 (같은 오디오를 여러 엔진으로 동시 변환, 결과 비교)

**의존성**: Phase 5 완료
**검증**: 엔진 간 전환이 동작하고, A/B 비교에서 지연시간/정확도 차이를 확인할 수 있다.

### 우선순위 전환 요약

기존 설계와의 핵심 차이:

1. **copy-only 출력 먼저** (Phase 4) → 상태 머신 안정화
2. **auto-paste/simulated typing은 그 다음** (Phase 5)
3. **엔진 대안은 마지막** (Phase 6) → whisper.cpp 우선, Apple Speech는 폴백

### 의존성 다이어그램

```
Phase 0.5 (Architecture Lock - 문서만)
    │
    ▼
Phase 1 (App Skeleton + State Machine)
    │
    ▼
Phase 2 (Audio Pipeline)
    │
    ▼
Phase 3 (STT Engine - whisper.cpp)
    │
    ▼
Phase 4 (Output System + 통합)  ← MVP 완료 지점
    │
    ▼
Phase 5 (P1: Advanced Output)
    │
    ▼
Phase 6 (P2: Engine Expansion)
```

---

## 10. 리스크 목록

### 10.1 기술 리스크

| ID | 리스크 | 영향도 | 발생 확률 | 완화 전략 |
|----|--------|--------|-----------|-----------|
| R-001 | whisper.cpp C++ 빌드 복잡성: SPM 통합 시 C++ 브릿지 헤더, 컴파일 시간, 플랫폼별 빌드 이슈 | 높음 | 중간 | SwiftWhisper 또는 WhisperKit 같은 검증된 Swift 래퍼 사용 검토. xcframework 사전 빌드 방식으로 빌드 시간 단축. Phase 3 초기에 빌드 파이프라인 검증. |
| R-002 | whisper.cpp 모델 다운로드 크기: base 모델 ~150MB, 사용자 초기 경험 저하 | 중간 | 높음 | 앱 번들에 tiny 모델(~75MB) 기본 포함, base 모델은 백그라운드 다운로드. 다운로드 진행 UI 제공. 모델 캐시 관리. |
| R-003 | AVAudioEngine과 whisper.cpp 간 오디오 포맷 불일치 | 중간 | 중간 | AudioFormatConverter 레이어로 16kHz mono Float32 변환 보장. Phase 2에서 포맷 변환 단위 테스트. |
| R-004 | CGEvent 기반 simulated typing이 일부 앱에서 동작 안 함 | 중간 | 높음 | 일부 앱(특히 Electron 기반)은 CGEvent를 무시할 수 있음. OutputHandler fallback chain으로 auto-paste → clipboard 자동 폴백. 앱별 호환성 목록 관리. |
| R-005 | 글로벌 단축키가 다른 앱과 충돌 | 낮음 | 중간 | 기본 단축키를 충돌 가능성이 낮은 조합으로 선택. 설정에서 단축키 변경 기능 제공 (P2). |
| R-006 | 메뉴바 앱에서 SwiftUI의 제약 | 중간 | 중간 | MenuBarExtra는 macOS 13+에서 지원. 복잡한 UI는 AppKit (NSPanel, NSStatusItem)으로 직접 구현. |
| R-007 | whisper.cpp 한국어 인식률이 기대 이하 | 중간 | 낮음 | base → small 모델로 업그레이드 옵션 제공. TranscriptionEngine 추상화로 Qwen3-ASR 등 대체 엔진 교체 가능. Phase 3에서 조기 벤치마크. |
| R-008 | whisper.cpp 메모리 사용량이 예상 초과 (500MB 목표) | 중간 | 낮음 | base 모델은 ~200MB로 안전. small 이상은 양자화(quantized) 모델 사용. 메모리 프로파일링을 Phase 3에서 수행. |

### 10.2 제품/UX 리스크

| ID | 리스크 | 영향도 | 발생 확률 | 완화 전략 |
|----|--------|--------|-----------|-----------|
| R-010 | 접근성 권한 설정이 사용자에게 어려움 | 중간 | 높음 | 단계별 스크린샷 포함 안내 UI. copy-only 모드를 기본값으로 설정하여 접근성 권한 없이도 핵심 기능 사용 가능. |
| R-011 | 플로팅 윈도우가 사용자 작업을 방해 | 낮음 | 중간 | 결과 표시 후 자동 숨김 타이머 (3초). 클릭 시 즉시 숨김. 윈도우 크기 최소화. |
| R-012 | 녹음 상태를 사용자가 인지하기 어려움 | 중간 | 중간 | 메뉴바 아이콘 변경 (마이크 아이콘 → 녹음 중 아이콘). 오디오 피드백 (시작/종료 효과음). 파형 표시 (P1). |
| R-013 | 모델 초기 로딩 지연으로 첫 사용 경험 저하 | 중간 | 중간 | 앱 시작 시 백그라운드 warmup. preparingEngine 상태에서 로딩 인디케이터 표시. 엔진 캐시로 재실행 시 빠른 시작. |

### 10.3 플랫폼 리스크

| ID | 리스크 | 영향도 | 발생 확률 | 완화 전략 |
|----|--------|--------|-----------|-----------|
| R-020 | App Sandbox 환경에서 CGEvent 사용 제한 | 높음 | 높음 | App Sandbox를 비활성화하거나, 접근성 권한으로 우회. Mac App Store 배포 포기 가능성 검토. Direct distribution (공증) 방식 고려. |
| R-021 | macOS 업데이트로 Carbon API (단축키) 폐기 가능 | 중간 | 낮음 | Carbon RegisterEventHotKey는 오래된 API지만 아직 대안 없음. macOS 릴리스 노트 모니터링. MASShortcut 같은 래퍼 라이브러리 검토. |
| R-022 | Apple Silicon / Intel 호환성 | 낮음 | 낮음 | Universal Binary로 빌드. whisper.cpp는 Apple Silicon 최적화(Metal, ANE) 활용 가능. Intel에서는 CPU 추론으로 폴백. |

### 10.4 리스크 대응 우선순위

1. **R-001** (C++ 빌드 복잡성): Phase 3 시작 즉시 빌드 파이프라인 검증
2. **R-020** (App Sandbox 제한): Phase 1에서 샌드박스 정책 결정
3. **R-002** (모델 다운로드 크기): Phase 3에서 모델 관리 전략 구현
4. **R-003** (오디오 포맷): Phase 2에서 AudioFormatConverter 단위 테스트
5. **R-007** (한국어 인식률): Phase 3에서 벤치마크 측정
6. **R-004** (CGEvent 호환성): Phase 5에서 주요 앱 대상 호환성 테스트

---

## 11. Phase 0.5 체크리스트

Phase 0.5 완료 기준: 아래 모든 항목이 체크되어야 Phase 1 구현을 시작할 수 있다.

### 인터페이스 확정

- [x] MVP 한 줄 정의 확정: "글로벌 단축키로 3~20초 짧은 음성을 받아 현재 커서 위치에 빠르게 텍스트를 입력하는 macOS 메뉴바 앱"
- [x] TranscriptionEngine protocol 최종 리뷰 완료
  - [x] engineID, displayName, supportedLanguages 속성 확정
  - [x] supportsOffline, supportsStreaming, maxRecommendedDuration 속성 확정
  - [x] warmup(), transcribe(), startStreaming(), stopAndFinalize(), cancelCurrentTask(), teardown() 메서드 시그니처 확정
- [x] TranscriptionResult struct 최종 리뷰 완료
  - [x] text, languageDetected, latencyMs, confidence, segments, isPartial, engineMetadata 필드 확정
  - [x] TranscriptionSegment (text, startTime, endTime, confidence) 확정
- [x] OutputHandler protocol 최종 리뷰 완료
  - [x] deliver(text:) -> OutputResult 시그니처 확정
  - [x] OutputResult (success, failureReason, fallbackAvailable, requiredPermission) 확정
  - [x] OutputFailureReason enum 확정
  - [x] Fallback chain 순서 확정: simulatedTyping → autoPaste → copyOnly

### 상태 머신 확정

- [x] AppStateValue enum 확정: idle, preparingEngine, recording, transcribing, delivering, error
- [x] 모든 상태 전이 조건 확정 (섹션 5.3 테이블)
- [x] 모든 실패 경로 확정
- [x] 에러 복구 전략 확정 (사용자 dismiss / 3초 자동 복구)

### 모델 확정

- [x] PermissionStatus struct 확정
- [x] PermissionState enum 확정
- [x] SupportedLanguage enum 확정
- [x] EngineError enum 확정

### 비기능 요구사항 확정

- [x] 지연 시간 목표 확인 (단축키 200ms, 최종 결과 2초)
- [x] 메모리 목표 확인 (유휴 50MB, 변환 중 500MB)
- [x] crash-free rate 목표 확인 (99.5%)

### 엔진 전략 확정

- [x] MVP 기본 엔진: whisper.cpp (base 모델)
- [x] 엔진 비교 테이블 작성 완료
- [x] whisper.cpp 통합 방식 결정: ggml-org/whisper.spm 또는 공식 XCFramework 직결
- [x] 모델 다운로드/배포 전략 결정: 첫 실행 시 다운로드 + 수동 경로 지정 허용

---

## 부록 A: 기술 스택 요약

| 카테고리 | 기술 | 비고 |
|----------|------|------|
| 언어 | Swift 5.9+ | Swift Concurrency 활용 |
| UI 프레임워크 | SwiftUI + AppKit | SwiftUI 메인, AppKit 보조 (NSPanel, NSStatusItem) |
| 오디오 | AVAudioEngine | 실시간 오디오 캡처 |
| STT (기본) | whisper.cpp | C++ 라이브러리, SPM 또는 xcframework (MVP 기본 엔진) |
| STT (대체) | SFSpeechRecognizer | Apple Speech framework, 폴백 엔진 (P2) |
| STT (확장) | Qwen3-ASR | Alibaba 오픈소스 ASR, 고정밀 (P2) |
| 클립보드 | NSPasteboard | 시스템 클립보드 접근 |
| 키 시뮬레이션 | CGEvent (Core Graphics) | 접근성 권한 필요 |
| 글로벌 단축키 | Carbon (RegisterEventHotKey) | 레거시 API이나 유일한 방법 |
| 최소 배포 타겟 | macOS 14.0 (Sonoma) | MenuBarExtra 지원 |
| 빌드 시스템 | Xcode 15+ | Swift Package Manager 의존성 관리 |

## 부록 B: 외부 의존성

**MVP 단계 필수 의존성**:

| 라이브러리 | 용도 | 통합 방식 |
|------------|------|-----------|
| whisper.cpp (또는 Swift 래퍼) | 로컬 STT 엔진 | SPM (whisper.spm) 또는 SwiftWhisper 또는 WhisperKit |

**향후 검토 대상**:

| 라이브러리 | 용도 | 시점 |
|------------|------|------|
| MASShortcut | 글로벌 단축키 래퍼 | Carbon API 대안 필요 시 |
| KeyboardShortcuts (sindresorhus) | SwiftUI 친화적 단축키 | 설정 UI 구현 시 (P2) |

---

*이 문서는 SST 앱의 전체 설계를 담고 있으며, 각 Phase 구현 시 상세 SPEC 문서를 별도로 작성합니다.*
