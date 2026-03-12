import Foundation
import os.log

private let logger = Logger(subsystem: "com.sst.app", category: "TextPostProcessor")

// MARK: - 정규화 규칙

enum NormalizationRule: String, Sendable, CaseIterable {
    case trimWhitespace       // 앞뒤 공백 제거
    case collapseNewlines     // 중복 줄바꿈 제거
    case collapseSpaces       // 연속 공백 하나로
    case removeLeadingPunct   // 문장 시작 불필요한 구두점 제거

    var displayName: String {
        switch self {
        case .trimWhitespace: return "앞뒤 공백 제거"
        case .collapseNewlines: return "중복 줄바꿈 제거"
        case .collapseSpaces: return "연속 공백 정리"
        case .removeLeadingPunct: return "시작 구두점 제거"
        }
    }
}

// MARK: - 후처리 결과

struct PostProcessedText: Sendable {
    let rawText: String
    let normalizedText: String
    let appliedRules: [NormalizationRule]
}

// MARK: - 텍스트 후처리기

struct TextPostProcessor: Sendable {

    /// 기본 정규화 규칙 전부 적용
    func process(_ rawText: String) -> PostProcessedText {
        var text = rawText
        var applied: [NormalizationRule] = []

        // 1. 앞뒤 공백 제거
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed != text {
            text = trimmed
            applied.append(.trimWhitespace)
        }

        // 2. 중복 줄바꿈 → 단일 줄바꿈
        let collapsedNewlines = collapseNewlines(text)
        if collapsedNewlines != text {
            text = collapsedNewlines
            applied.append(.collapseNewlines)
        }

        // 3. 연속 공백 → 단일 공백
        let collapsedSpaces = collapseSpaces(text)
        if collapsedSpaces != text {
            text = collapsedSpaces
            applied.append(.collapseSpaces)
        }

        // 4. 문장 시작 불필요한 구두점 제거 (whisper가 가끔 생성)
        let cleanedPunct = removeLeadingPunctuation(text)
        if cleanedPunct != text {
            text = cleanedPunct
            applied.append(.removeLeadingPunct)
        }

        if !applied.isEmpty {
            logger.info("[PostProcess] 적용된 규칙: \(applied.map(\.rawValue).joined(separator: ", "))")
        }

        return PostProcessedText(
            rawText: rawText,
            normalizedText: text,
            appliedRules: applied
        )
    }

    // MARK: - 개별 규칙

    private func collapseNewlines(_ text: String) -> String {
        text.replacingOccurrences(
            of: #"\n{2,}"#,
            with: "\n",
            options: .regularExpression
        )
    }

    private func collapseSpaces(_ text: String) -> String {
        text.replacingOccurrences(
            of: #"[ \t]{2,}"#,
            with: " ",
            options: .regularExpression
        )
    }

    private func removeLeadingPunctuation(_ text: String) -> String {
        // whisper가 가끔 문장 시작에 ., ,, ; 등을 넣음
        var result = text
        while let first = result.first, ".,;:!?".contains(first) {
            result = String(result.dropFirst()).trimmingCharacters(in: .whitespaces)
        }
        return result
    }
}
