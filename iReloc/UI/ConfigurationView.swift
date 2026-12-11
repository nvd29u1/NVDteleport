import SwiftUI
import UIKit

struct ConfigurationView: View {
    @ObservedObject var viewModel: iRelocViewModel
    @ObservedObject private var updateChecker = AppUpdateChecker.shared
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var copiedPrefsURL = false
    @State private var showProxyRulesSheet = false
    @State private var sharedFileItem: SharedFileItem?
    @State private var presentedRelease: AppReleaseInfo?
    @State private var updateAlertTitle = ""
    @State private var updateAlertMessage = ""
    @State private var showUpdateAlert = false
    @State private var showOpenReleasesInAlert = false

    private var durationLabel: String {
        switch Int(viewModel.durationSeconds.rounded()) {
        case 0: return L10n.tr("settings.duration.continuous")
        case 60: return L10n.format("settings.duration.seconds", 60)
        case 180: return L10n.format("settings.duration.seconds", 180)
        case 600: return L10n.format("settings.duration.seconds", 600)
        case 1800: return L10n.format("settings.duration.seconds", 1800)
        case 3600: return L10n.format("settings.duration.hours", 1)
        case 7200: return L10n.format("settings.duration.hours", 2)
        case 14400: return L10n.format("settings.duration.hours", 4)
        case 28800: return L10n.format("settings.duration.hours", 8)
        default: return L10n.format("settings.duration.seconds", Int(viewModel.durationSeconds.rounded()))
        }
    }

    var body: some View {
        ZStack {
            iRelocTheme.pageBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                stickyHeader

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 22) {
                        locationSection
                        shortcutsSection
                        appearanceSection
                        backupSection
                        aboutSection
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 18)
                }
            }
        }
        .sheet(item: $sharedFileItem) { item in
            ActivityShareSheet(url: item.url)
        }
        .sheet(isPresented: $showProxyRulesSheet) {
            AntiSnapbackRulesSheet()
        }
        .sheet(item: $presentedRelease) { release in
            ReleaseUpdateSheet(
                currentVersion: AppUpdateChecker.currentAppVersion,
                release: release,
                onDownload: { url in
                    openURL(url)
                }
            )
        }
        .alert(updateAlertTitle, isPresented: $showUpdateAlert) {
            if showOpenReleasesInAlert, let releasesURL = AppUpdateChecker.githubReleasesPageURL {
                Button(L10n.tr("settings.update.open_releases")) {
                    openURL(releasesURL)
                }
            }
            Button(L10n.tr("common.ok"), role: .cancel) {}
        } message: {
            Text(updateAlertMessage)
        }
    }

    // MARK: - Sticky Header

    private var stickyHeader: some View {
        iRelocModalHeader(title: L10n.tr("settings.title"), onDismiss: { dismiss() })
    }

    // MARK: - Section 1: Location Options

    private var locationSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle(L10n.tr("settings.section.location"))

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    SettingsIconBadge(systemName: "timer", color: iRelocTheme.primary)
                    Text(L10n.format("settings.nmea_interval", viewModel.intervalSeconds))
                        .font(.subheadline)
                        .foregroundStyle(iRelocTheme.onSurface)
                        .monospacedDigit()
                    Spacer(minLength: 4)
                    HStack(spacing: 0) {
                        Button {
                            iRelocTheme.hapticLight()
                            let next = ((viewModel.intervalSeconds - 0.5) * 2.0).rounded() / 2.0
                            viewModel.intervalSeconds = max(1.0, next)
                        } label: {
                            Image(systemName: "minus")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(iRelocTheme.onSurface.opacity(viewModel.intervalSeconds <= 1.0 ? 0.30 : 1.0))
                                .frame(width: 38, height: 32)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(viewModel.intervalSeconds <= 1.0)

                        Rectangle()
                            .fill(iRelocTheme.outlineVariant.opacity(0.50))
                            .frame(width: 0.8, height: 14)

                        Button {
                            iRelocTheme.hapticLight()
                            let next = ((viewModel.intervalSeconds + 0.5) * 2.0).rounded() / 2.0
                            viewModel.intervalSeconds = min(10.0, next)
                        } label: {
                            Image(systemName: "plus")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(iRelocTheme.onSurface.opacity(viewModel.intervalSeconds >= 10.0 ? 0.30 : 1.0))
                                .frame(width: 38, height: 32)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(viewModel.intervalSeconds >= 10.0)
                    }
                    .background(iRelocTheme.surfaceLowest, in: Capsule())
                    .overlay(Capsule().strokeBorder(iRelocTheme.outlineVariant.opacity(0.60), lineWidth: 0.8))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                rowDivider

                HStack(spacing: 12) {
                    SettingsIconBadge(systemName: "hourglass", color: iRelocTheme.primary)
                    Text(L10n.tr("settings.duration"))
                        .font(.subheadline)
                        .foregroundStyle(iRelocTheme.onSurface)
                    Spacer(minLength: 4)
                    Menu {
                        Button(L10n.tr("settings.duration.continuous")) { viewModel.durationSeconds = 0.0 }
                        Button(L10n.format("settings.duration.seconds", 60)) { viewModel.durationSeconds = 60.0 }
                        Button(L10n.format("settings.duration.seconds", 180)) { viewModel.durationSeconds = 180.0 }
                        Button(L10n.format("settings.duration.seconds", 600)) { viewModel.durationSeconds = 600.0 }
                        Button(L10n.format("settings.duration.seconds", 1800)) { viewModel.durationSeconds = 1800.0 }
                        Button(L10n.format("settings.duration.hours", 1)) { viewModel.durationSeconds = 3600.0 }
                        Button(L10n.format("settings.duration.hours", 2)) { viewModel.durationSeconds = 7200.0 }
                        Button(L10n.format("settings.duration.hours", 4)) { viewModel.durationSeconds = 14400.0 }
                        Button(L10n.format("settings.duration.hours", 8)) { viewModel.durationSeconds = 28800.0 }
                    } label: {
                        menuPickerLabel(durationLabel)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                rowDivider

                Toggle(isOn: $viewModel.gcj02CorrectionEnabled) {
                    HStack(spacing: 12) {
                        SettingsIconBadge(systemName: "globe.asia.australia.fill", color: iRelocTheme.tertiary)
                        Text(L10n.tr("settings.gcj02"))
                            .font(.subheadline)
                            .foregroundStyle(iRelocTheme.onSurface)
                    }
                }
                .tint(iRelocTheme.routeGreen)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                rowDivider

                Toggle(isOn: $viewModel.microJitterEnabled) {
                    HStack(spacing: 12) {
                        SettingsIconBadge(systemName: "dot.radiowaves.left.and.right", color: iRelocTheme.primary)
                        Text(L10n.tr("settings.micro_jitter"))
                            .font(.subheadline)
                            .foregroundStyle(iRelocTheme.onSurface)
                    }
                }
                .tint(iRelocTheme.routeGreen)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                rowDivider

                Toggle(isOn: $viewModel.backgroundLocationIndicatorEnabled) {
                    HStack(spacing: 12) {
                        SettingsIconBadge(systemName: "iphone.gen3", color: iRelocTheme.primary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.tr("settings.dynamic_island.title"))
                                .font(.subheadline)
                                .foregroundStyle(iRelocTheme.onSurface)
                            Text(
                                viewModel.backgroundLocationIndicatorEnabled
                                    ? L10n.tr("settings.dynamic_island.on_hint")
                                    : (viewModel.isAlwaysLocationAuthorized
                                        ? L10n.tr("settings.dynamic_island.off_ready")
                                        : L10n.tr("settings.dynamic_island.off_need_always"))
                            )
                            .font(.caption)
                            .foregroundStyle(
                                !viewModel.backgroundLocationIndicatorEnabled && !viewModel.isAlwaysLocationAuthorized
                                    ? iRelocTheme.amber
                                    : iRelocTheme.onSurfaceVariant
                            )
                        }
                    }
                }
                .tint(iRelocTheme.routeGreen)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                rowDivider

                HStack(spacing: 12) {
                    SettingsIconBadge(systemName: "clock.arrow.circlepath", color: iRelocTheme.primary)
                    Text(L10n.tr("settings.refresh_countdown.title"))
                        .font(.subheadline)
                        .foregroundStyle(iRelocTheme.onSurface)
                    Spacer(minLength: 4)
                    Menu {
                        ForEach(RefreshCountdownPreset.allCases) { preset in
                            Button {
                                viewModel.refreshCountdownPreset = preset
                            } label: {
                                Label(preset.title, systemImage: viewModel.refreshCountdownPreset == preset ? "checkmark" : "")
                            }
                        }
                    } label: {
                        menuPickerLabel(viewModel.refreshCountdownPreset.title)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                rowDivider

                Button {
                    iRelocTheme.hapticLight()
                    showProxyRulesSheet = true
                } label: {
                    HStack(spacing: 12) {
                        SettingsIconBadge(systemName: "shield.lefthalf.filled", color: iRelocTheme.tertiary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.tr("settings.proxy_rules.title"))
                                .font(.subheadline)
                                .foregroundStyle(iRelocTheme.onSurface)
                            Text(L10n.tr("settings.proxy_rules.subtitle"))
                                .font(.caption)
                                .foregroundStyle(iRelocTheme.onSurfaceVariant)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.forward")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(iRelocTheme.onSurfaceVariant)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                rowDivider

                HStack(spacing: 12) {
                    SettingsIconBadge(
                        systemName: "bolt.fill",
                        color: viewModel.isAlwaysLocationAuthorized ? iRelocTheme.tertiary : iRelocTheme.amberSolid
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("settings.background_mode.title"))
                            .font(.subheadline)
                            .foregroundStyle(iRelocTheme.onSurface)
                        Text(
                            viewModel.isAlwaysLocationAuthorized
                                ? L10n.tr("settings.background_mode.always")
                                : L10n.tr("settings.background_mode.upgrade_hint")
                        )
                        .font(.caption)
                        .foregroundStyle(viewModel.isAlwaysLocationAuthorized ? iRelocTheme.onSurfaceVariant : iRelocTheme.amber)
                    }
                    Spacer(minLength: 4)
                    if !viewModel.isAlwaysLocationAuthorized {
                        Button(L10n.tr("settings.background_mode.action")) {
                            viewModel.openAppSettings()
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(iRelocTheme.primary)
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(iRelocTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            sectionFooter(L10n.tr("settings.background_mode.footer"))
        }
    }

    // MARK: - Section 2: Shortcuts

    private var shortcutsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle(L10n.tr("settings.section.shortcuts"))

            VStack(spacing: 0) {
                shortcutInfoRow(
                    icon: "location.north.fill",
                    color: iRelocTheme.primary,
                    title: L10n.tr("intent.start_favorite.title"),
                    subtitle: L10n.tr("settings.shortcuts.start_summary")
                )
                rowDivider
                shortcutInfoRow(
                    icon: "point.topleft.down.curvedto.point.bottomright.up",
                    color: iRelocTheme.tertiary,
                    title: L10n.tr("intent.start_route.title"),
                    subtitle: L10n.tr("settings.shortcuts.route_summary")
                )
                rowDivider
                shortcutInfoRow(
                    icon: "number",
                    color: iRelocTheme.primary,
                    title: L10n.tr("intent.start_coord.title"),
                    subtitle: L10n.tr("settings.shortcuts.coord_summary")
                )
                rowDivider
                shortcutInfoRow(
                    icon: "stop.circle.fill",
                    color: iRelocTheme.error,
                    title: L10n.tr("intent.stop.title"),
                    subtitle: L10n.tr("settings.shortcuts.stop_summary")
                )
                rowDivider

                Button {
                    if let url = URL(string: "shortcuts://") {
                        openURL(url)
                    }
                } label: {
                    HStack(spacing: 12) {
                        SettingsIconBadge(systemName: "square.stack.3d.up.fill", color: iRelocTheme.primary)
                        Text(L10n.tr("settings.shortcuts.open_app"))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(iRelocTheme.primary)
                        Spacer()
                        Image(systemName: "arrow.up.forward")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(iRelocTheme.primary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                rowDivider

                Button {
                    UIPasteboard.general.string = "prefs:root=Privacy&path=LOCATION"
                    iRelocTheme.hapticLight()
                    copiedPrefsURL = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                        copiedPrefsURL = false
                    }
                } label: {
                    HStack(spacing: 12) {
                        SettingsIconBadge(systemName: "link", color: iRelocTheme.onSurfaceVariant)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(copiedPrefsURL ? L10n.tr("settings.shortcuts.copied") : L10n.tr("settings.shortcuts.copy_prefs_title"))
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(copiedPrefsURL ? iRelocTheme.tertiary : iRelocTheme.primary)
                            Text("prefs:root=Privacy&path=LOCATION")
                                .font(.caption.monospaced())
                                .foregroundStyle(iRelocTheme.onSurfaceVariant)
                                .lineLimit(1)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        Spacer()
                        Image(systemName: copiedPrefsURL ? "checkmark" : "doc.on.doc")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(copiedPrefsURL ? iRelocTheme.tertiary : iRelocTheme.primary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .background(iRelocTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            sectionFooter(L10n.tr("settings.shortcuts.footer"))
        }
    }

    // MARK: - Section 3: Map & Appearance

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle(L10n.tr("settings.section.appearance"))

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    SettingsIconBadge(systemName: "globe", color: iRelocTheme.primary)
                    Text(L10n.tr("settings.language"))
                        .font(.subheadline)
                        .foregroundStyle(iRelocTheme.onSurface)
                    Spacer(minLength: 4)
                    Menu {
                        ForEach(AppLanguage.allCases) { lang in
                            Button {
                                viewModel.appLanguage = lang
                            } label: {
                                Label(lang.title, systemImage: viewModel.appLanguage == lang ? "checkmark" : "")
                            }
                        }
                    } label: {
                        menuPickerLabel(viewModel.appLanguage.title)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                rowDivider

                HStack(spacing: 12) {
                    SettingsIconBadge(systemName: "circle.lefthalf.filled", color: iRelocTheme.primary)
                    Text(L10n.tr("settings.appearance"))
                        .font(.subheadline)
                        .foregroundStyle(iRelocTheme.onSurface)
                    Spacer(minLength: 4)
                    Menu {
                        ForEach(AppAppearanceMode.allCases) { m in
                            Button {
                                viewModel.appearanceMode = m
                            } label: {
                                Label(m.title, systemImage: viewModel.appearanceMode == m ? "checkmark" : "")
                            }
                        }
                    } label: {
                        menuPickerLabel(viewModel.appearanceMode.title)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                rowDivider

                HStack(spacing: 12) {
                    SettingsIconBadge(systemName: "map", color: iRelocTheme.primary)
                    Text(L10n.tr("settings.map_source"))
                        .font(.subheadline)
                        .foregroundStyle(iRelocTheme.onSurface)
                    Spacer(minLength: 4)
                    Menu {
                        ForEach(MapSource.allCases) { src in
                            Button {
                                viewModel.mapSource = src
                            } label: {
                                Label(src.title, systemImage: viewModel.mapSource == src ? "checkmark" : "")
                            }
                        }
                    } label: {
                        menuPickerLabel(viewModel.mapSource.shortTitle)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                if viewModel.mapSource == .appleNative {
                    rowDivider

                    HStack(spacing: 12) {
                        SettingsIconBadge(systemName: "square.3.layers.3d", color: iRelocTheme.primary)
                        Text(L10n.tr("settings.apple_map_style"))
                            .font(.subheadline)
                            .foregroundStyle(iRelocTheme.onSurface)
                        Spacer(minLength: 4)
                        Menu {
                            ForEach(MapDisplayStyle.allCases) { s in
                                Button {
                                    viewModel.mapStyle = s
                                } label: {
                                    Label(s.title, systemImage: viewModel.mapStyle == s ? "checkmark" : "")
                                }
                            }
                        } label: {
                            menuPickerLabel(viewModel.mapStyle.title)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .background(iRelocTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            sectionFooter(L10n.tr("settings.appearance.footer"))
        }
    }

    // MARK: - Section 4: Backup & Migration

    private var backupSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle(L10n.tr("settings.section.backup"))

            VStack(spacing: 0) {
                Button {
                    iRelocTheme.hapticLight()
                    if let url = viewModel.exportBackupArchive() {
                        sharedFileItem = SharedFileItem(url: url)
                    }
                } label: {
                    HStack(spacing: 12) {
                        SettingsIconBadge(systemName: "square.and.arrow.up", color: iRelocTheme.primary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.tr("backup.action.export"))
                                .font(.subheadline)
                                .foregroundStyle(iRelocTheme.onSurface)
                            Text(L10n.format("backup.export.summary", viewModel.favorites.count, viewModel.savedRoutes.count))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(iRelocTheme.onSurfaceVariant)
                        }
                        Spacer()
                        Image(systemName: "chevron.forward")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(iRelocTheme.onSurfaceVariant)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                rowDivider

                Button {
                    iRelocTheme.hapticLight()
                    iRelocDocumentPicker.present(kind: .backupOrGPX) { url in
                        if viewModel.importDataFile(from: url) {
                            iRelocTheme.hapticSuccess()
                        }
                    }
                } label: {
                    HStack(spacing: 12) {
                        SettingsIconBadge(systemName: "square.and.arrow.down", color: iRelocTheme.tertiary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.tr("backup.action.import_any"))
                                .font(.subheadline)
                                .foregroundStyle(iRelocTheme.onSurface)
                            Text(L10n.tr("backup.import.subtitle"))
                                .font(.caption)
                                .foregroundStyle(iRelocTheme.onSurfaceVariant)
                                .lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "chevron.forward")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(iRelocTheme.onSurfaceVariant)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .background(iRelocTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            sectionFooter(L10n.tr("settings.backup.footer"))
        }
    }

    // MARK: - Section 5: About & Website

    private var aboutSection: some View {
        let websiteURL = RLIntegrityGuard.officialWebsiteURL()
        let websiteDisplay = RLIntegrityGuard.officialWebsiteDisplay()
        return VStack(alignment: .leading, spacing: 8) {
            sectionTitle(L10n.tr("settings.section.about"))

            VStack(spacing: 0) {
                Button {
                    iRelocTheme.hapticLight()
                    if let url = websiteURL {
                        openURL(url)
                    }
                } label: {
                    HStack(spacing: 12) {
                        SettingsIconBadge(systemName: "globe", color: iRelocTheme.primary)
                        Text(L10n.tr("settings.website.title"))
                            .font(.subheadline)
                            .foregroundStyle(iRelocTheme.onSurface)
                        Spacer(minLength: 4)
                        HStack(spacing: 4) {
                            Text(websiteDisplay)
                                .font(.subheadline.weight(.medium))
                                .environment(\.layoutDirection, .leftToRight)
                            Image(systemName: "arrow.up.forward")
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(iRelocTheme.primary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                rowDivider

                Button {
                    guard !updateChecker.isChecking else { return }
                    iRelocTheme.hapticLight()
                    Task {
                        let result = await updateChecker.checkNow()
                        switch result {
                        case .updateAvailable(let release):
                            iRelocTheme.hapticSuccess()
                            presentedRelease = release
                        case .upToDate:
                            updateAlertTitle = L10n.tr("settings.update.up_to_date_title")
                            updateAlertMessage = L10n.format("settings.update.up_to_date_message", AppUpdateChecker.currentAppVersion)
                            showOpenReleasesInAlert = false
                            showUpdateAlert = true
                        case .noRelease:
                            updateAlertTitle = L10n.tr("settings.update.error_title")
                            updateAlertMessage = L10n.tr("settings.update.no_release")
                            showOpenReleasesInAlert = true
                            showUpdateAlert = true
                        case .failed(let message):
                            updateAlertTitle = L10n.tr("settings.update.error_title")
                            updateAlertMessage = message
                            showOpenReleasesInAlert = true
                            showUpdateAlert = true
                        }
                    }
                } label: {
                    HStack(spacing: 12) {
                        SettingsIconBadge(systemName: "arrow.triangle.2.circlepath", color: iRelocTheme.tertiary)
                        Text(L10n.tr("settings.update.title"))
                            .font(.subheadline)
                            .foregroundStyle(iRelocTheme.onSurface)
                        Spacer(minLength: 4)
                        if updateChecker.isChecking {
                            HStack(spacing: 6) {
                                ProgressView()
                                    .controlSize(.small)
                                Text(L10n.tr("settings.update.checking"))
                                    .font(.caption)
                                    .foregroundStyle(iRelocTheme.onSurfaceVariant)
                            }
                        } else {
                            HStack(spacing: 6) {
                                if let pending = updateChecker.availableRelease {
                                    Text("\(L10n.tr("settings.update.new_badge")) v\(pending.version)")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(pending.isForced ? iRelocTheme.amberSolid : iRelocTheme.routeGreen, in: Capsule())
                                } else {
                                    Text(AppUpdateChecker.formattedVersionLabel)
                                        .font(.subheadline.monospacedDigit())
                                        .foregroundStyle(iRelocTheme.onSurfaceVariant)
                                        .environment(\.layoutDirection, .leftToRight)
                                }
                                Image(systemName: "chevron.forward")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(iRelocTheme.onSurfaceVariant)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(updateChecker.isChecking)
            }
            .background(iRelocTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .onAppear {
            RLIntegrityGuard.attestAboutViewRendered(
                withWebsiteURL: websiteURL,
                displayDomain: websiteDisplay
            )
            viewModel.refreshIntegrityState(requireLaunchHooks: false)
        }
        .padding(.bottom, 16)
    }

    // MARK: - Helpers

    private var rowDivider: some View {
        Divider()
            .overlay(iRelocTheme.outlineVariant.opacity(0.35))
            .padding(.leading, 60)
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.headline.weight(.semibold))
            .foregroundStyle(iRelocTheme.onSurface)
    }

    private func sectionFooter(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(iRelocTheme.onSurfaceVariant)
            .padding(.horizontal, 4)
    }

    private func menuPickerLabel(_ value: String) -> some View {
        HStack(spacing: 4) {
            Text(value)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
            Image(systemName: "chevron.up.chevron.down")
                .font(.caption2.weight(.semibold))
        }
        .foregroundStyle(iRelocTheme.primary)
    }

    private func shortcutInfoRow(icon: String, color: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            SettingsIconBadge(systemName: icon, color: color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(iRelocTheme.onSurface)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(iRelocTheme.onSurfaceVariant)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

// MARK: - App Update Checker (Cloudflare Pages Functions + KV + GitHub Release Fallback)

enum AppUpdateCheckResult {
    case updateAvailable(AppReleaseInfo)
    case upToDate
    case noRelease
    case failed(String)
}

struct AppReleaseInfo: Identifiable, Equatable {
    let id = UUID()
    let version: String
    let build: Int?
    let title: String?
    let body: String
    let downloadURL: URL?
    let fallbackDownloadURL: URL?
    let publishedAt: String?
    let fileSizeBytes: Int64?
    let sha256: String?
    let isForced: Bool

    var formattedPublishedDate: String? {
        guard let publishedAt else { return nil }
        let iso = ISO8601DateFormatter()
        guard let date = iso.date(from: publishedAt) else { return nil }
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .none
        return df.string(from: date)
    }

    var formattedFileSize: String? {
        guard let bytes = fileSizeBytes, bytes > 0 else { return nil }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

private enum FlexibleLocalizedNotes: Decodable {
    case map([String: String])
    case single(String)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let dict = try? container.decode([String: String].self) {
            self = .map(dict)
        } else if let str = try? container.decode(String.self) {
            self = .single(str)
        } else {
            self = .single("")
        }
    }

    func resolvedText(for languageCode: String) -> String {
        switch self {
        case .single(let text):
            return text.trimmingCharacters(in: .whitespacesAndNewlines)
        case .map(let dict):
            let candidates = [languageCode, "zh-Hans", "en"]
            for key in candidates {
                if let val = dict[key]?.trimmingCharacters(in: .whitespacesAndNewlines), !val.isEmpty {
                    return val
                }
            }
            return dict.values.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        }
    }
}

private struct CloudflareVersionManifest: Decodable {
    let version: String
    let build: Int?
    let forceUpdate: Bool?
    let minSupportedVersion: String?
    let minIOSVersion: String?
    let title: String?
    let publishedAt: String?
    let downloadURL: String?
    let fallbackDownloadURL: String?
    let fileSizeBytes: Int64?
    let sha256: String?
    let notes: FlexibleLocalizedNotes?

    private enum CodingKeys: String, CodingKey {
        case version
        case build
        case forceUpdate = "force_update"
        case minSupportedVersion = "min_supported_version"
        case minIOSVersion = "min_ios_version"
        case title
        case publishedAt = "published_at"
        case downloadURL = "download_url"
        case fallbackDownloadURL = "fallback_download_url"
        case fileSizeBytes = "file_size_bytes"
        case sha256
        case notes
    }
}

private struct GitHubReleaseResponse: Decodable {
    let tagName: String
    let name: String?
    let body: String?
    let htmlURL: String
    let publishedAt: String?

    private enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name
        case body
        case htmlURL = "html_url"
        case publishedAt = "published_at"
    }
}

@MainActor
final class AppUpdateChecker: ObservableObject {
    static let shared = AppUpdateChecker()

    @Published private(set) var isChecking = false
    @Published var availableRelease: AppReleaseInfo?
    @Published var mandatoryRelease: AppReleaseInfo?

    private var hasCheckedOnLaunch = false

    private static var githubOwner: String { RLIntegrityGuard.officialGitHubOwner() }
    private static var githubRepo: String { RLIntegrityGuard.officialGitHubRepo() }

    static var cloudflareManifestURL: URL? {
        let host = RLIntegrityGuard.officialUpdateHost()
        let path = RLIntegrityGuard.officialUpdatePath()
        guard !host.isEmpty, !path.isEmpty else { return nil }
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = path
        return components.url
    }

    static var githubReleasesAPIURL: URL? {
        let owner = githubOwner
        let repo = githubRepo
        guard !owner.isEmpty, !repo.isEmpty else { return nil }
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.github.com"
        components.path = "/repos/\(owner)/\(repo)/releases/latest"
        return components.url
    }

    static var githubReleasesPageURL: URL? {
        let owner = githubOwner
        let repo = githubRepo
        guard !owner.isEmpty, !repo.isEmpty else { return nil }
        var components = URLComponents()
        components.scheme = "https"
        components.host = "github.com"
        components.path = "/\(owner)/\(repo)/releases"
        return components.url
    }

    static var currentAppVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    static var currentAppBuild: Int {
        Int((Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "") ?? 0
    }

    static var formattedVersionLabel: String {
        let build = (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? ""
        return build.isEmpty ? "v\(currentAppVersion)" : "v\(currentAppVersion) (\(build))"
    }

    private init() {}

    func checkOnLaunchIfNeeded() async {
        guard !hasCheckedOnLaunch else { return }
        hasCheckedOnLaunch = true
        RLIntegrityGuard.attestUpdateChecker(withManifestURL: Self.cloudflareManifestURL)
        _ = await checkNow()
    }

    @discardableResult
    func checkNow() async -> AppUpdateCheckResult {
        guard !isChecking else { return .upToDate }
        isChecking = true
        defer { isChecking = false }

        if let manifestResult = await fetchFromCloudflareManifest() {
            return applyCheckResult(manifestResult)
        }
        let githubResult = await fetchFromGitHubRelease()
        return applyCheckResult(githubResult)
    }

    private func applyCheckResult(_ result: AppUpdateCheckResult) -> AppUpdateCheckResult {
        if case .updateAvailable(let release) = result {
            availableRelease = release
            if release.isForced {
                mandatoryRelease = release
            }
        } else if case .upToDate = result {
            availableRelease = nil
            mandatoryRelease = nil
        }
        return result
    }

    private func fetchFromCloudflareManifest() async -> AppUpdateCheckResult? {
        guard let url = Self.cloudflareManifestURL else { return nil }
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 8.0
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("iReloc/\(Self.currentAppVersion)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            let manifest = try JSONDecoder().decode(CloudflareVersionManifest.self, from: data)
            let latestVersion = Self.normalizedVersion(manifest.version)
            let currentVersion = Self.normalizedVersion(Self.currentAppVersion)

            if let minIOS = manifest.minIOSVersion?.trimmingCharacters(in: .whitespacesAndNewlines), !minIOS.isEmpty {
                let deviceOS = UIDevice.current.systemVersion
                if Self.compareVersions(deviceOS, minIOS) == .orderedAscending {
                    return .upToDate
                }
            }

            let versionCmp = Self.compareVersions(latestVersion, currentVersion)
            let isNewerByBuild = (versionCmp == .orderedSame) && (manifest.build ?? 0) > Self.currentAppBuild
            guard versionCmp == .orderedDescending || isNewerByBuild else {
                return .upToDate
            }

            let belowMinSupported: Bool = {
                guard let minVer = manifest.minSupportedVersion?.trimmingCharacters(in: .whitespacesAndNewlines), !minVer.isEmpty else {
                    return false
                }
                return Self.compareVersions(currentVersion, Self.normalizedVersion(minVer)) == .orderedAscending
            }()
            let isForced = (manifest.forceUpdate == true) || belowMinSupported

            let resolvedNotes = manifest.notes?.resolvedText(for: L10n.resolvedLanguageCode) ?? ""
            let primaryURL = manifest.downloadURL
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .flatMap { $0.isEmpty ? nil : URL(string: $0, relativeTo: url)?.absoluteURL }
                ?? Self.githubReleasesPageURL
            let fallbackURL = manifest.fallbackDownloadURL
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .flatMap { $0.isEmpty ? nil : URL(string: $0, relativeTo: url)?.absoluteURL }

            let info = AppReleaseInfo(
                version: latestVersion,
                build: manifest.build,
                title: manifest.title?.trimmingCharacters(in: .whitespacesAndNewlines),
                body: resolvedNotes,
                downloadURL: primaryURL,
                fallbackDownloadURL: (fallbackURL != primaryURL) ? fallbackURL : nil,
                publishedAt: manifest.publishedAt,
                fileSizeBytes: manifest.fileSizeBytes,
                sha256: manifest.sha256,
                isForced: isForced
            )
            return .updateAvailable(info)
        } catch {
            return nil
        }
    }

    private func fetchFromGitHubRelease() async -> AppUpdateCheckResult {
        guard let apiURL = Self.githubReleasesAPIURL else {
            return .failed(L10n.tr("settings.update.error_title"))
        }
        var request = URLRequest(url: apiURL)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 12.0
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("iReloc/\(Self.currentAppVersion)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                return .failed(L10n.tr("settings.update.error_title"))
            }
            if http.statusCode == 404 {
                return .noRelease
            }
            guard (200...299).contains(http.statusCode) else {
                return .failed("HTTP \(http.statusCode)")
            }
            let decoded = try JSONDecoder().decode(GitHubReleaseResponse.self, from: data)
            let latestVersion = Self.normalizedVersion(decoded.tagName)
            let currentVersion = Self.normalizedVersion(Self.currentAppVersion)
            guard Self.compareVersions(latestVersion, currentVersion) == .orderedDescending else {
                return .upToDate
            }
            let info = AppReleaseInfo(
                version: latestVersion,
                build: nil,
                title: decoded.name?.trimmingCharacters(in: .whitespacesAndNewlines),
                body: decoded.body?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
                downloadURL: URL(string: decoded.htmlURL) ?? Self.githubReleasesPageURL,
                fallbackDownloadURL: nil,
                publishedAt: decoded.publishedAt,
                fileSizeBytes: nil,
                sha256: nil,
                isForced: false
            )
            return .updateAvailable(info)
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    private static func normalizedVersion(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("v") || s.hasPrefix("V") {
            s.removeFirst()
        }
        if let dash = s.firstIndex(of: "-") {
            s = String(s[..<dash])
        }
        return s
    }

    private static func compareVersions(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let lParts = lhs.split(separator: ".").map { Int($0) ?? 0 }
        let rParts = rhs.split(separator: ".").map { Int($0) ?? 0 }
        let count = max(lParts.count, rParts.count)
        for idx in 0..<count {
            let l = idx < lParts.count ? lParts[idx] : 0
            let r = idx < rParts.count ? rParts[idx] : 0
            if l < r { return .orderedAscending }
            if l > r { return .orderedDescending }
        }
        return .orderedSame
    }
}

struct ReleaseUpdateSheet: View {
    let currentVersion: String
    let release: AppReleaseInfo
    let onDownload: (URL) -> Void
    @Environment(\.dismiss) private var dismiss

    private var formattedNotes: AttributedString? {
        guard !release.body.isEmpty else { return nil }
        return try? AttributedString(
            markdown: release.body,
            options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )
    }

    var body: some View {
        ZStack {
            iRelocTheme.pageBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                if release.isForced {
                    Text(L10n.tr("settings.update.forced_title"))
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(iRelocTheme.onSurface)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                        .background {
                            Rectangle()
                                .fill(.ultraThinMaterial)
                                .overlay(iRelocTheme.headerSurface)
                        }
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(iRelocTheme.outlineVariant.opacity(0.4))
                                .frame(height: 0.5)
                        }
                } else {
                    iRelocModalHeader(title: L10n.tr("settings.update.available_title"), onDismiss: { dismiss() })
                }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        if release.isForced {
                            HStack(spacing: 10) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(iRelocTheme.amberSolid)
                                Text(L10n.tr("settings.update.forced_banner"))
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(iRelocTheme.onSurface)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(iRelocTheme.amberSolid.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(iRelocTheme.amberSolid.opacity(0.32), lineWidth: 0.85)
                            )
                        }

                        HStack(spacing: 12) {
                            SettingsIconBadge(
                                systemName: "arrow.down.circle.fill",
                                color: release.isForced ? iRelocTheme.amberSolid : iRelocTheme.tertiary,
                                size: 42
                            )
                            VStack(alignment: .leading, spacing: 4) {
                                Text((release.title?.isEmpty == false) ? release.title! : "v\(release.version)")
                                    .font(.headline.weight(.semibold))
                                    .foregroundStyle(iRelocTheme.onSurface)
                                HStack(spacing: 6) {
                                    Text("v\(currentVersion) → v\(release.version)")
                                        .font(.caption.monospacedDigit().weight(.medium))
                                        .foregroundStyle(iRelocTheme.primary)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(iRelocTheme.skyBlue.opacity(0.15), in: Capsule())
                                        .environment(\.layoutDirection, .leftToRight)

                                    if let sizeText = release.formattedFileSize {
                                        Text(sizeText)
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(iRelocTheme.onSurfaceVariant)
                                    }

                                    if let dateText = release.formattedPublishedDate {
                                        Text(dateText)
                                            .font(.caption)
                                            .foregroundStyle(iRelocTheme.onSurfaceVariant)
                                    }
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        .irelocTonalCard(cornerRadius: 18, padding: 14)

                        VStack(alignment: .leading, spacing: 8) {
                            Text(L10n.tr("settings.update.notes_header"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(iRelocTheme.onSurfaceVariant)
                                .padding(.horizontal, 4)

                            Group {
                                if let attributed = formattedNotes {
                                    Text(attributed)
                                } else if !release.body.isEmpty {
                                    Text(release.body)
                                } else {
                                    Text(L10n.tr("settings.update.notes_empty"))
                                        .foregroundStyle(iRelocTheme.onSurfaceVariant)
                                }
                            }
                            .font(.subheadline)
                            .foregroundStyle(iRelocTheme.onSurface)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .irelocTonalCard(cornerRadius: 18, padding: 14)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 18)
                }

                VStack(spacing: 10) {
                    iRelocLiquidGlassButton(
                        title: L10n.tr("settings.update.download"),
                        systemImage: "arrow.up.forward.app.fill"
                    ) {
                        if !release.isForced {
                            dismiss()
                        }
                        if let url = release.downloadURL ?? AppUpdateChecker.githubReleasesPageURL {
                            onDownload(url)
                        }
                    }

                    if let fallbackURL = release.fallbackDownloadURL {
                        Button {
                            onDownload(fallbackURL)
                        } label: {
                            Text(L10n.tr("settings.update.fallback_download"))
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(iRelocTheme.primary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    if !release.isForced {
                        Button {
                            dismiss()
                        } label: {
                            Text(L10n.tr("settings.update.later"))
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(iRelocTheme.onSurfaceVariant)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 16)
            }
        }
        .interactiveDismissDisabled(release.isForced)
    }
}
