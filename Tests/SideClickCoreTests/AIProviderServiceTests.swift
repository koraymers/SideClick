import Foundation
import SideClickCore
import Testing

@Suite("AIProviderService")
struct AIProviderServiceTests {
    @Test("endpointURL resolves valid routes for all provider kinds including Gemini OpenAI path")
    func endpointURLs() {
        #expect(TextBarAIProviderKind.gemini.defaultBaseURL == "https://generativelanguage.googleapis.com/v1beta/openai")
        let gemini = TextBarAIProviderConfig(id: "g", kind: .gemini, model: "gemini-2.0-flash")
        #expect(AIProviderService.endpointURL(for: gemini)?.absoluteString == "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions")

        let openai = TextBarAIProviderConfig(id: "o", kind: .openAI, model: "gpt-4o-mini")
        #expect(AIProviderService.endpointURL(for: openai)?.absoluteString == "https://api.openai.com/v1/chat/completions")

        let claude = TextBarAIProviderConfig(id: "c", kind: .claude, model: "claude-3-5-haiku-latest")
        #expect(AIProviderService.endpointURL(for: claude)?.absoluteString == "https://api.anthropic.com/v1/messages")

        let ollama = TextBarAIProviderConfig(id: "l", kind: .ollamaLocal, model: "llama3.2")
        #expect(AIProviderService.endpointURL(for: ollama)?.absoluteString == "http://127.0.0.1:11434/api/chat")

        let apple = TextBarAIProviderConfig(id: "a", kind: .appleIntelligence, model: "on-device")
        #expect(AIProviderService.endpointURL(for: apple) == nil)

        // Legacy persisted Gemini base URL without /openai is normalized automatically
        let legacyGemini = TextBarAIProviderConfig(
            id: "g-legacy",
            kind: .gemini,
            model: "gemini-2.0-flash",
            customBaseURL: "https://generativelanguage.googleapis.com/v1beta"
        )
        #expect(AIProviderService.endpointURL(for: legacyGemini)?.absoluteString == "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions")
    }

    @Test("Remote providers respect allowOnlineActions == false offline gate")
    func offlineGateBlocksRemoteProvider() async {
        let provider = TextBarAIProviderConfig(id: "g", kind: .gemini, model: "gemini-2.0-flash")
        let result = await AIProviderService.runPrompt(
            prompt: "Summarize",
            selectedText: "Hello",
            provider: provider,
            allowOnlineActions: false
        )
        #expect(result == .failure(.onlineDisabled))
    }
}
