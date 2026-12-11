import CoreLocation
import SwiftUI
import UIKit

private enum FavoriteEditDatum: String, CaseIterable, Identifiable {
    case wgs84
    case gcj02

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wgs84: return L10n.tr("manual.datum.wgs84")
        case .gcj02: return L10n.tr("manual.datum.gcj02")
        }
    }
}

/// Full editor for a saved FavoriteLocation (name, group tag, note, address, datum-aware coordinates & altitude).
struct FavoriteEditorSheet: View {
    @ObservedObject var viewModel: iRelocViewModel
    let favorite: FavoriteLocation
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var group = ""
    @State private var note = ""
    @State private var subtitle = ""
    @State private var datum: FavoriteEditDatum = .wgs84
    @State private var latText = ""
    @State private var lonText = ""
    @State private var altText = ""
    @State private var copiedToast = false

    private var previewTint: Color {
        FavoriteGroupColor.color(for: group)
    }

    private var parsedValues: (lat: Double, lon: Double, alt: Double)? {
        guard let lat = L10n.parseDouble(latText),
              let lon = L10n.parseDouble(lonText),
              lat.isFinite, lon.isFinite,
              (-90.0...90.0).contains(lat),
              (-180.0...180.0).contains(lon) else {
            return nil
        }
        let altTrimmed = altText.trimmingCharacters(in: .whitespaces)
        let alt: Double
        if altTrimmed.isEmpty {
            alt = favorite.altitude
        } else if let parsedAlt = L10n.parseDouble(altTrimmed), parsedAlt.isFinite, (-500.0...50_000.0).contains(parsedAlt) {
            alt = parsedAlt
        } else {
            return nil
        }
        return (lat, lon, alt)
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && parsedValues != nil
    }

    var body: some View {
        ZStack {
            iRelocTheme.pageBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                stickyHeader

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        previewCard
                        basicFieldsSection
                        coordinateFieldsSection
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                }

                stickyFooter
            }
        }
        .irelocOnChange(of: datum) { newDatum in
            guard let lat = L10n.parseDouble(latText),
                  let lon = L10n.parseDouble(lonText),
                  lat.isFinite, lon.isFinite,
                  (-90.0...90.0).contains(lat),
                  (-180.0...180.0).contains(lon) else { return }
            let converted: CLLocationCoordinate2D = newDatum == .gcj02
                ? CoordinateTransform.wgs84ToGCJ02(lat: lat, lon: lon)
                : CoordinateTransform.gcj02ToWGS84(lat: lat, lon: lon)
            latText = String(format: "%.6f", converted.latitude)
            lonText = String(format: "%.6f", converted.longitude)
        }
        .onAppear {
            name = favorite.name
            group = favorite.group ?? ""
            note = favorite.note ?? ""
            subtitle = favorite.subtitle ?? ""
            datum = .wgs84
            latText = String(format: "%.6f", favorite.latitude)
            lonText = String(format: "%.6f", favorite.longitude)
            altText = String(format: "%.1f", favorite.altitude)
        }
    }

    private var stickyHeader: some View {
        iRelocModalHeader(title: L10n.tr("places.edit.title"), onDismiss: { dismiss() }) {
            MapHUDIconButton(
                systemName: "checkmark",
                isActive: canSave,
                activeColor: iRelocTheme.cobaltBlue
            ) {
                saveFavorite()
            }
            .disabled(!canSave)
            .opacity(canSave ? 1.0 : 0.40)
            .accessibilityLabel(L10n.tr("common.save"))
        }
    }

    private var previewCard: some View {
        HStack(spacing: 12) {
            SettingsIconBadge(
                systemName: group.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "star.fill" : "bookmark.fill",
                color: previewTint,
                size: 40
            )

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? favorite.name : name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(iRelocTheme.onSurface)
                        .lineLimit(1)
                    let trimmedGroup = group.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmedGroup.isEmpty {
                        Text(trimmedGroup)
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(iRelocTheme.surfaceLowest, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                            .foregroundStyle(previewTint)
                    }
                }
                let hasSubtitle = !subtitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                Text(hasSubtitle ? subtitle : "\(latText), \(lonText)")
                    .font(.caption)
                    .foregroundStyle(iRelocTheme.onSurfaceVariant)
                    .lineLimit(1)
                    .environment(\.layoutDirection, hasSubtitle ? (L10n.isRTL ? .rightToLeft : .leftToRight) : .leftToRight)
            }

            Spacer(minLength: 4)

            Button {
                let cleanAlt = altText.trimmingCharacters(in: .whitespacesAndNewlines)
                let coordStr = cleanAlt.isEmpty ? "\(latText), \(lonText)" : "\(latText), \(lonText), \(cleanAlt)m"
                UIPasteboard.general.string = "\(name) (\(coordStr))"
                iRelocTheme.hapticSuccess()
                copiedToast = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    copiedToast = false
                }
            } label: {
                Image(systemName: copiedToast ? "checkmark" : "doc.on.doc")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(copiedToast ? iRelocTheme.tertiary : iRelocTheme.primary)
                    .frame(width: 34, height: 34)
                    .background(iRelocTheme.surfaceLowest, in: Circle())
                    .overlay(Circle().strokeBorder(iRelocTheme.outlineVariant.opacity(0.60), lineWidth: 0.8))
            }
            .buttonStyle(.plain)
        }
        .irelocTonalCard(cornerRadius: 18, padding: 14)
    }

    private var basicFieldsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.tr("places.edit.section.basic"))
                .font(.headline.weight(.semibold))
                .foregroundStyle(iRelocTheme.onSurface)

            VStack(spacing: 10) {
                tonalField(icon: "mappin.and.ellipse", placeholder: L10n.tr("places.name.placeholder"), text: $name)
                tonalField(icon: "tag", placeholder: L10n.tr("places.edit.group.placeholder"), text: $group)

                if !viewModel.favoriteGroups.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(viewModel.favoriteGroups, id: \.self) { existingGroup in
                                let selected = group.trimmingCharacters(in: .whitespacesAndNewlines) == existingGroup
                                let chipTint = FavoriteGroupColor.color(for: existingGroup)
                                Button {
                                    iRelocTheme.hapticLight()
                                    group = selected ? "" : existingGroup
                                } label: {
                                    Text(existingGroup)
                                        .font(.caption.weight(.medium))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(selected ? chipTint : chipTint.opacity(0.14), in: Capsule())
                                        .foregroundStyle(selected ? .white : chipTint)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                tonalField(icon: "note.text", placeholder: L10n.tr("places.edit.note.placeholder"), text: $note)
                tonalField(icon: "map", placeholder: L10n.tr("places.edit.address.placeholder"), text: $subtitle)
            }
            .irelocTonalCard(cornerRadius: 18, padding: 14)
        }
    }

    private var coordinateFieldsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.tr("manual.section.header"))
                .font(.headline.weight(.semibold))
                .foregroundStyle(iRelocTheme.onSurface)

            VStack(spacing: 10) {
                Picker(L10n.tr("manual.datum.label"), selection: $datum) {
                    ForEach(FavoriteEditDatum.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                numericField(label: L10n.tr("intent.param.latitude"), placeholder: L10n.tr("manual.lat.placeholder"), text: $latText)
                numericField(label: L10n.tr("intent.param.longitude"), placeholder: L10n.tr("manual.lon.placeholder"), text: $lonText)
                numericField(label: L10n.tr("intent.param.altitude"), placeholder: L10n.tr("manual.alt.placeholder"), text: $altText)
            }
            .irelocTonalCard(cornerRadius: 18, padding: 14)

            if parsedValues == nil {
                Text(L10n.tr("manual.footer.invalid"))
                    .font(.caption)
                    .foregroundStyle(iRelocTheme.error)
                    .padding(.horizontal, 4)
            } else {
                Text(datum == .gcj02 ? L10n.tr("manual.footer.gcj02_hint") : L10n.tr("manual.footer.hint"))
                    .font(.caption)
                    .foregroundStyle(iRelocTheme.onSurfaceVariant)
                    .padding(.horizontal, 4)
            }
        }
    }

    private var stickyFooter: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(iRelocTheme.outlineVariant.opacity(0.4))
                .frame(height: 0.5)

            iRelocLiquidGlassButton(
                title: L10n.tr("common.save"),
                systemImage: "checkmark.circle",
                disabled: !canSave
            ) {
                saveFavorite()
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 16)
        }
        .background {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(iRelocTheme.headerSurface)
        }
    }

    private func saveFavorite() {
        guard let parsed = parsedValues else { return }
        let wgs: CLLocationCoordinate2D = datum == .gcj02
            ? CoordinateTransform.gcj02ToWGS84(lat: parsed.lat, lon: parsed.lon)
            : CLLocationCoordinate2D(latitude: parsed.lat, longitude: parsed.lon)
        viewModel.updateFavorite(
            id: favorite.id,
            name: name,
            subtitle: subtitle,
            group: group,
            note: note,
            latitude: wgs.latitude,
            longitude: wgs.longitude,
            altitude: parsed.alt
        )
        iRelocTheme.hapticSuccess()
        dismiss()
    }

    private func tonalField(icon: String, placeholder: String, text: Binding<String>) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundStyle(iRelocTheme.onSurfaceVariant)
                .frame(width: 20)
            TextField(placeholder, text: text)
                .font(.subheadline)
                .foregroundStyle(iRelocTheme.onSurface)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(iRelocTheme.surfaceLowest, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(iRelocTheme.outlineVariant.opacity(0.55), lineWidth: 0.8)
        )
    }

    private func numericField(label: String, placeholder: String, text: Binding<String>) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(iRelocTheme.onSurfaceVariant)
                .lineLimit(1)
                .frame(minWidth: 72, alignment: .leading)
            TextField(placeholder, text: text)
                .keyboardType(.numbersAndPunctuation)
                .font(.subheadline.monospaced().monospacedDigit())
                .foregroundStyle(iRelocTheme.onSurface)
                .environment(\.layoutDirection, .leftToRight)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(iRelocTheme.surfaceLowest, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(iRelocTheme.outlineVariant.opacity(0.55), lineWidth: 0.8)
        )
    }
}
