import Foundation

// MARK: - Output Handler Protocol

protocol OutputHandler: Sendable {
    var handlerID: String { get }
    var displayName: String { get }
    var requiresAccessibility: Bool { get }

    func deliver(text: String) async -> OutputResult
}
