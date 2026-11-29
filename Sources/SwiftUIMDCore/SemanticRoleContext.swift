// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Snapshot-local context index derived solely from a prepared display
/// document. The document body is the text root; paper is not a text
/// ancestor. Includes displayed blocks, items, rows, cells and inline
/// leaves, not synthetic markers, inline wrappers or image-alt descendants.
/// Deferred content contributes its visible placeholder only. Traversal
/// and path length are bounded by the admitted preparation tree.
public struct SemanticRoleContextIndex: Sendable {
    public let revision: UUID
    private let paths: [PreparedNodeID: [SemanticStyleContract.DocumentStyleRole]]

    public init(_ prepared: PreparedDisplayDocument) {
        revision = prepared.revision
        var paths: [PreparedNodeID: [SemanticStyleContract.DocumentStyleRole]] = [:]
        for block in prepared.blocks {
            Self.collect(block, parent: [.body], into: &paths)
        }
        self.paths = paths
    }

    /// Foreign revisions and IDs without a displayed occurrence refuse.
    public func rolePath(for id: PreparedNodeID) -> [SemanticStyleContract.DocumentStyleRole]? {
        guard id.revision == revision else { return nil }
        return paths[id]
    }

    private typealias Role = SemanticStyleContract.DocumentStyleRole

    private static func collect(_ text: InlineTextProjection, parent: [Role],
                                into paths: inout [PreparedNodeID: [Role]]) {
        for run in text.runs {
            paths[run.id] = parent + run.semanticRolePath
        }
    }

    private static func heading(_ level: Int) -> Role {
        switch level {
        case 1: .h1
        case 2: .h2
        case 3: .h3
        case 4: .h4
        case 5: .h5
        case 6: .h6
        // Preparation already refuses invalid heading levels.
        default: .unsupportedContent
        }
    }

    private static func collect(_ block: BlockDisplayProjection, parent: [Role],
                                into paths: inout [PreparedNodeID: [Role]]) {
        let path: [Role]
        switch block.content {
        case .paragraph(let text):
            path = parent + [.paragraph]
            collect(text, parent: path, into: &paths)
        case .heading(let level, let text):
            path = parent + [heading(level)]
            collect(text, parent: path, into: &paths)
        case .quote(let children):
            path = parent + [.quote]
            for child in children {
                collect(child, parent: path, into: &paths)
            }
        case .list(let list):
            let role: Role
            switch list.style {
            case .bullet: role = .unorderedList
            case .ordered: role = .orderedList
            }
            path = parent + [role]
            for item in list.items {
                let itemPath = path + [item.checked == nil ? .listItem : .taskListItem]
                paths[item.id] = itemPath
                for child in item.blocks {
                    collect(child, parent: itemPath, into: &paths)
                }
            }
        case .table(let table):
            path = parent + [.table]
            for row in table.rows {
                let rowPath = path + [row.isHeader ? .tableHeaderRow : .tableBodyRow]
                paths[row.id] = rowPath
                for cell in row.cells {
                    let cellPath = rowPath + [row.isHeader ? .tableHeader : .tableBodyCell]
                    paths[cell.id] = cellPath
                    collect(cell.content, parent: cellPath, into: &paths)
                }
            }
        case .code(let code):
            // Keep the code fallback context. Reuse the existing typed
            // rich admission (no source scanning), catalog the rich role
            // without granting rendering capability.
            switch RichArtifactSource(code: code)?.kind {
            case .mathDisplay?: path = parent + [.code, .displayMath]
            case .mermaid?: path = parent + [.code, .diagram]
            default: path = parent + [.code]
            }
        case .mathDisplay:
            path = parent + [.displayMath]
        case .thematicBreak:
            path = parent + [.thematicBreak]
        case .deferred(let preview):
            path = parent + [preview.kind == .footnote ? .footnote : .unsupportedContent]
        }
        paths[block.id] = path
    }
}

/// Provenance of explicit inheritable text declarations, not computed
/// native typography. Nil means no explicit owner in the admitted context.
/// Relative weights, decoration painting, defaults and geometry are separate.
/// Task overlay follows the accepted NR09B native contract (list-item base);
/// the pinned CSS projector's nil task values emit inherit, not that overlay.
/// This difference is tracked for NR09D, not represented as renderer parity.
public struct SemanticTextContextDeclarations: Sendable {
    private typealias Role = SemanticStyleContract.DocumentStyleRole
    private typealias Property = SemanticStyleContract.DocumentStyleProperty
    private let owners: [Property: Role]

    public init(selection: SemanticStyleSelection,
                rolePath: [SemanticStyleContract.DocumentStyleRole]) {
        let styles = Dictionary(uniqueKeysWithValues:
            selection.resolvedMode.styles.filter { $0.role.isEditableInCurrentProfile }
                .map { ($0.role, $0) })
        let properties: [Property] = [.font, .foreground, .size, .weight, .slant]

        func local(_ role: Role) -> [Property: Role] {
            guard let style = styles[role] else { return [:] }
            let specified = style.specifiedProperties
            return Dictionary(uniqueKeysWithValues: properties.compactMap { property in
                specified.contains(property) ? (property, role) : nil
            })
        }

        var effective: [Property: Role] = [:]
        var immediate: [Property: Role] = [:]
        var previous: Role?
        for role in rolePath {
            var declarations = local(role)
            if role == .taskListItem {
                // Structural task role exists even in v1. Overlay its
                // admitted explicit values on the ordinary list-item base.
                declarations = local(.listItem).merging(declarations) { _, task in task }
            }
            if role == .paragraph,
               previous == .quote || previous == .listItem || previous == .taskListItem {
                // Direct quote/list/task parent takes precedence only for
                // its own explicit declarations. A grandparent is not a
                // direct override. Inline descendants can override again.
                declarations.merge(immediate) { _, parent in parent }
            }
            effective.merge(declarations) { _, closer in closer }
            immediate = declarations
            previous = role
        }
        owners = effective
    }

    public func sourceRole(for property: SemanticStyleContract.DocumentStyleProperty)
        -> SemanticStyleContract.DocumentStyleRole? {
        owners[property]
    }
}
