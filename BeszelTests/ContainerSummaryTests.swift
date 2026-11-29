import Foundation
import Testing
@testable import Beszel

struct ContainerSummaryTests {
    private func record(_ name: String, status: String = "Up 2 hours", health: Int = 0, updated: Int64) throws -> ContainerRecord {
        let json = """
        {"id":"\(name)","collectionId":"c","collectionName":"containers","name":"\(name)","cpu":0,"memory":0,
         "health":\(health),"status":"\(status)","system":"s","updated":\(updated)}
        """
        return try JSONDecoder().decode(ContainerRecord.self, from: Data(json.utf8))
    }

    @Test func staleRecordWithUpStatusCountsAsStopped() throws {
        // Beszel keeps a stopped container's last "Up …" status and stops updating it.
        let summary = ContainerSummary(records: [
            try record("fresh", updated: 1_000_000),
            try record("stale", updated: 1_000_000 - 240_000),
        ])
        #expect(summary.total == 2)
        #expect(summary.running == 1)
    }

    @Test func cutoffMatchesWebUI() throws {
        // containers-table.tsx keeps records less than 70 s behind the newest one.
        let summary = ContainerSummary(records: [
            try record("newest", updated: 1_000_000),
            try record("justFresh", updated: 1_000_000 - 69_999),
            try record("justStale", updated: 1_000_000 - 70_000),
        ])
        #expect(summary.running == 2)
    }

    @Test func countsUnhealthyAmongRunning() throws {
        let summary = ContainerSummary(records: [
            try record("ok", health: 2, updated: 1_000_000),
            try record("bad", health: 3, updated: 999_000),
            try record("exited", status: "Exited (0)", updated: 1_000_000),
        ])
        #expect(summary.total == 3)
        #expect(summary.running == 2)
        #expect(summary.unhealthy == 1)
    }
}
