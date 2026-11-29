# Indonesian prose patterns

## Translationese

1. **"Yang ... adalah ..."** → subject + verb.
   - Before: "Yang kami ukur adalah waktu respons server."
   - After: "Kami mengukur waktu respons server."
2. **Passive `dilakukan/digunakan/ditunjukkan`** → active verb with an actor.
   - Before: "Pengujian dilakukan pada dua kondisi."
   - After: "Kami menguji dua kondisi."
3. **Nominalization `pengukuran/pemulihan/perbandingan`** → verb.
   - Before: "Perbandingan hasil pengukuran dilakukan pada dua kondisi."
   - After: "Kami membandingkan hasil pengukuran pada dua kondisi."
4. **`tersebut`** → `itu`.
   - Before: "Sistem tersebut menggunakan cache."
   - After: "Sistem itu menggunakan cache."
5. **`hal ini`** → `ini` or name the thing.
   - Before: "Hal ini membuat server lambat."
   - After: "Ini membuat server lambat." / "Cache penuh membuat server lambat."
6. **`dengan demikian`** → `jadi` or `karena itu`.
   - Before: "Cache penuh. Dengan demikian, server melambat."
   - After: "Cache penuh, jadi server melambat."
7. **`sebagaimana`** → `seperti`.
   - Before: "Sebagaimana ditunjukkan pada Tabel 2, latensi naik."
   - After: "Seperti pada Tabel 2, latensi naik."
8. **`adapun`** → cut or `kalau`.
   - Before: "Adapun parameter yang diuji adalah suhu dan tekanan."
   - After: "Parameter yang diuji: suhu dan tekanan."
9. **`pada penelitian ini`** → `kami` or a direct subject.
   - Before: "Pada penelitian ini dilakukan pengujian terhadap dua model."
   - After: "Kami menguji dua model."
10. **`bertujuan untuk`** → `untuk` or cut.
    - Before: "Sistem ini bertujuan untuk mengurangi biaya."
    - After: "Sistem ini dibuat untuk mengurangi biaya."
11. **`merupakan`** → `adalah`, `ini`, or a direct sentence.
    - Before: "Cache merupakan komponen yang berperan penting dalam sistem."
    - After: "Cache mempercepat sistem."
12. **`memiliki kemampuan untuk`** → `bisa`.
    - Before: "Sistem memiliki kemampuan untuk memulihkan diri."
    - After: "Sistem bisa pulih sendiri."
13. **`melakukan pengujian`** → `menguji`.
    - Before: "Kami melakukan pengujian pada dua model."
    - After: "Kami menguji dua model."
14. **`dapat dilihat bahwa`** → cut or `terlihat`.
    - Before: "Dapat dilihat bahwa latensi turun setelah cache aktif."
    - After: "Latensi turun setelah cache aktif."
15. **`di mana` / `yang mana`** (the English "where/which" calque) → `yang`,
    `dengan`, or cut.
    - Before: "Ada tiga kondisi di mana cache harus dibersihkan."
    - After: "Cache harus dibersihkan pada tiga kondisi."
    - Before: "Kami memakai model yang mana hasilnya paling stabil."
    - After: "Kami memakai model dengan hasil paling stabil."
16. **`terdapat`** → `ada`.
    - Before: "Terdapat tiga parameter yang diuji."
    - After: "Ada tiga parameter yang diuji."
17. **`dikarenakan`** → `karena`.
    - Before: "Server lambat dikarenakan cache penuh."
    - After: "Server lambat karena cache penuh."
18. **`berbagai macam`** → `berbagai`.
    - Before: "Kami menguji berbagai macam ukuran cache."
    - After: "Kami menguji berbagai ukuran cache."
19. **`sangat penting untuk`** → `perlu` or an imperative.
    - Before: "Sangat penting untuk memeriksa log sebelum deploy."
    - After: "Periksa log sebelum deploy."
20. **`hal yang perlu diperhatikan adalah`** → `perhatikan`.
    - Before: "Hal yang perlu diperhatikan adalah ukuran cache."
    - After: "Perhatikan ukuran cache."

## Fact traps

- **Mechanism.** Sumber: prosedur imperatif otomatis. Salah: "operator
  mengetik perintah". Benar: "pemeriksa otomatis menjalankan runbook".
- **Number.** Source: 4.2 s gap, 5 s poll. Wrong: "close to half of the
  five-second interval". Right: "close to the five-second interval".

Style edits must not change numbers, mechanisms, or claims.

## AI tells in Indonesian

- **Rule of three.** "Cepat, andal, dan efisien" sounds like a brochure. Name
  the property that matters and the number behind it: "Latensi turun dari 200
  ms ke 80 ms."
- **Em dash.** Use a comma, colon, or period. Repeated dashes read like
  translated marketing copy.
- **"Bukan hanya ... tetapi juga ..."** State both facts plainly, or keep the
  stronger one.
- **"Yang menarik adalah"** Cut it; state the finding.
- **"Pada akhirnya"** Cut it, or give the actual result.
- **"Mari kita"** Cut it in docs and theses. In a deck, use it once at most.
- **"Dapat disimpulkan bahwa"** Write "jadi" or state the conclusion.
- **Inflated verbs.** "Menekankan", "menyoroti", "berperan penting",
  "mencerminkan", and "mendorong" usually hide a concrete verb. Use "mengukur",
  "menurunkan", "menaikkan", "menyebabkan", or "memakai".
- **Generic conclusions.** "Dengan demikian, sistem ini memberikan dampak
  positif" says nothing. Report the measured effect.
- **"Sebagai seorang ..."** Cut it. Say what the person did.
- **"Perlu diketahui bahwa"** Cut it. State the fact.

## Common pseudo-translations

| Pseudo-Indonesian | Better |
|---|---|
| kadence | interval pemeriksaan, seberapa sering dicek |
| apparatus | setup, alat uji |
| atribusi | penyebab |
| predikat | patokan |
| estimand | yang diukur |
| robust | tahan terhadap gangguan |
| seamless | mulus, tanpa jeda |
| leverage | manfaatkan |
| deliverable | hasil, keluaran |
| actionable | bisa langsung dikerjakan |
| insight | temuan, pemahaman |
| best practice | cara yang terbukti, praktik yang lazim |
| scalability | kemampuan menangani beban |

## Collocations

| Grammatical but unnatural | Natural |
|---|---|
| penantian | waktu tunggu |
| melakukan pengecekan | mengecek |
| melakukan pengukuran | mengukur |
| mengalami penurunan | turun |
| mengalami peningkatan | naik |
| memberikan kontribusi | berkontribusi |
| membuat keputusan | memutuskan |
| mengadakan pengujian | menguji |
| dalam rangka | untuk |
| sehubungan dengan | soal |
| berkenaan dengan | soal |
| penanganan masalah | cara menangani masalah |
| penggunaan | cara pakai |
| penyelesaian | cara menyelesaikan |

Cek collocation, bukan cuma grammar. Kalau kata itu benar secara tata bahasa
tetapi tidak pernah dipakai orang untuk makna itu, ganti.

| Term | Use when | Better |
|---|---|---|
| kecepatan pemulihan | you mean recovery | kecepatan pemulihan |
| kecepatan deteksi | you mean detection | kecepatan deteksi |
| atribusi | you mean cause | penyebab |
| predikat | you mean predicate/criterion | patokan |
| estimand | you mean target of measurement | yang diukur |

## Register traps

| Context | Stiff | Natural |
|---|---|---|
| Chat | "Dengan demikian, saya akan melakukan pengecekan terhadap log." | "Jadi saya cek log dulu." |
| Deck | "Sistem ini memiliki kemampuan untuk melakukan pemulihan secara otomatis." | "Sistem ini pulih sendiri." |
| Thesis | "Yang menjadi fokus penelitian ini adalah perbandingan dua model." | "Penelitian ini membandingkan dua model." |
| Docs | "Pengguna diharapkan untuk melakukan konfigurasi pada berkas tersebut." | "Atur konfigurasi di berkas itu." |
