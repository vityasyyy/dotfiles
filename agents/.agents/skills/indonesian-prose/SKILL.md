---
name: indonesian-prose
description: >-
  Use when writing or revising Indonesian prose for chat replies, slides,
  essays, theses, or docs. Catches English-translation syntax,
  nominalizations, stacked hedges, and forced slang; keeps a natural middle
  register.
---

# Indonesian Prose

Natural is not slang. Natural means the sentence moves like Indonesian, not
like English translated word by word. Write directly in Indonesian; do not
draft in English and translate.

## Register

| Context | Use |
|---|---|
| Chat | `saya/kamu`, relaxed but polite. `nggak`, `udah`, `gimana` sparingly. No `gue/lo`, no `banget` every sentence. |
| Deck | `kita`, spoken, short sentences, analogies. No slang. |
| Thesis | `kami`, formal but active. No `tersebut`, `hal ini`, `dengan demikian`, `sebagaimana`. No `kita`. |
| Docs | Direct imperative or neutral third person; short. |

## Top 10 translationese patterns

1. **"Yang ... adalah ..."** → subject + verb.
   Before: "Yang kami ukur adalah waktu respons server." After: "Kami mengukur waktu respons server."
2. **Passive `dilakukan/digunakan/ditunjukkan`** → active verb with an actor.
   Before: "Pengujian dilakukan pada dua kondisi." After: "Kami menguji dua kondisi."
3. **Nominalization `pengukuran/pemulihan/perbandingan`** → verb.
   Before: "Perbandingan hasil pengukuran dilakukan pada dua kondisi."
   After: "Kami membandingkan hasil pengukuran pada dua kondisi."
4. **`tersebut`** → `itu`.
   Before: "Sistem tersebut menggunakan cache." After: "Sistem itu menggunakan cache."
5. **`hal ini`** → `ini` or name the thing.
   Before: "Hal ini membuat server lambat." After: "Ini membuat server lambat."
6. **`dengan demikian`** → `jadi` or `karena itu`. Before: "Cache penuh. Dengan demikian, server melambat." After: "Cache penuh, jadi server melambat."
7. **`sebagaimana`** → `seperti`. Before: "Sebagaimana ditunjukkan pada Tabel 2, latensi naik." After: "Seperti pada Tabel 2, latensi naik."
8. **`adapun`** → cut or `kalau`. Before: "Adapun parameter yang diuji adalah suhu dan tekanan." After: "Parameter yang diuji: suhu dan tekanan."
9. **`pada penelitian ini`** → `kami` or a direct subject.
   Before: "Pada penelitian ini dilakukan pengujian terhadap dua model."
   After: "Kami menguji dua model."
10. **`bertujuan untuk`** → `untuk` or cut.
    Before: "Sistem ini bertujuan untuk mengurangi biaya."
    After: "Sistem ini dibuat untuk mengurangi biaya."

## Terms

- Keep established English technical terms when the audience knows them:
  GitOps, ArgoCD, Kubernetes, drift, field, checker, runbook, self-heal.
  Define once; do not alternate.
- For a general audience, translate the concept: "field" → "bagian
  konfigurasi"; "self-heal" → "koreksi otomatis"; "reconciliation" →
  "pengecekan dan penyelarasan ulang".
- Avoid pseudo-Indonesian: "kadence" → "interval pemeriksaan" / "seberapa
  sering dicek"; "apparatus" → "setup" / "alat uji"; "atribusi" → "penyebab";
  "predikat" → "patokan"; "estimand" → "yang diukur".
- Cek collocation, bukan cuma grammar. `Penantian` benar secara tata bahasa,
  tetapi orang mengatakan `waktu tunggu`.

## Revision loop

1. **Fact pass first.** Check names, numbers, and mechanisms against the
   source. Do not invent a mechanism to make the prose flow. Do not round a
   number or compare it to a different baseline.
   Sumber: prosedur imperatif otomatis. Salah: "operator mengetik perintah".
   Benar: "pemeriksa otomatis menjalankan runbook".
2. Read aloud. If you stumble, rewrite.
3. Check the 10 patterns.
4. Check the register.
5. Cut 20%: hedges, empty openers, transitions.
6. Check terms. Style may change, claims may not.

## Do not over-correct

- `adalah` is sometimes correct; do not replace every one.
- Passive is correct when the actor is unknown or irrelevant.
- Do not use slang in formal contexts.
- Do not make every sentence short; vary rhythm.
- Do not remove necessary hedging in a thesis; do not stack it.
- Jangan menambah catatan meta, jumlah kata, atau penjelasan struktur kecuali diminta.

## Examples

**Chat.** "Cache-nya penuh, jadi server lambat. Saya cek log dulu, nanti saya
kabari kalau penyebabnya sudah ketemu."

**Deck.** "Cache penuh memperlambat seluruh layanan. Kita lihat tiga angka:
waktu respons, request yang gagal, dan waktu sampai cache normal lagi. Anggap
cache seperti meja kerja: kalau penuh, tangan kita lambat bergerak."

**Thesis.** "Kami menguji dua model pada 1.000 request. Model A merespons
rata-rata 120 ms; model B 180 ms. Selisih ini konsisten pada tiga pengulangan,
sehingga kami memilih model A untuk pengujian berikutnya."

Full patterns, AI tells, pseudo-translations, and register traps:
[`patterns.md`](patterns.md).
