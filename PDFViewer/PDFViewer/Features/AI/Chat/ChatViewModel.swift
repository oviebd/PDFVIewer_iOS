//
//  ChatViewModel.swift
//  PDFViewer
//

import Foundation

@MainActor
final class ChatViewModel: ObservableObject {
    @Published private(set) var messages: [ChatMessage] = []
    @Published var inputText: String = ""
    @Published private(set) var state: AIFeatureState<AIAnswer> = .idle

    private let documentID: String
    private let useCase: ChatUseCase
    private var task: Task<Void, Never>?

    init(documentID: String, useCase: ChatUseCase = ChatUseCase()) {
        self.documentID = documentID
        self.useCase = useCase
    }

    deinit {
        task?.cancel()
    }

    func sendSuggestedPrompt(_ prompt: String) {
        inputText = prompt
        send()
    }

    func send() {
        let question = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return }

        if let blocked = AIViewModelErrorHandler.blockedState() {
            state = .error(blocked.userMessage ?? AppStrings.AI.unavailable)
            return
        }

        inputText = ""
        messages.append(ChatMessage(role: .user, text: question))
        state = .retrieving

        task?.cancel()
        task = Task {
            do {
                state = .generating
                let answer = try await useCase.execute(
                    question: question,
                    documentID: documentID,
                    conversation: messages
                )
                guard !Task.isCancelled else {
                    state = .cancelled
                    return
                }
                messages.append(
                    ChatMessage(
                        role: .assistant,
                        text: answer.text,
                        sourcePages: answer.sourcePages
                    )
                )
                state = .success(answer)
            } catch {
                AIViewModelErrorHandler.applyChatState(error, state: &state)
            }
        }
    }

    func cancel() {
        task?.cancel()
    }
}
