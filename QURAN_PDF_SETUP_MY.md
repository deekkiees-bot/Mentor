# MENTOR Qur'an PDF setup

This source adds three selectable Qur'an PDF editions in More > Settings:

1. Madinah Green — choose `Madinah mushaf — green.pdf`
2. IndoPak Nastaleeq — choose `IndoPak muṣḥaf — Nastaleeq  15 lines (printed).pdf`
3. Madinah Compact — choose `Madinah mushaf — 15 lines.pdf`

The PDFs are intentionally not bundled into the APK. On the phone, open each entry in Settings and select its PDF from storage. The app copies the selected file into its private app documents folder and remembers the path. This keeps the APK smaller, but storing all three PDFs still requires several hundred MB of phone storage.

The reader uses the original PDF page rendering, RTL horizontal page swiping, and saves the selected printed page through the existing Tilawat save action. The current page offsets are based on visual checks of page 20 in the three PDFs: Green +3, IndoPak Nastaleeq +6, Compact +0. Verify the beginning and ending printed-page alignment on-device before release.

Dependencies added: `file_picker` and `path_provider`.
