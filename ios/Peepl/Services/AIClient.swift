import Foundation

/// Port of src/lib/ai.ts `ai()` + src/lib/llmParse.ts `refine`: the server's "parse" task, validated.
enum AIClient {
    static var session: URLSession = .shared
    private static var off = false
    /// Tests call this to forget a 503 / 404 from an earlier case.
    static func reset() { off = false }

    /// Settings switch: nothing leaves the phone unless this is on. Default off.
    static let enabledKey = "peepl.openaiEnabled"
    static var enabled: Bool {
        get { UserDefaults.standard.bool(forKey: enabledKey) && Consent.agreed }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    static var base: String {
        // -PeeplAPIBase <url>: UI tests point it at nothing, so they never use the network
        (UserDefaults.standard.string(forKey: "PeeplAPIBase") ?? Bundle.main.object(forInfoDictionaryKey: "PeeplAPIBase") as? String).flatMap { $0.isEmpty ? nil : $0 }
            ?? "https://peepl-steel.vercel.app"
    }

    /// POST JSON with the App Attest bearer token; one fresh token and retry on 401. nil = offline (no token, no answer).
    static func send(_ path: String, _ body: [String: Any], timeout: TimeInterval) async -> (Data, HTTPURLResponse)? {
        guard enabled, let url = URL(string: base + "/api/ai/" + path) else { return nil }
        for attempt in 0..<2 {
            guard let token = await AppAttest.token(refresh: attempt > 0) else { return nil }
            var req = URLRequest(url: url, timeoutInterval: timeout)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "content-type")
            req.setValue("Bearer \(token)", forHTTPHeaderField: "authorization")
            req.httpBody = try? JSONSerialization.data(withJSONObject: body)
            guard let (data, resp) = try? await session.data(for: req), let http = resp as? HTTPURLResponse else { return nil }
            if http.statusCode != 401 || attempt == 1 { return (data, http) }
        }
        return nil
    }

    private static func cut(_ v: String) -> String {
        if v.count <= 44 { return v }
        var s = String(v.prefix(44))
        if let r = s.range(of: #"\s+\S*$"#, options: .regularExpression) { s.removeSubrange(r) }
        return s + "…"
    }

    static func parse(_ note: String) async -> Draft? {
        let t = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard enabled, !off, !t.isEmpty, let (data, http) = await send("parse", ["text": t], timeout: 10) else { return nil }
        if http.statusCode == 503 || http.statusCode == 404 { off = true; return nil }
        guard (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        func get(_ k: String) -> String { (json[k] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" }
        func rx(_ v: String, _ p: String) -> String { v.replacingOccurrences(of: p, with: "", options: [.regularExpression, .caseInsensitive]) }

        var d = Draft()
        // Names and places must really be in the note: a model sometimes makes them up
        func found(_ k: String) -> String? {
            let v = get(k)
            return !v.isEmpty && t.localizedCaseInsensitiveContains(v) ? v : nil
        }
        d.name = found("name").map { rx($0, #"^(?:Dr|Mr|Mrs|Ms|Prof)\.?\s+"#) }
        d.company = found("company"); d.from = found("from"); d.lives = found("lives")
        func plain(_ k: String) -> String? { get(k).isEmpty ? nil : cut(get(k)) }
        d.does = plain("does"); d.follow = plain("follow")
        let met = rx(rx(get("met"), #"^(?:at|in|through)\s+"#), #"^(?:an?|the)\s+"#)
        d.met = met.isEmpty ? nil : cut(met)
        if var r = plain("remember") {
            if r.range(of: #"^(?:loves?|likes?|enjoys?|into|plays?|climbs?|runs?|collects?|obsessed|passionate)\b"#, options: [.regularExpression, .caseInsensitive]) == nil { r = cut("Loves \(r)") }
            d.remember = r
        }
        let goal = get("goal")
        if !goal.isEmpty { d.goal = cut(goal.range(of: #"^wants? to"#, options: [.regularExpression, .caseInsensitive]) != nil ? goal : "Wants to \(goal)") }
        return d
    }
}

// MARK: Find (web ai.ts rankWithAi / draftMessage)
extension AIClient {
    private static func clip(_ s: String?, _ n: Int) -> String {
        guard let s else { return "" }
        if s.count <= n { return s }
        var t = String(s.prefix(n))
        if let r = t.range(of: #"\s+\S*$"#, options: .regularExpression) { t.removeSubrange(r) }
        return t + "…"
    }

    /// What the model may know about someone: their profile, never their id.
    private static func facts(_ p: PersonInfo) -> [String: Any] {
        ["job": p.profession, "lives": p.livesNow.city, "from": p.from.city, "met": p.met.context ?? "", "tags": p.tags,
         "story": clip(p.story, 600), "recent": p.moments.prefix(2).map { clip($0.transcript ?? $0.text ?? $0.title, 120) }]
    }

    /// POST /api/ai/<task>; nil on any failure. 503 / 404 turn the AI off for the session.
    private static func post(_ task: String, _ body: [String: Any], timeout: TimeInterval) async -> [String: Any]? {
        guard enabled, !off, let (data, http) = await send(task, body, timeout: timeout) else { return nil }
        if http.statusCode == 503 || http.statusCode == 404 { off = true; return nil }
        guard (200..<300).contains(http.statusCode) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    nonisolated(unsafe) static var rankCalls = 0 // tests: an edit must not trigger another rank
    static func rank(_ query: String, result: AskResult, people: [PersonInfo], embedder: Embedder) async -> AskResult {
        rankCalls += 1
        // A relaxed answer (groups + note) already explains itself; the AI's flat list would drop that.
        guard enabled, case .people(let a) = result, a.groups == nil else { return result }
        var seen = Set(a.matches.map(\.person.id))
        // Everyone, closest first (the last term catches anyone the embedder skipped). No cap on how many are judged.
        let closest = await Semantic.closestMatches(query, people: people, n: people.count, embedder: embedder)
        let pool = ((a.near ?? []) + closest + people.map { Match(person: $0, why: $0.profession) }).filter { seen.insert($0.person.id).inserted }
        guard !pool.isEmpty else { return result }

        let verdict = await judge(query, pool)
        guard !verdict.isEmpty else { return result }
        var fit: [Match] = [], notQuite: [Match] = []
        for (i, var m) in pool.enumerated() {
            guard let v = verdict[i] else { continue } // its batch failed: not judged either way
            if v.fits { if !v.why.isEmpty { m.why = v.why }; fit.append(m) } else { notQuite.append(m) }
        }
        let matches = (a.matches + fit).map { m -> Match in
            var m = m
            if m.action == nil {
                let first = m.person.firstName
                m.action = Action(kind: .message, label: "Draft a message", to: m.person.name, draft: "",
                    goal: "The user was looking for: “\(query)”, and \(first) is the person who fits (\(m.why)). Write to \(first) and ask for exactly that.")
            }
            return m
        }
        return .people(PeopleAnswer(
            title: matches.isEmpty ? "No one matches “\(query)” yet" : "\(matches.count) \(matches.count == 1 ? "person" : "people") for “\(query)”",
            matches: matches, near: matches.isEmpty ? Array(notQuite.prefix(2)) : nil,
            note: verdict.count < pool.count ? "OpenAI could only check \(verdict.count) of \(pool.count) people." : nil))
    }

    private static let batch = 20 // the server's limit per request (server/ai.ts)

    /// Each pool index the AI answered for. The first batch goes alone (it fetches the token and finds out whether the AI
    /// is off), the rest together.
    // shortcut: the server allows the app 300 rank calls per 10 minutes, so past ~6000 people (or many searches in a big list) some batches get 429; raise NATIVE_LIMITS in server/ai.ts then.
    private static func judge(_ query: String, _ pool: [Match]) async -> [Int: (fits: Bool, why: String)] {
        @Sendable func send(_ start: Int) async -> [(Int, Bool, String)] {
            let candidates = pool[start..<min(start + batch, pool.count)].enumerated().map { ["i": $0.offset].merging(facts($0.element.person)) { a, _ in a } }
            guard let out = await post("rank", ["query": query, "candidates": candidates], timeout: 10),
                  let results = out["results"] as? [[String: Any]] else { return [] }
            return results.compactMap { r in
                guard let i = r["i"] as? Int, candidates.indices.contains(i) else { return nil }
                return (start + i, r["fits"] as? Bool ?? false, r["why"] as? String ?? "")
            }
        }
        var rows = await send(0)
        await withTaskGroup(of: [(Int, Bool, String)].self) { group in
            for start in stride(from: batch, to: pool.count, by: batch) { group.addTask { await send(start) } }
            for await r in group { rows += r }
        }
        var verdict: [Int: (fits: Bool, why: String)] = [:]
        for (i, fits, why) in rows { verdict[i] = (fits, why) }
        return verdict
    }

    static func draft(_ person: PersonInfo, action: Action) async -> String {
        if let text = await draftText(person, action: action) { return text }
        return !action.draft.isEmpty ? action.draft : "Hey \(person.firstName)! Hope you’re doing well. Want to catch up soon?"
    }

    /// The server's draft, or nil (switch off, offline, error, empty) so a caller can try the next step.
    static func draftText(_ person: PersonInfo, action: Action) async -> String? {
        guard enabled else { return nil }
        var p = facts(person); p["name"] = person.firstName
        let out = await post("draft", ["person": p, "kind": action.kind.rawValue, "goal": action.goal ?? action.draft], timeout: 15)
        let text = (out?["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? nil : text
    }
}
