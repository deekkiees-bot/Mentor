# Mentor
## Qur'an Reader data

The Qur'an Reader uses verbatim Uthmani Arabic text from the Tanzil Project and the 604-page Madinah Mushaf page-boundary index from `Mushaf-Learning/quran-text` (MIT). The GitHub Actions workflow runs `tools/fetch_quran_pages.py` before Flutter builds, verifies all 604 page boundaries and 6,236 ayahs, then bundles the generated JSON as an app asset. The finished app can read the bundled text offline. No Quran PDF is used by the reader.

Attribution and source links are included in `assets/data/QURAN_TEXT_ATTRIBUTION.txt`. Tanzil text is not modified.
