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
