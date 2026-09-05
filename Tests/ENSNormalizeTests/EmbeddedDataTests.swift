//
//  EmbeddedDataTests.swift
//  ENSNormalizeTests
//
//  THAT fork. The embedded payloads must be byte-identical to the checked-in
//  .bin files they were generated from; otherwise a stale regeneration would
//  ship a normaliser that disagrees with its own spec.
//

import Foundation
import XCTest

@testable import ENSNormalize

final class EmbeddedDataTests: XCTestCase {

    /// Reads `Sources/ENSNormalize/data/<name>.bin` relative to this file, so the
    /// comparison is against the repository's source of truth, not a copy.
    private func checkedInBin(_ name: String) throws -> Data {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // ENSNormalizeTests/
            .deletingLastPathComponent()   // Tests/
            .deletingLastPathComponent()   // repo root
        let url = repoRoot
            .appendingPathComponent("Sources/ENSNormalize/data/\(name).bin")
        return try Data(contentsOf: url)
    }

    func testEmbeddedNFIsByteIdenticalToCheckedInBin() throws {
        let expected = try checkedInBin("nf")
        XCTAssertEqual(EmbeddedData.nf.count, EmbeddedData.nfByteCount)
        XCTAssertEqual(EmbeddedData.nf, expected)
    }

    func testEmbeddedSpecIsByteIdenticalToCheckedInBin() throws {
        let expected = try checkedInBin("spec")
        XCTAssertEqual(EmbeddedData.spec.count, EmbeddedData.specByteCount)
        XCTAssertEqual(EmbeddedData.spec, expected)
    }

    /// The shared instance must come up from embedded bytes alone — this is the
    /// path Android takes, where no resource bundle exists.
    func testSharedInstanceInitialisesFromEmbeddedBytes() throws {
        XCTAssertEqual(try ENSIP15.normalize("bRAnTlY.eTh"), "brantly.eth")
    }
}
