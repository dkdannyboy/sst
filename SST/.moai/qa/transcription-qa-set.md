# SST 전사 QA 테스트 세트

모델: ggml-small.bin (461MB)
엔진: whisper.cpp (CPU, Accelerate)
평가 기준: 핵심 키워드 보존 여부, 숫자/고유명사 인식, 한영 혼합 붕괴 여부

## 평가 기준

| 등급 | 기준 |
|------|------|
| PASS | 핵심 키워드 100% 보존, 의미 변형 없음 |
| MINOR | 띄어쓰기/구두점 차이, 의미는 동일 |
| FAIL | 핵심 키워드 누락 또는 의미 변형 |
| CRASH | 전사 실패, 앱 오류, 빈 결과 |

허용 오차:
- 띄어쓰기 차이: MINOR (한국어 특성상)
- 구두점 유무: MINOR
- 대소문자 차이: MINOR
- 핵심 단어 누락/변형: FAIL

---

## 1. 한국어 짧은 문장 (20개)

| # | 발화 문장 | 핵심 키워드 | 길이 | 결과 | 등급 |
|---|----------|------------|------|------|------|
| K01 | 안녕하세요 반갑습니다 | 안녕, 반갑 | 3초 | | |
| K02 | 오늘 날씨가 정말 좋네요 | 오늘, 날씨, 좋 | 3초 | | |
| K03 | 회의는 오후 세 시에 시작합니다 | 회의, 오후, 세 시, 시작 | 3초 | | |
| K04 | 점심 뭐 먹을까요 | 점심, 먹 | 2초 | | |
| K05 | 이 프로젝트 마감이 다음 주입니다 | 프로젝트, 마감, 다음 주 | 3초 | | |
| K06 | 카페에서 아메리카노 한 잔 주세요 | 카페, 아메리카노, 한 잔 | 3초 | | |
| K07 | 지하철 몇 번 출구로 나가면 되나요 | 지하철, 몇 번, 출구 | 3초 | | |
| K08 | 주말에 영화 보러 갈까요 | 주말, 영화 | 3초 | | |
| K09 | 내일 아침 일곱 시에 알람 맞춰줘 | 내일, 아침, 일곱 시, 알람 | 3초 | | |
| K10 | 감사합니다 좋은 하루 보내세요 | 감사, 좋은 하루 | 3초 | | |
| K11 | 이 문서를 검토해 주시겠어요 | 문서, 검토 | 3초 | | |
| K12 | 택시 불러줘 강남역으로 가야 해 | 택시, 강남역 | 3초 | | |
| K13 | 비밀번호를 변경하고 싶습니다 | 비밀번호, 변경 | 3초 | | |
| K14 | 다음 정류장에서 내려야 합니다 | 다음, 정류장, 내려 | 3초 | | |
| K15 | 이 근처에 약국이 어디 있나요 | 근처, 약국, 어디 | 3초 | | |
| K16 | 어제 본 드라마 재밌었어 | 어제, 드라마, 재밌 | 3초 | | |
| K17 | 코드 리뷰 부탁드립니다 | 코드 리뷰, 부탁 | 3초 | | |
| K18 | 서버가 다운됐는데 확인해 주세요 | 서버, 다운, 확인 | 3초 | | |
| K19 | 내일 출장이라 오늘 일찍 퇴근합니다 | 내일, 출장, 오늘, 퇴근 | 4초 | | |
| K20 | 이번 업데이트에 버그가 있는 것 같아요 | 업데이트, 버그 | 4초 | | |

## 2. 영어 짧은 문장 (20개)

| # | 발화 문장 | 핵심 키워드 | 길이 | 결과 | 등급 |
|---|----------|------------|------|------|------|
| E01 | Hello how are you doing | hello, how, you | 3초 | | |
| E02 | Can you send me the report | send, report | 3초 | | |
| E03 | The meeting starts at two PM | meeting, two PM | 3초 | | |
| E04 | I need to fix this bug before lunch | fix, bug, lunch | 3초 | | |
| E05 | Let me check the documentation | check, documentation | 3초 | | |
| E06 | Please review my pull request | review, pull request | 3초 | | |
| E07 | The deployment failed last night | deployment, failed, night | 3초 | | |
| E08 | We should schedule a call for tomorrow | schedule, call, tomorrow | 3초 | | |
| E09 | This feature needs more testing | feature, testing | 3초 | | |
| E10 | Good morning everyone | good morning, everyone | 2초 | | |
| E11 | The database migration is complete | database, migration, complete | 3초 | | |
| E12 | Can we push this to production | push, production | 3초 | | |
| E13 | I'll be working from home today | working, home, today | 3초 | | |
| E14 | The API response time is too slow | API, response time, slow | 3초 | | |
| E15 | Let's grab coffee after the standup | coffee, standup | 3초 | | |
| E16 | The test coverage is at eighty percent | test coverage, eighty percent | 3초 | | |
| E17 | We need to refactor this module | refactor, module | 3초 | | |
| E18 | The client wants the feature by Friday | client, feature, Friday | 3초 | | |
| E19 | I found a security vulnerability | security, vulnerability | 3초 | | |
| E20 | The build is passing on CI | build, passing, CI | 3초 | | |

## 3. 한영 혼합 (10개)

| # | 발화 문장 | 핵심 키워드 | 길이 | 결과 | 등급 | 붕괴여부 |
|---|----------|------------|------|------|------|---------|
| M01 | API 호출이 실패하고 있어요 | API, 호출, 실패 | 3초 | | | |
| M02 | 이 function을 리팩토링해야 해요 | function, 리팩토링 | 3초 | | | |
| M03 | Docker container가 죽었어요 | Docker, container, 죽 | 3초 | | | |
| M04 | PR 올렸으니 review 부탁드립니다 | PR, review, 부탁 | 3초 | | | |
| M05 | database 마이그레이션 스크립트 확인해 주세요 | database, 마이그레이션, 확인 | 4초 | | | |
| M06 | 이 bug은 production에서만 발생합니다 | bug, production, 발생 | 3초 | | | |
| M07 | Slack 채널에 메시지 보내줘 | Slack, 채널, 메시지 | 3초 | | | |
| M08 | JWT token이 만료된 것 같아요 | JWT, token, 만료 | 3초 | | | |
| M09 | CI pipeline이 중간에 멈췄어요 | CI, pipeline, 멈춰 | 3초 | | | |
| M10 | GitHub에 이슈 등록해 주세요 | GitHub, 이슈, 등록 | 3초 | | | |

## 4. 숫자/이메일/고유명사 (10개)

| # | 발화 문장 | 핵심 키워드 | 길이 | 결과 | 등급 |
|---|----------|------------|------|------|------|
| S01 | 전화번호는 공일공 구구팔칠 육오사삼입니다 | 010, 9987, 6543 | 4초 | | |
| S02 | 가격은 삼만 오천원입니다 | 삼만, 오천원 | 3초 | | |
| S03 | 서울특별시 강남구 테헤란로 427 | 강남구, 테헤란로, 427 | 4초 | | |
| S04 | 버전 3.2.1로 업데이트하세요 | 버전, 3.2.1, 업데이트 | 3초 | | |
| S05 | 이메일 주소는 test at gmail dot com입니다 | test, gmail, com | 4초 | | |
| S06 | 아이피 주소가 192.168.1.1이에요 | 192, 168, 1, 1 | 4초 | | |
| S07 | 오후 두시 삼십분에 만나요 | 두시, 삼십분 | 3초 | | |
| S08 | HTTP 에러 코드 사백사입니다 | HTTP, 에러, 404 | 3초 | | |
| S09 | 구글 크롬 브라우저를 사용하세요 | 구글, 크롬, 브라우저 | 3초 | | |
| S10 | 애플 맥북 프로 M3 칩이 좋아요 | 애플, 맥북, M3 | 3초 | | |

## 5. 길이별 테스트

| # | 길이 | 언어 | 발화 내용 요약 | 결과 | 등급 | 비고 |
|---|------|------|--------------|------|------|------|
| L01 | 3초 | 한국어 | 짧은 인사 | | | K01 재활용 |
| L02 | 10초 | 한국어 | 2-3문장 연속 발화 | | | |
| L03 | 20초 | 한국어 | 5-6문장 연속 발화 | | | |
| L04 | 3초 | 영어 | 짧은 인사 | | | E01 재활용 |
| L05 | 10초 | 영어 | 2-3문장 연속 발화 | | | |
| L06 | 20초 | 영어 | 5-6문장 연속 발화 | | | |

---

## 집계 템플릿

| 카테고리 | 총 개수 | PASS | MINOR | FAIL | CRASH | 통과율 |
|---------|--------|------|-------|------|-------|--------|
| 한국어 | 20 | | | | | |
| 영어 | 20 | | | | | |
| 한영 혼합 | 10 | | | | | |
| 숫자/고유명사 | 10 | | | | | |
| 길이별 | 6 | | | | | |
| **합계** | **66** | | | | | |

## 관찰 사항

### 공통 실패 패턴
- (테스트 후 기록)

### 한국어 띄어쓰기 체감
- (테스트 후 기록)

### 영어 대소문자/구두점
- (테스트 후 기록)

### 한영 혼합 붕괴 패턴
- (테스트 후 기록)

### 후처리 효과
- (정규화 전후 비교)
