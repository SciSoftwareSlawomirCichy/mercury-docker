{{/*
initContainer czekający na gotowość zależności (odpowiednik `depends_on` z `condition: service_healthy` w docker-compose).
Używa obrazu głównego kontenera (ma `bash`), więc nie wymaga dodatkowego obrazu w rejestrze.
Argumenty: dict "image" (obraz) "targets" (lista `host:port`).
*/}}
{{- define "mercury.waitFor" -}}
- name: wait-for-dependencies
  image: "{{ .image }}"
  command:
    - bash
    - -c
    - |
      for target in {{ join " " .targets }}; do
        host="${target%%:*}"; port="${target##*:}"
        until (exec 3<>"/dev/tcp/${host}/${port}") 2>/dev/null; do
          echo "waiting for ${host}:${port}"
          sleep 2
        done
        echo "${host}:${port} is ready"
      done
{{- end -}}

{{/*
Sondy komponentów pomocniczych (PostgreSQL, ActiveMQ, OpenLDAP, Ehcache, POI, nginx): sprawdzają, czy port TCP odpowiada.
`startupProbe` daje czas na pierwszy start (60 x 5 s), potem `livenessProbe` restartuje kontener, gdy port milczy
przez 60 s (6 x 10 s), a `readinessProbe` oznacza, że komponent przyjmuje połączenia.
Argument: numer portu.
*/}}
{{- define "mercury.tcpProbes" -}}
startupProbe:
  tcpSocket:
    port: {{ . }}
  periodSeconds: 5
  timeoutSeconds: 5
  failureThreshold: 60
livenessProbe:
  tcpSocket:
    port: {{ . }}
  periodSeconds: 10
  timeoutSeconds: 5
  failureThreshold: 6
readinessProbe:
  tcpSocket:
    port: {{ . }}
  periodSeconds: 10
  timeoutSeconds: 5
  failureThreshold: 3
{{- end -}}

{{/*
Sondy węzła Mercury. Wszystkie pytają o `/mercury-ws-app/monitor/NodeMonitorRest/load` (GET zwraca 405, odpowiedź jest
natychmiastowa i lekka, w odróżnieniu od `openapi.json` o rozmiarze ok. 1 MB). Ta ścieżka przechodzi też przez tryb
serwisowy węzła (`NodeMaintenanceFilter`, np. odtwarzanie indeksu z kopii zapasowej odpowiada 503 na pozostałe adresy
i trwa nawet kilkanaście minut), więc sonda nie wyłączy ani nie zrestartuje węzła w czasie restore.
- `startupProbe` i `readinessProbe`: aplikacja jest wdrożona (kod HTTP inny niż 000 i 404; do końca wdrożenia Tomcat
  zwraca 404 dla wszystkich adresów).
- `livenessProbe`: Tomcat odpowiada po HTTP (kod inny niż 000). Gdy JVM zginie (np. OOM-killer) albo przestanie
  odpowiadać przez 2 minuty, kontener jest restartowany.
Brak odpowiedzi sondy nie zrobi nic bez tego: PID 1 kontenera (`tail`) przeżywał niegdyś śmierć JVM (obserwacja 202).
*/}}
{{- define "mercury.nodeProbes" -}}
startupProbe:
  exec:
    command:
      - bash
      - -c
      - 'code=$(curl -s -m 5 -o /dev/null -w "%{http_code}" http://127.0.0.1:8080/mercury-ws-app/monitor/NodeMonitorRest/load); [ "$code" != 000 ] && [ "$code" != 404 ]'
  periodSeconds: 10
  timeoutSeconds: 10
  failureThreshold: 90
livenessProbe:
  exec:
    command:
      - bash
      - -c
      - 'code=$(curl -s -m 5 -o /dev/null -w "%{http_code}" http://127.0.0.1:8080/mercury-ws-app/monitor/NodeMonitorRest/load); [ "$code" != 000 ]'
  periodSeconds: 10
  timeoutSeconds: 10
  failureThreshold: 12
readinessProbe:
  exec:
    command:
      - bash
      - -c
      - 'code=$(curl -s -m 5 -o /dev/null -w "%{http_code}" http://127.0.0.1:8080/mercury-ws-app/monitor/NodeMonitorRest/load); [ "$code" != 000 ] && [ "$code" != 404 ]'
  periodSeconds: 10
  timeoutSeconds: 10
  failureThreshold: 3
{{- end -}}

{{/*
Token klastra (mercury.ws.security.token, zadanie 260). Wartosc z values (credentials.securityToken), a gdy jest pusta:
token juz zapisany w ConfigMap przy poprzednim wydaniu (upgrade zachowuje token), a jesli go nie ma, nowy losowy (64 znaki).
Ten sam token trafia do kazdego wezla klastra przez ConfigMap.
*/}}
{{- define "mercury.securityToken" -}}
{{- if .Values.credentials.securityToken -}}
{{- .Values.credentials.securityToken -}}
{{- else -}}
{{- $existing := lookup "v1" "ConfigMap" .Release.Namespace "mercury-hgdb" -}}
{{- if and $existing $existing.data (index $existing.data "SECURITY_TOKEN") -}}
{{- index $existing.data "SECURITY_TOKEN" -}}
{{- else -}}
{{- randAlphaNum 64 -}}
{{- end -}}
{{- end -}}
{{- end -}}
