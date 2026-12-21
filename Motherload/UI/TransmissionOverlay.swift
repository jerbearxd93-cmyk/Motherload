//
//  TransmissionOverlay.swift
//  Motherload
//
//  Full-screen radio message from Mr. Natas, shown when the miner reaches a new depth band.
//

import SwiftUI

struct TransmissionOverlay: View {
    let message: String
    var speaker: String = "Mr. Natas"
    /// Bundled picture of the speaker, from the original game.
    var picture: String? = "dialog_natas"
    let onContinue: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.6)
                .ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    if let name = picture, let image = PixelArtFactory.bundledImage(name) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 64, height: 64)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Label("Incoming transmission", systemImage: "antenna.radiowaves.left.and.right")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(.green)
                        Text(speaker)
                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                    }
                }
                Text(message)
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Spacer()
                    Button("Acknowledge", action: onContinue)
                        .buttonStyle(.borderedProminent)
                }
            }
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(red: 0.12, green: 0.09, blue: 0.14))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.green.opacity(0.5), lineWidth: 1)
            )
            .padding(24)
        }
    }
}
