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
    /// A tap on the place line of a boxed Location row.
    var onPlaceTap: (() -> Void)?

    @State private var draft: String
    @FocusState private var isEditing: Bool
    @ScaledMetric(relativeTo: .caption) private var labelLineHeight = FileInfoRowModel.labelLineHeight
    @ScaledMetric(relativeTo: .subheadline) private var valueLineHeight = FileInfoRowModel.valueLineHeight
    @ScaledMetric(relativeTo: .subheadline) private var iconSize = FileInfoRowModel.iconSize
    @ScaledMetric(relativeTo: .caption2) private var lineLabelWidth = FileInfoRowModel.lineLabelWidth
    @ScaledMetric(relativeTo: .subheadline) private var valueFontLineHeight = FileInfoRowModel.valueFontLineHeight

    init(
        model: FileInfoRowModel,
        mapCoordinates: CLLocationCoordinate2D? = nil,
        onCommit: ((String, @escaping (Bool) -> Void) -> Void)? = nil,
        onTap: (() -> Void)? = nil,
        onPlaceTap: (() -> Void)? = nil
    ) {
        self.model = model
        self.mapCoordinates = mapCoordinates
        self.onCommit = onCommit
        self.onTap = onTap
        self.onPlaceTap = onPlaceTap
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
        .accessibilityElement(children: isEditing || model.hasPlaceButton ? .contain : .ignore)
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

        case .plain where model.place != nil:
            VStack(spacing: FileInfoRowModel.mapGap) {
                VStack(spacing: FileInfoRowModel.lineGap) {
                    if model.isSet { plainValueText }
                    if model.place?.isSet == true { placeText }
                }
                map
            }

        case .plain:
            VStack(spacing: FileInfoRowModel.mapGap) {
                valueText
                map
            }

        case .boxed where model.place != nil:
            locationBox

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

    /// A Location box with the place line: the coordinates, a thin line, the place and address, then the map.
    /// The two lines are two buttons; a tap on the map does what the coordinates line does.
    private var locationBox: some View {
        boxed(VStack(spacing: FileInfoRowModel.mapGap) {
            Button { onTap?() } label: {
                HStack(alignment: .top, spacing: FileInfoRowModel.boxPadding) {
                    plainValueText
                    icon
                        .frame(height: valueLineHeight)
                }
                .contentShape(Rectangle())
            }
            .accessibilityLabel(model.accessibilityLabel)
            .accessibilityHint(model.accessibilityHint ?? "")
            Rectangle()
                .fill(Color.white.opacity(FileInfoRowModel.separatorOpacity))
                .frame(height: 1)
                .accessibilityHidden(true)
            Button { onPlaceTap?() } label: {
                HStack(alignment: .top, spacing: FileInfoRowModel.placeIconGap) {
                    placeText
                    Image(systemName: model.placeIconName)
                        .font(.system(size: 17))
                        .foregroundColor(.white)
                        .frame(width: iconSize, height: valueLineHeight)
                }
                .contentShape(Rectangle())
            }
            .accessibilityLabel(model.placeAccessibilityLabel)
            .accessibilityHint(model.accessibilityHint ?? "")
            if mapCoordinates != nil {
                Button { onTap?() } label: { map }
                    .accessibilityHidden(true)
            }
        })
        .buttonStyle(.plain)
    }

    /// The place name in white over the address in grey, or the placeholder when there is no place.
    private var placeText: some View {
        let place = model.place
        return VStack(alignment: .leading, spacing: 0) {
            if let name = place?.name {
                Text(nameText(name, typed: place?.typedName))
                    .font(FileInfoRowModel.valueFont)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, minHeight: valueLineHeight, alignment: .leading)
            }
            if let address = place?.address {
                let lines = place?.addressLines ?? 1
                Text(address)
                    .font(FileInfoRowModel.valueFont)
                    .foregroundColor(placeholderColor)
                    .lineLimit(lines)
                    .lineSpacing(max(valueLineHeight - valueFontLineHeight, 0))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: CGFloat(lines) * valueLineHeight)
            }
            if place?.isSet != true {
                Text(model.placePlaceholder)
                    .font(FileInfoRowModel.valueFont)
                    .foregroundColor(placeholderColor)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, minHeight: valueLineHeight, alignment: .leading)
            }
        }
    }

    /// The name in white; a mark before or after the typed part, such as "Near", is grey as the address.
    private func nameText(_ name: String, typed: String?) -> AttributedString {
        var text = AttributedString(name)
        text.foregroundColor = .white
        guard let typed, let range = text.range(of: typed) else { return text }
        text.foregroundColor = placeholderColor
        text[range].foregroundColor = .white
        return text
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
