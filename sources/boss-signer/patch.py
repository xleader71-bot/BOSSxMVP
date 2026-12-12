#!/usr/bin/env python3
"""Apply BOSS Signer branding + key gate to a Feather checkout.
Run from Feather repo root: python3 patch.py <patch-dir>
GPL-3.0: licence and upstream credits are kept; branding only.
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
    ("FEATHER_PROJECT_VERSION=2.10.0", "FEATHER_PROJECT_VERSION=2.10.1"),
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

print("BOSS Signer patch applied OK")
