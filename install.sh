#!/usr/bin/env bash
# Installation complète du serveur d'envoi de la newsletter (Debian 12).
# Usage (sur le serveur) :
#   curl -fsSL https://raw.githubusercontent.com/Gautb88/lettres-infra/main/install.sh | sudo bash
# Le script peut être relancé sans risque : il ne remplace jamais un .env existant.
set -euo pipefail

DOMAINE="${DOMAINE:-lettres.observatoire-justice.org}"
SOURCE="${SOURCE:-https://raw.githubusercontent.com/Gautb88/lettres-infra/main}"
DOSSIER=/opt/mailing

if [ "$(id -u)" -ne 0 ]; then
  echo "Ce script doit être lancé avec sudo." >&2
  exit 1
fi

echo "==> 1/6 Mises à jour du système"
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get -y -q upgrade
apt-get -y -q install ufw unattended-upgrades curl ca-certificates openssl cron

echo "==> 2/6 Mises à jour de sécurité automatiques"
cat > /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF

echo "==> 3/6 Pare-feu (SSH, HTTP, HTTPS uniquement)"
ufw allow OpenSSH
ufw allow 80/tcp
ufw allow 443
ufw --force enable

echo "==> 4/6 Docker"
if ! command -v docker >/dev/null 2>&1; then
  curl -fsSL https://get.docker.com | sh
fi
systemctl enable --now docker

echo "==> 5/6 Application (Listmonk, base de données, HTTPS)"
mkdir -p "$DOSSIER/uploads" "$DOSSIER/sauvegardes"
cd "$DOSSIER"
for f in docker-compose.yml Caddyfile sauvegarde.sh .env.example; do
  curl -fsSL "$SOURCE/$f" -o "$f"
done
chmod +x sauvegarde.sh
chown 1000:1000 uploads

NOUVEAU_MDP=""
if [ ! -f .env ]; then
  DB_PASSWORD="$(openssl rand -hex 24)"
  NOUVEAU_MDP="$(openssl rand -hex 12)"
  cat > .env <<EOF
DOMAINE=$DOMAINE
DB_PASSWORD=$DB_PASSWORD
LISTMONK_ADMIN_USER=admin
LISTMONK_ADMIN_PASSWORD=$NOUVEAU_MDP
EOF
fi
chmod 600 .env

docker compose pull -q
docker compose up -d

echo "==> 6/6 Sauvegarde quotidienne (3 h du matin, 14 jours conservés)"
LIGNE="0 3 * * * $DOSSIER/sauvegarde.sh >> $DOSSIER/sauvegardes.log 2>&1"
( crontab -l 2>/dev/null | grep -v 'sauvegarde.sh' || true; echo "$LIGNE" ) | crontab -

sleep 20
docker compose ps

echo
echo "=================================================================="
echo " Installation terminée."
echo " Adresse : https://$DOMAINE/admin"
if [ -n "$NOUVEAU_MDP" ]; then
  echo " Identifiant : admin"
  echo " Mot de passe : $NOUVEAU_MDP"
  echo
  echo " >>> Copiez ce mot de passe dans votre gestionnaire de mots de passe."
  echo " >>> Il ne sera plus affiché. Ne l'envoyez à personne, ni à Claude."
else
  echo " (.env existant conservé : le mot de passe administrateur n'a pas changé)"
fi
echo "=================================================================="
