//
//  GroupIdentityTests.swift
//  ENSNormalizeTests
//
//  THAT fork (that-ios android-performance-510): `Group` compares and hashes as its identity (`index`, `name`) instead
//  of every field. These cells hold that equality to the field-by-field one for every pair of groups the spec decodes
//  (and the two special groups), hold the hash to the equality, and time the normalizer's construction — the cost the
//  identity removes. The normalization vectors themselves (`ENSNormalizeTests.testValidation`, `testNF`) are unchanged
//  and must still pass: they are the behaviour.
//

import Foundation
import XCTest

@testable import ENSNormalize

/// The synthesized equality, written out: every stored field.
private func fieldsEqual(_ a: Group, _ b: Group) -> Bool {
    a.index == b.index && a.name == b.name && a.kind == b.kind && a.cmWhitelisted == b.cmWhitelisted
        && a.primary == b.primary && a.secondary == b.secondary
}

public class GroupIdentityTests: XCTestCase {

    func testIdentityEqualityIsFieldEqualityForEveryGroup() {
        let spec = ENSIP15.shared
        let all = spec.groups + [spec.ASCII, spec.EMOJI, spec.LATIN, spec.GREEK]
        XCTAssertGreaterThan(spec.groups.count, 100)
        for a in all {
            for b in all {
                XCTAssertEqual(a == b, fieldsEqual(a, b), "\(a.index) \(a.name) vs \(b.index) \(b.name)")
                if a == b { XCTAssertEqual(a.hashValue, b.hashValue) }
            }
        }
    }

    func testEveryDecodedGroupHasItsOwnIdentity() {
        let spec = ENSIP15.shared
        let identities = spec.groups.map { "\($0.index)|\($0.name)" }
        XCTAssertEqual(Set(identities).count, identities.count)
        XCTAssertEqual(spec.groups.map(\.index), Array(0..<spec.groups.count))
        XCTAssertNotEqual(spec.ASCII, spec.EMOJI)
    }

    func testDecodeTwiceGivesEqualTables() {
        // A second decode of the embedded spec (not the shared one) agrees with it field by field.
        let fresh = ENSIP15(NF())
        let shared = ENSIP15.shared
        XCTAssertEqual(fresh.groups.count, shared.groups.count)
        for (a, b) in zip(fresh.groups, shared.groups) { XCTAssertTrue(fieldsEqual(a, b)) }
        XCTAssertEqual(fresh.wholes.count, shared.wholes.count)
        XCTAssertEqual(fresh.confusables.count, shared.confusables.count)
        XCTAssertEqual(fresh.possiblyValid, shared.possiblyValid)
        XCTAssertEqual(fresh.mapped, shared.mapped)
    }

    func testDifferentIdentitiesNeverShareTheirSets() {
        // Stronger than the equality needs (the synthesized equality already told groups apart by `index`): no two
        // groups of different identity carry the same primary AND secondary sets, so identity is not hiding a duplicate.
        let spec = ENSIP15.shared
        let all = spec.groups + [spec.ASCII, spec.EMOJI]
        for (i, a) in all.enumerated() {
            for b in all[(i + 1)...] where a.index != b.index || a.name != b.name {
                XCTAssertFalse(
                    a.primary == b.primary && a.secondary == b.secondary,
                    "\(a.index) \(a.name) and \(b.index) \(b.name) share their sets"
                )
            }
        }
        // The special groups' identities are their own: not each other's, not any decoded group's.
        let decoded = Set(spec.groups.map { "\($0.index)|\($0.name)" })
        for special in [spec.ASCII, spec.EMOJI] {
            XCTAssertFalse(decoded.contains("\(special.index)|\(special.name)"), special.name)
        }
        XCTAssertNotEqual("\(spec.ASCII.index)|\(spec.ASCII.name)", "\(spec.EMOJI.index)|\(spec.EMOJI.name)")
        // LATIN and GREEK are decoded groups, found by name.
        XCTAssertTrue(spec.groups.contains { fieldsEqual($0, spec.LATIN) })
        XCTAssertTrue(spec.groups.contains { fieldsEqual($0, spec.GREEK) })
    }

    /// Every label of every ENSIP-15 vector that validates: its group, and whether it is text only (no emoji token).
    private func vectorLabelGroups() throws -> [(label: [Cp], group: Group, textOnly: Bool)] {
        struct Test: Decodable { var name: String; var norm: String?; var error: Bool? }
        let spec = ENSIP15.shared
        var out: [(label: [Cp], group: Group, textOnly: Bool)] = []
        for test in try JSONDecoder().decode([Test].self, from: try readJSON("tests")) where !(test.error ?? false) {
            for label in split(explode(test.name)) {
                guard let tokens = try? spec.outputTokenize(label, false) else { continue }
                let norm = spec.flattenTokens(tokens)
                guard let group = try? spec.checkValidLabel(norm, tokens) else { continue }
                let textOnly = tokens.allSatisfy { if case .text = $0 { return true } else { return false } }
                out.append((label, group, textOnly))
            }
        }
        return out
    }

    func testGreekDecisionOnEveryVector() throws {
        // `applyNorm`'s beautify maps ξ to Ξ exactly when the label's group `== GREEK`: on every vector label the
        // identity equality decides as the field equality does, there are Greek labels to decide on, and a text-only
        // label's beautified form is its normalized form with exactly that rule applied.
        let spec = ENSIP15.shared
        let labels = try vectorLabelGroups()
        XCTAssertGreaterThan(labels.count, 1000)
        var greek = 0
        for (label, group, textOnly) in labels {
            let byIdentity = group == spec.GREEK
            XCTAssertEqual(byIdentity, fieldsEqual(group, spec.GREEK), toHexSequence(label))
            if byIdentity { greek += 1 }
            guard textOnly,
                  let beautified = try? spec.applyNorm(label, beautify: true),
                  let normalized = try? spec.applyNorm(label) else { continue }
            let expected = fieldsEqual(group, spec.GREEK) ? normalized.map { $0 == 0x3BE ? 0x39E : $0 } : normalized
            XCTAssertEqual(beautified, expected, toHexSequence(label))
        }
        XCTAssertGreaterThan(greek, 0, "no Greek label among the vectors")
        print("Greek labels among the vectors: \(greek) of \(labels.count)")
    }

    func testEmitVectorOutputsForBeforeAfterDiff() throws {
        // With ENSNORMALIZE_VECTORS_OUT set (under xcodebuild: TEST_RUNNER_ENSNORMALIZE_VECTORS_OUT), every vector's
        // normalized and beautified output (hex) or its error is written there, one line each: run at the pin and on
        // this branch and diff the two files — the outputs are byte-identical or the change is wrong.
        guard let path = ProcessInfo.processInfo.environment["ENSNORMALIZE_VECTORS_OUT"] else { return }
        struct Test: Decodable { var name: String; var norm: String?; var error: Bool? }
        var lines: [String] = []
        for test in try JSONDecoder().decode([Test].self, from: try readJSON("tests")) {
            let name = explode(test.name)
            let norm = (try? ENSIP15.shared.normalize(name)).map(toHexSequence) ?? "error"
            let beautified = (try? ENSIP15.shared.beautify(name)).map(toHexSequence) ?? "error"
            lines.append("\(toHexSequence(name))\t\(norm)\t\(beautified)")
        }
        try (lines.joined(separator: "\n") + "\n").write(toFile: path, atomically: true, encoding: .utf8)
        print("wrote \(lines.count) vector outputs to \(path)")
    }

    func testConstructionTime() {
        // Not a gate on a figure (machines differ); a record of it, and a ceiling far above the fixed cost.
        let start = Date()
        _ = ENSIP15(NF())
        let seconds = Date().timeIntervalSince(start)
        print("ENSIP15 construction: \(Int(seconds * 1000)) ms")
        XCTAssertLessThan(seconds, 10)
    }
}
