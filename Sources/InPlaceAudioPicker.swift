import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Zero-Copy (asCopy: false) Dosya ve Klasör Seçici.
/// Şarkıları uygulamanın kendi içine KOPYALAMAZ; doğrudan iPhone'umda / iCloud Drive içindeki
/// orijinal konumlarından Security-Scoped Bookmark ile okur.
struct InPlaceAudioPicker: UIViewControllerRepresentable {
    var onPickURLs: ([URL]) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let types: [UTType] = [
            .audio,
            .mp3,
            .mpeg4Audio,
            .wav,
            .aiff,
            .folder
        ]
        // KRİTİK: asCopy: false sayesinde iOS dosyayı uygulama alanına kopyalamaz!
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: false)
        picker.allowsMultipleSelection = true
        picker.shouldShowFileExtensions = true
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let parent: InPlaceAudioPicker

        init(parent: InPlaceAudioPicker) {
            self.parent = parent
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            parent.onPickURLs(urls)
            parent.dismiss()
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            parent.dismiss()
        }
    }
}
