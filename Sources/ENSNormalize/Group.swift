//
//  Group.swift
//  ENSNormalize
//
//  Created by raffy.eth on 8/24/25.
//

public struct Group: Sendable, Hashable, CustomStringConvertible {

    public enum Kind: Sendable {
        case ascii
        case emoji
        case unrestricted
        case restricted
    }

    public let name: String
    public let kind: Kind
    let index: Int
    let cmWhitelisted: Bool
    public let primary: Set<Cp>
    public let secondary: Set<Cp>

    init(
        _ index: Int,
        _ kind: Kind,
        _ name: String,
        _ primary: Set<Cp>,
        _ secondary: Set<Cp> = [],
        _ cm: Bool = false
    ) {
        self.index = index
        self.kind = kind
        self.name = name
        self.cmWhitelisted = cm
        self.primary = primary
        self.secondary = secondary
    }

    public func contains(_ cp: Cp) -> Bool {
        return primary.contains(cp) || secondary.contains(cp)
    }

    public var description: String {
        if case .restricted = kind {
            return "Restricted[\(name)]"
        } else {
            return name
        }
    }

    // THAT fork (that-ios android-performance-510): a group is equal to and hashes as its identity, `index` and `name`.
    //
    // The synthesized conformance compared and hashed `primary` and `secondary` element by element — tens of thousands
    // of code points for the large scripts — and `Decoder.readWholes` asks `Set<Group>` for every code point of every
    // confusable, so building `ENSIP15.shared` hashed the big groups over and over: on an Android emulator about a
    // quarter of the process's CPU for its first ten seconds (simpleperf: `Set<UInt32>.hash(into:)` and SipHash), and
    // ~8 s on a mid-range device (ens-kit `ENSName.warmUp`). `group == GREEK` in each label's check compared whole sets
    // too. Every `Group` is made by the decoder (one per index, 0 ..< n, each with its own name) or is one of the two
    // special groups (index -1, "ASCII" and "Emoji"), and `init` is internal, so two groups have the same index and name
    // exactly when every field is the same: this equality is the synthesized one for every group that exists
    // (`GroupIdentityTests` checks it pair by pair over the decoded spec).
    public static func == (lhs: Group, rhs: Group) -> Bool {
        lhs.index == rhs.index && lhs.name == rhs.name
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(index)
        hasher.combine(name)
    }

}
