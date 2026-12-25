import Foundation
import Testing
@testable import MacroTracker

/// Which replies AppModel lets on screen. Every reply is held until the test sends it, so the order is exact.
@MainActor
struct DayLoadingTests {
    private let server = HeldServer()
    private let model = AppModel()
    private let monday = "2026-01-05", sunday = "2026-01-04", saturday = "2026-01-03"

    init() {
        model.api = server.api
        model.date = monday
    }

    @Test func lateReplyForAnEarlierDayIsIgnored() async throws {
        model.shift(days: -1)
        try await server.requests(1)
        model.shift(days: -1)
        try await server.requests(2)
        // Out of order: Saturday, the selected day, answers first.
        server.reply(1, day: saturday, kcal: 300)
        try await until { model.day != nil }
        server.reply(0, day: sunday, kcal: 200)
        try await settle()
        #expect(model.date == saturday)
        #expect(model.day?.date == saturday)
        #expect(model.day?.totals.kcal == 300)
    }

    @Test func earlierDayNeverFillsInForAPendingOne() async throws {
        model.shift(days: -1)
        try await server.requests(1)
        model.shift(days: -1)
        try await server.requests(2)
        server.reply(0, day: sunday, kcal: 200)
        try await settle()
        #expect(model.day == nil)
        server.reply(1, day: saturday, kcal: 300)
        try await until { model.day != nil }
        #expect(model.day?.date == saturday)
    }

    @Test func lateErrorForAnEarlierDayIsIgnored() async throws {
        model.shift(days: -1)
        try await server.requests(1)
        model.shift(days: -1)
        try await server.requests(2)
        server.reply(1, day: saturday, kcal: 300)
        try await until { model.day != nil }
        server.fail(0)
        try await settle()
        #expect(model.error == nil)
        #expect(model.day?.date == saturday)
    }

    @Test func changingDayClearsNumbersAndErrorAtOnce() async throws {
        try await loadMonday()
        let refresh = Task { await model.load() }
        try await server.requests(2)
        server.fail(1)
        await refresh.value
        #expect(model.day?.date == monday, "A failed refresh keeps the day")
        #expect(model.error != nil)
        model.shift(days: -1)
        #expect(model.date == sunday)
        #expect(model.day == nil)
        #expect(model.error == nil)
    }

    @Test func refreshFinishingAfterADayChangeIsIgnored() async throws {
        try await loadMonday()
        let refresh = Task { await model.load() }
        try await server.requests(2)
        model.shift(days: -1)
        try await server.requests(3)
        server.reply(1, day: monday, kcal: 100)
        await refresh.value
        #expect(model.day == nil)
        server.reply(2, day: sunday, kcal: 200)
        try await until { model.day != nil }
        #expect(model.day?.date == sunday)
    }

    @Test func reloadAfterAWriteIsIgnoredOnceTheDayChanges() async throws {
        try await loadMonday()
        let write = Task { await model.perform { _ in } }
        try await server.requests(2)
        model.shift(days: -1)
        try await server.requests(3)
        server.reply(2, day: sunday, kcal: 200)
        try await until { model.day != nil }
        server.reply(1, day: monday, kcal: 100)
        #expect(await write.value == nil)
        #expect(model.day?.date == sunday)
    }

    /// A refresh sent before an edit must not undo it on screen by answering last.
    @Test func olderReplyForTheSameDayIsIgnored() async throws {
        try await loadMonday()
        let refresh = Task { await model.load() }
        try await server.requests(2)
        let write = Task { await model.perform { _ in } }
        try await server.requests(3)
        server.reply(2, day: monday, kcal: 50)
        _ = await write.value
        server.reply(1, day: monday, kcal: 100)
        await refresh.value
        #expect(model.day?.totals.kcal == 50)
    }

    @Test func cancelledRefreshStillGetsItsReply() async throws {
        let refresh = Task { await model.load() }
        try await server.requests(1)
        refresh.cancel()
        try await settle()
        server.reply(0, day: monday, kcal: 100)
        await refresh.value
        #expect(model.day?.date == monday)
        #expect(model.error == nil)
    }

    @Test func emptyDayWithoutTargetsLoads() async throws {
        model.shift(days: -1)
        try await server.requests(1)
        server.reply(0, day: sunday, kcal: 0)
        try await until { model.day != nil }
        #expect(model.day?.entries.isEmpty == true)
        #expect(model.day?.targets == nil)
        #expect(model.error == nil)
    }

    @Test func failedLoadCanBeRetried() async throws {
        model.shift(days: -1)
        try await server.requests(1)
        server.fail(0)
        try await until { model.error != nil }
        #expect(model.day == nil)
        let retry = Task { await model.load() }
        try await server.requests(2)
        #expect(model.error == nil, "Retrying goes back to loading")
        server.reply(1, day: sunday, kcal: 200)
        await retry.value
        #expect(model.day?.date == sunday)
        #expect(model.error == nil)
    }

    private func loadMonday() async throws {
        let load = Task { await model.load() }
        try await server.requests(1)
        server.reply(0, day: monday, kcal: 100)
        await load.value
        #expect(model.day?.date == monday)
    }

    /// Long enough for a reply already sent to reach the model, for tests that expect nothing to change.
    private func settle() async throws { try await Task.sleep(for: .milliseconds(200)) }
}

private struct TimedOut: Error {}

@MainActor
private func until(_ condition: () -> Bool) async throws {
    for _ in 0..<1000 {
        if condition() { return }
        try await Task.sleep(for: .milliseconds(10))
    }
    throw TimedOut()
}

/// A server that holds every request until the test answers it by its place in the order they arrived.
@MainActor
private final class HeldServer {
    private let host = "\(UUID().uuidString.lowercased()).test"

    var api: API {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [HeldRequest.self]
        return API(baseURL: URL(string: "https://\(host)")!, token: "x", session: URLSession(configuration: config))
    }

    func requests(_ count: Int) async throws {
        try await until { HeldRequest.all(host).count >= count }
    }

    func reply(_ index: Int, day: String, kcal: Double) {
        let zero = #""protein_g":0,"carbs_g":0,"fat_g":0"#
        send(index, 200, #"{"date":"\#(day)","targets":null,"totals":{"kcal":\#(kcal),\#(zero)},"remaining":null,"entries":[]}"#)
    }

    func fail(_ index: Int) { send(index, 500, "down") }

    private func send(_ index: Int, _ status: Int, _ body: String) {
        let held = HeldRequest.all(host)[index]
        let response = HTTPURLResponse(url: held.request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        held.client?.urlProtocol(held, didReceive: response, cacheStoragePolicy: .notAllowed)
        held.client?.urlProtocol(held, didLoad: Data(body.utf8))
        held.client?.urlProtocolDidFinishLoading(held)
    }
}

private final class HeldRequest: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var held: [String: [HeldRequest]] = [:]

    static func all(_ host: String) -> [HeldRequest] { lock.withLock { held[host] ?? [] } }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.lock.withLock { Self.held[request.url!.host()!, default: []].append(self) }
    }
    override func stopLoading() {}
}
