#!/bin/bash
set -e

echo "==============================================="
echo "   🚀 Ubuntu Server Initial Setup Script"
echo "==============================================="
echo

# Проверка root-доступа
if [ "$EUID" -ne 0 ]; then
  echo "❌ Пожалуйста, запустите скрипт от root: sudo bash setup_server.sh"
  exit 1
fi

# === 1. Обновление системы ===
echo "🧩 Обновление пакетов..."
apt update && apt upgrade -y
apt install -y curl wget git ufw fail2ban ca-certificates gnupg lsb-release

# === 2. Создание пользователя ===
echo
read -p "Введите имя нового пользователя: " USERNAME

if id "$USERNAME" &>/dev/null; then
  echo "⚠️ Пользователь $USERNAME уже существует, пропускаем создание."
else
  echo "🔧 Создаём пользователя $USERNAME..."
  adduser "$USERNAME"
  usermod -aG sudo "$USERNAME"
  echo "✅ Пользователь $USERNAME добавлен в группу sudo."
fi

# === 3. Настройка SSH ===
echo
echo "🔒 Настройка SSH..."
apt install -y openssh-server
systemctl enable --now ssh

SSH_CONFIG="/etc/ssh/sshd_config"

# Создание резервной копии конфига
cp "$SSH_CONFIG" "${SSH_CONFIG}.bak.$(date +%s)"

# Настройка безопасности
sed -i 's/^#*PermitRootLogin.*/PermitRootLogin no/' "$SSH_CONFIG"
sed -i 's/^#*PasswordAuthentication.*/PasswordAuthentication no/' "$SSH_CONFIG"
sed -i 's/^#*PermitEmptyPasswords.*/PermitEmptyPasswords no/' "$SSH_CONFIG"
sed -i 's/^#*PubkeyAuthentication.*/PubkeyAuthentication yes/' "$SSH_CONFIG"

systemctl restart ssh

# Создание папки для SSH-ключей
USER_HOME=$(eval echo "~$USERNAME")
mkdir -p "$USER_HOME/.ssh"
chmod 700 "$USER_HOME/.ssh"
touch "$USER_HOME/.ssh/authorized_keys"
chmod 600 "$USER_HOME/.ssh/authorized_keys"
chown -R "$USERNAME":"$USERNAME" "$USER_HOME/.ssh"

echo
echo "📋 Скопируйте ваш публичный SSH-ключ в файл:"
echo "   $USER_HOME/.ssh/authorized_keys"
echo "   После этого вы сможете подключаться без пароля."
echo

# === 4. Настройка firewall ===
echo "🧱 Настройка UFW..."
ufw allow OpenSSH
ufw --force enable

# === 5. Установка Docker ===
echo
echo "🐳 Установка Docker и Docker Compose..."

# Удаляем старые версии (если есть)
apt remove -y docker docker-engine docker.io containerd runc || true

# Устанавливаем репозиторий Docker
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | \
  gpg --dearmor -o /etc/apt/keyrings/docker.gpg

echo \
  "deb [arch=$(dpkg --print-architecture) \
  signed-by=/etc/apt/keyrings/docker.gpg] \
  https://download.docker.com/linux/ubuntu \
  $(lsb_release -cs) stable" | tee /etc/apt/sources.list.d/docker.list > /dev/null

apt update
apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Добавляем пользователя в группу docker
usermod -aG docker "$USERNAME"
systemctl enable --now docker

echo "✅ Docker успешно установлен и настроен."

# === 6. Настройка Fail2Ban ===
echo
echo "🛡 Установка и настройка fail2ban..."
systemctl enable fail2ban
systemctl start fail2ban

# === Завершение ===
echo
echo "==============================================="
echo "✅ Базовая настройка сервера завершена!"
echo "-----------------------------------------------"
echo "👤 Пользователь: $USERNAME"
echo "🔑 SSH: включён, root-доступ запрещён"
echo "🐋 Docker: установлен и запущен"
echo "🧱 Firewall: активен (UFW)"
echo "🛡 Fail2Ban: запущен"
echo
echo "⚠️ Не забудьте добавить свой SSH-ключ в:"
echo "   $USER_HOME/.ssh/authorized_keys"
echo
echo "Перезайдите в систему под новым пользователем:"
echo "   ssh $USERNAME@<IP-адрес>"
echo
echo "==============================================="
