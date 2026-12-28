#!/bin/bash
set -e
cd "$(dirname "$0")/.."
REG=$(aws sts get-caller-identity --query Account --output text).dkr.ecr.ap-south-1.amazonaws.com

aws ecr get-login-password --region ap-south-1 | sudo docker login -u AWS --password-stdin $REG
sudo docker build -t $REG/selfheal-app:v1 app
sudo docker push $REG/selfheal-app:v1
sudo docker pull mysql:8.0
sudo docker tag mysql:8.0 $REG/selfheal-mysql:8.0
sudo docker push $REG/selfheal-mysql:8.0

cat > /tmp/remote.sh <<'EOF'
mkdir -p /opt/selfheal && cd /opt/selfheal
echo '__SQL__' | base64 -d > init.sql
chmod 644 init.sql
if [ ! -f db.env ]; then
  PW=$(openssl rand -hex 16)
  printf 'MYSQL_ROOT_PASSWORD=%s\nDB_PASS=%s\n' "$PW" "$PW" > db.env
  chmod 600 db.env
fi
aws ecr get-login-password --region ap-south-1 | docker login -u AWS --password-stdin __REG__
docker network create selfheal
docker run -d --name db --network selfheal --restart unless-stopped --env-file db.env \
  -v selfheal-db:/var/lib/mysql -v /opt/selfheal/init.sql:/docker-entrypoint-initdb.d/init.sql:ro \
  __REG__/selfheal-mysql:8.0
until docker exec db sh -c 'MYSQL_PWD=$MYSQL_ROOT_PASSWORD mysqladmin ping -h127.0.0.1 -uroot --silent'; do sleep 5; done
docker run -d --name app --network selfheal --restart unless-stopped --env-file db.env \
  -e DB_HOST=db -e DB_USER=root -p 8000:8000 __REG__/selfheal-app:v1
EOF
sed -i "s|__REG__|$REG|g; s|__SQL__|$(base64 -w0 app/init.sql)|" /tmp/remote.sh
echo "Now paste the output of: cat /tmp/remote.sh  into Session Manager (after sudo -i)"
