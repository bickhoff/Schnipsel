import AppKit
import Testing

@testable import SchnipselCore

@Test func classification() {
    #expect(Classifier.classify("Hallo Welt") == .text)
    #expect(Classifier.classify("https://example.com/a?b=1") == .link)
    #expect(Classifier.classify("siehe https://example.com") == .text)
    #expect(Classifier.classify("#7C5CF5") == .color)
    #expect(Classifier.classify("#Hashtag") == .text)
    #expect(Classifier.classify("func a() {\n    return 1\n}") == .code)
    #expect(Classifier.hexColor("#fff")?.red == 1)
}

@Test func historyKeepsEverythingAndPinsStayOnTop() {
    var history = History()
    let first = ClipItem.text("a")
    for item in [first, .text("b"), .text("c")] { history.add(item) }
    for index in 0..<100 { history.add(.text("eintrag \(index)")) }
    #expect(history.items.count == 103)
    #expect(history.items.first?.text == "eintrag 99")

    // Angeheftet: steht oben und überlebt erneutes Kopieren und „Verlauf löschen“.
    history.togglePin(id: first.id)
    #expect(history.items.first?.text == "a")
    history.add(.text("a"))
    #expect(history.items.first?.isPinned == true)
    #expect(history.items.count == 103)
    history.clear()
    #expect(history.items.map(\.text) == ["a"])

    // Doppelte Inhalte wandern nach oben statt sich zu wiederholen.
    history.add(.text("x"))
    history.add(.text("y"))
    history.add(.text("x"))
    #expect(history.items.map(\.text) == ["a", "x", "y"])
}

@Test func longTextsMoveToTheirOwnFile() throws {
    let long = String(repeating: "Zeile mit Inhalt\n", count: 4000)
    let result = try #require(Capture.text(long).makeItem())
    #expect(result.item.blobName != nil)
    #expect(result.item.text.count == ClipItem.indexTextLength)
    #expect(result.item.characterCount == long.count)
    #expect(result.blob == Data(long.utf8))

    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let storage = HistoryStorage(directory: folder)
    defer { try? FileManager.default.removeItem(at: folder) }
    storage.writeBlob(try #require(result.blob), name: try #require(result.item.blobName))
    #expect(result.item.fullText(blobURL: storage.blobURL(result.item.blobName!)) == long)
    #expect(ClipItem.text("kurz").blobName == nil)
}

@Test func searchIgnoresCaseAndAccents() throws {
    let item = ClipItem.text("Die Rechnung von Herrn Müller kommt morgen")
    let query = SearchQuery("MULLER rechn")
    #expect(query.matches(key: SearchQuery.key(for: item)))
    #expect(!SearchQuery("müller abend").matches(key: SearchQuery.key(for: item)))
    #expect(SearchQuery("   ").isEmpty)

    let excerpt = try #require(query.excerpt(of: item.text))
    #expect(excerpt.highlights.count == 2)
    #expect(excerpt.highlights.map { String(excerpt.text[$0]) }.sorted() == ["Müller", "Rechn"])

    var image = ClipItem.image(png: Data([1, 2, 3]), width: 1, height: 1)
    image.ocrText = "Kassenbon Bäckerei"
    #expect(SearchQuery("backerei").matches(key: SearchQuery.key(for: image)))
}

@Test func recognizesTextInImages() throws {
    let bitmap = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 900, pixelsHigh: 200, bitsPerSample: 8,
                                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSColor.white.setFill()
    NSRect(x: 0, y: 0, width: 900, height: 200).fill()
    NSAttributedString(string: "Rechnung 4711", attributes: [
        .font: NSFont.systemFont(ofSize: 72, weight: .medium), .foregroundColor: NSColor.black,
    ]).draw(at: NSPoint(x: 40, y: 50))
    NSGraphicsContext.restoreGraphicsState()

    let text = TextRecognizer.recognize(try #require(bitmap.cgImage))
    #expect(text.contains("Rechnung"))
    #expect(text.contains("4711"))
}

private func withPasteboard(_ body: (NSPasteboard) throws -> Void) rethrows {
    // Private Zwischenablage, die echte bleibt unberührt.
    let pasteboard = NSPasteboard(name: .init("test-" + UUID().uuidString))
    defer { pasteboard.releaseGlobally() }
    try body(pasteboard)
}

@Test func formattingIsKeptOnlyWhenAsked() throws {
    try withPasteboard { pasteboard in
        pasteboard.clearContents()
        pasteboard.setString("<b>fett</b>", forType: .html)
        pasteboard.setString("{\\rtf1 \\b fett}", forType: .rtf)
        pasteboard.setString("fett", forType: .string)
        let capture = try #require(PasteboardReader.read(pasteboard))
        guard case .text(let text, let formatting) = capture else { Issue.record("kein Text"); return }
        #expect(text == "fett")
        #expect(Set(formatting.keys) == ["public.html", "public.rtf"])

        let result = try #require(capture.makeItem())
        let name = try #require(result.item.formattingName)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let storage = HistoryStorage(directory: folder)
        defer { try? FileManager.default.removeItem(at: folder) }
        storage.writeBlob(try #require(result.formatting), name: name)

        // Standard: reiner Text.
        PasteboardWriter.write(result.item, blobURL: nil, to: pasteboard)
        #expect(pasteboard.string(forType: .string) == "fett")
        #expect(pasteboard.types?.contains(.html) == false)
        #expect(pasteboard.types?.contains(.rtf) == false)

        // Auf Wunsch mit der ursprünglichen Formatierung.
        PasteboardWriter.write(result.item, blobURL: nil, formattingURL: storage.blobURL(name), to: pasteboard)
        #expect(pasteboard.string(forType: .string) == "fett")
        #expect(pasteboard.string(forType: .html) == "<b>fett</b>")
        #expect(pasteboard.types?.contains(.rtf) == true)

        storage.pruneBlobs(keeping: [result.item])
        #expect(FileManager.default.fileExists(atPath: storage.blobURL(name).path))
    }
}

@Test func confidentialAndEmptyContentIsIgnored() {
    withPasteboard { pasteboard in
        pasteboard.clearContents()
        pasteboard.setString("geheim", forType: .string)
        pasteboard.setString("", forType: .init("org.nspasteboard.ConcealedType"))
        #expect(PasteboardReader.read(pasteboard) == nil)

        pasteboard.clearContents()
        pasteboard.setString("  \n ", forType: .string)
        #expect(PasteboardReader.read(pasteboard) == nil)
    }
}

@Test func imagesAndFilesSurviveTheRoundTrip() throws {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 4, pixelsHigh: 2, bitsPerSample: 8,
                                  samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                  colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let storage = HistoryStorage(directory: folder)
    defer { try? FileManager.default.removeItem(at: folder) }

    try withPasteboard { pasteboard in
        pasteboard.clearContents()
        pasteboard.setData(bitmap.tiffRepresentation!, forType: .tiff)
        let result = try #require(PasteboardReader.read(pasteboard)?.makeItem())
        #expect(result.item.kind == .image)
        #expect(result.item.pixelWidth == 4 && result.item.pixelHeight == 2)

        let name = try #require(result.item.blobName)
        storage.writeBlob(try #require(result.blob), name: name)
        #expect(PasteboardWriter.write(result.item, blobURL: storage.blobURL(name), to: pasteboard))
        #expect(pasteboard.data(forType: .png) == result.blob)

        storage.save([result.item])
        #expect(storage.load() == [result.item])
        let attributes = try FileManager.default.attributesOfItem(atPath: storage.blobURL(name).path)
        #expect(attributes[.posixPermissions] as? Int == 0o600)
        storage.pruneBlobs(keeping: [])
        #expect(!FileManager.default.fileExists(atPath: storage.blobURL(name).path))

        pasteboard.clearContents()
        pasteboard.writeObjects([URL(fileURLWithPath: "/System/Library") as NSURL])
        #expect(PasteboardReader.read(pasteboard) == .files(["/System/Library"]))
    }
}

@Test func historyFromVersionOneStillLoads() throws {
    // So sah ein Eintrag vor Anheften und Texterkennung aus.
    let json = """
    [{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","kind":"text","text":"Hallo","preview":"Hallo",
      "characterCount":5,"filePaths":[],"pixelWidth":0,"pixelHeight":0,"sourceApp":"Mail",
      "sourceBundleID":"com.apple.mail","date":787000000,"fingerprint":"t:abc"}]
    """
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    try Data(json.utf8).write(to: folder.appendingPathComponent("history.json"))

    let items = HistoryStorage(directory: folder).load()
    #expect(items.count == 1)
    #expect(items.first?.text == "Hallo")
    #expect(items.first?.isPinned == false)
    #expect(items.first?.ocrText == nil)
}


@Test func detectsOneTimeCodes() {
    #expect(OneTimeCode.detect(in: "482913") == "482913")
    #expect(OneTimeCode.detect(in: "482 913") == "482913")
    #expect(OneTimeCode.detect(in: "Dein Bestätigungscode lautet 7351. Gib ihn nicht weiter.") == "7351")
    #expect(OneTimeCode.detect(in: "Your verification code is 120-334") == "120334")
    #expect(OneTimeCode.detect(in: "Treffen um 1400 im Büro") == nil)
    #expect(OneTimeCode.detect(in: "Rechnung 2026 über 1.240,00 €") == nil)
}

@Test func calculatesSafely() {
    #expect(MathExpression.evaluate("12 × 7,5 + 3") == 93)
    #expect(MathExpression.evaluate("(2+3)*4") == 20)
    #expect(MathExpression.evaluate("2^10") == 1024)
    #expect(MathExpression.evaluate("200 * 15%") == 30)
    #expect(MathExpression.evaluate("1.234,5 + 0,5") == 1235)
    #expect(MathExpression.evaluate("10 / 0") == nil)
    #expect(MathExpression.evaluate("-5") == nil)
    #expect(MathExpression.evaluate("Hallo 2+2") == nil)
    #expect(MathExpression.format(93.5, locale: Locale(identifier: "de_DE")) == "93,5")
}

@Test func detectsDatesPhonesAndLinks() {
    let found = DetectedData.detect(in: "Ruf mich an: +49 30 1234567, Infos unter https://example.com")
    #expect(found.contains { if case .phone = $0.kind { return true } else { return false } })
    #expect(found.contains { if case .link = $0.kind { return true } else { return false } })
}

@Test func secretsNeverEnterTheHistory() throws {
    let result = try #require(Capture.secret("geheim123").makeItem())
    #expect(result.item.isSecret && result.item.isLocked)
    #expect(result.item.text.isEmpty)
    #expect(!SearchQuery.key(for: result.item).contains("geheim"))
}

@Test func insightsSummarizeUsage() {
    let calendar = Calendar(identifier: .gregorian)
    let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 15))!
    var events: [UsageEvent] = []
    for day in 0..<3 {
        let date = calendar.date(byAdding: .day, value: -day, to: now)!
        events.append(UsageEvent(action: .copy, date: date, kind: .text, app: "Safari", bundleID: nil, characters: 100))
        events.append(UsageEvent(action: .paste, date: date, kind: .text, app: "Mail", bundleID: nil, characters: 400,
                                 fingerprint: "f", preview: "Adresse"))
    }
    let insights = Insights(events: events, days: 7, now: now, calendar: calendar)
    #expect(insights.copies == 3 && insights.pastes == 3)
    #expect(insights.streak == 3)
    #expect(insights.sources.first?.name == "Safari")
    #expect(insights.savedMinutes == 6)
    #expect(insights.favorite?.count == 3)
    #expect(insights.busiestHour == 15)
}
