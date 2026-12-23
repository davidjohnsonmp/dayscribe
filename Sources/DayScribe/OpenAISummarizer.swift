import Foundation

struct OpenAISummarizer {
    private let endpoint = URL(string: "https://api.openai.com/v1/responses")!

    func summarise(
        segments: [TranscriptSegment],
        apiKey: String,
        model: String,
        progress: @MainActor (String) -> Void
    ) async throws -> String {
        guard !segments.isEmpty else {
            throw NSError(domain: "DayScribe.Summary", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "There is no transcript to summarise."])
        }
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            throw NSError(domain: "DayScribe.Summary", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "Add an OpenAI API key in Settings before generating a summary."])
        }

        let groups = TranscriptChunker.chunks(segments)
        var notes: [String] = []
        for (index, group) in groups.enumerated() {
            try Task.checkCancellation()
            await progress("Analysing transcript section \(index + 1) of \(groups.count)…")
            let transcript = group.map { "[\($0.timestamp)] \($0.text)" }.joined(separator: "\n")
            let prompt = """
            You are analysing one chronological section of a long personal-day recording.
            Produce a concise evidence-grounded working note, not a polished final essay.
            Preserve the original language(s): retain Korean in Korean and English in English; do not translate names or quotations unnecessarily.
            Extract concrete events, activities, people, places, decisions, commitments, tasks, unresolved questions, and meaningful changes of plan.
            Attach the supplied [HH:MM:SS] timestamp to every material claim. Do not invent missing details. Distinguish explicit statements from reasonable inference, and mark uncertainty.
            Keep the note compact enough to combine with notes from other sections.

            TRANSCRIPT SECTION \(index + 1) OF \(groups.count):
            \(transcript)
            """
            notes.append(try await request(prompt: prompt, apiKey: key, model: model))
        }

        var level = notes
        while level.joined(separator: "\n\n").count > 24_000 {
            var reduced: [String] = []
            let batches = stride(from: 0, to: level.count, by: 8).map {
                Array(level[$0..<min($0 + 8, level.count)])
            }
            for (index, batch) in batches.enumerated() {
                try Task.checkCancellation()
                await progress("Consolidating evidence (pass \(index + 1) of \(batches.count))…")
                let prompt = """
                Condense these chronological section notes into a coherent evidence ledger.
                Preserve timestamps, event order, concrete facts, decisions, action items, and uncertainties.
                Remove repetition but never merge distinct events or turn an inference into a fact.
                Keep Korean and English in their original languages.

                NOTES:
                \(batch.joined(separator: "\n\n---\n\n"))
                """
                reduced.append(try await request(prompt: prompt, apiKey: key, model: model))
            }
            level = reduced
        }

        await progress("Writing the final daily summary…")
        let finalPrompt = """
        Write a detailed, useful daily record from the chronological evidence notes below.
        Write primarily in the language used by the speaker; where the material genuinely alternates between Korean and English, preserve both naturally.
        Do not claim that this is a complete account of the person's day if the recording has gaps.
        Do not invent dates, identities, places, motivations, or outcomes. Mark uncertain interpretations explicitly.
        Every timeline item, decision, and action item must include at least one supporting [HH:MM:SS] timestamp from the notes.

        Use these Markdown sections:
        # Daily Overview
        ## Chronological Timeline
        ## Key Conversations and Topics
        ## Decisions and Commitments
        ## Action Items
        ## People, Places, and References
        ## Open Questions and Uncertainties

        Evidence notes:
        \(level.joined(separator: "\n\n---\n\n"))
        """
        return try await request(prompt: finalPrompt, apiKey: key, model: model)
    }

    private func request(prompt: String, apiKey: String, model: String) async throws -> String {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 180
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": model,
            "input": prompt,
            "store": false
        ])

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw NSError(domain: "DayScribe.OpenAI", code: 3,
                          userInfo: [NSLocalizedDescriptionKey: "The summary service returned an invalid response."])
        }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "No response body"
            throw NSError(domain: "DayScribe.OpenAI", code: http.statusCode,
                          userInfo: [NSLocalizedDescriptionKey: "OpenAI API error (HTTP \(http.statusCode)): \(body.prefix(1_200))"])
        }

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        if let direct = json["output_text"] as? String, !direct.isEmpty { return direct }
        if let output = json["output"] as? [[String: Any]] {
            let texts = output.flatMap { item -> [String] in
                (item["content"] as? [[String: Any]] ?? []).compactMap { part in
                    guard (part["type"] as? String) == "output_text" else { return nil }
                    return part["text"] as? String
                }
            }
            if !texts.isEmpty { return texts.joined(separator: "\n") }
        }
        throw NSError(domain: "DayScribe.OpenAI", code: 4,
                      userInfo: [NSLocalizedDescriptionKey: "The summary service returned no readable text."])
    }
}
