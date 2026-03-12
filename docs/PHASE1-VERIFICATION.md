# Phase 1 검증 체크리스트

> 작성일: 2026-03-12
> 목적: Phase 2 (whisper.cpp) 진입 전 앱 골격 검증

---

## A. 빌드 전 체크리스트

### 프로젝트 설정

| # | 항목 | 상태 | 비고 |
|---|------|------|------|
| A-1 | Xcode > New > macOS App (SwiftUI) 생성 | [ ] | Product Name: SST |
| A-2 | Bundle Identifier: com.sst.app | [ ] | |
| A-3 | Deployment Target: macOS 14.0 | [ ] | |
| A-4 | 기본 생성 파일 삭제 (ContentView 등) | [ ] | |
| A-5 | SST/SST/ 하위 모든 .swift 파일 추가 | [ ] | 16개 파일 |
| A-6 | Info.plist가 타깃에 연결됨 | [ ] | LSUIElement=YES 포함 |
| A-7 | 모든 파일의 Target Membership 확인 | [ ] | 빠진 파일 없는지 |

### Signing & Capabilities

| # | 항목 | 상태 | 비고 |
|---|------|------|------|
| A-8 | Signing: 로컬 개발 서명 설정 | [ ] | |
| A-9 | Hardened Runtime > Audio Input 활성화 | [ ] | 마이크 접근용 |
| A-10 | App Sandbox: 비활성화 검토 | [ ] | CGEvent 사용 예정이므로 |

### 컴파일 확인

| # | 항목 | 상태 | 비고 |
|---|------|------|------|
| A-11 | 빌드 에러 0개 | [ ] | |
| A-12 | 빌드 경고 확인 (critical 경고 0개) | [ ] | |
| A-13 | Carbon import 정상 (HotkeyManager) | [ ] | |
| A-14 | @Observable / @MainActor 격리 문제 없음 | [ ] | |
| A-15 | any Protocol 문법 오류 없음 | [ ] | AppCoordinator |

---

## B. 런타임 QA 체크리스트

### B-1. 앱 최초 실행

| # | 시나리오 | 기대 결과 | 상태 |
|---|----------|-----------|------|
| B-1a | 앱 실행 | 크래시 없이 실행됨 | [ ] |
| B-1b | 메뉴바 아이콘 | waveform.circle 아이콘 표시 | [ ] |
| B-1c | Dock 아이콘 | Dock에 표시 안 됨 | [ ] |
| B-1d | 메뉴바 클릭 | 팝오버 윈도우 열림 | [ ] |
| B-1e | 초기 상태 | "준비됨" 또는 "대기 중" 표시 | [ ] |
| B-1f | 종료 버튼 | 앱 정상 종료 | [ ] |

### B-2. 마이크 권한

| # | 시나리오 | 기대 결과 | 상태 |
|---|----------|-----------|------|
| B-2a | 첫 녹음 시도 시 | macOS 권한 팝업 표시 | [ ] |
| B-2b | 허용 클릭 | ready 상태, 녹음 시작 가능 | [ ] |
| B-2c | 거부 클릭 | 에러 메시지 + "시스템 설정" 버튼 | [ ] |
| B-2d | 거부 후 재시도 | 안내 메시지 유지, 앱 안 죽음 | [ ] |
| B-2e | 시스템 설정 버튼 | macOS 설정 > 마이크 열림 | [ ] |

### B-3. 메뉴바 녹음 제어

| # | 시나리오 | 기대 결과 | 상태 |
|---|----------|-----------|------|
| B-3a | "녹음 시작" 버튼 | 상태 "녹음 중..." + 빨간 표시 | [ ] |
| B-3b | 녹음 중 시간 표시 | 0:00부터 카운트업 | [ ] |
| B-3c | "중지" 버튼 | "처리 중..." → "준비됨" | [ ] |
| B-3d | Mock 결과 표시 | "테스트 전사 결과입니다..." 텍스트 | [ ] |
| B-3e | 결과 영역 "복사" | 클립보드에 텍스트 복사됨 | [ ] |

### B-4. 글로벌 단축키

| # | 시나리오 | 기대 결과 | 상태 |
|---|----------|-----------|------|
| B-4a | Control+Option+Space (다른 앱 포커스) | 녹음 시작 | [ ] |
| B-4b | 같은 키 다시 | 녹음 중지 + 전사 | [ ] |
| B-4c | 단축키 등록 실패 시 | 메뉴바에 안내 표시 | [ ] |
| B-4d | 메뉴바 버튼 fallback | 단축키 없어도 동작 | [ ] |

### B-5. 녹음 파일 검증

| # | 시나리오 | 기대 결과 | 상태 |
|---|----------|-----------|------|
| B-5a | 3초 녹음 후 정지 | 임시 WAV 파일 생성됨 | [ ] |
| B-5b | 파일 크기 | 0이 아님 (3초 ≈ 96KB at 16kHz/Float32) | [ ] |
| B-5c | 파일 포맷 | 16kHz, mono, Float32 | [ ] |
| B-5d | 0.2초 녹음 | 파일 버려짐 (0.3초 미만 필터) | [ ] |
| B-5e | 10초 녹음 | 파일 크기 비례 증가 | [ ] |

검증 방법:
```bash
# 임시 파일 경로 확인 (로그에서 확인)
ls -la /tmp/sst_recording_*

# 파일 정보 (afinfo 사용)
afinfo /tmp/sst_recording_*.wav
# 기대: Sample Rate: 16000, Channels: 1, Format: Float32
```

### B-6. Mock 전사 흐름

| # | 시나리오 | 기대 결과 | 상태 |
|---|----------|-----------|------|
| B-6a | 녹음 후 processing | 상태 "처리 중..." 표시 | [ ] |
| B-6b | ~0.5초 후 | 더미 텍스트 반환 | [ ] |
| B-6c | 한국어 모드 | "테스트 전사 결과입니다. (녹음 길이: X.Xs)" | [ ] |
| B-6d | English 모드 | "This is a test transcription result..." | [ ] |
| B-6e | 클립보드 자동 복사 | Cmd+V로 붙여넣기 가능 | [ ] |

### B-7. 에러 시나리오

| # | 시나리오 | 기대 결과 | 상태 |
|---|----------|-----------|------|
| B-7a | 권한 거부 + 녹음 시도 | 에러 표시, 앱 안 죽음 | [ ] |
| B-7b | 매우 짧은 녹음 (< 0.3초) | 무시, ready 복귀 | [ ] |
| B-7c | 녹음 중 이중 시작 | 무시 또는 안전 처리 | [ ] |
| B-7d | 에러 → "다시 시도" 버튼 | 녹음 재시작 | [ ] |
| B-7e | 에러 → "닫기" 버튼 | ready 상태 복귀 | [ ] |

### B-8. 재실행 안정성

| # | 시나리오 | 기대 결과 | 상태 |
|---|----------|-----------|------|
| B-8a | 앱 종료 → 재실행 | 정상 시작 | [ ] |
| B-8b | hotkey 중복 등록 | 없음 (이전 세션 정리됨) | [ ] |
| B-8c | 이전 임시 파일 | 시작 시 자동 정리 | [ ] |
| B-8d | 10회 반복 실행/종료 | 상태 꼬임 없음 | [ ] |

### B-9. 언어 전환

| # | 시나리오 | 기대 결과 | 상태 |
|---|----------|-----------|------|
| B-9a | 한국어 → English 전환 | 버튼 텍스트 변경 | [ ] |
| B-9b | English → 한국어 전환 | 버튼 텍스트 변경 | [ ] |
| B-9c | 전환 후 녹음 | 해당 언어 Mock 결과 | [ ] |

---

## C. 수정 완료 사항

| # | 이슈 | 수정 내용 | 상태 |
|---|------|-----------|------|
| C-1 | Speech 권한 과잉 | PermissionManager에서 SFSpeech 권한 제거, Info.plist에서 NSSpeechRecognitionUsageDescription 제거 | FIXED |
| C-2 | 자동 에러 복구 | 3초 auto-recovery 제거 → 수동 "다시 시도" / "닫기" 버튼 | FIXED |
| C-3 | Hotkey 실패 fallback | register() → Bool 반환, 실패 시 메뉴바 안내 + 버튼 fallback | FIXED |
| C-4 | Hotkey 중복 등록 | register() 진입 시 기존 등록 해제 후 재등록 | FIXED |
| C-5 | AudioRecorder double-start | startRecording() 진입 시 기존 세션 정리 | FIXED |
| C-6 | 에러 UI 개선 | "다시 시도" / "닫기" / "시스템 설정" 버튼 추가 | FIXED |
| C-7 | 메뉴바 녹음 버튼 | Hotkey 없이도 메뉴바에서 녹음 시작 가능 | FIXED |
| C-8 | 구조화된 로그 | 모든 로그에 [Permission] [Hotkey] [Audio] [FSM] [Engine] [Output] 태그 | FIXED |

---

## D. Phase 1 통과 기준

아래 8개 모두 PASS여야 Phase 2 진입 가능:

| # | 기준 | 상태 |
|---|------|------|
| 1 | 메뉴바 앱 정상 실행 (Dock 없이) | [ ] |
| 2 | 마이크 권한 흐름 정상 (허용/거부) | [ ] |
| 3 | 메뉴바 버튼으로 녹음 시작/정지 | [ ] |
| 4 | 글로벌 단축키 동작 (Control+Option+Space) | [ ] |
| 5 | 실제 WAV 파일 생성 (16kHz/mono) | [ ] |
| 6 | Mock 전사 결과 생성 + 메뉴바 표시 | [ ] |
| 7 | 클립보드 복사 동작 (copy-only) | [ ] |
| 8 | 에러 후 재시도 + 앱 재실행 안정적 | [ ] |

---

## E. Console.app 로그 확인 방법

```bash
# 실시간 SST 앱 로그 확인
log stream --predicate 'subsystem == "com.sst.app"' --level info
```

기대되는 정상 흐름 로그:
```
[App] setup started
[Hotkey] registered: Control + Option + Space
[Engine] Mock engine warming up...
[Engine] Mock engine ready
[App] setup complete, engine ready
[Permission] microphone status: granted
[FSM] toggleRecording called in phase: 준비됨
[Audio] recording started → sst_recording_2026-03-12T...wav
[FSM] toggleRecording called in phase: 녹음 중...
[Audio] recording stopped: 3.2s, file: sst_recording_2026-03-12T...wav
[Engine] transcription complete (500ms): 테스트 전사 결과입니다...
[Output] clipboard write succeeded (28 chars)
[FSM] processing → ready
```
