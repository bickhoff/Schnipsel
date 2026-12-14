import AppKit
import SwiftUI

struct ScreenshotInspector: View {
    let record: ScreenshotRecord
    let library: ScreenshotLibrary
    let close: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    if let category = record.category {
                        Label(category.title, systemImage: category.symbol)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .frame(height: 24)
                            .background(Capsule().fill(Color(nsColor: category.tint)))
                    }
                    Spacer()
                    Button(action: close) {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Color.primary.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                }
                Color.primary.opacity(0.04)
                    .aspectRatio(CGFloat(max(record.width, 1)) / CGFloat(max(record.height, 1)), contentMode: .fit)
                    .overlay { Thumbnail(url: record.url, maxPixel: 1400) }
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
                    .onTapGesture(count: 2) { library.open(record) }
                    .id(record.path)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))

                VStack(alignment: .leading, spacing: 6) {
                    Text(record.displayTitle)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .textSelection(.enabled)
                    Text("\(record.date.formatted(date: .long, time: .shortened)) · \(record.width) × \(record.height)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    if record.usedIntelligence == true {
                        Label("Eingeordnet mit Apple Intelligence", systemImage: "sparkles")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(IntelligenceGlow.gradient)
                    }
                }

                HStack(spacing: 8) {
                    action(String(localized: "Kopieren"), "doc.on.doc") { library.copyImage(record) }
                    action("Finder", "folder") { library.reveal(record) }
                    action(String(localized: "Öffnen"), "arrow.up.forward.square") { library.open(record) }
                    action(String(localized: "Löschen"), "trash", role: .destructive) {
                        library.moveToTrash(record)
                        close()
                    }
                }

                if let labels = record.labels, !labels.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Erkannte Inhalte").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 6, alignment: .leading)],
                                  alignment: .leading, spacing: 6) {
                            ForEach(labels, id: \.self) { label in
                                Text(ImageLabel.localized(label))
                                    .font(.system(size: 11, weight: .medium))
                                    .lineLimit(1)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(Color.accentColor.opacity(0.12)))
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                    }
                }

                if let text = record.text, !text.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Erkannter Text").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                            Spacer()
                            Button("Kopieren") { library.copyText(record) }
                                .buttonStyle(.link)
                                .font(.system(size: 11.5))
                        }
                        Text(text)
                            .font(.system(size: 12))
                            .lineSpacing(2)
                            .lineLimit(40)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.05)))
                    }
                } else if !record.isAnalyzed {
                    Label("Wird gerade sortiert …", systemImage: "text.viewfinder")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(20)
            .animation(.smooth(duration: 0.3), value: record)
        }
        .background(.regularMaterial)
    }

    private func action(_ title: String, _ symbol: String, role: ButtonRole? = nil, perform: @escaping () -> Void) -> some View {
        Button(role: role, action: perform) {
            VStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 14, weight: .medium))
                Text(title).font(.system(size: 10.5, weight: .medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.primary.opacity(0.06)))
            .foregroundStyle(role == .destructive ? AnyShapeStyle(Color.red) : AnyShapeStyle(.primary))
        }
        .buttonStyle(.plain)
    }
}
