import Foundation
import XCTest

import CherryPickerCore
import CherryPickerServer
import Hummingbird
import HummingbirdTesting

/// Black-box acceptance tests for reviewing several unconfirmed transactions
/// at once from the inbox. Observes only HTTP requests and responses.
@available(macOS 14.0, *)
final class BulkTransactionReviewBlackBoxAcceptanceTests: XCTestCase, @unchecked Sendable {
    private let allowedLogin = "fixture-device@example.test"
    private let codec = OutboxJSONCodec()

    func testBulkReviewSetsPerformanceAndBenefitsForEverySelectedTransaction() async throws {
        let databaseURL = try temporaryDatabaseURL()
        defer { removeDatabaseFiles(at: databaseURL) }
        let app = try makeApplication(databaseURL: databaseURL)

        try await app.test(.router) { client in
            let card = try await fetchFirstCard(using: client)
            let benefitIDs = (card["benefits"] as? [[String: Any]] ?? []).compactMap { $0["id"] as? String }
            let firstBenefit = try XCTUnwrap(benefitIDs.first)

            let firstID = try await ingest(
                makeApprovalEvent(
                    id: UUID(uuidString: "B1000000-0000-0000-0000-000000000001")!,
                    capturedAt: "2026-08-17T10:00:00+09:00",
                    amount: "11,000원",
                    merchant: "Synthetic Bulk First"
                ),
                using: client
            )
            let secondID = try await ingest(
                makeApprovalEvent(
                    id: UUID(uuidString: "B1000000-0000-0000-0000-000000000002")!,
                    capturedAt: "2026-08-17T11:00:00+09:00",
                    amount: "12,000원",
                    merchant: "Synthetic Bulk Second"
                ),
                using: client
            )
            let untouchedID = try await ingest(
                makeApprovalEvent(
                    id: UUID(uuidString: "B1000000-0000-0000-0000-000000000003")!,
                    capturedAt: "2026-08-17T12:00:00+09:00",
                    amount: "13,000원",
                    merchant: "Synthetic Bulk Untouched"
                ),
                using: client
            )

            let payload: [String: Any] = ["items": [firstID, secondID].map { id in
                [
                    "id": id,
                    "review": ["performance": "included", "benefitIds": [firstBenefit], "memo": ""],
                    "aggregationExcluded": false
                ] as [String: Any]
            }]
            try await client.execute(
                uri: "/api/v1/transactions/bulk-review",
                method: .post,
                headers: managementHeaders(login: allowedLogin, mutation: true),
                body: httpByteBuffer(try jsonData(payload))
            ) { response in
                try requireStatus(response, .ok)
                let transactions = try transactionObjects(from: response.body)
                XCTAssertEqual(transactions.compactMap { $0["id"] as? String }, [firstID, secondID])
                for transaction in transactions {
                    XCTAssertEqual(transaction["reviewStatus"] as? String, "reviewed")
                    XCTAssertEqual(transaction["performance"] as? String, "included")
                    XCTAssertEqual(transaction["benefitIds"] as? [String], [firstBenefit])
                }
            }

            let unreviewed = try await fetchTransactions(
                uri: "/api/v1/transactions?scope=unreviewed",
                using: client
            )
            XCTAssertEqual(unreviewed.compactMap { $0["id"] as? String }, [untouchedID])
        }
    }

    func testBulkReviewIsAllOrNothing() async throws {
        let databaseURL = try temporaryDatabaseURL()
        defer { removeDatabaseFiles(at: databaseURL) }
        let app = try makeApplication(databaseURL: databaseURL)

        try await app.test(.router) { client in
            let validID = try await ingest(
                makeApprovalEvent(
                    id: UUID(uuidString: "B2000000-0000-0000-0000-000000000001")!,
                    capturedAt: "2026-08-17T10:00:00+09:00",
                    amount: "5,000원",
                    merchant: "Synthetic Atomic Valid"
                ),
                using: client
            )
            let otherID = try await ingest(
                makeApprovalEvent(
                    id: UUID(uuidString: "B2000000-0000-0000-0000-000000000002")!,
                    capturedAt: "2026-08-17T11:00:00+09:00",
                    amount: "6,000원",
                    merchant: "Synthetic Atomic Other"
                ),
                using: client
            )

            func item(_ id: String, benefitIDs: [String] = [], performance: Any = "included") -> [String: Any] {
                [
                    "id": id,
                    "review": ["performance": performance, "benefitIds": benefitIDs, "memo": ""],
                    "aggregationExcluded": false
                ]
            }
            let cases: [([[String: Any]], HTTPResponse.Status)] = [
                ([item(validID), item(otherID, benefitIDs: [UUID().uuidString])], .badRequest),
                ([item(validID), item(otherID, performance: NSNull())], .badRequest),
                ([item(validID), item(UUID().uuidString)], .notFound),
                ([item(validID), item(validID)], .badRequest),
                ([], .badRequest)
            ]
            for (items, status) in cases {
                try await client.execute(
                    uri: "/api/v1/transactions/bulk-review",
                    method: .post,
                    headers: managementHeaders(login: allowedLogin, mutation: true),
                    body: httpByteBuffer(try jsonData(["items": items]))
                ) { response in
                    try requireStatus(response, status)
                }
            }

            try await client.execute(
                uri: "/api/v1/transactions/bulk-review",
                method: .post,
                headers: managementHeaders(login: allowedLogin, json: true),
                body: httpByteBuffer(try jsonData(["items": [item(validID)]]))
            ) { response in
                try requireStatus(response, .forbidden)
            }

            let unreviewed = try await fetchTransactions(
                uri: "/api/v1/transactions?scope=unreviewed",
                using: client
            )
            XCTAssertEqual(Set(unreviewed.compactMap { $0["id"] as? String }), [validID, otherID])
        }
    }

    func testInboxSuggestionsAreReadOnlyAndOnlyCompleteMatchingChoicesCanBeConfirmed() async throws {
        let url = try temporaryDatabaseURL()
        defer { removeDatabaseFiles(at: url) }
        let app = try makeApplication(databaseURL: url)
        try await app.test(.router) { client in
            let check = try await fetchFirstCard(using: client)
            let benefits = try XCTUnwrap(check["benefits"] as? [[String: Any]])
            let coffee = try XCTUnwrap(benefits.first { $0["shortLabel"] as? String == "커피" }?["id"] as? String)
            let small = try await approval("합성매장", "4,000원", using: client)
            let merchant = try await approval("스타벅스", "6,100원", using: client)
            let manual = try await approval("네이버페이", "18,000원", using: client)
            let broken = try await ingest(
                OutboxEvent(eventId: UUID(), capturedAt: Date(), originalMessage: "unsupported fixture"),
                using: client
            )
            let rows = try await fetchTransactions(uri: "/api/v1/transactions?scope=unreviewed", using: client)
            let byID = Dictionary(uniqueKeysWithValues: try rows.map { (try XCTUnwrap($0["id"] as? String), $0) })
            let low = try XCTUnwrap(byID[small]?["reviewSuggestion"] as? [String: Any])
            XCTAssertEqual(low["performance"] as? String, "included")
            XCTAssertEqual(low["benefitIds"] as? [String], [])
            XCTAssertEqual(low["reason"] as? String, "belowMinimum")
            XCTAssertEqual(low["minimumAmount"] as? Int, 5_000)
            let suggestion = try XCTUnwrap(byID[merchant]?["reviewSuggestion"] as? [String: Any])
            XCTAssertEqual(suggestion["benefitIds"] as? [String], [coffee])
            let partial = try XCTUnwrap(byID[manual]?["reviewSuggestion"] as? [String: Any])
            XCTAssertNil(partial["benefitIds"])
            XCTAssertNil(byID[broken]?["reviewSuggestion"])
            XCTAssertTrue(rows.allSatisfy { $0["performance"] == nil && $0["reviewStatus"] as? String == "unreviewed" })
            XCTAssertTrue(rows.allSatisfy { $0["receivedMessage"] == nil && $0["originalMessage"] == nil })

            let before = try await detail(merchant, using: client)
            XCTAssertEqual(before.transaction.reviewSuggestion?.reason, .eligibleMerchant)
            XCTAssertTrue(before.transaction.benefitIds.isEmpty)
            XCTAssertTrue(before.receivedMessage.contains("[Synthetic Fixture]"))

            let correct = [item(small), item(merchant, benefits: [coffee])]
            try await confirm(correct, expected: .forbidden, csrf: false, using: client)
            try await confirm([item(small), item(manual)], expected: .conflict, using: client)
            try await confirm([item(small), item(merchant)], expected: .conflict, using: client)
            try await confirm([item(small), item(broken)], expected: .conflict, using: client)
            let unchanged = try await fetchTransactions(uri: "/api/v1/transactions?scope=unreviewed", using: client)
            XCTAssertEqual(unchanged.count, 4)
            try await confirm(correct, expected: .ok, using: client)
            try await confirm(correct, expected: .conflict, using: client)
            let after = try await detail(merchant, using: client)
            XCTAssertEqual(before.receivedMessage, after.receivedMessage)
            XCTAssertEqual(after.transaction.benefitIds.map(\.uuidString), [coffee])
            XCTAssertNil(after.transaction.reviewSuggestion)
            let remaining = try await fetchTransactions(uri: "/api/v1/transactions?scope=unreviewed", using: client)
            XCTAssertEqual(Set(remaining.compactMap { $0["id"] as? String }), [manual, broken])
        }
    }

    func testNewerManualReviewAndChangedHistoryInvalidateWholeBatch() async throws {
        let url = try temporaryDatabaseURL()
        defer { removeDatabaseFiles(at: url) }
        let app = try makeApplication(databaseURL: url)
        try await app.test(.router) { client in
            let card = try await fetchFirstCard(using: client)
            let benefits = try XCTUnwrap(card["benefits"] as? [[String: Any]])
            let pay = try XCTUnwrap(benefits.first?["id"] as? String)
            var prior: [String] = []
            let candidate = try await approval("합성상점", "11,000원", using: client)
            for amount in ["14,000원", "12,000원", "15,500원"] {
                let id = try await approval("합성 상점", amount, using: client)
                try await setReview(id, benefits: [pay], using: client)
                prior.append(id)
            }
            let suggested = try await detail(candidate, using: client)
            XCTAssertEqual(suggested.transaction.reviewSuggestion?.reason, .pastReviews)
            XCTAssertEqual(suggested.transaction.reviewSuggestion?.historyCount, 3)
            XCTAssertEqual(suggested.transaction.reviewSuggestion?.benefitIds?.map(\.uuidString), [pay])

            let small = try await approval("일반매장", "2,500원", using: client)
            try await setReview(prior[0], benefits: [], using: client)
            try await confirm([item(small), item(candidate, benefits: [pay])], expected: .conflict, using: client)
            let changed = try await detail(candidate, using: client)
            XCTAssertEqual(changed.transaction.reviewSuggestion?.reason, .conflictingReviews)
            XCTAssertNil(changed.transaction.reviewSuggestion?.benefitIds)

            let other = try await approval("다른매장", "2,200원", using: client)
            try await setReview(small, benefits: [], performance: "excluded", memo: "직접 수정", using: client)
            try await confirm([item(other), item(small)], expected: .conflict, using: client)
            try await setReview(small, benefits: [], onlyIfUnreviewed: true, expected: .conflict, using: client)
            let preserved = try await detail(small, using: client)
            XCTAssertEqual(preserved.transaction.memo, "직접 수정")
            XCTAssertEqual(preserved.transaction.performance, .excluded)
            XCTAssertNil(preserved.transaction.reviewSuggestion)
            let untouched = try await detail(other, using: client)
            XCTAssertEqual(untouched.transaction.reviewStatus, .unreviewed)
        }
    }

    func testHistoryIsIsolatedByOwnedCardAndDoesNotCountCancellations() async throws {
        let url = try temporaryDatabaseURL()
        defer { removeDatabaseFiles(at: url) }
        let store = try SQLiteEventStore(databaseURL: url)
        let first = try await store.createManagedCard(request: .init(
            cardTypeCode: "hana.mg-plus-s", displayName: "합성 하나", lastFour: "1234"
        ))
        let second = try await store.createManagedCard(request: .init(
            cardTypeCode: "hana.mg-plus-s", displayName: "합성 둘", lastFour: "5678"
        ))
        let pay = try XCTUnwrap(first.benefits.first?.id)
        func insert(_ amount: Int, mask: String = "1*3*", kind: String = "승인") async throws -> UUID {
            let receipt = try await store.ingest(OutboxEvent(
                eventId: UUID(), capturedAt: Date(),
                originalMessage: "[Web발신]\nMG+ 하나\(mask)\(kind) 합*성 \(amount)원 일시불 12/19 11:30 가상결제 누적100,000원"
            ))
            return try XCTUnwrap(receipt.transactionID)
        }
        let request = TransactionUpdateRequest(
            review: .init(performance: .included, benefitIds: [pay], memo: ""), aggregationExcluded: false
        )
        for amount in [10_000, 11_000] {
            _ = try await store.reviewTransaction(id: insert(amount), request: request)
        }
        let cancellation = try await insert(15_000, kind: "취소")
        _ = try await store.reviewTransaction(id: cancellation, request: request)
        let candidate = try await insert(16_000)
        let other = try await insert(16_000, mask: "5*7*")
        let before = try await store.managedTransactions(scope: "unreviewed")
        XCTAssertEqual(before.count, 2)
        XCTAssertTrue(before.allSatisfy { $0.reviewSuggestion?.isComplete == false })

        _ = try await store.reviewTransaction(id: insert(12_000), request: request)
        let reopened = try SQLiteEventStore(databaseURL: url)
        let rows = try await reopened.managedTransactions(scope: "unreviewed")
        let one = try XCTUnwrap(rows.first { $0.id == candidate })
        let two = try XCTUnwrap(rows.first { $0.id == other })
        XCTAssertEqual(one.cardId, first.id)
        XCTAssertEqual(one.reviewSuggestion?.historyCount, 3)
        XCTAssertEqual(one.reviewSuggestion?.benefitIds, [pay])
        XCTAssertEqual(two.cardId, second.id)
        XCTAssertNil(two.reviewSuggestion?.benefitIds)
        XCTAssertNil(two.reviewSuggestion?.historyCount)
    }

    private func approval<Client>(_ merchant: String, _ amount: String, using client: Client) async throws -> String
    where Client: TestClientProtocol {
        try await ingest(makeApprovalEvent(
            id: UUID(), capturedAt: "2026-08-17T12:30:00+09:00", amount: amount, merchant: merchant
        ), using: client)
    }

    private func detail<Client>(_ id: String, using client: Client) async throws -> TransactionDetailResponse
    where Client: TestClientProtocol {
        let captured = LockedValue<TransactionDetailResponse?>(nil)
        try await client.execute(
            uri: "/api/v1/transactions/\(id)", method: .get, headers: managementHeaders(login: allowedLogin)
        ) { response in
            try requireStatus(response, .ok)
            captured.set(try self.codec.decode(TransactionDetailResponse.self, from: Data(response.body.readableBytesView)))
        }
        return try XCTUnwrap(captured.get())
    }

    private func item(_ id: String, benefits: [String] = []) -> [String: Any] {
        [
            "id": id, "aggregationExcluded": false,
            "review": ["performance": "included", "benefitIds": benefits, "memo": ""] as [String: Any]
        ]
    }

    private func confirm<Client>(
        _ items: [[String: Any]], expected: HTTPResponse.Status, csrf: Bool = true, using client: Client
    ) async throws where Client: TestClientProtocol {
        try await client.execute(
            uri: "/api/v1/transactions/bulk-review", method: .post,
            headers: managementHeaders(login: allowedLogin, json: true, mutation: csrf),
            body: httpByteBuffer(try jsonData(["items": items, "confirmSuggestions": true]))
        ) { response in
            try requireStatus(response, expected)
        }
    }

    private func setReview<Client>(
        _ id: String, benefits: [String], performance: String = "included", memo: String = "",
        onlyIfUnreviewed: Bool = false, expected: HTTPResponse.Status = .ok, using client: Client
    ) async throws where Client: TestClientProtocol {
        let payload: [String: Any] = [
            "review": ["performance": performance, "benefitIds": benefits, "memo": memo] as [String: Any],
            "aggregationExcluded": false, "onlyIfUnreviewed": onlyIfUnreviewed
        ]
        try await client.execute(
            uri: "/api/v1/transactions/\(id)", method: .patch,
            headers: managementHeaders(login: allowedLogin, mutation: true),
            body: httpByteBuffer(try jsonData(payload))
        ) { response in
            try requireStatus(response, expected)
        }
    }

    private func makeApplication(databaseURL: URL) throws -> some ApplicationProtocol {
        let store = try SQLiteEventStore(databaseURL: databaseURL)
        return try CherryPickerHTTPApplication(
            store: store,
            authorizer: TailscaleIdentityAuthorizer(allowedLogin: allowedLogin),
            codec: codec
        ).application
    }

    private func fetchCards<Client>(using client: Client) async throws -> [[String: Any]]
    where Client: TestClientProtocol {
        let captured = LockedValue<[[String: Any]]>([])
        try await client.execute(
            uri: "/api/v1/cards",
            method: .get,
            headers: managementHeaders(login: allowedLogin)
        ) { response in
            try requireStatus(response, .ok)
            captured.set(try cardObjects(from: response.body))
        }
        return captured.get()
    }

    private func fetchFirstCard<Client>(using client: Client) async throws -> [String: Any]
    where Client: TestClientProtocol {
        let cards = try await fetchCards(using: client)
        return try XCTUnwrap(cards.first)
    }

    private func fetchTransactions<Client>(
        uri: String,
        using client: Client
    ) async throws -> [[String: Any]] where Client: TestClientProtocol {
        let captured = LockedValue<[[String: Any]]>([])
        try await client.execute(
            uri: uri,
            method: .get,
            headers: managementHeaders(login: allowedLogin)
        ) { response in
            try requireStatus(response, .ok)
            captured.set(try transactionObjects(from: response.body))
        }
        return captured.get()
    }

    private func ingest<Client>(_ event: OutboxEvent, using client: Client) async throws -> String
    where Client: TestClientProtocol {
        let captured = LockedValue<String?>(nil)
        let request = try codec.encode(BatchSyncRequest(events: [event]))
        try await client.execute(
            uri: "/api/v1/events/batch",
            method: .post,
            headers: managementHeaders(login: allowedLogin, json: true),
            body: httpByteBuffer(request)
        ) { response in
            try requireStatus(response, .ok)
            let decoded = try self.codec.decode(
                BatchSyncResponse.self,
                from: Data(response.body.readableBytesView)
            )
            captured.set(decoded.results.first?.transactionID?.uuidString)
        }
        return try XCTUnwrap(captured.get())
    }

    private func makeApprovalEvent(
        id: UUID,
        capturedAt: String,
        amount: String,
        merchant: String
    ) -> OutboxEvent {
        OutboxEvent(
            eventId: id,
            capturedAt: ISO8601DateFormatter().date(from: capturedAt)!,
            originalMessage: """
            [Synthetic Fixture]
            MG카드(4775)체크승인
            \(amount)
            08/17 08:55
            \(merchant)
            """
        )
    }

    private func temporaryDatabaseURL() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("BulkTransactionReviewTests-\(UUID().uuidString)")
            .appendingPathExtension("sqlite")
        guard !FileManager.default.fileExists(atPath: url.path) else {
            throw CocoaError(.fileWriteFileExists)
        }
        return url
    }

    private func removeDatabaseFiles(at url: URL) {
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(atPath: url.path + suffix)
        }
    }
}

private final class LockedValue<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value

    init(_ value: Value) {
        self.value = value
    }

    func get() -> Value {
        lock.withLock { value }
    }

    func set(_ newValue: Value) {
        lock.withLock { value = newValue }
    }
}

private func managementHeaders(
    login: String? = nil,
    json: Bool = false,
    mutation: Bool = false
) -> HTTPFields {
    var fields: HTTPFields = [:]
    if let login {
        fields[.init("Tailscale-User-Login")!] = login
    }
    if json || mutation {
        fields[.contentType] = "application/json"
    }
    if mutation {
        fields[.init("X-CherryPicker-CSRF")!] = "same-origin"
    }
    return fields
}

private func jsonData(_ object: Any) throws -> Data {
    try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
}

private func jsonObject(from body: ByteBuffer) throws -> [String: Any] {
    try XCTUnwrap(
        JSONSerialization.jsonObject(with: Data(body.readableBytesView)) as? [String: Any]
    )
}

private func cardObjects(from body: ByteBuffer) throws -> [[String: Any]] {
    try XCTUnwrap(jsonObject(from: body)["cards"] as? [[String: Any]])
}

private func transactionObjects(from body: ByteBuffer) throws -> [[String: Any]] {
    try XCTUnwrap(jsonObject(from: body)["transactions"] as? [[String: Any]])
}

private func httpByteBuffer(_ data: Data) -> ByteBuffer {
    var buffer = ByteBufferAllocator().buffer(capacity: data.count)
    buffer.writeBytes(data)
    return buffer
}

private struct UnexpectedHTTPStatus: Error, CustomStringConvertible {
    let expected: HTTPResponse.Status
    let actual: HTTPResponse.Status

    var description: String {
        "Expected HTTP \(expected), received \(actual). The bulk review route may not be implemented yet."
    }
}

private func requireStatus(
    _ response: TestResponse,
    _ expected: HTTPResponse.Status
) throws {
    guard response.status == expected else {
        throw UnexpectedHTTPStatus(expected: expected, actual: response.status)
    }
}
