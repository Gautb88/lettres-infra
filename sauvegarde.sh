#!/usr/bin/env bash
# Sauvegarde quotidienne de la base Listmonk (contacts, listes, campagnes, modèles).
# Conserve 14 jours. Lancé chaque nuit par cron.
set -euo pipefail

cd /opt/mailing
mkdir -p sauvegardes
fichier="sauvegardes/listmonk-$(date +%F).sql.gz"

docker compose exec -T db pg_dump -U listmonk listmonk | gzip > "$fichier.tmp"
mv "$fichier.tmp" "$fichier"

find sauvegardes -name 'listmonk-*.sql.gz' -mtime +14 -delete
echo "Sauvegarde OK : $fichier"
