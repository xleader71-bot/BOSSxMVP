//
//  BossKeyGate.swift
//  BOSS Signer (Feather fork, GPL-3.0 — see LICENSE)
//
//  Online key gate for BOSSxMVP keys. Keys are created/revoked by the owner
//  in his panel; the app checks online, keys are device-locked, and a
//  72-hour offline grace applies only after a previous successful check.
//  A revoked/expired answer never gets grace.
//

import SwiftUI
import UIKit

struct BossKeyGate<Content: View>: View {
	private let content: () -> Content

	@State private var unlocked = false
	@State private var checking = false
	@State private var keyText: String = UserDefaults.standard.string(forKey: BossKeys.storedKeyPref) ?? ""
	@State private var status: String = "Your key is checked online and locked to this device."
	@State private var statusIsError = false

	init(@ViewBuilder content: @escaping () -> Content) {
		self.content = content
	}

	var body: some View {
		Group {
			if unlocked {
				content()
			} else {
				gate
			}
		}
		.preferredColorScheme(.dark)
		.task {
			if !unlocked, let stored = UserDefaults.standard.string(forKey: BossKeys.storedKeyPref), !stored.isEmpty {
				await check(key: stored, activate: false)
			}
		}
	}

	private var neon: Color { Color(red: 0.10, green: 0.62, blue: 1.0) }
	private var pale: Color { Color(red: 0.62, green: 0.80, blue: 1.0) }

	private var gate: some View {
		ZStack {
			LinearGradient(
				colors: [Color(red: 0.0, green: 0.02, blue: 0.08), Color(red: 0.01, green: 0.08, blue: 0.22), Color.black],
				startPoint: .top, endPoint: .bottom
			)
			.ignoresSafeArea()

			ScrollView {
				VStack(spacing: 16) {
					Image(systemName: "crown.fill")
						.font(.system(size: 40, weight: .bold))
						.foregroundStyle(neon)
						.shadow(color: neon.opacity(0.8), radius: 12)

					(
						Text("BOSS").foregroundStyle(.white)
						+ Text("xMVP").foregroundStyle(neon)
					)
					.font(.system(size: 40, weight: .heavy).italic())

					Text("BOSS SIGNER")
						.font(.system(size: 13, weight: .semibold))
						.kerning(3)
						.foregroundStyle(pale)

					if let banner = BossKeys.bannerImage {
						Image(uiImage: banner)
							.resizable()
							.scaledToFill()
							.frame(height: 140)
							.clipped()
							.clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
							.overlay(
								RoundedRectangle(cornerRadius: 22, style: .continuous)
									.stroke(neon.opacity(0.65), lineWidth: 1)
							)
					}

					TextField("BOSS-XXXX-XXXX-XXXX-XXXX", text: $keyText)
						.textInputAutocapitalization(.characters)
						.autocorrectionDisabled()
						.multilineTextAlignment(.center)
						.font(.system(size: 16, weight: .semibold, design: .monospaced))
						.foregroundStyle(.white)
						.tint(neon)
						.padding(.vertical, 16)
						.background(Color(red: 0.02, green: 0.10, blue: 0.24).opacity(0.65))
						.clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
						.overlay(
							RoundedRectangle(cornerRadius: 16, style: .continuous)
								.stroke(neon.opacity(0.7), lineWidth: 1)
						)
						.submitLabel(.go)
						.onSubmit { submit() }

					Button {
						submit()
					} label: {
						if checking {
							ProgressView().tint(.white)
								.frame(maxWidth: .infinity)
								.padding(.vertical, 4)
						} else {
							Text("Activate")
								.font(.system(size: 17, weight: .bold))
								.frame(maxWidth: .infinity)
								.padding(.vertical, 4)
						}
					}
					.buttonStyle(.borderedProminent)
					.buttonBorderShape(.capsule)
					.tint(neon)
					.disabled(checking)

					Text(status)
						.font(.system(size: 13))
						.foregroundStyle(statusIsError ? Color.red : pale)
						.multilineTextAlignment(.center)

					Link("Get a key — @hxdi_012 on TikTok", destination: URL(string: "https://www.tiktok.com/@hxdi_012")!)
						.font(.system(size: 14, weight: .semibold))
						.foregroundStyle(neon)
				}
				.padding(22)
			}
		}
	}

	private func submit() {
		let key = keyText.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
		guard !key.isEmpty else {
			status = "Enter your key first."
			statusIsError = true
			return
		}
		Task { await check(key: key, activate: true) }
	}

	@MainActor
	private func check(key: String, activate: Bool) async {
		guard !checking else { return }
		checking = true
		status = "Checking key…"
		statusIsError = false
		defer { checking = false }

		let result = await BossKeys.verify(key: key, activate: activate)
		switch result {
		case .valid:
			let defaults = UserDefaults.standard
			defaults.set(key, forKey: BossKeys.storedKeyPref)
			defaults.set(Date(), forKey: BossKeys.lastValidatedPref)
			unlocked = true
		case .rejected(let message):
			status = message
			statusIsError = true
		case .offline:
			// Offline grace: only after a previous successful check.
			let defaults = UserDefaults.standard
			if defaults.string(forKey: BossKeys.storedKeyPref) == key,
			   let last = defaults.object(forKey: BossKeys.lastValidatedPref) as? Date,
			   Date().timeIntervalSince(last) < 72 * 3600 {
				unlocked = true
			} else {
				status = "No connection. Connect to the internet and try again."
				statusIsError = true
			}
		}
	}
}

enum BossKeys {
	static let server = "https://bossxmvp-keys.bossxmvp.workers.dev"
	static let storedKeyPref = "BOSSSignerStoredKey"
	static let deviceIDPref = "BOSSSignerDeviceID"
	static let lastValidatedPref = "BOSSSignerLastValidated"

	static var bannerImage: UIImage? {
		guard let path = Bundle.main.path(forResource: "BossBanner", ofType: "jpg") else { return nil }
		return UIImage(contentsOfFile: path)
	}

	static var deviceID: String {
		if let stored = UserDefaults.standard.string(forKey: deviceIDPref), !stored.isEmpty {
			return stored
		}
		let fresh = UIDevice.current.identifierForVendor?.uuidString ?? UUID().uuidString
		UserDefaults.standard.set(fresh, forKey: deviceIDPref)
		return fresh
	}

	enum Result {
		case valid
		case rejected(String)
		case offline
	}

	static func verify(key: String, activate: Bool) async -> Result {
		guard let url = URL(string: server + (activate ? "/api/activate" : "/api/validate")) else {
			return .offline
		}
		var request = URLRequest(url: url)
		request.httpMethod = "POST"
		request.timeoutInterval = 12
		request.setValue("application/json", forHTTPHeaderField: "Content-Type")
		let body: [String: String] = [
			"key": key,
			"deviceId": deviceID,
			"deviceName": UIDevice.current.name,
		]
		request.httpBody = try? JSONSerialization.data(withJSONObject: body)

		do {
			let (data, _) = try await URLSession.shared.data(for: request)
			guard
				let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
			else {
				return .offline
			}
			if (json["ok"] as? Bool) == true {
				return .valid
			}
			return .rejected((json["error"] as? String) ?? "Key not accepted.")
		} catch {
			return .offline
		}
	}
}
