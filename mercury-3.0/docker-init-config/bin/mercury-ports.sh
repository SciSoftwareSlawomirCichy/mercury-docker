#!/bin/bash
# Zarządzenie dostępem do portów Mercury podczas startu serwera Tomcat.
# Uruchomienie skryptu wymaga uprawnień użytkownika uprzywilejowanego
# Uruchomienie skryptu wymaga wcześniejszej odpowiedniej konfiguracji firewalld.
# 1. skonfigurowanie zon
# 2. zdefiniowanie serwisu zawierającego listę portów obsługiwanych przez serwer Mercury
# Note: Zmiany wprowadzane do konfiguracji firewall NIE są permanentne.
ZONE_NAME=public
SERVICE_NAME=mercury
export ZONE_NAME SERVICE_NAME

enable(){
	echo "firewall-cmd --zone=$ZONE_NAME --add-service=$SERVICE_NAME"
}

disable(){
 	echo "firewall-cmd --zone=$ZONE_NAME --remove-service=$SERVICE_NAME"
}

case "$1" in
        enable)
                enable
                ;;
        disable)
                disable
                ;;
        *)
                echo "Usage: $0 {enable|disable}"
esac

