---
name: rilis-tiket
description: Baca feedback QA terakhir tiap tiket (Ready To Review/Done) lalu bertindak - kembalikan ke Todo, build variant lain (Beta/Prod), atau audit + merge PR/MR tiket ke branch integrasi. Dipanggil lewat `/rilis-tiket KODE...`. Use when asked to follow up QA feedback, build another variant, or merge a ticket PR; kata kunci - rilis tiket, feedback QA, tolak tiket, build beta, merge PR tiket.
argument-hint: KODE...
---
Tindak lanjuti feedback QA untuk satu atau lebih tiket (`$ARGUMENTS`). Sesi ini = **Release**: ikuti `~/.agent-workflow/repo/agents/release.md`. Keputusan (izin Todo, izin merge, izin Prod) ke user lewat chat: ringkasan + satu saran. Rilis per versi (PR rilis, build live, tag) bukan di sini: itu `/branch-manager --rilis`.

Baca dulu (jangan disalin ke sini): `~/.agent-workflow/repo/skills/_shared/rules.md`, `build-release.md` (Merge PR tiket), `report-format.md`, `credentials.md`. Skrip: `$AGENT_WORKFLOW_DIR/bin/<skrip>` (`AGENT_WORKFLOW_DIR` diisi seperti di `rules.md`). Remote: `origin` = downstream (fork), `upstream` = repo utama.

```mermaid
flowchart LR
  T[Tiket + feedback QA terakhir] --> D{Keadaan}
  D -- Siap + PR/MR --> A[Audit] --> M[Izin ya] --> G[Merge PR tiket]
  D -- Ditolak --> R[Izin user] --> O[Todo + komentar]
  D -- Minta build --> B[Sinkron dokumen + Matriks env] --> V[Build variant + komentar]
  D -- Tanpa feedback --> N[Lapor saja]
```

## Langkah
0. **Prasyarat (sekali):** checklist **Platform tiket** di `rules.md` lulus (platform di memory project; belum → tanya user dulu); daftar status project punya **Todo** (belum → "Setup status tiket" di `rules.md`; tanpa platform → lewati); `<primary>`/`<protected>` dan strategi merge PR tiket (squash atau merge commit) dari memory project (`rules.md` → Lokasi; belum ada → tanya, simpan). `git fetch upstream origin`.
1. **Per tiket, baca keadaan:** baca tiket + komentar (adapter platform) (status Ready To Review/Done, tiket lain → lapor dan lewati), PR/MR-nya (`gh pr list --search <KODE>` / `glab mr list`) + komentar review. **Feedback QA terakhir** = komentar manusia terbaru (tiket + PR/MR) setelah komentar agen terakhir.
2. **Pilih tindakan:**
   | Keadaan | Tindakan |
   |---|---|
   | Ditolak QA | 3a |
   | Positif, belum siap, QA minta build variant lain (Beta/Prod) | 3b |
   | Siap (Done, atau izin merge QA: `build-release.md` → Merge PR tiket) + punya PR/MR belum merged | 3c |
   | PR/MR tiket sudah merged | Lapor saja, tanpa tindakan |
   | Positif tanpa izin merge dan tanpa permintaan build (belum Done) | Lapor saja, tanpa tindakan |
   | Tidak ada feedback QA | Lapor, tidak ada tindakan |

   Beberapa keadaan sekaligus → urutan **siap > ditolak > minta build**. Feedback saling bertentangan → tanya user, jangan menebak.
3. **Tindakan:**
   - **3a Ditolak:** ringkas arahan QA (apa yang ditolak, dari siapa, di mana). Minta izin user; "ya" → pindah status ke **Todo** (adapter platform, id/label dari daftar status project) + komentar ringkasan arahan (baris pertama link PR/MR bila ada). Putaran berikutnya lewat `/validate-tiket` (validasi ulang) lalu `/develop-tiket`. Tidak jawab ya → tidak ada perubahan.
   - **3b Minta build:**
     1. **Sinkron dokumen** sama persis dengan `/validate-tiket` langkah 1 (kontrak API, blueprint, prototipe desain; catat ref).
     2. **Cek ulang Matriks env** untuk server tujuan (method aman saja, seperti `/develop-tiket` langkah 3; tanpa fuzzing, tanpa menulis data). Endpoint **Belum ada** / **Beda kontrak** di server tujuan → berhenti dan tanya.
     3. Pastikan isi tiket ada di build itu (branch/PR tiket; tidak ada → tanya). Build variant yang diminta di worktree tiket `<repo>-<nomor>` (sejajar checkout domain). Sudah dihapus → `git fetch origin`, lalu buat ulang sejajar checkout domain (`rules.md` → Workspace & worktree): branch lokal `<jenis>/<KODE>` sudah ada → worktree di branch itu (tanpa `-b`), lalu `git -C <worktree> merge --ff-only origin/<branch tiket>` (tidak bisa fast-forward → berhenti dan tanya); belum ada lokal → buat dengan `-b <jenis>/<KODE> origin/<branch tiket>`. Build (`build-release.md`: nomor build, upload; antre `build:heavy`); hapus lagi setelah build bila `git status --porcelain` kosong dan sudah di-push (tanpa `--force`). **Prod: izin eksplisit** dulu.
     4. Catatan rilis dan komentar tiket (baris pertama link laporan/build) menyebut **nama server + base URL API** build itu, tanpa kredensial.
   - **3c Siap:** audit sesuai tabel `build-release.md` → Merge PR tiket (approved, CI hijau, diff sesuai tiket, Matriks env live **Sesuai kontrak**).
     - Cek PR revert: `gh pr list --repo <upstream> --state merged --limit 200 --json headRefName --jq '.[].headRefName' | grep -E '^(un)?revert/<KODE>-[0-9]+$'` (GitLab: `glab mr list --merged -F json` lalu `source_branch` dengan filter yang sama), ambil nomor urut `<n>` tertinggi dari branch `revert/<KODE>-<n>`. Ada, dan belum ada PR merged dari `unrevert/<KODE>-<n>` dengan `<n>` yang sama → buat PR **revert dari revert** (branch `unrevert/<KODE>-<n>`; aturan di `build-release.md` → Rilis) dan merge setelah "ya"; baru PR tiket. Sudah ada pasangannya → lewati.
     - Lolos → minta "ya" user, lalu merge: `gh pr merge <n> --repo <upstream> --squash|--merge` / `glab mr merge <n>`, strategi dari memory; belum tercatat → tanya, jangan menebak. Gagal satu syarat → lapor + saran, tidak merge. Komentar tiket (link PR + commit merge, plus catatan bersyarat QA bila ada); status tiket tidak diubah.
4. **Ringkasan** ke user:
   | KODE | Feedback | Tindakan | Build/PR | Status |
   |---|---|---|---|---|

Agen tidak pernah memindah tiket ke Done dan tidak pernah merge PR rilis ke `<primary>`.

## Berhenti lebih awal / galat
- Platform tiket belum dipilih / adapternya atau `gh`/`glab` tidak terjangkau, status Todo belum ada di daftar → berhenti dan tanya.
- Build terhenti/dibatalkan → lepas kunci `build:heavy` (`release build:heavy <owner>`, `devices.md` → Build berat) sebelum lapor.
- Tidak ada yang di-merge atau dibuild tanpa jawaban "ya" yang diminta di atas.
