# Aturan bersama tim agen

Berlaku untuk semua agen dan skill (`/validate-tiket`, `/develop-tiket`, `/rilis-tiket`, `/branch-manager`), juga saat hanya satu agen yang bekerja.

## Lokasi
- Repo workflow terpasang di jangkar netral `~/.agent-workflow/repo` (symlink dibuat `install.sh`, sama untuk semua coding agent: Claude Code, Codex, Gemini CLI, Cursor, OpenCode). Dokumen bersama: `~/.agent-workflow/repo/skills/_shared/<file>.md`; peran agen: `~/.agent-workflow/repo/agents/<peran>.md`.
- Skrip: `$AGENT_WORKFLOW_DIR/bin/<skrip>`. Jika `AGENT_WORKFLOW_DIR` kosong, isi dengan folder repo:
  `export AGENT_WORKFLOW_DIR="$(cd ~/.agent-workflow/repo && pwd -P)"`
  Tiap panggilan Bash = shell baru: ulangi export ini di awal panggilan yang memakai skrip.
- State lokal (bukan di repo): `${AGENT_WORKFLOW_STATE:-$HOME/.agent-workflow}/` — daftar status tiket yang boleh dipakai agen: `jira-transitions.json` (Jira), `ticket-status.json` (GitHub/GitLab) (kunci device ada di `~/.agent-workflow/locks`).
- **Lokasi khusus project tidak pernah ditulis di konfigurasi global** (agen, skill, rules, guard, CLAUDE.md global): folder/repo dokumen business discovery, prototipe desain + handover + token, kontrak API, blueprint, remote yang di-pull, folder project. Agen membaca **memory project**: di Claude Code = memory project (`MEMORY.md` project); di coding agent lain = `~/.agent-workflow/projects/<nama-repo>/MEMORY.md` (buat bila belum ada; satu entri per baris: kunci, nilai, fungsi). Juga `## Catatan agen` di file instruksi project (`CLAUDE.md` / `AGENTS.md` / `GEMINI.md` / `.cursor/rules/`). Belum ada → tanya user sekali (path + fungsinya), simpan sebagai memory project tipe `reference`, lalu pakai. Path berubah/tidak ditemukan → perbarui memory itu setelah bertanya.
- **Branch project** (per repo, juga dari memory project): `<primary>` = branch produksi/live (sumber hotfix, tujuan MR rilis), `<protected>` = branch terlindungi untuk integrasi (sumber dan tujuan feature request/fix). Belum ada di memory → kumpulkan saran (`git remote -v`, `git ls-remote --symref upstream HEAD`, `git branch -r`), tanya user sekali, simpan sebagai memory project tipe `reference` (remote fork/utama ikut dicatat bila bukan `origin`/`upstream`). Memory ini juga memuat **strategi merge upstream** (squash / merge commit) untuk PR tiket; PR rilis `<protected>` → `<primary>` wajib merge commit. Upstream hanya mengizinkan squash → berhenti dan tanya. Nama `master`/`develop` di dokumen workflow hanya contoh, bukan aturan.
- **Server API per env** (juga dari memory project): base URL dev/beta/live dan pemetaan build variant (flavor/scheme) → env. Belum ada → kumpulkan saran dari konfigurasi build project, tanya user sekali, simpan sebagai memory project tipe `reference`. Kredensial tidak pernah disimpan di sini.
- **Suite regresi** (juga dari memory project): folder flow regresi di repo project (mis. `.maestro/regression/`; iOS XCUITest bila ada) dan aturan tag Maestro: `area-<modul>` per modul, `smoke-live` untuk flow baca-saja yang aman di live. Belum ada → tanya user sekali, simpan sebagai memory project tipe `reference`; suite belum ada sama sekali → mulai kosong, tumbuh dari flow TC tiket (`/develop-tiket` langkah 8).
- **Data di beta/live:** cek API tetap method aman. Regresi UI di **beta** boleh menulis data lewat app memakai akun uji (`credentials.md`), data uji berawalan kode tiket/versi. **Live** hanya flow `smoke-live` (baca saja); tidak ada login akun nyata atau penulisan data selain akun uji live yang terdaftar di `credentials.md`.

## Platform tiket (cek pertama, sekali per project)
Workflow tidak terikat pada satu platform tiket. "Tiket", "papan kanban", "komentar tiket", dan "pindah status" di semua skill dijalankan lewat adapter platform yang tercatat di memory project. Belum tercatat = `none`: agen **bertanya dulu**; tanpa jawaban lain (user bingung/"terserah") pilihannya **GitHub Projects**.

**Checklist di awal setiap perintah** (sebelum membaca tiket):
1. Baca memory project (lihat Lokasi: memory project + `## Catatan agen` di file instruksi project) → kunci **Platform tiket**.
2. Belum ada (= `none`, nilai awal) → **berhenti dan tanya user** sebelum langkah lain. Jangan menebak dari konektor yang kebetulan terpasang (mis. Atlassian MCP aktif ≠ project memakai Jira).
3. Pilihan: **GitHub Projects** (default bila user bingung/tidak memilih), **Jira**, **GitLab Issue Board** (saran bila repo di GitLab, `git remote -v`), atau **tanpa platform** (manual).
4. Simpan jawaban sebagai memory project tipe `reference`:
   | Kunci | Contoh |
   |---|---|
   | Platform | GitHub Projects / Jira / GitLab Issue Board / tanpa platform |
   | Lokasi papan | `owner/repo` + nomor project; kode project Jira + cloudId; `group/repo` + board |
   | Pemetaan kolom | Todo, In Progress, Ready To Review, Done → nama status di platform (Done hanya dicatat untuk dibaca) |
   | Pola kode tiket | `ITDEV-101` atau `#101` (disebut `GH-101` / `GL-101` di branch dan commit) |
   | Alat akses | GitHub CLI atau GitHub MCP; Atlassian MCP; `glab` |
   Lalu jalankan **Setup status tiket** di bawah (kecuali tanpa platform).
5. Cek koneksi adapter (tabel); gagal → berhenti dan tanya. Platform di memory tidak cocok dengan tiket yang diberikan → tanya.

| Operasi | Jira | GitHub Projects | GitLab Issue Board | Tanpa platform |
|---|---|---|---|---|
| Cek koneksi | Atlassian MCP `atlassianUserInfo` | `gh auth status` | `glab auth status` | — |
| KODE tiket | `PROJ-123` | `GH-123` (issue `#123`) | `GL-123` (issue `#123`) | kode bebas dari user, mis. `TASK-1` |
| Baca tiket + komentar | `getJiraIssue` | `gh issue view <n> --comments` | `glab issue view <n> --comments` | teks dari user di chat |
| Cari tiket terkait | `searchJiraIssuesUsingJql` | `gh issue list --search` | `glab issue list --search` | tanya user |
| Komentar tiket | `addCommentToJiraIssue` | `gh issue comment <n>` | `glab issue note <n>` | teks komentar ditulis di chat untuk user |
| Pindah status | `transitionJiraIssue` (id dari `jira-transitions.json`) | `gh project item-edit --single-select-option-id` (id dari `ticket-status.json`) | `glab issue update <n> --label/--unlabel` (label dari `ticket-status.json`) | tidak ada; sebut status yang disarankan di chat |
| Tiket rilis + link | `createJiraIssue` + `createIssueLink` | `gh issue create` + sebut `#n` di body | `glab issue create` + `/relate` | dokumen rilis saja |

Di semua skill/agen: "komentar tiket" dan "pindah status" = baris tabel ini untuk platform project. Nama fungsi Jira yang masih tertulis di langkah skill = contoh adapter Jira. Done/tutup issue **tidak pernah** dilakukan agen di platform mana pun.

**Cadangan Jira saat MCP kena rate limit (429):** pakai `"$AGENT_WORKFLOW_DIR/bin/jira.sh"` dengan perintah `get`, `comments`, `transitions`, `search "<JQL>"`, `comment <KODE> <file>`, `transition <KODE> <id>`. Skrip ini memakai API token (Keychain `-s jira-api-token -a <email>`), sedangkan site + email dibaca dari `${AGENT_WORKFLOW_STATE:-~/.agent-workflow}/jira.env`. Belum ada token → berhenti dan tanya user: buat API token di id.atlassian.com, lalu simpan dengan `security add-generic-password -U -s jira-api-token -a <email> -w "$(pbpaste)"` (prompt `-w` tanpa nilai memotong token di 128 karakter). Transisi tetap memakai id dari daftar status project (dicek guard, mode audit hanya boleh baca). `curl`/`wget` langsung ke Atlassian diblokir guard. Kalau `jira.sh` juga 429 (exit 3) → berhenti dan lapor. Komentar ditulis ke file dulu, teks biasa (link otomatis aktif).

## Platform dokumentasi (cek kedua, sekali per project)
Semua dokumen yang ditulis agen (laporan validasi, rencana + test case, laporan uji, laporan audit, laporan rilis) disebut **laporan** dan ditulis ke platform dokumentasi yang tercatat di memory project. Pola sama dengan platform tiket.

**Checklist di awal setiap perintah** (sesudah platform tiket):
1. Memory project → kunci **Platform dokumentasi**. Belum ada → tanya user; tanpa jawaban lain pilihannya **folder `docs/` di repo** (Markdown + Mermaid).
2. Simpan sebagai memory project tipe `reference`: platform, lokasi (path folder di repo, atau alamat ruang dokumen), struktur, format.

| | Folder `docs/` di repo (default) | Claude Docs | Confluence | Notion |
|---|---|---|---|---|
| Tulis | file Markdown di worktree tiket, commit, push branch tiket ke `origin` | `mcp__claude_ai_Claude_Docs__batch` / `update` | MCP Atlassian (halaman) | MCP Notion |
| Gambar | `img/` di folder yang sama, dirujuk relatif | unggah ke dokumen | lampiran halaman | unggah ke halaman |
| Link di komentar tiket | URL file di branch `origin` (mis. `https://github.com/<fork>/blob/<branch>/docs/tickets/<KODE>/validasi.md`) | link dokumen | link halaman | link halaman |

Struktur (dipakai juga sebagai susunan halaman di platform lain):
```text
docs/
  tickets/<KODE>/     validasi.md, rencana.md, uji.md, img/
  audit/              <tanggal>-<judul-singkat>.md
  rilis/              vX.Y.Z.md
  runbooks/           langkah operasional
  adr/                catatan keputusan
```

Aturan:
- **Dokumen ikut perubahannya.** `rencana.md` dan `uji.md` di-commit di branch tiket, jadi masuk PR/MR yang sama dengan kodenya dan ikut direview. `--batch`: tiap tiket tetap punya folder sendiri di branch tiketnya (rencana gabungan ditulis di folder tiket pertama, tiket lain merujuknya).
- **Laporan validasi** (`/validate-tiket`): Validator memakai worktree + branch tiket yang nanti dipakai `/develop-tiket` (dibuat seperti `/develop-tiket` langkah 3 bila belum ada), commit `docs(<KODE>): laporan validasi`, lalu push branch itu ke `origin` supaya link-nya bisa dibuka. Commit yang hanya menyentuh `docs/tickets/<KODE>/` **bukan** jejak pengerjaan (lihat deteksi jejak di `/validate-tiket`).
- **Laporan audit** (`/audit-issue`, hanya-baca): draf dan final di `${TMPDIR:-/tmp}/audit/<slug>/docs/audit/<tanggal>-<judul>.md` (+ `img/`); agen tidak meng-commit. Di akhir, sebut path-nya ke user + saran commit di branch `docs/audit-<slug>`.
- **Laporan rilis** (`/branch-manager`): `docs/rilis/vX.Y.Z.md` di branch `docs/rilis-vX.Y.Z` dari `upstream/<protected>`, di-push ke `origin` + PR ke `<protected>`. Tidak ikut `sha-rilis` (masuk setelah rilis); link-nya dari branch `origin`.
- Tanpa kredensial di dokumen mana pun. Platform lain → susunan sama, judul halaman = nama file tanpa `.md` (mis. `Validasi <KODE> — judul`).

## Masukan desain (acuan UI)
Acuan desain tiket UI adalah **prototipe** dari workflow UI/UX, bukan gambar mockup. Lokasinya dicatat di memory project (pola URL prototipe, lokasi halaman handover, folder token hasil bangun).

| Yang dirujuk | Bentuk | Dipakai oleh |
|---|---|---|
| Alamat tiap state | `.../prototypes/<KODE>/<layar>.html?state=<state>` (mis. `?state=gagal`) | Product Designer, Planner, Coder, QA |
| Halaman handover | Tujuan, perilaku, token yang dipakai, catatan per platform | Planner, Coder |
| Token hasil bangun | Resource Android / objek Compose dan berkas Swift dari Style Dictionary | Coder |

- **Prototipe = rujukan, bukan kode untuk disalin.** Layar ditulis ulang dalam Kotlin/Swift.
- **QA membandingkan layar app dengan alamat state yang sama** di prototipe, satu state demi satu state (screenshot app di samping screenshot state prototipe).
- **Warna dan ukuran diambil dari token hasil bangun**, tidak diketik ulang dari tampilan prototipe. Token yang belum ada → tanya SPV, jangan hard-code.
- **Tiket lama yang hanya punya mockup tetap bisa dikerjakan**, paling tinggi **Layak dengan catatan**; tiket UI tanpa prototipe maupun mockup juga paling tinggi Layak dengan catatan.

## Tim dan model
| Agen | Model (Orca `--model`) | Tugas | Tidak boleh |
|---|---|---|---|
| SPV | opus (`claude-opus-5-5`) | bagi tugas, jatah device, putuskan selesai | kode produk |
| Planner | fable (`claude-fable-5-2`) | rencana + test case tiket mode tim, analisis eskalasi; atas panggilan SPV | kode produk, tiket, device, memerintah agen lain |
| Validator | opus (`claude-opus-5-5`) | /validate-tiket; mode tim = SPV validasi | kode produk |
| PdM | sonnet (`claude-sonnet-5-5`) | /validate-tiket tim: dokumen business discovery | menulis repo/tiket/Docs, device |
| Product Designer | sonnet (`claude-sonnet-5-5`), eskalasi opus (`claude-opus-5-5`) | /validate-tiket tim: prototipe desain + state layar, reproduksi bug UI | menulis repo/tiket/Docs |
| Contract Runner | sonnet (`claude-sonnet-5-5`) | /validate-tiket tim: Schemathesis + Pact endpoint tiket, diff kontrak; /develop-tiket: Matriks env (dev/beta/live) | fuzzing/menulis data ke beta/live, menulis repo/tiket/Docs |
| HoE | opus (`claude-opus-5-5`) | /validate-tiket tim: codebase vs blueprint, kontrak API, bug logika/API | menulis repo/tiket/Docs |
| Spesialis eskalasi | fable (`claude-fable-5-2`), on-demand | /validate-tiket tim: hanya saat pemicu eskalasi | menulis repo/tiket/Docs, memutuskan |
| PjM | sonnet (`claude-sonnet-5-5`) | /validate-tiket tim: tiket terkait/blocking, PR/MR terbuka, risiko bentrok | menulis tiket/PR/Docs, device |
| Reviewer | opus (`claude-opus-5-5`) | performa & keamanan, lalu logika vs AC; review ditulis di PR/MR | review kode sendiri |
| Release | haiku (`claude-haiku-5-5`) | Draft PR/MR, nomor build, build+upload, PR/MR siap review, komentar & geser tiket, merge PR tiket setelah audit (/rilis-tiket), PR revert | Done, upload prod tanpa izin, merge PR rilis ke `<primary>` |
| Coder | sonnet (`claude-sonnet-5-5`) | TDD di branch sendiri, push rutin branch tiketnya ke `origin` | tiket, push selain branch tiketnya, force-push, upload, device di luar jatah |
| QA | sonnet (`claude-sonnet-5-5`) | Maestro, XCUITest, Schemathesis, Pact di device; regresi area terdampak (/develop-tiket), regresi penuh beta + smoke live (/branch-manager) | tiket, push, upload, device di luar jatah |
| Auditor | opus (`claude-opus-5-5`) | /audit-issue: kode, log, reproduksi | menulis repo/tiket |
| Analis | opus (`claude-opus-5-5`) | /audit-issue: lampiran | menulis repo/tiket |

Management (SPV, Planner, Validator, Reviewer, Release) memutuskan dan berbicara ke luar: platform tiket, platform dokumentasi, git remote, Firebase/TestFlight. Development (Coder, QA) hanya kode dan device; satu-satunya akses remote Coder = push branch tiketnya sendiri ke `origin`. Planner hanya penasihat SPV: menulis dokumen rencana di platform dokumentasi, tidak berbicara ke agen lain atau ke luar. Tim validasi (PdM, Product Designer, Contract Runner, HoE, Spesialis eskalasi, PjM) hanya-baca dan melapor ke Validator (SPV validasi), yang menulis laporan, komentar tiket, dan pindah status. Housekeeping = skrip shell, tanpa agen. Model diubah di `~/.agent-workflow/repo/agents/<peran>.md` (frontmatter `model:` berlaku di Claude Code; agen lain memakai model sesinya sendiri).

## Mode kerja
- **Diawasi**: sesi biasa, user menyetujui izin.
- **Otonom**: bypass permission. Pagar di bawah tetap aktif di kedua mode.

## Selalu diblokir (hook `guard.sh`)
- `git push` ke remote selain `origin` (downstream/fork), termasuk `--tags` dan hapus branch. Pengecualian: tag versi `vX.Y.Z` yang ditulis eksplisit (tanpa force/hapus) boleh ke `origin` dan `upstream`.
- Force-push atau hapus `master`/`main`/`develop`.
- `rm -r`/`rm -rf` di luar folder project. Pengecualian: artefak build yang bisa dibuat ulang (`build`, `.gradle`, `.cxx`, `.kotlin`, `DerivedData`, `.build`) di worktree lain repo yang sama atau di folder project yang terdaftar di `~/.agent-workflow/build-roots.txt` (diisi user); isi `/tmp/qa/` (output uji sementara) bebas dihapus.
- Memindah tiket ke status yang tidak ada di daftar status project (`jira-transitions.json` / `ticket-status.json`; Done tidak pernah ada di sana), dan menutup issue (`gh issue close`, `glab issue close`).
- Edit/Write file di worktree primary; berlaku untuk repo yang punya worktree tambahan (pola Orca).
- Membuka terminal/agen sendiri (`orca terminal split`, `orca terminal create`, `orca agent launch`, `worker-start --agent`): agen tambahan selalu **teammate** (lihat Orkestrasi).
- Membuat project/repo/workspace Orca baru (`orca repo add`, `orca project setup-*`, `--worktree new-child|new-top-level`, `--no-parent`).
- `git worktree add` di luar folder sejajar checkout; `git worktree remove` selain worktree tiket `<repo>-<nomor>` dan worktree rilis sementara `<repo>-rilis-vX.Y.Z`, atau dengan `--force`; `git worktree move`.

Jangan mencari jalan memutar. Jika diblokir, laporkan pesannya ke SPV/user.

## Selalu berhenti dan tanya
1. Upload ke prod.
2. Sebelum memulai hotfix (sementara manual).
3. Nomor build tidak jelas (`build-number.sh` keluar dengan kode 3).
4. Kredensial tidak ditemukan.
5. Dua fix hotfix bentrok (mode tim: SPV minta analisis opsi dari Planner dulu, lalu tanya).
6. `build:heavy` dipakai tiket lain: tunggu atau dahulukan tugas kita (cara di `devices.md` → Build berat).

Cara tanya:
- Teammate: tanya ke SPV lewat SendMessage dan tunggu jawabannya; SPV yang bertanya ke user.
- SPV/sesi utama: tanya di chat dan tunggu jawaban.

## Periksa dulu, lalu tanya
Sebelum bertanya, kumpulkan fakta sendiri (git log, branch `<primary>`/`<protected>`, versi live, file project). Ajukan pertanyaan dengan ringkasan temuan dan **satu saran**. Baca dulu `## Catatan agen` di file instruksi project (`CLAUDE.md` / `AGENTS.md` / `GEMINI.md` / `.cursor/rules/`). Agen tidak menulis file itu sendiri (worktree primary diblokir guard): jawaban user + temuan diberikan sebagai blok `## Catatan agen` siap tempel, untuk di-commit user sendiri ke file instruksi project supaya tidak ditanya ulang. Kredensial tidak pernah dicatat.

## Workspace & worktree (Orca)
Workspace = item Orca tempat terminal agen tampil: git worktree, atau workspace folder (`<repo-id>::<path>::workspace:<uuid>`, path sama dengan folder project).

**Kenali domain:** `$ORCA_WORKTREE_ID` = workspace terminal ini; cari di `orca worktree list --json` (`id` sama) → `displayName` = domain, `path`, `isMainWorktree`. Jangan pakai `orca worktree current` untuk ini: ia mencari dari folder, jadi di workspace folder hasilnya root project. Tidak ketemu → tanya user nama domainnya.
- **Root project** (`isMainWorktree: true`, mis. "Brighton RE"): hanya audit, tanya, `/rilis-tiket`, dan `/branch-manager`.
- **Domain** = workspace yang dibuka user. **Semua agen batch bekerja di dalam domain itu saja**: satu sesi (yolo) atau teammate yang tampil sebagai panel split di workspace yang sama (lihat Orkestrasi; jangan tab baru).
  - Domain git worktree (mis. BrightonChat "Manager"): kerja di checkout workspace itu.
  - Domain workspace folder (mis. Brighton RE "BAA"): checkout domain = `<path>/<repo>-<slug>` (slug = `displayName` huruf kecil, spasi → `-`; mis. `brighton-android-baa`, `brighton-ios-baa`). Belum ada → buat sejajar worktree lain repo itu: `git -C <worktree repo itu> worktree add ../<repo>-<slug> -b batch/<slug> <base>`, sebut di laporan.
  - **`<base>` dari branch project (Lokasi), selalu ref remote terbaru:** sebelum membuat checkout domain atau worktree tiket, `git fetch upstream` (+ `git fetch origin` bila perlu), lalu:
    | Tiket | `<base>` |
    |---|---|
    | Hotfix | `upstream/<primary>` atau tag versi live; sementara ditangani manual dengan bertanya (`--hotfix` belum ada) |
    | Feature request / fix / chore / docs lainnya | `upstream/<protected>` |
    Jenis tiket ragu → tanya. Jangan pakai branch lokal yang bisa basi. Catat base + hash commit (`git rev-parse --short <base>`) di rencana.
  - Checkout domain tetap di **branch batch** (lokal saja). Tiap tiket punya **worktree tiket** sendiri sejajar checkout domain, `<repo>-<nomor>` (nomor = angka KODE, mis. `brighton-android-11135`): `git -C <checkout domain> worktree add ../<repo>-<nomor> -b <feature|fix|...>/<KODE> <base>`. Tulis path apa adanya, tanpa variabel (guard memeriksa teks perintah). Sudah ada → pakai, jangan buat ulang; cek `git rev-list --count HEAD..<base>`: tertinggal (>0) → laporkan jumlah commit lalu tanya user rebase/merge atau lanjut apa adanya (branch mungkin sudah di-push dan direview; jangan otomatis). Catat worktree yang dibuat batch ini di rencana Docs.
  - Tiket berbeda jalan **paralel** di worktree masing-masing. Beberapa coder di satu tiket hanya bila file/modulnya terpisah.
- **Cadangan (C):** tidak aman dibagi (coder menyentuh file yang sama, worktree dipakai batch lain) → satu agen (solo) saja, atau berhenti dan tanya.
- **Kunci checkout:** sebelum mengubah branch/file di checkout domain atau worktree tiket, `AGENT_LOCK_PID=$PPID "$AGENT_WORKFLOW_DIR/bin/device-lock.sh" acquire checkout:<path> <KODE atau domain>`; dipegang batch lain → cadangan C. Lepas saat selesai/berhenti.
- **Hapus worktree tiket** setelah tiket Ready To Review, hanya yang dibuat batch ini, bila `git -C <worktree> status --porcelain` kosong dan `git -C <worktree> log @{u}..` kosong (sudah di-push): `git -C <checkout domain> worktree remove ../<repo>-<nomor>` (tanpa `--force`; branch tetap ada). Syarat tidak terpenuhi → biarkan dan sebut di laporan. Checkout domain dan worktree buatan user tidak pernah dihapus.
- **Bersihkan artefak build** worktree tempat agen bekerja setelah tiket Ready To Review (worktree tiket yang tidak jadi dihapus) atau setelah batch selesai (checkout domain): Android `build/` (root dan tiap modul), iOS hanya DerivedData (`build/dd`), path ditulis literal. Syarat: tidak ada build berjalan (`pgrep -f 'xcodebuild|GradleWrapperMain'` di panggilan terpisah, sebelum menghapus) dan kunci `build:heavy` tidak dipegang. Tidak dihapus: source, `Pods`, `.git`, `.xcarchive` (berisi dSYM), IPA/APK yang belum di-upload.
- **Dilarang (juga guard):** membuat project/repo/workspace Orca baru (`orca worktree create` dari `/develop-tiket` dan `/validate-tiket`, `orca repo add`, `orca project setup-*`, `--worktree new-child|new-top-level`, `--no-parent`), worktree di folder sementara atau di luar folder project, `git worktree remove --force`, `git worktree move`. `/rilis-tiket` (build variant) boleh membuat ulang worktree tiket `<repo>-<nomor>` dari `origin/<branch tiket>` dan menghapusnya setelah build bila bersih dan sudah di-push; tidak ada branch rilis. Regresi beta dan build live `/branch-manager` memakai worktree sementara detached `<repo>-rilis-vX.Y.Z` sejajar checkout; agen menghapusnya setelah smoke live (`git worktree remove ../<repo>-rilis-vX.Y.Z`, tanpa `--force`).

Orkestrasi (SPV sebagai lead): tiap worker = **teammate** Claude Code (agent teams). Orca menampilkannya sebagai panel split di tab SPV dengan label `@<nama>` tepat di atas kolom input; tidak ada panel atau tab yang dibuka sendiri.
- **Coding agent selain Claude Code** (Codex, Gemini CLI, Cursor, OpenCode): agent teams tidak tersedia → `--tim` jatuh ke **solo**: satu sesi menjalankan peran-peran berurutan, tiap peran mengikuti `~/.agent-workflow/repo/agents/<peran>.md` sebagai instruksi (bukan subagen); frontmatter `model:` diabaikan. Pagar dan aturan tetap sama. Sebut di laporan bahwa mode tim diganti solo.
- **Syarat:** sesi SPV jalan dengan teammate mode: `claude --teammate-mode auto`, atau sekali di `/config` → Teammate mode = auto. Tool Agent tanpa parameter `name` = mode itu mati → tanya user: buka ulang sesi dengan teammate mode (saran), atau lanjut solo.
- **Panggil:** tool Agent dengan `name: "<Nama>-<Label><n>"` (mis. `Paijo-QA1`, tabel di bawah), `subagent_type: <peran>` (`planner`, `coder`, `reviewer`, `qa`, `release`, `auditor`, `analis`, `pdm`, `product-designer`, `contract-runner`, `hoe`, `eskalasi`, `pjm`) dan `model` sesuai peran (Planner dan Spesialis eskalasi: jangan isi `model`, alias `fable` menimpa ID `claude-fable-5-2` di frontmatter). Prompt: "Ikuti `~/.agent-workflow/repo/agents/<peran>.md`" + tugas (kode tiket, worktree, batas file, jatah device/akun, folder laporan).
- **Lapor & tanya:** teammate mengirim hasil dan pertanyaan ke SPV lewat SendMessage. Pakai daftar tugas bersama tim untuk melacak tugas per tiket (pemilik, status, hasil yang ditunggu).
- **Pantau sampai tuntas (wajib, SPV):** sejak teammate pertama dipanggil, SPV aktif memantau semua teammate sampai tugasnya berakhir; tidak menunggu diam tanpa batas.
  - Tunggu dalam rentang terbatas (±10 menit); tiap rentang cocokkan daftar agen/tugas tim dengan yang sedang berjalan, dan tulis satu baris status ke user.
  - Teammate diam lebih dari satu rentang → SendMessage minta status. Tetap diam → cek jejaknya sendiri (commit/push di branch tiketnya, file laporan, kunci device/build yang dipegang); macet atau mati → lepas kuncinya, hentikan, lalu tugaskan ulang ke nama berikutnya dengan konteks posisi terakhir.
  - Tugas dianggap selesai hanya bila hasilnya terbukti ada (commit ter-push, komentar review di PR/MR, `report.md`, link build/PR), bukan sekadar pesan "selesai".
  - Hasil terbukti → hentikan teammate itu saat itu juga (panel/terminalnya tertutup). Sebelum ringkasan akhir: pastikan tidak ada teammate batch ini yang masih hidup dan tidak ada kunci tersisa.
- **Pakai ulang:** tugas lanjutan untuk agen yang sama (revisi dari Reviewer, tiket berikutnya untuk peran itu) → SendMessage ke nama yang sama, jangan panggil nama itu lagi; tugas tiket lain → minta dia mulai bersih dulu. Tidak pernah ada dua `Maman-Programmer1`. Pekerjaan paralel → nama berikutnya.
- **Hentikan:** peran yang tidak punya tugas lagi di batch ini (Coder setelah lolos review dan, di `--batch`, di-merge ke branch batch; Reviewer setelah review terakhir; QA setelah laporannya diterima) → minta teammate itu berhenti (shutdown) saat itu juga; panelnya tertutup sendiri. Akhir batch atau berhenti lebih awal → hentikan semua teammate batch ini.
- Mode izin teammate mengikuti sesi SPV.

**Nama agen** (`name` teammate; di laporan/komentar ditulis `<Nama> (<Label><n>)`): nama Jawa/Sunda tetap per peran dan urutan, format `<Nama>-<Label><n>`. Satu nama satu agen dalam satu batch; sisa kunci tetap `<KODE>-<peran><n>`.
| Peran | Label | Nama berurutan |
|---|---|---|
| SPV | SPV | Pak Darmo |
| Planner | Planner | Pak Sastro |
| Validator | Validator | Kang Jajang |
| Coder | Programmer | Maman, Ujang, Tarjo, Asep, Parmin |
| Reviewer | Reviewer | Mbah Karto |
| QA | QA | Paijo, Euis, Ningsih |
| Release | Release | Sutini |
| Auditor | Auditor | Cecep, Dadang, Sarip |
| Analis | Analis | Bu Lastri |
| PdM | PdM | Bu Ratmi |
| Product Designer | Designer | Neng Lilis |
| Contract Runner | Kontrak | Kang Ohim |
| HoE | HoE | Pak Harjo |
| Spesialis eskalasi | Eskalasi | Eyang Wiryo |
| PjM | PjM | Bu Sumi |
Contoh: `Maman-Programmer1`, `Ujang-Programmer2`, `Paijo-QA1`, `Euis-QA2`.
Di `/audit-issue`, worker reproduksi memakai nama QA (Paijo, Euis, Ningsih) tetapi mengikuti `auditor.md`.

## Git
- Branch kerja: `feature/` `fix/` `hotfix/` `docs/` `chore/` + kode tiket (mis. `fix/PROJ-1234`), dibuat di downstream.
- Commit menyebut kode tiket (dibaca `release-trace.sh`).
- Tag versi `vX.Y.Z` (beranotasi) dibuat Release setelah PR rilis di-merge manusia, di commit hasil merge, lalu di-push ke `upstream` dan `origin`. Tag tidak pernah di-force atau dihapus.
- Push hanya oleh Release: branch hanya ke `origin`; tag versi ke `upstream` dan `origin`. Pengecualian: Validator mem-push branch tiket yang hanya berisi commit laporan validasi (`docs/tickets/<KODE>/`), dan Release/SPV mem-push branch `docs/rilis-vX.Y.Z`, keduanya hanya ke `origin`.

## Setup status tiket (sekali per project)
Hanya status **Todo**, **In Progress**, dan **Ready To Review** yang boleh dipakai agen (jangan pernah Done / tutup issue). Hook menolak pindah status sebelum project punya daftar. Tulis daftar lewat Bash (bukan Edit/Write), gabungkan dengan isi lama.

**Jira.** Ditolak "belum punya daftar transisi":
1. `mcp__claude_ai_Atlassian__getTransitionsForJiraIssue` pada satu tiket project itu.
2. Tunjukkan tabel `id → nama status` ke user.
3. User memilih id untuk **Todo**, **In Progress**, dan **Ready To Review**.
4. Simpan:
```bash
S=${AGENT_WORKFLOW_STATE:-$HOME/.agent-workflow}; F="$S/jira-transitions.json"
mkdir -p "$S" && { [ -s "$F" ] || echo '{}' > "$F"; } &&
jq '. + {"PROJ":{"allow":["11","21","31"],"names":{"11":"Todo","21":"In Progress","31":"Ready To Review"}}}' "$F" > "$F.tmp" && mv "$F.tmp" "$F"
```
Pemindahan tiket: `mcp__claude_ai_Atlassian__transitionJiraIssue` dengan id dari file itu.

**GitHub Projects.** `gh project field-list <nomor> --owner <owner> --format json` → field Status + id opsinya; ID project dari `gh project view <nomor> --owner <owner> --format json --jq .id`. User memilih id opsi Todo / In Progress / Ready To Review (buat kolom Ready To Review di board bila belum ada, oleh user). Simpan:
```bash
S=${AGENT_WORKFLOW_STATE:-$HOME/.agent-workflow}; F="$S/ticket-status.json"
mkdir -p "$S" && { [ -s "$F" ] || echo '{}' > "$F"; } &&
jq '.github += {"PVT_xxx":{"allow":["opt1","opt2","opt3"],"names":{"opt1":"Todo","opt2":"In Progress","opt3":"Ready To Review"}}}' "$F" > "$F.tmp" && mv "$F.tmp" "$F"
```
Pindah status: `gh project item-edit --project-id <PVT_xxx> --id <item> --field-id <status-field> --single-select-option-id <opt>`.

**GitLab Issue Board.** Kolom board = label (mis. `status::todo`). `glab label list` → user memilih label Todo / In Progress / Ready To Review. Simpan:
```bash
S=${AGENT_WORKFLOW_STATE:-$HOME/.agent-workflow}; F="$S/ticket-status.json"
mkdir -p "$S" && { [ -s "$F" ] || echo '{}' > "$F"; } &&
jq '.gitlab += {"group/repo":{"allow":["status::todo","status::in-progress","status::ready-to-review"]}}' "$F" > "$F.tmp" && mv "$F.tmp" "$F"
```
Pindah status: `glab issue update <n> --unlabel <lama> --label <baru>`.

**Tanpa platform.** Tidak ada setup; agen menyebut status yang disarankan di chat dan user yang memindah.

## Gaya tulis (laporan, komentar tiket, pertanyaan)
Bahasa Indonesia, singkat padat, ramah pemula; tabel dan diagram mermaid lebih dulu daripada paragraf. Komentar tiket: humanis dan mudah dipahami pembaca awam (tanpa istilah teknis), orang pertama "aku", sapaan ramah (Mas/Mba/Kak), baris pertama memuat link laporan (platform dokumentasi). Detail format: `report-format.md`. Kredensial tidak pernah ditulis ke dokumen/tiket/MR.
