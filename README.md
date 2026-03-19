# Hysteria 2 Auto Install (Ubuntu 22.04)
## Автоматическая установка и настройка сервера Hysteria 2 с:

- Получением TLS-сертификата через Let's Encrypt
- Автоматическим открытием порта 80 (для валидации)
- Настройкой UFW
- Опциональным masquerade (proxy-режим)
- Генерацией клиентской ссылки
- Генерацией QR-кода через qrencode
- Созданием systemd-службы с автозапуском
- Повторной установкой без перевыпуска сертификатов

## Требования

- VPS с Ubuntu 22.04
- Привязанный домен к IP сервера
- Открытые порты:
  
  80 (для получения сертификата)
  
  443 (для работы сервера)

## Что делает скрипт

- Проверяет наличие сертификатов в /etc/letsencrypt/live/DOMAIN
- Если сертификатов нет — выпускает через Let's Encrypt
- Устанавливает Hysteria 2
- Создаёт /etc/hysteria/config.yaml
- Добавляет службу systemd
- Включает автозапуск
- Выводит клиентскую ссылку
- Генерирует QR-код
- При повторном запуске сертификаты не перевыпускаются.

## Установка и запуск:
```
git clone https://github.com/dzen25/hiseria2_server_instal&&cd hiseria2_server_instal&&sudo bash histeria2_server_install.sh
```

#### Используйте флаг ```-f``` для пропуска проверки определенной версии системы

## Masquerade (опционально)

При установке можно выбрать:

- Без masquerade

- С masquerade (proxy mode) - указать сайт для маскировки:
Пример:
```
https://m.vk.com
https://www.apple.com
https://www.microsoft.com
```


## После установки
### Управление выполняется через менеджер:

- Показать ссылку клиента:
 ```
 hysteria2-manager link
 ```

- Показать QR-код:
 ```
 hysteria2-manager qr
 ```

- Удалить сервер:
```
  hysteria2-manager uninstall
  ```
### При удалении, скрипт:

- Останавливает службу
  
- Убирает её из автозагрузки
  
- Удаляет Hysteria
  
- Оставляет TLS-сертификаты (чтобы при повторной установке не перевыпускать их)


## Пример конфигурации
```
listen: :443

tls:
  cert: /etc/letsencrypt/live/example.com/fullchain.pem
  key: /etc/letsencrypt/live/example.com/privkey.pem

auth:
  type: password
  password: "your_password"

masquerade:
  type: proxy
  proxy:
    url: https://example.com
    rewriteHost: true
```
### Важно: в proxy.url обязательно указывать http:// или https://.




## Управление службой
- ```systemctl status hysteria``` 
- ```systemctl restart hysteria```
- ```systemctl stop hysteria```
- ```journalctl -u hysteria -n 50```
  
### Проверка порта
- ```ss -tulpn | grep 443```

## UFW
Скрипт:
- Открывает 80/tcp
- Открывает 443/tcp
- Включает firewall при необходимости

### Проверка: 
- ```ufw status```

## Удаление сервера
- ```systemctl stop hysteria```
- ```systemctl disable hysteria```
- ```rm -rf /etc/hysteria```
- ```rm /usr/local/bin/hysteria```

### Сертификаты Let's Encrypt при этом не удаляются.

### Примечание

Если служба падает с ошибкой:

```invalid config: masquerade.proxy.url: unsupported protocol scheme ""```

Это означает, что в proxy.url отсутствует https:// или http://.

## Безопасность

- Используйте сложный пароль
- Ограничьте доступ к SSH
- Закройте неиспользуемые порты
- Регулярно обновляйте систему

##  Официальный сайт:
https://v2.hysteria.network/
