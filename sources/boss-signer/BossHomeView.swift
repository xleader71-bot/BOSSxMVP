//
//  BossHomeView.swift
//  BOSS Signer (Feather fork, GPL-3.0 — see LICENSE)
//
//  Neon blue/black glass home screen. Cards wire to real functionality:
//  Import uses Feather's file importer, Sign/Install go to the Library
//  (where signing and installing happen), Settings goes to Settings.
//

import SwiftUI
import NimbleViews

struct BossHomeView: View {
	@State private var _isImportingPresenting = false

	private var neon: Color { Color(red: 0.10, green: 0.62, blue: 1.0) }
	private var pale: Color { Color(red: 0.62, green: 0.80, blue: 1.0) }
	private var deep: Color { Color(red: 0.01, green: 0.07, blue: 0.20) }

	var body: some View {
		ZStack {
			LinearGradient(
				colors: [Color(red: 0.0, green: 0.02, blue: 0.08), deep, Color.black],
				startPoint: .top, endPoint: .bottom
			)
			.ignoresSafeArea()

			Circle()
				.fill(neon.opacity(0.35))
				.frame(width: 340, height: 340)
				.blur(radius: 90)
				.offset(x: 150, y: -330)
			Circle()
				.fill(neon.opacity(0.22))
				.frame(width: 300, height: 300)
				.blur(radius: 90)
				.offset(x: -170, y: 360)

			ScrollView {
				VStack(spacing: 16) {
					header
					welcomeCard
					grid
					footerCard
				}
				.padding(18)
				.padding(.top, 8)
			}
		}
		.preferredColorScheme(.dark)
		.sheet(isPresented: $_isImportingPresenting) {
			FileImporterRepresentableView(
				allowedContentTypes: [.ipa, .tipa],
				allowsMultipleSelection: true,
				onDocumentsPicked: { urls in
					guard !urls.isEmpty else { return }
					for url in urls {
						let id = "FeatherManualDownload_\(UUID().uuidString)"
						let dl = DownloadManager.shared.startArchive(from: url, id: id)
						try? DownloadManager.shared.handlePachageFile(url: url, dl: dl)
					}
					DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
						select(tab: "library")
					}
				}
			)
			.ignoresSafeArea()
		}
	}

	// MARK: - Pieces

	private var header: some View {
		HStack(alignment: .center, spacing: 12) {
			ZStack {
				RoundedRectangle(cornerRadius: 16, style: .continuous)
					.fill(deep.opacity(0.75))
					.overlay(
						RoundedRectangle(cornerRadius: 16, style: .continuous)
							.stroke(neon.opacity(0.8), lineWidth: 1)
					)
				Image(systemName: "crown.fill")
					.font(.system(size: 26, weight: .bold))
					.foregroundColor(neon)
					.shadow(color: neon.opacity(0.9), radius: 8)
			}
			.frame(width: 56, height: 56)

			VStack(alignment: .leading, spacing: 2) {
				(
					Text("BOSS ").foregroundColor(.white)
					+ Text("Signer").foregroundColor(neon)
				)
				.font(.system(size: 30, weight: .heavy).italic())

				Text("SIGN · INSTALL · ENJOY")
					.font(.system(size: 11, weight: .semibold))
					.tracking(2.5)
					.foregroundColor(pale)
			}

			Spacer()

			HStack(spacing: 6) {
				Image(systemName: "crown.fill")
					.font(.system(size: 13, weight: .bold))
				Text("BOSSxMVP")
					.font(.system(size: 14, weight: .bold))
			}
			.foregroundColor(neon)
			.padding(.horizontal, 14)
			.padding(.vertical, 10)
			.background(deep.opacity(0.7))
			.clipShape(Capsule())
			.overlay(Capsule().stroke(neon.opacity(0.8), lineWidth: 1))
			.shadow(color: neon.opacity(0.45), radius: 8)
		}
	}

	private var welcomeCard: some View {
		Button {
			select(tab: "library")
		} label: {
			ZStack(alignment: .leading) {
				if let banner = BossKeys.bannerImage {
					Image(uiImage: banner)
						.resizable()
						.scaledToFill()
						.frame(height: 128)
						.clipped()
				}
				LinearGradient(
					colors: [Color.black.opacity(0.82), deep.opacity(0.55), Color.black.opacity(0.25)],
					startPoint: .leading, endPoint: .trailing
				)

				HStack(spacing: 14) {
					ZStack {
						RoundedRectangle(cornerRadius: 18, style: .continuous)
							.fill(deep.opacity(0.8))
							.overlay(
								RoundedRectangle(cornerRadius: 18, style: .continuous)
									.stroke(neon.opacity(0.85), lineWidth: 1)
							)
						Image(systemName: "crown.fill")
							.font(.system(size: 30, weight: .bold))
							.foregroundColor(neon)
							.shadow(color: neon.opacity(0.9), radius: 10)
					}
					.frame(width: 68, height: 68)

					VStack(alignment: .leading, spacing: 3) {
						Text("Welcome back!")
							.font(.system(size: 19, weight: .bold))
							.foregroundColor(.white)
						Text("BOSSxMVP")
							.font(.system(size: 24, weight: .heavy).italic())
							.foregroundColor(neon)
						Text("Ready to sign your app?")
							.font(.system(size: 14))
							.foregroundColor(pale)
					}

					Spacer()

					Image(systemName: "chevron.right")
						.font(.system(size: 16, weight: .bold))
						.foregroundColor(.white)
						.frame(width: 44, height: 44)
						.background(deep.opacity(0.75))
						.clipShape(Circle())
						.overlay(Circle().stroke(neon.opacity(0.85), lineWidth: 1))
				}
				.padding(16)
			}
			.frame(height: 128)
			.clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
			.overlay(
				RoundedRectangle(cornerRadius: 26, style: .continuous)
					.stroke(neon.opacity(0.75), lineWidth: 1)
			)
			.shadow(color: neon.opacity(0.35), radius: 14)
		}
		.buttonStyle(.plain)
	}

	private var grid: some View {
		LazyVGrid(
			columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)],
			spacing: 14
		) {
			card(icon: "folder.fill", title: "Import", subtitle: "Choose your file") {
				_isImportingPresenting = true
			}
			card(icon: "key.fill", title: "Sign", subtitle: "Sign your app") {
				select(tab: "library")
			}
			card(icon: "shippingbox.fill", title: "Install", subtitle: "Install ipa") {
				select(tab: "library")
			}
			card(icon: "gearshape.fill", title: "Settings", subtitle: "Customize BOSS Signer") {
				select(tab: "settings")
			}
		}
	}

	private func card(icon: String, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
		Button(action: action) {
			VStack(alignment: .leading, spacing: 10) {
				HStack {
					Image(systemName: icon)
						.font(.system(size: 30, weight: .bold))
						.foregroundColor(neon)
						.shadow(color: neon.opacity(0.9), radius: 10)
					Spacer()
					Image(systemName: "chevron.right")
						.font(.system(size: 12, weight: .bold))
						.foregroundColor(.white)
						.frame(width: 30, height: 30)
						.background(deep.opacity(0.8))
						.clipShape(Circle())
						.overlay(Circle().stroke(neon.opacity(0.8), lineWidth: 1))
				}
				VStack(alignment: .leading, spacing: 2) {
					Text(title)
						.font(.system(size: 19, weight: .bold))
						.foregroundColor(.white)
					Text(subtitle)
						.font(.system(size: 13))
						.foregroundColor(pale)
						.lineLimit(1)
						.minimumScaleFactor(0.8)
				}
			}
			.padding(16)
			.frame(maxWidth: .infinity, minHeight: 118, alignment: .leading)
			.background(
				LinearGradient(
					colors: [deep.opacity(0.85), Color(red: 0.0, green: 0.03, blue: 0.10).opacity(0.9)],
					startPoint: .topLeading, endPoint: .bottomTrailing
				)
			)
			.clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
			.overlay(
				RoundedRectangle(cornerRadius: 24, style: .continuous)
					.stroke(neon.opacity(0.7), lineWidth: 1)
			)
			.shadow(color: neon.opacity(0.3), radius: 10)
		}
		.buttonStyle(.plain)
	}

	private var footerCard: some View {
		HStack(spacing: 14) {
			Image(systemName: "crown.fill")
				.font(.system(size: 26, weight: .bold))
				.foregroundColor(neon)
				.shadow(color: neon.opacity(0.9), radius: 8)

			VStack(alignment: .leading, spacing: 2) {
				Text("BOSS Signer")
					.font(.system(size: 16, weight: .bold))
					.foregroundColor(neon)
				(
					Text("Made by ").foregroundColor(pale)
					+ Text("BOSSxMVP").foregroundColor(neon).bold()
				)
				.font(.system(size: 13))
			}

			Spacer()

			Divider()
				.frame(height: 38)
				.background(neon.opacity(0.4))

			Link(destination: URL(string: "https://www.tiktok.com/@hxdi_012")!) {
				VStack(alignment: .leading, spacing: 2) {
					Text("TikTok")
						.font(.system(size: 15, weight: .semibold))
						.foregroundColor(.white)
					Text("@hxdi_012")
						.font(.system(size: 13))
						.foregroundColor(pale)
				}
			}
		}
		.padding(16)
		.background(deep.opacity(0.65))
		.clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
		.overlay(
			RoundedRectangle(cornerRadius: 24, style: .continuous)
				.stroke(neon.opacity(0.65), lineWidth: 1)
		)
		.shadow(color: neon.opacity(0.25), radius: 10)
	}

	private func select(tab: String) {
		NotificationCenter.default.post(name: Notification.Name("BossSelectTab"), object: tab)
	}
}
