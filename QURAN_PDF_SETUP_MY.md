# MENTOR Qur’an PDF setup

The default Qur’an edition is stored in GitHub as four files under `assets/quran/`:
`mentor_quran2.part00` through `mentor_quran2.part03`.

The GitHub Actions workflow runs `bash tool/assemble_quran_pdfs.sh` before `flutter pub get`.
The script joins the four parts into `assets/quran/quran_1.pdf`, validates the PDF header,
and then Flutter bundles it into the APK as the default edition.

Settings can be used to import an alternate PDF. The app should fall back to the bundled
default edition if the imported alternate file is deleted. Verify this behavior and the
Qur’an reader on a physical Android device before release.
