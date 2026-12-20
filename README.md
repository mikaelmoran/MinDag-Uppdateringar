# Uppdateringar till MinDag

Krypterade utgåvor av MinDag. Filerna kan inte användas utan det gemensamma
uppdateringslösenordet.

- `latest.json` visar den senaste versionen. Pi:ar med MinDag och Mac-appen
  **Installera MinDag** läser den för att hitta nya versioner.
- `MMM-MinDag-X.Y.Z.mdu` är programmet, krypterat med AES-256-GCM.

## Installera på en ny Raspberry Pi

Öppna Terminal på Pi:ns skrivbord (Raspberry Pi OS med skrivbord) och kör:

```bash
curl -fsSL https://raw.githubusercontent.com/mikaelmoran/MinDag-Uppdateringar/main/installera.sh | bash
```

Skriptet hämtar den senaste versionen, kontrollerar kontrollsumman, frågar
efter uppdateringslösenordet, installerar MinDag och sparar lösenordet på Pi:n,
så att MinDag sedan kan uppdatera sig själv.
