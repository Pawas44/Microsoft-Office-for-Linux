# Plan — Microsoft-Office-for-Linux Repository Build

> **Scope & Compatibility Notice:**
> - **Licensing boundary:** Automated license-bypass / activation cracking (`activator/Activator.cmd`, `ohook.dll`, Ohook hook) is excluded. Only legitimate ODT `PIDKEY` / KMS / `ospp.vbs` licensing checks are included.
> - **ODT pairing fix:** Fixed `prompt.txt` mismatch where `Channel="PerpetualVL2024"` was paired with `ProPlus2024Retail`; matched `PerpetualVL2024` with `ProPlus2024Volume` (and added `--edition retail` for `Channel="Retail"` + `ProPlus2024Retail`).

1. `./research_notes.md` — findings from the search gate, with source URLs.
   - Purpose: Document Wine 64-bit prefix behavior, ODT product/channel pairing (`ProPlus2024Volume` vs `ProPlus2024Retail`), and Office 2024 Wine compatibility caveats.
   - Weapon: Markdown / Web search verification.
   - Deps: None.

2. `./.gitignore` — repository exclusion rules.
   - Purpose: Exclude ISO images, CAB/install media in `assets/office_iso/`, `.wine-office2024/`, extracted staging directories, logs, and local key overrides.
   - Weapon: Git ignore rules.
   - Deps: None.

3. `./config/configuration.xml` — base ODT configuration template for Office 2024 x64.
   - Purpose: Provide valid `PerpetualVL2024` / `ProPlus2024Volume` XML configuration excluding unneeded legacy apps (`Groove`, `Lync`, `OneDrive`, `Teams`).
   - Weapon: Office Deployment Tool XML.
   - Deps: `./research_notes.md`.

4. `./assets/office_iso/.gitkeep` — placeholder to preserve repository layout.
   - Purpose: Keep `assets/office_iso/` directory structure in Git while ignoring actual installer binaries.
   - Weapon: Empty marker file.
   - Deps: `./.gitignore`.

5. `./install_office.sh` — automated Bash installer for Kali Linux / Debian / Ubuntu.
   - Purpose: Install Wine + dependencies, initialize 64-bit `~/.wine-office2024` prefix with `dotnet48` and `vcrun2019`, clean stale Office registry keys / ClickToRun installs, unpack ISO/source, generate runtime ODT XML, run `setup.exe /configure`, verify/apply legitimate KMS or MAK licensing via `ospp.vbs`, and provide optional Git initialization/push helper.
   - Weapon: Bash (`set -euo pipefail`), `apt-get`, `wine`, `winetricks`, `7z`, `reg.exe`, `git`.
   - Deps: `./config/configuration.xml`, `./.gitignore`.

6. `./README.md` — project documentation, verification guide, compatibility notes, and GitHub push instructions.
   - Purpose: Explain repo layout, usage, Word verification (`WINWORD.EXE` / `ospp.vbs /dstatus`), Wine limitations + VM/WinApps fallback, and GitHub push commands.
   - Weapon: Markdown.
   - Deps: `./install_office.sh`, `./config/configuration.xml`.
