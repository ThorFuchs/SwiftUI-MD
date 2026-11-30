// SPDX-License-Identifier: Apache-2.0
import Foundation

/// A request for an ordinary structural list marker, not a generated
/// source token, synthetic occurrence ID or already formatted counter.
public struct SemanticOrdinaryMarkerRequest: Equatable, Sendable {
    public let kind: SemanticStyleContract.StyleMarkerKind
    public let typography: SemanticTypographyValue
    public let foreground: SemanticForegroundValue
}

/// A read-only task marker request. V1 has no editable checkbox slot.
/// V2 retains actual checked state and admitted explicit paint/size.
public enum SemanticTaskMarkerRequest: Equatable, Sendable {
    case legacy(checked: Bool)
    case styled(checked: Bool, size: Double,
                foreground: SemanticStyleContract.ResolvedThemeColor,
                surface: SemanticSurfacePaint)
}

public struct SemanticListItemGeometry: Equatable, Sendable {
    public let id: PreparedNodeID
    public let originalMarker: ListDisplayMarker
    public let checked: Bool?
    public let childIDs: [PreparedNodeID]
    public let gapBefore: Double
    public let ordinaryMarker: SemanticOrdinaryMarkerRequest?
    public let taskMarker: SemanticTaskMarkerRequest?
}

public struct SemanticListGeometry: Equatable, Sendable {
    public let blockID: PreparedNodeID
    public let role: SemanticStyleContract.DocumentStyleRole
    public let tight: Bool
    public let spacing: SemanticLocalBlockSpacing
    public let indent: Double
    public let markerPosition: SemanticStyleContract.StyleMarkerPosition
    public let items: [SemanticListItemGeometry]
}

public struct SemanticQuoteGeometry: Equatable, Sendable {
    public let blockID: PreparedNodeID
    public let childIDs: [PreparedNodeID]
    public let spacing: SemanticLocalBlockSpacing
    public let railWidth: Double
    public let railColor: SemanticStyleContract.ResolvedThemeColor
    public let paddingStart: Double
    public let paddingEnd: Double
    public let paddingBlock: Double
    public let surface: SemanticSurfacePaint
}

/// Immediate logical requests from actual indexed compounds. No rendered
/// counter strings, synthetic occurrence IDs, recursive view preparation
/// or source parsing. The caller owns the later placement policy.
public enum SemanticCompoundGeometry {
    private typealias Contract = SemanticStyleContract
    private typealias Role = Contract.DocumentStyleRole

    private static func pixels(_ value: Contract.ResolvedLength) -> Double {
        value.value * (value.unit == .rem ? Contract.rootFontPixels : 1)
    }

    public static func list(_ block: BlockDisplayProjection, context: SemanticRoleContextIndex,
                            selection: SemanticStyleSelection) -> SemanticListGeometry? {
        guard case .list(let list) = block.content,
              let path = context.rolePath(for: block.id) else { return nil }
        let role: Role
        switch list.style {
        case .bullet: role = .unorderedList
        case .ordered: role = .orderedList
        }
        guard path.last == role,
              let layout = selection.resolvedMode.style(for: role)?.layout,
              let local = SemanticGeometryProjection.blockSpacing(selection: selection, role: role)
        else { return nil }
        let mode = selection.resolvedMode
        let modern = selection.snapshot.theme.profile == .markdownV2
        let markerRole: Role = role == .orderedList ? .orderedMarker : .unorderedMarker
        guard let markerKind = mode.style(for: markerRole)?.marker,
              markerKind.isAllowed(for: markerRole) else { return nil }
        let parent = path.dropLast().last
        let nested = parent == .listItem || parent == .taskListItem
        let spacing = SemanticLocalBlockSpacing(before: local.before,
            after: nested && layout.after == nil ? 0 : local.after)

        var items: [SemanticListItemGeometry] = []
        items.reserveCapacity(list.items.count)
        for (ordinal, item) in list.items.enumerated() {
            let itemRole: Role = item.checked == nil ? .listItem : .taskListItem
            let itemPath = path + [itemRole]
            guard context.rolePath(for: item.id) == itemPath else { return nil }
            // Children can include a typed rich fence with two trailing
            // roles. Check its immediate structural prefix, not a made-up
            // child role or a second source-derived traversal.
            for child in item.blocks {
                guard let childPath = context.rolePath(for: child.id),
                      childPath.count > itemPath.count,
                      childPath.starts(with: itemPath) else { return nil }
            }
            let gapRole: Role = modern && item.checked != nil ? .taskListItem : .listItem
            let gap = ordinal == 0 ? 0 : mode.style(for: gapRole)?.layout.itemSpacing.map(pixels) ?? 4
            let ordinary: SemanticOrdinaryMarkerRequest?
            if item.checked == nil || (!modern && role == .orderedList) {
                let markerPath = itemPath + [markerRole]
                guard let typography = SemanticTypographyProjection.resolve(selection: selection, rolePath: markerPath),
                      let foreground = SemanticPaintProjection.foreground(selection: selection, rolePath: markerPath)
                else { return nil }
                ordinary = .init(kind: markerKind, typography: typography, foreground: foreground)
            } else {
                ordinary = nil
            }
            let task: SemanticTaskMarkerRequest?
            if let checked = item.checked {
                if modern {
                    let taskRole: Role = checked ? .checkedMarker : .uncheckedMarker
                    guard let style = mode.style(for: taskRole),
                          let size = style.size, let foreground = style.foreground,
                          let surface = style.surface else { return nil }
                    let scaled = pixels(size) * (Double(selection.adjustments.textPercent) / 100)
                    guard scaled.isFinite, scaled > 0 else { return nil }
                    task = .styled(checked: checked, size: scaled, foreground: foreground,
                                   surface: .explicit(surface))
                } else {
                    task = .legacy(checked: checked)
                }
            } else {
                task = nil
            }
            items.append(.init(id: item.id, originalMarker: item.marker, checked: item.checked,
                childIDs: item.blocks.map(\.id), gapBefore: gap,
                ordinaryMarker: ordinary, taskMarker: task))
        }
        return .init(blockID: block.id, role: role, tight: list.tight,
            spacing: spacing, indent: layout.indent.map(pixels) ?? 24,
            markerPosition: layout.markerPosition ?? .outside, items: items)
    }

    public static func quote(_ block: BlockDisplayProjection, context: SemanticRoleContextIndex,
                             selection: SemanticStyleSelection) -> SemanticQuoteGeometry? {
        guard case .quote(let children) = block.content,
              let path = context.rolePath(for: block.id), path.last == .quote,
              let spacing = SemanticGeometryProjection.blockSpacing(selection: selection, role: .quote)
        else { return nil }
        for child in children {
            guard let childPath = context.rolePath(for: child.id),
                  childPath.count > path.count, childPath.starts(with: path) else { return nil }
        }
        return .init(blockID: block.id, childIDs: children.map(\.id), spacing: spacing,
            railWidth: 3, railColor: selection.resolvedMode.accent,
            paddingStart: 16, paddingEnd: 0, paddingBlock: 8,
            surface: SemanticPaintProjection.surface(selection: selection, role: .quote))
    }
}
