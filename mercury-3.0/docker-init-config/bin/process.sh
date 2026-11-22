#!/bin/bash
# Proces główny kontenera (PID 1 wywołuje go po starcie Tomcata): pokazuje catalina.out w logu kontenera i pilnuje JVM.
# Gdy Tomcat padnie (plik PID istnieje, ale proces nie żyje, np. zabity przez OOM-killera), kończy się z błędem,
# dzięki czemu Docker (`restart`) i Kubernetes uruchamiają kontener od nowa. Zatrzymanie przez shutdown.sh usuwa plik PID,
# więc ręczne wyłączenie lub restart Tomcata w kontenerze nie kończy kontenera.
PID_FILE="${CATALINA_PID:-$TOMCAT_HOME/temp/tomcat.pid}"
CHECK_INTERVAL=5
CONFIRMATIONS=3

tail -n 1 -F "$TOMCAT_HOME/logs/catalina.out" &
TAIL_PID=$!
trap 'kill $TAIL_PID 2>/dev/null; exit 0' SIGTERM SIGINT

dead=0
while kill -0 "$TAIL_PID" 2>/dev/null; do
	if [ -f "$PID_FILE" ]; then
		PID=$(cat "$PID_FILE" 2>/dev/null)
		if [ -n "$PID" ] && [ ! -d "/proc/$PID" ]; then
			dead=$((dead + 1))
			if [ "$dead" -ge "$CONFIRMATIONS" ]; then
				echo "Tomcat (PID $PID) nie dziala, plik $PID_FILE nie zostal usuniety przez stop: konczę kontener, zeby zostal uruchomiony ponownie."
				kill "$TAIL_PID" 2>/dev/null
				exit 1
			fi
		else
			dead=0
		fi
	else
		dead=0
	fi
	sleep "$CHECK_INTERVAL"
done
