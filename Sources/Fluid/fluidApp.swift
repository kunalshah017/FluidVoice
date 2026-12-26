//
//  fluidApp.swift
//  fluid
//
//  Created by Barathwaj Anandan on 7/30/25.
//

import AppKit
import ApplicationServices
import SwiftUI

@main
struct FluidApp: App {
    @StateObject private var menuBarManager = MenuBarManager()
    @ObservedObject private var settings = SettingsStore.shared
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup(id: "main") {
            #if DEBUG
            if ProcessInfo.processInfo.environment["FLUIDVOICE_MIC_PHASE1"] != nil
                || ProcessInfo.processInfo.environment["FLUIDVOICE_VPIO_ACOUSTIC"] == "1"
            {
                Color.clear
            } else {
                self.applicationContent
            }
            #else
            self.applicationContent
            #endif
        }
        .defaultSize(width: 1000, height: 700)
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings...") {
                    self.menuBarManager.openPreferencesFromUI()
                }
                .keyboardShortcut(",", modifiers: .command)
            }
            CommandGroup(after: .textEditing) {
                Button("Find") {
                    NotificationCenter.default.post(name: .sidebarSearchFocusRequested, object: nil)
                }
                .keyboardShortcut("f", modifiers: .command)
            }
            CommandGroup(replacing: .appTermination) {
                QuitCommand()
            }
        }
    }

    private var applicationContent: some View {
        AdaptiveAppTheme(accent: self.settings.accentColor) {
            ContentView()
                .environmentObject(self.menuBarManager)
                // Resolve the singleton only when the normal application content branch is built.
                // The DEBUG C2 autorun branch returns Color.clear before this view is evaluated.
                .environmentObject(AppServices.shared)
        }
    }
}

/// Only the menu command changes: logout, updates and restarts still need terminate to quit.
private struct QuitCommand: View {
    @ObservedObject private var settings = SettingsStore.shared

    var body: some View {
        Button(self.settings.commandQClosesWindow ? "Close to Menu Bar" : "Quit FluidVoice") {
            if self.settings.commandQClosesWindow {
                self.closeMainWindow()
            } else {
                NSApp.terminate(nil)
            }
        }
        .keyboardShortcut("q", modifiers: .command)
    }

    /// macOS keeps focus on a menu bar app after its last window closes, so hand it to the window below.
    private func closeMainWindow() {
        guard let window = NSApp.mainWindow else { return }
        let closedNumber = window.windowNumber
        window.performClose(nil)
        // An open sheet can refuse the close.
        guard !window.isVisible else { return }

        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        let below = windows.first {
            $0[kCGWindowLayer as String] as? Int == 0 && $0[kCGWindowNumber as String] as? Int != closedNumber
        }
        guard let pid = below?[kCGWindowOwnerPID as String] as? pid_t else { return }
        // Does nothing when the window below is another FluidVoice window.
        TypingService.activateAppForRecovery(pid: pid)
    }
}
