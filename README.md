# Claude Desktop: two accounts at the same time on one Mac

Run a **second, fully independent Claude Desktop** next to your normal one on macOS, signed in to a **different Claude account** (for example work and personal), with its own chats, its own Claude Code (Code tab) history and its own Cowork data. Neither instance logs the other out.

- No patched binaries, no re-signing of Claude, no token copying. The second instance is an **unmodified APFS clone** of the official app; Anthropic's signature and notarization stay valid.
- No profile-manager UI. You get a second app, **Claude 2**, with a "2" badge on its icon.
- Plain, readable shell scripts. No network calls, no telemetry, no background service, no root.

> **Unofficial.** This project is not affiliated with, endorsed by or supported by Anthropic. "Claude" is a trademark of Anthropic. Use it only with accounts you own and follow [Anthropic's terms](https://www.anthropic.com/legal). It is meant for keeping separate accounts apart, not for getting around usage limits.

Türkçe açıklama aşağıda: [Türkçe](#türkçe)

---

## How it works

Claude 2 has two parts:

| Part | Path | What it is |
|---|---|---|
| Clone | `~/Library/Application Support/Claude-2-App/Claude.app` | An unmodified `cp -Rc` (APFS clone) of `/Applications/Claude.app`. Uses almost no extra disk space. Because it lives at a different path, macOS treats it as a separate app. |
| Launcher | `~/Applications/Claude 2.app` | A tiny AppleScript app that opens the clone with its own profile. |

The launcher runs exactly this:

```bash
open -n -a "$HOME/Library/Application Support/Claude-2-App/Claude.app" \
  --env CLAUDE_CONFIG_DIR="$HOME/.claude-2" \
  --args --user-data-dir="$HOME/Library/Application Support/Claude-2"
```

- `--user-data-dir` gives Claude 2 its own cookies, session, cache and Cowork VM.
- `CLAUDE_CONFIG_DIR` makes Claude 2's Code tab use `~/.claude-2` instead of `~/.claude`. Your original Claude and the `claude` CLI in your terminal keep using `~/.claude`.
- If Claude 2 is already running, the launcher brings it forward instead of starting a second process on the same profile (Claude itself does not prevent that).

**Never touched:** `/Applications/Claude.app` and its signature, your original profile, `~/.claude`, the Keychain, URL handlers, system settings.

## Requirements

- macOS on an APFS volume (tested on macOS 26).
- Claude Desktop installed in `/Applications/Claude.app` (tested with 18.x).

## Install

```bash
git clone https://github.com/tgoksen/claude-desktop-second-account.git
cd claude-desktop-second-account
./install.sh --dry-run   # optional: shows what will happen
./install.sh
```

Read the scripts before running them; they are short.

## First sign-in (order matters)

On macOS, sign-in links (`claude://`, email magic links, SSO callbacks) **always open `/Applications/Claude.app`**, never the clone. If you sign in to Claude 2 while your normal Claude is running, the link can land in the wrong instance and put the new account into your **original** profile.

`sign-in-mode` avoids that:

1. Quit **every** Claude window (right-click the Dock icon > Quit).
2. Double-click `sign-in-mode.command` (or run `./sign-in-mode.sh`). It opens the Claude 2 profile temporarily from `/Applications/Claude.app`, runs a safety test, and prints **SAFE** or **STOP**. Don't touch the Claude window until it does (about 20 seconds).
3. Only after **SAFE**: sign in with your **second** account.
4. Quit that window (Cmd+Q).
5. Open Claude 2 from `~/Applications/Claude 2.app`. Then open your normal Claude.

Use sign-in mode again whenever Claude 2 needs a new sign-in or an MCP/connector authorization that comes back through a `claude://` link.

## Daily use

- **Original:** `/Applications/Claude.app` as usual.
- **Claude 2:** always `~/Applications/Claude 2.app`. Don't open the clone directly; it would start without its profile (`status.sh` warns about this).
- **Dock:** drag `~/Applications/Claude 2.app` (not the running icon) into the Dock. While Claude 2 runs, the Dock also shows a plain "Claude" tile for it: the running app's name and icon belong to Anthropic's signed bundle and are intentionally not changed. Tell the windows apart by the account shown in each.
- **Don't sign in to the same account in both.**
- `./status.sh` shows which instance is which, their profiles, `CLAUDE_CONFIG_DIR` and the `claude://` handler. It never reads tokens or chat content.

## Updates

When the original Claude updates itself, the clone stays on the old version. `./status.sh` shows "Version differs". To refresh:

1. Quit Claude 2.
2. Run `./install.sh`. The clone is re-made and its signature verified; your Claude 2 account and data are kept.

If Claude 2 offers an in-app update, prefer the steps above.

## Uninstall

```bash
./uninstall.sh               # removes the launcher and the clone, keeps Claude 2's data
./uninstall.sh --purge-data  # also moves Claude 2's profile and ~/.claude-2 to the Trash (asks you to type DELETE)
```

`uninstall.sh` only removes things it can identify as its own (launcher bundle ID, a marker file in the clone folder). It never touches the Keychain item `Claude Safe Storage`, which the original Claude also uses.

## Configuration

Paths and names live in `config.sh`. Change them and run `./install.sh` again. You can make a third instance by copying the folder and changing every path and the launcher name and bundle ID.

## Known limitations

- `claude://` links (sign-in, MCP authorization, shared links) always go to `/Applications/Claude.app`. Use sign-in mode for Claude 2.
- Chrome extension pairing is off in Claude 2.
- Logs (`~/Library/Logs/Claude`) and the preferences plist are shared between both instances.
- If you use Cowork in both, each profile downloads its own VM (several GB).
- Both bundles share a bundle ID, so their updaters might share a temp folder.
- One macOS user is not a hard security boundary. For full isolation, use a separate macOS user.

### Tested vs. untested

Tested on one Mac (macOS 26, Claude Desktop 18.x): both instances running at the same time on two different accounts; Code tab isolation (`~/.claude` vs `~/.claude-2`); the clone's signature and Gatekeeper; the launcher's duplicate guard; sign-in mode.

Not yet tested: Cowork in Claude 2, refreshing the clone after a real Claude update, Claude 2 updating itself, `--purge-data`. Reports and PRs are welcome.

## Files

| File | Purpose |
|---|---|
| `config.sh` | Paths and names |
| `install.sh` | Makes the clone, builds and installs the launcher. `--dry-run`, `--build-only` |
| `sign-in-mode.sh`, `sign-in-mode.command` | Safe sign-in for Claude 2 |
| `status.sh` | Read-only diagnostics |
| `uninstall.sh` | Removes what `install.sh` created; `--purge-data` for data |
| `src/launcher.sh` | What the launcher runs |
| `src/launcher.applescript` | AppleScript wrapper (macOS 26 refuses script-only bundles) |
| `src/make-icon.js` | Draws the "2" badge on your local Claude icon at install time |

## Prior work

Thanks to these projects, which were reviewed while designing this one:

- [piotr-liszka/claude-desktop-profiles](https://github.com/piotr-liszka/claude-desktop-profiles)
- [cgclark/multi-claude-desktop](https://github.com/cgclark/multi-claude-desktop)
- [tschannik/claude-accounts](https://github.com/tschannik/claude-accounts)

This project takes the unmodified clone + `--user-data-dir` route, avoids re-signing (which drops Claude's entitlements such as Keychain access groups and virtualization for Cowork), and adds the sign-in mode, a duplicate-instance guard and separate `CLAUDE_CONFIG_DIR` for the Code tab.

## License

[MIT](LICENSE)

---

## Türkçe

Mac'te **iki farklı Claude hesabını aynı anda** kullanmak için: normal Claude'unun yanında, ayrı hesapla giriş yapılmış, tamamen bağımsız ikinci bir Claude Desktop (**Claude 2**). Sohbetler, Code sekmesi geçmişi ve Cowork verisi ayrı tutulur; biri diğerinin oturumunu kapatmaz.

- Claude'un dosyalarına dokunulmaz, yeniden imzalanmaz, token kopyalanmaz. Claude 2, resmi uygulamanın **değiştirilmemiş APFS kopyasıdır**; Anthropic imzası geçerli kalır.
- Resmi değildir, Anthropic ile bağlantısı yoktur. Yalnızca kendi hesaplarınla ve Anthropic'in kurallarına uyarak kullan.

**Kurulum:**

```bash
git clone https://github.com/tgoksen/claude-desktop-second-account.git
cd claude-desktop-second-account
./install.sh
```

**İlk giriş (sırası önemli):** Giriş bağlantıları her zaman `/Applications/Claude.app`'i açar. Bu yüzden:

1. Bütün Claude pencerelerini kapat (Dock'ta sağ tık > Çık).
2. `sign-in-mode.command` dosyasına çift tıkla. Terminal'de **SAFE** yazana kadar Claude penceresine dokunma.
3. **SAFE** yazınca ikinci hesabınla giriş yap, sonra o pencereyi Cmd+Q ile kapat.
4. Claude 2'yi `~/Applications/Claude 2.app` ile aç, sonra normal Claude'u aç.

**Günlük kullanım:** Orijinal için her zamanki Claude, ikinci hesap için `~/Applications/Claude 2.app` (simgesinde "2" var). Dock'a eklemek için bu dosyayı Dock'a sürükle. Aynı hesabı iki tarafta birden açma.

**Claude güncellenince:** Claude 2'yi kapat, `./install.sh` çalıştır.

**Kaldırma:** `./uninstall.sh` (veriler kalır), `./uninstall.sh --purge-data` (veriler de Çöp Sepeti'ne gider).
