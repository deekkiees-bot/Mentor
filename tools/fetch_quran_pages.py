#!/usr/bin/env python3
"""Build offline Madani Mushaf pages from Tanzil Uthmani XML + 604-page index.

Arabic ayah text is copied verbatim from Tanzil. The script does not normalize,
replace, or otherwise edit Arabic characters. The page index is the 604-page
Madinah Mushaf mapping from Mushaf-Learning/quran-text (MIT).
"""
import json
import os
import sys
import urllib.request
import xml.etree.ElementTree as ET

TANZIL_XML_URL = (
    "https://tanzil.net/pub/download/index.php?"
    "quranType=uthmani&outType=xml&agree=true"
)
PAGE_INDEX_URL = (
    "https://raw.githubusercontent.com/Mushaf-Learning/quran-text/"
    "main/metadata/pages.json"
)
OUT = "assets/data/quran_madinah_pages.json"


def download(url: str) -> bytes:
    request = urllib.request.Request(
        url,
        headers={"User-Agent": "MENTOR-Islamic-Prayer-Times-App/1.0"},
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read()


def main() -> None:
    print("Downloading official Tanzil Uthmani XML...", flush=True)
    xml_bytes = download(TANZIL_XML_URL)
    print(f"Uthmani XML received: {len(xml_bytes):,} bytes", flush=True)

    print("Downloading 604-page Madinah Mushaf page index...", flush=True)
    page_index_bytes = download(PAGE_INDEX_URL)
    page_starts = json.loads(page_index_bytes.decode("utf-8"))
    if len(page_starts) != 604:
        raise RuntimeError(f"Expected 604 page boundaries, received {len(page_starts)}")

    root = ET.fromstring(xml_bytes)
    all_verses = []
    for surah in root.findall("sura"):
        surah_number = int(surah.attrib["index"])
        surah_name = surah.attrib.get("name", "")
        for ayah in surah.findall("aya"):
            ayah_number = int(ayah.attrib["index"])
            arabic_text = ayah.attrib.get("text", "")
            if not arabic_text:
                raise RuntimeError(f"Missing Arabic text at {surah_number}:{ayah_number}")
            all_verses.append({
                "key": f"{surah_number}:{ayah_number}",
                "text": arabic_text,
                "surah": surah_number,
                "surah_name": surah_name,
                "ayah": ayah_number,
            })

    if len(all_verses) != 6236:
        raise RuntimeError(f"Expected 6,236 ayahs from Tanzil, received {len(all_verses)}")
    if all_verses[0]["key"] != "1:1" or all_verses[-1]["key"] != "114:6":
        raise RuntimeError("Unexpected start/end ayah in Tanzil XML")

    verse_positions = {verse["key"]: index for index, verse in enumerate(all_verses)}
    starts = []
    for expected_page, item in enumerate(page_starts, start=1):
        if int(item["page"]) != expected_page:
            raise RuntimeError(f"Page index out of order at page {expected_page}")
        key = f"{int(item['sura'])}:{int(item['aya'])}"
        if key not in verse_positions:
            raise RuntimeError(f"Page {expected_page} starts at unknown ayah {key}")
        starts.append(verse_positions[key])

    if starts[0] != 0 or starts != sorted(starts) or len(set(starts)) != 604:
        raise RuntimeError("Madinah page boundaries are not valid and strictly increasing")

    pages = {}
    for index, start in enumerate(starts):
        end = starts[index + 1] if index + 1 < len(starts) else len(all_verses)
        if end <= start:
            raise RuntimeError(f"Empty or invalid page {index + 1}")
        pages[str(index + 1)] = all_verses[start:end]

    flattened = [verse["key"] for page in pages.values() for verse in page]
    expected = [verse["key"] for verse in all_verses]
    if flattened != expected:
        raise RuntimeError("Page grouping did not preserve every ayah in canonical order")

    data = {
        "schema_version": 1,
        "source": "Tanzil Project Uthmani text + Madinah 604-page mapping",
        "source_url": "https://tanzil.net",
        "page_mapping_source": "Mushaf-Learning/quran-text metadata/pages.json (MIT)",
        "pages": pages,
    }
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as output:
        json.dump(data, output, ensure_ascii=False, separators=(",", ":"))
    print(f"Verified 604 pages / 6,236 ayahs; wrote {OUT} ({os.path.getsize(OUT):,} bytes)", flush=True)


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print(f"ERROR: {error}", file=sys.stderr)
        sys.exit(1)
