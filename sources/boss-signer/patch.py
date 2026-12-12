#!/usr/bin/env python3
"""Apply BOSS Signer branding + key gate to a Feather checkout.
Run from Feather repo root: python3 patch.py <patch-dir>
GPL-3.0: LICENSE files kept and a nameless licence line stays in About.
"""
import base64, pathlib, shutil, sys

patch_dir = pathlib.Path(sys.argv[1]).resolve()
root = pathlib.Path.cwd()

def edit(rel, replacements, required=True):
    p = root / rel
    t = p.read_text()
    for old, new in replacements:
        if old not in t:
            if required:
                raise SystemExit(f"PATCH FAILED: {old[:80]!r} not found in {rel}")
            continue
        t = t.replace(old, new)
    p.write_text(t)
    print("patched", rel)

# 1) Display name BOSS Signer (bundle ID unchanged), version bump
edit("Feather.xcodeproj/project.pbxproj", [
    ("INFOPLIST_KEY_CFBundleDisplayName = Feather;", "INFOPLIST_KEY_CFBundleDisplayName = \"BOSS Signer\";"),
])
edit("Feather.xcconfig", [
    ("FEATHER_PROJECT_VERSION=2.10.0", "FEATHER_PROJECT_VERSION=2.10.2"),
], required=False)

# 2) Force dark + neon tint defaults in app entry, wrap root in key gate
edit("Feather/FeatherApp.swift", [
    ("\t\tWindowGroup {\n\t\t\tVStack {",
     "\t\tWindowGroup {\n\t\t\tBossKeyGate {\n\t\t\tVStack {"),
    # close BossKeyGate after the .onAppear block of the root VStack:
    # the onAppear ends with tint line, then \t\t\t}\n\t\t}\n\t} (WindowGroup/body)
    ("""				UIApplication.topViewController()?.view.window?.tintColor = UIColor(Color(hex: UserDefaults.standard.string(forKey: "Feather.userTintColor") ?? "#848ef9"))
			}
		}
	}""",
     """				UIApplication.topViewController()?.view.window?.tintColor = UIColor(Color(hex: UserDefaults.standard.string(forKey: "Feather.userTintColor") ?? "#1a9cff"))
			}
			}
		}
	}"""),
    ("""				if let style = UIUserInterfaceStyle(rawValue: UserDefaults.standard.integer(forKey: "Feather.userInterfaceStyle")) {
					UIApplication.topViewController()?.view.window?.overrideUserInterfaceStyle = style
				}""",
     """				// BOSS Signer: neon blue/black glass is dark by design.
				UIApplication.topViewController()?.view.window?.overrideUserInterfaceStyle = .dark"""),
])

# 3) Neon tint as the default everywhere Feather defaults its accent
for rel in [
    "Feather/Views/Common/FRAppIconView.swift",
    "Feather/Views/Settings/Appearance/AppearanceTintColorView.swift",
    "Feather/Views/Settings/Appearance/AppearanceView.swift",
]:
    p = root / rel
    if p.exists():
        t = p.read_text().replace('"#848ef9"', '"#1a9cff"')
        p.write_text(t)
        print("tint default -> neon in", rel)

# 4) Info.plist: dark appearance
edit("Feather/Resources/Info.plist", [
    ("\t<key>UIFileSharingEnabled</key>",
     "\t<key>UIUserInterfaceStyle</key>\n\t<string>Dark</string>\n\t<key>UIFileSharingEnabled</key>"),
])

# 5) Key gate source + banner (file-system-synchronized group picks both up)
shutil.copy(patch_dir / "BossKeyGate.swift", root / "Feather/BossKeyGate.swift")
banner = base64.b64decode((patch_dir / "BossBanner.jpg.b64").read_bytes())
(root / "Feather/Resources/BossBanner.jpg").write_bytes(banner)
print("gate + banner installed")

# 6) App icon: crown on blue/black glass at every icon slot present
icon = base64.b64decode((patch_dir / "icon.png.b64").read_bytes())
icon_targets = [
    "Feather/Resources/Assets.xcassets/AppIcon.appiconset/feather.png",
    "Feather/Resources/Assets.xcassets/AppIcon.appiconset/feather_dark.png",
    "Feather/Resources/Assets.xcassets/AppIcon.appiconset/feather_tint.png",
    "Feather/Resources/Assets.xcassets/Glyph.imageset/feather.png",
    "Feather/Resources/AppIcon.icon/Assets/feather.png",
    "Feather/Resources/AppIcon.icon/Assets/feather 5.png",
]
for rel in icon_targets:
    p = root / rel
    if p.exists():
        p.write_bytes(icon)
        print("icon ->", rel)

# 7) Home tab: neon glass home screen (BossHomeView.swift)
shutil.copy(patch_dir / "BossHomeView.swift", root / "Feather/BossHomeView.swift")
print("home view installed")

edit("Feather/Views/TabView/TabEnum.swift", [
    ("enum TabEnum: String, CaseIterable, Hashable {\n\tcase sources",
     "enum TabEnum: String, CaseIterable, Hashable {\n\tcase home\n\tcase sources"),
    ('\t\tcase .sources:     \treturn .localized("Sources")',
     '\t\tcase .home:    \t\treturn .localized("Home")\n\t\tcase .sources:     \treturn .localized("Sources")'),
    ('\t\tcase .sources: \t\treturn "globe.desk"',
     '\t\tcase .home: \t\treturn "house.fill"\n\t\tcase .sources: \t\treturn "globe.desk"'),
    ("\t\tswitch tab {\n\t\tcase .sources: SourcesView()",
     "\t\tswitch tab {\n\t\tcase .home: BossHomeView()\n\t\tcase .sources: SourcesView()"),
    ("\t\treturn [\n\t\t\t.sources,",
     "\t\treturn [\n\t\t\t.home,\n\t\t\t.sources,"),
])

# Tab switching from Home cards (BossSelectTab notification, object = rawValue)
(root / "Feather/Views/TabView/Bars/TabbarView.swift").write_text('''//
//  TabbarView.swift
//  Feather (BOSS Signer fork, GPL-3.0 — see LICENSE)
//

import SwiftUI

struct TabbarView: View {
\t@State private var selectedTab: TabEnum = .home

\tvar body: some View {
\t\tTabView(selection: $selectedTab) {
\t\t\tForEach(TabEnum.defaultTabs, id: \\.hashValue) { tab in
\t\t\t\tTabEnum.view(for: tab)
\t\t\t\t\t.tabItem {
\t\t\t\t\t\tLabel(tab.title, systemImage: tab.icon)
\t\t\t\t\t}
\t\t\t\t\t.tag(tab)
\t\t\t}
\t\t}
\t\t.onReceive(NotificationCenter.default.publisher(for: Notification.Name("BossSelectTab"))) { note in
\t\t\tif let raw = note.object as? String, let tab = TabEnum(rawValue: raw) {
\t\t\t\tselectedTab = tab
\t\t\t}
\t\t}
\t}
}
''')
print("patched TabbarView (home first + card switching)")

edit("Feather/Views/TabView/Bars/ExtendedTabbarView.swift", [
    ("\t@State private var _isAddingPresenting = false",
     "\t@State private var _isAddingPresenting = false\n\t@State private var _selectedTab: String = TabEnum.home.rawValue"),
    ("\t\tTabView {", "\t\tTabView(selection: $_selectedTab) {"),
    ("\t\t\t\tTab(tab.title, systemImage: tab.icon) {\n\t\t\t\t\tTabEnum.view(for: tab)\n\t\t\t\t}\n\t\t\t}\n\t\t\t\n\t\t\tForEach(TabEnum.customizableTabs",
     "\t\t\t\tTab(tab.title, systemImage: tab.icon, value: tab.rawValue) {\n\t\t\t\t\tTabEnum.view(for: tab)\n\t\t\t\t}\n\t\t\t}\n\t\t\t\n\t\t\tForEach(TabEnum.customizableTabs"),
    ("\t\t\t\tTab(tab.title, systemImage: tab.icon) {\n\t\t\t\t\tTabEnum.view(for: tab)\n\t\t\t\t}\n\t\t\t\t.customizationID",
     "\t\t\t\tTab(tab.title, systemImage: tab.icon, value: tab.rawValue) {\n\t\t\t\t\tTabEnum.view(for: tab)\n\t\t\t\t}\n\t\t\t\t.customizationID"),
    ('Tab(.localized("All Repositories"), systemImage: "globe.desk") {',
     'Tab(.localized("All Repositories"), systemImage: "globe.desk", value: "sources-all") {'),
    ("\t\t\t\t\tTab {\n\t\t\t\t\t\tNavigationStack {",
     '\t\t\t\t\tTab(value: "source-\\(source.objectID.uriRepresentation().absoluteString)") {\n\t\t\t\t\t\tNavigationStack {'),
    ("\t\t.tabViewCustomization($customization)",
     """\t\t.tabViewCustomization($customization)
\t\t.onReceive(NotificationCenter.default.publisher(for: Notification.Name("BossSelectTab"))) { note in
\t\t\tif let raw = note.object as? String {
\t\t\t\t_selectedTab = raw
\t\t\t}
\t\t}"""),
])

# 8) About: BOSS Signer title, credits = BOSSxMVP only, no sponsors,
#    nameless GPL licence line kept (LICENSE files untouched).
(root / "Feather/Views/Settings/About/AboutView.swift").write_text('''//
//  AboutView.swift
//  BOSS Signer (Feather fork, GPL-3.0 — see LICENSE)
//

import SwiftUI
import NimbleViews
import NimbleJSON

struct AboutView: View {
\tprivate var neon: Color { Color(red: 0.10, green: 0.62, blue: 1.0) }

\tvar body: some View {
\t\tNBList(.localized("About")) {
\t\t\tSection {
\t\t\t\tVStack {
\t\t\t\t\tFRAppIconView(size: 72)

\t\t\t\t\tText("BOSS Signer")
\t\t\t\t\t\t.font(.largeTitle)
\t\t\t\t\t\t.bold()
\t\t\t\t\t\t.foregroundColor(neon)

\t\t\t\t\tHStack(spacing: 4) {
\t\t\t\t\t\tText(.localized("Version"))
\t\t\t\t\t\tText(Bundle.main.version)
\t\t\t\t\t}
\t\t\t\t\t.font(.footnote)
\t\t\t\t\t.foregroundColor(.secondary)
\t\t\t\t}
\t\t\t}
\t\t\t.frame(maxWidth: .infinity)
\t\t\t.listRowBackground(EmptyView())

\t\t\tNBSection(.localized("Credits")) {
\t\t\t\tButton {
\t\t\t\t\tUIApplication.open("https://www.tiktok.com/@hxdi_012")
\t\t\t\t} label: {
\t\t\t\t\tHStack(spacing: 18) {
\t\t\t\t\t\tZStack {
\t\t\t\t\t\t\tCircle()
\t\t\t\t\t\t\t\t.fill(Color(red: 0.01, green: 0.07, blue: 0.20))
\t\t\t\t\t\t\t\t.overlay(Circle().stroke(neon.opacity(0.8), lineWidth: 1))
\t\t\t\t\t\t\tImage(systemName: "crown.fill")
\t\t\t\t\t\t\t\t.font(.system(size: 20, weight: .bold))
\t\t\t\t\t\t\t\t.foregroundColor(neon)
\t\t\t\t\t\t}
\t\t\t\t\t\t.frame(width: 45, height: 45)

\t\t\t\t\t\tVStack(alignment: .leading, spacing: 2) {
\t\t\t\t\t\t\tText("BOSSxMVP")
\t\t\t\t\t\t\t\t.font(.headline)
\t\t\t\t\t\t\t\t.foregroundColor(.primary)
\t\t\t\t\t\t\tText("Developer · @hxdi_012")
\t\t\t\t\t\t\t\t.font(.subheadline)
\t\t\t\t\t\t\t\t.foregroundColor(.secondary)
\t\t\t\t\t\t}

\t\t\t\t\t\tSpacer()

\t\t\t\t\t\tImage(systemName: "arrow.up.right")
\t\t\t\t\t\t\t.foregroundColor(.secondary.opacity(0.65))
\t\t\t\t\t}
\t\t\t\t}
\t\t\t}

\t\t\tNBSection(.localized("Licence")) {
\t\t\t\tText("Based on open-source software (GPL-3.0)")
\t\t\t\t\t.foregroundColor(.secondary)
\t\t\t}
\t\t}
\t}
}
''')
print("patched AboutView (BOSS Signer, BOSSxMVP credit only, licence line)")

# 9) Settings: no upstream donation/GitHub links, About label branded
edit("Feather/Views/Settings/SettingsView.swift", [
    ('\tprivate let _donationsUrl = "https://github.com/sponsors/claration"\n\tprivate let _githubUrl = "https://github.com/claration/Feather"',
     '\tprivate let _tiktokUrl = "https://www.tiktok.com/@hxdi_012"'),
    ("""\t\t\t\t#if !NIGHTLY && !DEBUG
\t\t\t\t\tSettingsDonationCellView(site: _donationsUrl)
\t\t\t\t#endif
""", ""),
    ('Text(verbatim: .localized("About %@", arguments: Bundle.main.name))',
     'Text(verbatim: "About BOSS Signer")'),
    ("""\t\t\tButton(.localized("Submit Feedback"), systemImage: "safari") {
\t\t\t\tUIApplication.open(URL(string: "\\(_githubUrl)/issues/new/choose")!)
\t\t\t}
\t\t\tButton(.localized("GitHub Repository"), systemImage: "safari") {
\t\t\t\tUIApplication.open(_githubUrl)
\t\t\t}""",
     """\t\t\tButton("BOSSxMVP on TikTok", systemImage: "music.note") {
\t\t\t\tUIApplication.open(_tiktokUrl)
\t\t\t}"""),
    ('Text(.localized("If any issues occur within the app please report it via the GitHub repository. When submitting an issue, make sure to submit detailed information."))',
     'Text("Made by BOSSxMVP. Follow @hxdi_012 on TikTok for updates and keys.")'),
])

print("BOSS Signer patch applied OK")
