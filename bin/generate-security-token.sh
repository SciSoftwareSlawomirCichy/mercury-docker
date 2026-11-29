#!/bin/bash
# Generuje losowy token klastra Mercury (mercury.ws.security.token, zmienna SECURITY_TOKEN, zadanie 260).
# Ta sama wartosc musi byc ustawiona w kazdym wezle klastra. Token jest sekretem: nie zapisuj go w repozytorium.
#
# Uzycie:
#   bin/generate-security-token.sh            # wypisuje token (64 znaki szesnastkowe)
#   bin/generate-security-token.sh 48         # liczba losowych bajtow (domyslnie 32)
#   bin/generate-security-token.sh --env      # wypisuje linie SECURITY_TOKEN=... do wklejenia do .env
set -euo pipefail

BYTES=32
ENV_LINE=0
for arg in "$@"; do
	case "$arg" in
		--env) ENV_LINE=1 ;;
		''|*[!0-9]*) echo "Nieznany argument: $arg" >&2; exit 2 ;;
		*) BYTES=$arg ;;
	esac
done

if command -v openssl > /dev/null 2>&1; then
	TOKEN=$(openssl rand -hex "$BYTES")
else
	TOKEN=$(head -c "$BYTES" /dev/urandom | od -An -tx1 | tr -d ' \n')
fi

if [ "$ENV_LINE" -eq 1 ]; then
	echo "SECURITY_TOKEN=$TOKEN"
else
	echo "$TOKEN"
fi
