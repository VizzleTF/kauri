import AppKit
import Sharing
import SwiftUI
import UniformTypeIdentifiers

struct ExcludedApplicationsSettingsView: View {
    @Shared(.excludedApplications)
    private var applications

    @State
    private var selection: Set<String> = []
    @State
    private var isImporting = false

    private var canRemoveSelection: Bool {
        !selection.isDisjoint(with: applications.map(\.identifier))
    }

    @Environment(\.palette)
    private var palette

    var body: some View {
        SettingsPage(SettingsPane.excludedApplications.title) {
            SettingsCard(.Settings.excludedApplications) {
                SettingsBlock(top: 6, bottom: 10) {
                    list
                }
                SettingsBlock(top: 12, bottom: 14) {
                    HStack(spacing: 8) {
                        Button {
                            isImporting = true
                        } label: {
                            Label(.Settings.addApps, systemImage: "plus")
                        }
                        .buttonStyle(KauriButtonStyle(kind: .primary))
                        Button(action: removeSelection) {
                            Label(.Settings.remove, systemImage: "minus")
                        }
                        .buttonStyle(KauriButtonStyle(kind: .destructive))
                        .disabled(!canRemoveSelection)
                    }
                }
            }
        }
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: [.applicationBundle],
            allowsMultipleSelection: true,
            onCompletion: handleImport
        )
        .fileDialogDefaultDirectoryIfAvailable(
            FileManager.default.urls(for: .applicationDirectory, in: .localDomainMask).first
        )
    }

    private var list: some View {
        ScrollView {
            VStack(spacing: 2) {
                ForEach(applications, id: \.identifier) { application in
                    ApplicationSettingsRow(
                        application: application,
                        isSelected: selection.contains(application.identifier)
                    )
                    .onTapGesture { select(application.identifier) }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 320)
        .accessibilityLabel(Text(.Settings.excludedApplications))
        .overlay {
            if applications.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "app.dashed")
                        .font(.largeTitle)
                        .accessibilityHidden(true)
                    Text(.Settings.noExcludedApps)
                        .font(.headline)
                    Text(.Settings.addAnAppToStopSavingItsClipboardHistory)
                        .font(.system(size: 12))
                }
                .foregroundStyle(Color(nsColor: palette.text2))
                .multilineTextAlignment(.center)
                .padding()
                .allowsHitTesting(false)
            }
        }
        .focusable()
        .onDeleteCommand(perform: removeSelection)
    }

    /// Click selects one app; Command-click adds or removes it, as in a native list.
    private func select(_ identifier: String) {
        if NSEvent.modifierFlags.contains(.command) {
            if selection.contains(identifier) {
                selection.remove(identifier)
            } else {
                selection.insert(identifier)
            }
        } else {
            selection = [identifier]
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        guard case let .success(urls) = result else { return }
        var additions: [ApplicationInformation] = []
        for url in urls {
            let hasAccess = url.startAccessingSecurityScopedResource()
            defer {
                if hasAccess {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            guard let info = Bundle(url: url)?.infoDictionary,
                  let application = ApplicationInformation(info: info as [String: AnyObject]) else {
                continue
            }
            additions.append(application)
        }
        $applications.withLock { applications in
            for application in additions where !applications.contains(where: { $0.identifier == application.identifier }) {
                applications.append(application)
            }
        }
        selection.removeAll()
    }

    private func removeSelection() {
        $applications.withLock { $0.removeAll { selection.contains($0.identifier) } }
        selection.removeAll()
    }
}

private struct ApplicationSettingsRow: View {
    let application: ApplicationInformation
    let isSelected: Bool

    @Environment(\.palette)
    private var palette

    private var icon: NSImage {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: application.identifier) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSWorkspace.shared.icon(for: .applicationBundle)
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: icon)
                .resizable()
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(application.name)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(Color(nsColor: isSelected ? palette.pillText : palette.text))
                Text(application.identifier)
                    .font(.system(size: 11))
                    .foregroundStyle(Color(nsColor: isSelected && palette.look == .onyx ? palette.pillText.withAlphaComponent(0.7) : palette.text2))
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: Palette.smallRadius, style: .continuous)
                .fill(Color(nsColor: isSelected ? palette.pill : .clear))
        )
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

private extension View {
    @ViewBuilder
    func fileDialogDefaultDirectoryIfAvailable(_ directory: URL?) -> some View {
        if #available(macOS 14.0, *) {
            fileDialogDefaultDirectory(directory)
        } else {
            self
        }
    }
}
