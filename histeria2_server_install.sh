#!/bin/bash

set -e

### ===============================
### Проверка root
### ===============================
if [ "$EUID" -ne 0 ]; then
  echo "Запускать нужно от root"
  exit 1
fi

### ===============================
### Проверка Ubuntu 22.04
### ===============================

# Проверяем, не передан ли флаг -f для принудительного выполнения
FORCE_MODE=false
if [[ "$1" == "-f" ]]; then
  FORCE_MODE=true
  shift # Убираем флаг из аргументов
fi

if ! grep -q "22.04" /etc/os-release; then
  if [ "$FORCE_MODE" = false ]; then
    echo "Скрипт рассчитан на Ubuntu 22.04"
    echo "Для принудительного выполнения используйте флаг -f"
    exit 1
  else
    echo "ВНИМАНИЕ: Принудительное выполнение на инной версии Ubuntu"
  fi
fi

### ===============================
### Обновление системы
### ===============================
apt update && apt upgrade -y

### ===============================
### Установка пакетов
### ===============================
apt install -y curl wget ufw certbot qrencode

### ===============================
### Ввод домена и email
### ===============================
read -p "Введите домен: " DOMAIN
read -p "Введите email для Let's Encrypt: " EMAIL

### ===============================
### Проверка резолвинга
### ===============================
SERVER_IP=$(curl -s https://api.ipify.org)
DOMAIN_IP=$(getent ahosts $DOMAIN | awk '{print $1; exit}')

if [ -z "$DOMAIN_IP" ]; then
  echo "Домен не резолвится"
  exit 1
fi

if [ "$SERVER_IP" != "$DOMAIN_IP" ]; then
  echo "IP домена ($DOMAIN_IP) не совпадает с сервером ($SERVER_IP)"
  exit 1
fi

### ===============================
### Firewall
### ===============================
ufw allow 22/tcp
ufw allow 80/tcp
ufw allow 443/tcp
ufw allow 443/udp

ufw --force enable

### ===============================
### Сертификаты
### ===============================
CERT_PATH="/etc/letsencrypt/live/$DOMAIN/fullchain.pem"

if [ ! -f "$CERT_PATH" ]; then
  echo "Получаем сертификат..."
  ufw allow 80/tcp || true
  certbot certonly --standalone --non-interactive --agree-tos \
    --email $EMAIL -d $DOMAIN
else
  echo "Сертификат уже существует, пропускаем выпуск"
fi

### ===============================
### Установка Hysteria 2
### ===============================
wget -O /usr/local/bin/hysteria \
https://github.com/apernet/hysteria/releases/latest/download/hysteria-linux-amd64

chmod +x /usr/local/bin/hysteria

### ===============================
### Генерация пароля
### ===============================
PASSWORD=$(tr -dc A-Za-z0-9 </dev/urandom | head -c 18)

### ===============================
### Masquerade выбор
### ===============================
read -p "Использовать masquerade? (y/n): " MASQ

MASQ_BLOCK=""

if [ "$MASQ" = "y" ]; then
  read -p "Введите https:// URL для маскировки (по умолчанию https://www.cloudflare.com): " MASQ_URL
  MASQ_URL=${MASQ_URL:-https://www.cloudflare.com}

  MASQ_BLOCK=$(cat <<EOF

masquerade:
  type: proxy
  proxy:
    url: $MASQ_URL
    rewriteHost: true
EOF
)
fi

### ===============================
### Создание директорий
### ===============================
mkdir -p /etc/hysteria

### ===============================
### Серверный конфиг
### ===============================
cat > /etc/hysteria/config.yaml <<EOF
listen: :443

tls:
  cert: /etc/letsencrypt/live/$DOMAIN/fullchain.pem
  key: /etc/letsencrypt/live/$DOMAIN/privkey.pem

auth:
  type: password
  password: "$PASSWORD"
$MASQ_BLOCK
EOF

### ===============================
### Systemd служба
### ===============================
cat > /etc/systemd/system/hysteria.service <<EOF
[Unit]
Description=Hysteria 2 Server
After=network.target

[Service]
ExecStart=/usr/local/bin/hysteria server -c /etc/hysteria/config.yaml
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable hysteria
systemctl start hysteria

### ===============================
### Клиентская ссылка
### ===============================
LINK="hysteria2://$PASSWORD@$DOMAIN:443/?sni=$DOMAIN#Hysteria2"

echo ""
echo "===== Установка завершена ====="
echo "Ссылка клиента:"
echo "$LINK"
echo ""

### ===============================
### Менеджер
### ===============================
cat > /usr/local/bin/hysteria2-manager <<EOF
#!/bin/bash

DOMAIN="$DOMAIN"
PASSWORD="$PASSWORD"
LINK="hysteria2://$PASSWORD@$DOMAIN:443/?sni=$DOMAIN#Hysteria2"

case "\$1" in
  link)
    echo "\$LINK"
    ;;
  qr)
    qrencode -t ANSIUTF8 "\$LINK"
    ;;
  restart)
    systemctl restart hysteria
    echo "Перезапущено"
    ;;
  uninstall)
    systemctl stop hysteria
    systemctl disable hysteria
    rm -f /etc/systemd/system/hysteria.service
    rm -rf /etc/hysteria
    rm -f /usr/local/bin/hysteria
    rm -f /usr/local/bin/hysteria2-manager
    ufw delete allow 443/tcp || true
    ufw delete allow 443/udp || true
    ufw delete allow 80/tcp || true
    systemctl daemon-reload
    echo "Удалено (сертификаты сохранены)"
    ;;
  *)
    echo "Использование:"
    echo "hysteria2-manager link"
    echo "hysteria2-manager qr"
    echo "hysteria2-manager restart"
    echo "hysteria2-manager uninstall"
    ;;
esac
EOF

chmod +x /usr/local/bin/hysteria2-manager

echo "Для генерации QR:"
echo "hysteria2-manager qr"
