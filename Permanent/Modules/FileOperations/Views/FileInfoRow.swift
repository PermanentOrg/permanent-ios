//
//  FileInfoRow.swift
//  Permanent
//
//  Created by Lucian Cerbu on 28.10.2026.
//

import CoreLocation
import SwiftUI

/// A row of the Info tab. A boxed name or description is typed in place and committed when the field loses focus;
/// a boxed date or location reports a tap. A plain row is text only, except a web-only date, which reports a tap.
struct FileInfoRow: View {
    let model: FileInfoRowModel
    /// The saved place of a Location row; the row shows it on a map under its value.
    var mapCoordinates: CLLocationCoordinate2D?
    /// Gets the typed text and answers whether it was saved, so an unsaved text goes back to the value.
    var onCommit: ((String, @escaping (Bool) -> Void) -> Void)?
    var onTap: (() -> Void)?

    @State private var draft: String
    @FocusState private var isEditing: Bool
    @ScaledMetric(relativeTo: .caption) private var labelLineHeight = FileInfoRowModel.labelLineHeight
    @ScaledMetric(relativeTo: .subheadline) private var valueLineHeight = FileInfoRowModel.valueLineHeight
    @ScaledMetric(relativeTo: .subheadline) private var iconSize = FileInfoRowModel.iconSize
    @ScaledMetric(relativeTo: .caption2) private var lineLabelWidth = FileInfoRowModel.lineLabelWidth

    init(
        model: FileInfoRowModel,
        mapCoordinates: CLLocationCoordinate2D? = nil,
        onCommit: ((String, @escaping (Bool) -> Void) -> Void)? = nil,
        onTap: (() -> Void)? = nil
    ) {
        self.model = model
        self.mapCoordinates = mapCoordinates
        self.onCommit = onCommit
        self.onTap = onTap
        _draft = State(initialValue: model.value ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: FileInfoRowModel.labelGap) {
            Text(model.title)
                .font(FileInfoRowModel.labelFont)
                .foregroundColor(.white)
                .frame(minHeight: labelLineHeight)
            value
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.black)
        // One element per row; the field and its icon come apart only while the field is being edited.
        .accessibilityElement(children: isEditing ? .contain : .ignore)
        .accessibilityLabel(model.accessibilityLabel)
        .accessibilityHint(model.accessibilityHint ?? "")
        .accessibilityAddTraits(model.isButton ? .isButton : [])
        .accessibilityAction { activate() }
        .onChange(of: model.value) { draft = $0 ?? "" }
        .onChange(of: isEditing) { editing in
            if !editing { commit() }
        }
    }

    @ViewBuilder private var value: some View {
        switch model.style {
        case .plain where model.isWebOnly:
            Button { onTap?() } label: {
                HStack(alignment: .top, spacing: FileInfoRowModel.boxPadding) {
                    valueText
                    icon
                        .frame(height: valueLineHeight)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

        case .plain:
            VStack(spacing: FileInfoRowModel.mapGap) {
                valueText
                map
            }

        case .boxed:
            box
        }
    }

    @ViewBuilder private var box: some View {
        if model.isTyped {
            boxed(HStack(spacing: FileInfoRowModel.boxPadding) {
                TextField("", text: $draft, prompt: Text(model.placeholder).foregroundColor(placeholderColor))
                    .font(FileInfoRowModel.valueFont)
                    .foregroundColor(.white)
                    .tint(.white)
                    .focused($isEditing)
                    .submitLabel(.done)
                    .onSubmit { isEditing = false }
                    .frame(minHeight: valueLineHeight)
                Button { isEditing = true } label: { icon }
                    .accessibilityLabel(model.accessibilityHint ?? "")
            })
        } else {
            Button { onTap?() } label: {
                boxed(VStack(spacing: FileInfoRowModel.mapGap) {
                    HStack(alignment: .top, spacing: FileInfoRowModel.boxPadding) {
                        valueText
                        icon
                            .frame(height: valueLineHeight)
                    }
                    map
                })
            }
            .buttonStyle(.plain)
        }
    }

    /// The box around a boxed value: padding inside a rounded 1 pt border.
    private func boxed<Content: View>(_ content: Content) -> some View {
        content
            .padding(FileInfoRowModel.boxPadding)
            .contentShape(Rectangle())
            .overlay(
                RoundedRectangle(cornerRadius: FileInfoRowModel.boxCornerRadius)
                    .strokeBorder(Color.white.opacity(FileInfoRowModel.borderOpacity), lineWidth: 1)
            )
    }

    @ViewBuilder private var valueText: some View {
        if let lines = model.complexDate?.infoLines {
            VStack(alignment: .leading, spacing: FileInfoRowModel.lineGap) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    complexLine(line)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            plainValueText
        }
    }

    /// A From or To line: its caps label in a fixed column, then the date.
    private func complexLine(_ line: ComplexDateText.InfoLine) -> some View {
        HStack(spacing: 10) {
            if let label = line.label {
                Text(label.uppercased())
                    .font(FileInfoRowModel.lineLabelFont)
                    .tracking(FileInfoRowModel.lineLabelTracking)
                    .foregroundColor(placeholderColor)
                    .lineLimit(1)
                    .frame(width: lineLabelWidth, alignment: .leading)
            }
            Text(line.text)
                .font(FileInfoRowModel.valueFont)
                .foregroundColor(.white)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: valueLineHeight)
    }

    private var plainValueText: some View {
        Text(model.text)
            .font(FileInfoRowModel.valueFont)
            .foregroundColor(model.isSet ? .white : placeholderColor)
            .lineLimit(1)
            .frame(maxWidth: .infinity, minHeight: valueLineHeight, alignment: .leading)
    }

    /// Touches pass through the map, so a tap on it does what the row does.
    @ViewBuilder private var map: some View {
        if let mapCoordinates {
            InfoLocationMap(coordinates: mapCoordinates)
                .frame(height: FileInfoRowModel.mapHeight)
                .clipShape(RoundedRectangle(cornerRadius: FileInfoRowModel.mapCornerRadius))
                .allowsHitTesting(false)
        }
    }

    private var icon: some View {
        Image(systemName: model.iconName ?? "plus")
            .font(.system(size: 17))
            .foregroundColor(.white)
            .frame(width: iconSize, height: iconSize)
    }

    private var placeholderColor: Color {
        Color.white.opacity(FileInfoRowModel.placeholderOpacity)
    }

    /// What a VoiceOver double tap does on a boxed row: typed rows start editing, the others open their screen.
    private func activate() {
        guard model.isButton else { return }
        if model.isTyped {
            isEditing = true
        } else {
            onTap?()
        }
    }

    private func commit() {
        guard model.isTyped, let onCommit else { return }
        onCommit(draft) { saved in
            if !saved { draft = model.value ?? "" }
        }
    }
}
