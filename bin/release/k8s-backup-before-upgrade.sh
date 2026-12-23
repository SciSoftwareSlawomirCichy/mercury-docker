#!/usr/bin/env bash
# Kopia zapasowa klastra Kubernetes przed `helm upgrade` (chart mercury-three-node-cluster, release `mercury`).
# Uruchamiać na masterze (tam działa kubectl). Skrypt tylko ODCZYTUJE stan klastra; zapisuje wyłącznie do katalogu kopii.
#
# Co zapisuje (katalog $OUT):
#   - pg-<baza>.dump       kopie baz PostgreSQL w formacie własnym (pg_dump -Fc): mercury-db, mercury-common, mercury-ldap, mercury-activemq
#                          (druga kopia zostaje na węźle roboczym w katalogu backup-<data> obok pgdata, poza katalogiem danych bazy),
#   - pg-globals.sql       role i ustawienia globalne (pg_dumpall --globals-only),
#   - ldap-data.ldif       dane OpenLDAP (slapcat -n 1) i ldap-config.ldif (slapcat -n 0),
#   - resources.yaml       wdrożenia, usługi, ConfigMapy, PV i PVC mercurythreenode-* (ZAWIERA hasła i token klastra: plik ma prawa 600),
#   - helm-release.yaml    sekrety historii wydań helm (podstawa do `helm rollback`),
#   - images.txt           obrazy działające przed aktualizacją,
#   - SHA256SUMS           sumy kontrolne.
# Nie obejmuje indeksów Lucene (wolumeny NFS mercury-lucene-N): można je odtworzyć z bazy poleceniem `mercury-cmd.sh gl Case`.
#
# Użycie: k8s-backup-before-upgrade.sh [katalog_kopii]      (domyślnie ~/backup-mercury-db/upgrade-<data>-<godzina>)
# Zmienne: NS (namespace, domyślnie mercury-cluster), PG_USER (domyślnie postgres).
set -euo pipefail

NS="${NS:-mercury-cluster}"
PG_USER="${PG_USER:-postgres}"
OUT="${1:-$HOME/backup-mercury-db/upgrade-$(date +%Y%m%d-%H%M)}"
k() { kubectl -n "$NS" "$@"; }

databases=(mercury-db mercury-common mercury-ldap mercury-activemq)

# miejsce: kopia w formacie -Fc jest mniejsza od bazy, ale wymagam wolnego miejsca co najmniej rozmiaru baz
need=$(k exec deploy/postgres-db -- psql -U "$PG_USER" -Atc "select coalesce(sum(pg_database_size(datname)),0) from pg_database where datname like 'mercury-%'")
mkdir -p "$OUT"
avail=$(df -B1 --output=avail "$OUT" | tail -1 | tr -d ' ')
echo "Bazy: $((need / 1024 / 1024)) MB, wolne miejsce w $OUT: $((avail / 1024 / 1024)) MB"
if [ "$avail" -lt "$need" ]; then
	echo "BŁĄD: za mało wolnego miejsca na kopię (potrzeba co najmniej rozmiaru baz)." >&2
	exit 2
fi
umask 077

echo "== obrazy i zasoby"
k get deploy -o custom-columns='NAZWA:.metadata.name,OBRAZ:.spec.template.spec.containers[*].image' > "$OUT/images.txt"
k get deploy,svc,cm,pvc,secret -o yaml > "$OUT/resources.yaml"
echo "---" >> "$OUT/resources.yaml"
kubectl get pv -o yaml | python3 -c "
import sys,yaml
d=yaml.safe_load(sys.stdin); d['items']=[i for i in d['items'] if i['metadata']['name'].startswith('mercurythreenode-')]
print(yaml.safe_dump(d))" >> "$OUT/resources.yaml" 2>/dev/null || echo "(PV pominięte: brak modułu yaml w python3)"
k get secret -l owner=helm -o yaml > "$OUT/helm-release.yaml"

echo "== PostgreSQL (role)"
k exec deploy/postgres-db -- pg_dumpall -U "$PG_USER" --globals-only > "$OUT/pg-globals.sql"

# Dump 19 GB nie może iść strumieniem przez `kubectl exec` (API serwer i master zrywają połączenie: i/o timeout). Dlatego pg_dump działa
# w tle w podzie i zapisuje plik w katalogu danych poda (poza pgdata), a gotowy plik przenoszę na mastera przez ssh do węzła roboczego.
STAMP=$(basename "$OUT")
PODDIR="/var/lib/postgresql/data/backup-$STAMP"
HOSTPATH=$(k get deploy postgres-db -o jsonpath='{.spec.template.spec.volumes[?(@.hostPath)].hostPath.path}')
NODE=$(k get pod -l io.kompose.service=postgres-db -o jsonpath='{.items[0].spec.nodeName}')
k exec deploy/postgres-db -- mkdir -p "$PODDIR"
if [ -z "$HOSTPATH" ]; then
	echo "UWAGA: baza nie jest na hostPath - kopie zostaną w podzie ($PODDIR), bez przeniesienia na mastera." >&2
fi

for db in "${databases[@]}"; do
	echo "== PostgreSQL: $db"
	k exec deploy/postgres-db -- sh -c "rm -f '$PODDIR/pg-$db.rc'; nohup sh -c 'pg_dump -U $PG_USER -Fc $db -f $PODDIR/pg-$db.dump.part; echo \$? > $PODDIR/pg-$db.rc' > /dev/null 2>&1 &"
	rc=""
	until rc=$(k exec deploy/postgres-db -- cat "$PODDIR/pg-$db.rc" 2>/dev/null); do
		sleep 20
	done
	if [ "$rc" != "0" ]; then
		echo "BŁĄD: pg_dump bazy $db zakończył się kodem $rc." >&2
		exit 3
	fi
	# kontrola: spis zawartości kopii musi się dać odczytać
	k exec deploy/postgres-db -- sh -c "pg_restore -l '$PODDIR/pg-$db.dump.part' > /dev/null && mv '$PODDIR/pg-$db.dump.part' '$PODDIR/pg-$db.dump'"
	if [ -n "$HOSTPATH" ]; then
		remote="$HOSTPATH/backup-$STAMP/pg-$db.dump"
		ssh -o BatchMode=yes "$NODE" "cat '$remote'" > "$OUT/pg-$db.dump.part"
		rsize=$(ssh -o BatchMode=yes "$NODE" "stat -c %s '$remote'")
		lsize=$(stat -c %s "$OUT/pg-$db.dump.part")
		if [ "$rsize" != "$lsize" ]; then
			echo "BŁĄD: rozmiar kopii $db po przeniesieniu ($lsize) różni się od źródła ($rsize)." >&2
			exit 4
		fi
		mv "$OUT/pg-$db.dump.part" "$OUT/pg-$db.dump"
		echo "   przeniesiono na mastera ($((lsize / 1024 / 1024)) MB); kopia pozostaje też w $NODE:$remote"
	fi
done

echo "== OpenLDAP"
k exec deploy/openldap -- slapcat -n 1 > "$OUT/ldap-data.ldif"
k exec deploy/openldap -- slapcat -n 0 > "$OUT/ldap-config.ldif"

( cd "$OUT" && sha256sum * > SHA256SUMS )
chmod 600 "$OUT"/*
echo
echo "Kopia gotowa: $OUT"
ls -la "$OUT"
cat <<EOF

Następny krok (na maszynie z helm i kubectl dla klastra, w katalogu mercury-docker/charts):
  # 1) podgląd bez zmian na klastrze
  helm upgrade mercury ./mercury-three-node-cluster -n $NS --reset-then-reuse-values \\
      -f mercury-three-node-cluster/values-klaster-testowy.yaml --dry-run=server
  # 2) aktualizacja (bez --atomic: cofnięcie automatyczne przywróciłoby też stary układ wolumenu bazy)
  helm upgrade mercury ./mercury-three-node-cluster -n $NS --reset-then-reuse-values \\
      -f mercury-three-node-cluster/values-klaster-testowy.yaml --timeout 20m
  # 3) kontrola
  kubectl -n $NS get pods -o wide ; kubectl -n $NS get deploy -o wide
Przy problemach: helm rollback mercury <rewizja> -n $NS, a potem sprawdź wolumen bazy (hostPath na k8s-worker4-ai).
EOF
