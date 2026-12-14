"""Diyanet ilçe kimlik listesini assets/data/ilceler.json olarak üretir.

Liste, namazvakitleri.diyanet.gov.tr'deki ilçe kimliklerini (IlceID) taşıyan
ezanvakti.emushaf.net aynasından alınır; yalnızca geliştirme sırasında çalışır,
uygulama bu siteye bağlanmaz. Vakitler Diyanet'in kendi sayfasından çekilir.

Kullanım (proje kökünden): python tools/build_ilceler.py
"""
import json
import time
import urllib.error
import urllib.request

BASE = "https://ezanvakti.emushaf.net"
TURKIYE = 2


def get(path):
    req = urllib.request.Request(BASE + path, headers={"User-Agent": "curl/8"})
    for wait in (2, 10, 30, 60, 120):
        try:
            with urllib.request.urlopen(req, timeout=30) as r:
                time.sleep(1.5)  # aracı site hız sınırı koyuyor (429)
                return json.load(r)
        except urllib.error.HTTPError as e:
            if e.code != 429:
                raise
            time.sleep(wait)
    raise RuntimeError("hız sınırı aşılamadı: " + path)


out = {}
for s in get(f"/sehirler/{TURKIYE}"):
    ilceler = get(f"/ilceler/{s['SehirID']}")
    out[s["SehirAdi"]] = [[i["IlceAdi"], int(i["IlceID"])] for i in ilceler]

assert len(out) == 81, len(out)
with open("assets/data/ilceler.json", "w", encoding="utf-8") as f:
    json.dump(out, f, ensure_ascii=False, separators=(",", ":"))
print(len(out), "il,", sum(len(v) for v in out.values()), "ilçe")
