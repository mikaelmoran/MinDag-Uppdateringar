#!/usr/bin/env bash
# Installerar den senaste MinDag på en Raspberry Pi med Raspberry Pi OS (skrivbord).
# Kör i en terminal på Pi:ns skrivbord:
#   curl -fsSL https://raw.githubusercontent.com/mikaelmoran/MinDag-Uppdateringar/main/installera.sh | bash
# Programmet är krypterat; uppdateringslösenordet behövs. Det sparas på Pi:n så att
# MinDag sedan kan uppdatera sig själv.
set -euo pipefail

FEED="https://raw.githubusercontent.com/mikaelmoran/MinDag-Uppdateringar/main/latest.json"
PREFIX="https://raw.githubusercontent.com/mikaelmoran/MinDag-Uppdateringar/"
PWFILE="$HOME/.config/mindag/update-password"
fail() { printf '\nFEL: %s\n' "$*" >&2; exit 1; }

printf '\n  MinDag – installation från nätet\n  --------------------------------\n\n'
[[ -r /proc/device-tree/model ]] && grep -qa 'Raspberry Pi' /proc/device-tree/model || fail "Det här är gjort för en Raspberry Pi."
[[ -e /dev/tty ]] || fail "Kör kommandot i en terminal."

need=()
command -v node >/dev/null || need+=(nodejs)
command -v unzip >/dev/null || need+=(unzip)
if ((${#need[@]})); then
  printf 'Installerar %s (du kan behöva ange Pi:ns lösenord)...\n' "${need[*]}"
  sudo apt-get update -qq </dev/tty && sudo apt-get install -y -qq "${need[@]}" </dev/tty
fi

work="$(mktemp -d)"; chmod 700 "$work"; trap 'rm -rf "$work"' EXIT
curl -fsSL "$FEED" -o "$work/latest.json" || fail "Kunde inte nå MinDags uppdateringar. Är Pi:n ansluten till internet?"
read -r version url sha < <(node -e '
  const r = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
  if (!/^\d+\.\d+\.\d+$/.test(r.version) || !/^[a-f0-9]{64}$/.test(r.sha256) || !r.url.startsWith(process.argv[2]) || !r.url.endsWith(".mdu")) process.exit(1);
  console.log(r.version, r.url, r.sha256);' "$work/latest.json" "$PREFIX") || fail "Versionslistan ser inte rätt ut."
printf 'Hämtar MinDag %s...\n' "$version"
curl -fsSL "$url" -o "$work/mindag.mdu" || fail "Nedladdningen misslyckades."
echo "$sha  $work/mindag.mdu" | sha256sum --quiet -c - || fail "Nedladdningen blev skadad. Försök igen."

password=""
if [[ -s "$PWFILE" ]]; then
  password="$(cat "$PWFILE")"; printf 'Använder uppdateringslösenordet som redan finns på Pi:n.\n'
fi
for attempt in 1 2 3; do
  if [[ -z "$password" ]]; then
    if [[ -n "${MINDAG_TEST_PASSWORD_FILE:-}" ]]; then password="$(cat "$MINDAG_TEST_PASSWORD_FILE")"   # endast test
    else IFS= read -r -s -p 'Uppdateringslösenord: ' password </dev/tty; printf '\n'; fi
  fi
  rc=0
  node -e '
    const fs = require("fs"), c = require("crypto");
    const pw = fs.readFileSync(0, "utf8").replace(/\n$/, ""), e = fs.readFileSync(process.argv[1]);
    if (e.length <= 52 || e.subarray(0, 8).toString() !== "MINDAGU1") process.exit(2);
    const k = c.scryptSync(pw, e.subarray(8, 24), 32, {N: 16384, r: 8, p: 1, maxmem: 32 * 1024 * 1024});
    const d = c.createDecipheriv("aes-256-gcm", k, e.subarray(24, 36));
    d.setAAD(e.subarray(0, 36)); d.setAuthTag(e.subarray(36, 52));
    try { fs.writeFileSync(process.argv[2], Buffer.concat([d.update(e.subarray(52)), d.final()]), {mode: 0o600}); }
    catch (_) { process.exit(1); }' "$work/mindag.mdu" "$work/mindag.zip" <<<"$password" || rc=$?
  [[ $rc -eq 0 ]] && break
  [[ $rc -eq 2 ]] && fail "Filen är inte en MinDag-uppdatering."
  printf 'Fel lösenord.\n'; password=""
  [[ $attempt -eq 3 ]] && fail "Fel lösenord tre gånger. Ingenting installerades."
done

unzip -q "$work/mindag.zip" -d "$work" || fail "Paketet kunde inte packas upp."
(cd "$work/MMM-MinDag" && sha256sum --quiet -c INNEHALL.sha256) || fail "Paketet är skadat. Ingenting installerades."
printf 'MinDag %s är hämtad och kontrollerad.\n\n' "$version"
if [[ -n "${MINDAG_DRY_RUN:-}" ]]; then printf 'Provkörning: installerar inte.\n'; exit 0; fi

bash "$work/MMM-MinDag/INSTALLERA.sh" </dev/tty
if [[ ! -s "$PWFILE" && -d "$HOME/.local/opt/mindag" ]]; then
  mkdir -p "$(dirname "$PWFILE")"; chmod 700 "$(dirname "$PWFILE")"
  (umask 077; printf '%s\n' "$password" >"$PWFILE"); chmod 600 "$PWFILE"
  printf 'Uppdateringslösenordet är sparat, så MinDag kan uppdatera sig själv.\n'
fi
