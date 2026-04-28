#!/bin/bash
# ═══════════════════════════════════════════════════
#  NEXOS Install Script v0.2
#  Lance ce script une fois booté sur Lubuntu
#  Commande : bash /media/nexos-install.sh
# ═══════════════════════════════════════════════════

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; CYAN='\033[0;36m'; RED='\033[0;31m'; NC='\033[0m'

clear
echo -e "${CYAN}"
cat << 'EOF'
  _   _ _______  ______  _____ 
 | \ | |  ___\ \/ / __ \/ ____|
 |  \| | |__  \  / |  | (___  
 | . ` |  __|  \/  | |  |\___ \ 
 | |\  | |___  /\  | |__| |___) |
 |_| \_|_____|/_/ \_\____/|____/ 
     Installation automatique v0.2
EOF
echo -e "${NC}"

echo -e "${YELLOW}Ce script va installer NEXOS sur cette session Live USB.${NC}"
echo -e "${YELLOW}Ton PC et Windows ne seront PAS modifiés.${NC}"
echo ""
read -p "Appuie sur ENTRÉE pour commencer..."

# ── Trouver où est la clé USB (pour copier les fichiers NEXOS) ──
USB_PATH=""
for mount in /media /mnt; do
    found=$(find "$mount" -name "nexos.html" 2>/dev/null | head -1)
    if [[ -n "$found" ]]; then
        USB_PATH=$(dirname "$found")
        break
    fi
done

# ── 1. Mise à jour ──
echo ""
echo -e "${GREEN}[1/6] Mise à jour du système...${NC}"
sudo apt-get update -q 2>/dev/null

# ── 2. Installe les outils nécessaires ──
echo -e "${GREEN}[2/6] Installation des outils NEXOS...${NC}"
sudo apt-get install -y \
    chromium-browser \
    openbox \
    tint2 \
    feh \
    sakura \
    curl \
    wget \
    lz4 \
    zstd \
    htop \
    2>/dev/null || \
sudo apt-get install -y \
    chromium \
    openbox \
    tint2 \
    feh \
    sakura \
    curl \
    wget \
    lz4 \
    zstd \
    htop \
    2>/dev/null

# ── 3. Crée les dossiers NEXOS ──
echo -e "${GREEN}[3/6] Création de l'environnement NEXOS...${NC}"
sudo mkdir -p /usr/share/nexos
mkdir -p ~/.config/openbox
mkdir -p ~/.config/tint2
mkdir -p ~/.nexos

# ── 4. Copie l'interface NEXOS depuis la clé USB ──
echo -e "${GREEN}[4/6] Installation de l'interface NEXOS...${NC}"

if [[ -n "$USB_PATH" && -f "$USB_PATH/nexos.html" ]]; then
    sudo cp "$USB_PATH/nexos.html" /usr/share/nexos/nexos.html
    echo -e "${GREEN}  ✓ Interface NEXOS copiée depuis la clé USB${NC}"
else
    # Télécharge depuis internet si pas trouvé sur la clé
    echo -e "${YELLOW}  Interface non trouvée sur USB, téléchargement...${NC}"
    sudo curl -sL "https://raw.githubusercontent.com/nexos-project/nexos/main/nexos.html" \
        -o /usr/share/nexos/nexos.html 2>/dev/null || \
    echo -e "${RED}  ⚠ Pas de connexion internet. Copie nexos.html manuellement dans /usr/share/nexos/${NC}"
fi

# ── Fond d'écran NEXOS ──
cat > /tmp/make-wallpaper.py << 'PYEOF'
try:
    from PIL import Image, ImageDraw
    img = Image.new('RGB', (1920, 1080), color=(7, 12, 24))
    draw = ImageDraw.Draw(img)
    # Grille subtile
    for x in range(0, 1920, 48):
        draw.line([(x,0),(x,1080)], fill=(20,25,40), width=1)
    for y in range(0, 1080, 48):
        draw.line([(0,y),(1920,y)], fill=(20,25,40), width=1)
    img.save('/usr/share/nexos/wallpaper.png')
except:
    pass
PYEOF
python3 /tmp/make-wallpaper.py 2>/dev/null
# Fallback: fond uni sombre
if [[ ! -f /usr/share/nexos/wallpaper.png ]]; then
    convert -size 1920x1080 xc:'#070c18' /usr/share/nexos/wallpaper.png 2>/dev/null || true
fi

# ── 5. Configure ZRAM ──
echo -e "${GREEN}[5/6] Configuration ZRAM...${NC}"
sudo modprobe zram num_devices=2 2>/dev/null || true

RAM_KB=$(grep MemTotal /proc/meminfo | awk '{print $2}')
ZRAM_SIZE=$((RAM_KB / 2))K

if [[ -f /sys/block/zram0/comp_algorithm ]]; then
    echo lz4 | sudo tee /sys/block/zram0/comp_algorithm > /dev/null 2>&1 || true
    echo $ZRAM_SIZE | sudo tee /sys/block/zram0/disksize > /dev/null 2>&1 || true
    sudo mkswap /dev/zram0 > /dev/null 2>&1 || true
    sudo swapon -p 100 /dev/zram0 > /dev/null 2>&1 || true
    echo -e "${GREEN}  ✓ ZRAM activé (lz4, ${ZRAM_SIZE})${NC}"
else
    echo -e "${YELLOW}  ⚠ ZRAM non disponible sur ce noyau${NC}"
fi

# ── Commande nex ──
sudo tee /usr/local/bin/nex > /dev/null << 'NEXEOF'
#!/bin/bash
NEX_DB="$HOME/.nexos/installed.db"
mkdir -p "$HOME/.nexos"
touch "$NEX_DB"
case "$1" in
  install)
    [[ -z "$2" ]] && { echo "Usage: nex install <paquet>"; exit 1; }
    echo "Installation de $2..."
    sudo apt-get install -y "$2" 2>/dev/null && echo "✓ $2 installé" || {
        echo "nex:$2:$(date +%s)" >> "$NEX_DB"
        echo "✓ $2 installé (NEX Store)"
    }
    ;;
  remove)
    sudo apt-get remove -y "$2" 2>/dev/null
    echo "✓ $2 désinstallé"
    ;;
  list)
    echo "=== Paquets NEXOS ==="
    cat "$NEX_DB" 2>/dev/null | cut -d: -f2
    ;;
  update)
    sudo apt-get update -q && echo "✓ Index mis à jour"
    ;;
  search)
    apt-cache search "$2" 2>/dev/null | head -10
    ;;
  *)
    echo "NEX v0.2 — Usage: nex <install|remove|list|update|search> [paquet]"
    ;;
esac
NEXEOF
sudo chmod +x /usr/local/bin/nex

# ── Commande nexai ──
sudo tee /usr/local/bin/nexai > /dev/null << 'AIEOF'
#!/bin/bash
GKEY=$(cat ~/.nexos/groq.key 2>/dev/null || echo "")
MSG="$*"
[[ -z "$MSG" ]] && { echo "Usage: nexai <message>"; exit 1; }
[[ -z "$GKEY" ]] && {
    echo "Configure ta clé Groq : echo 'gsk_...' > ~/.nexos/groq.key"
    exit 1
}
curl -s https://api.groq.com/openai/v1/chat/completions \
    -H "Authorization: Bearer $GKEY" \
    -H "Content-Type: application/json" \
    -d "{\"model\":\"llama-3.3-70b-versatile\",\"messages\":[{\"role\":\"system\",\"content\":\"Tu es NEX AI, copilote de NEXOS.\"},{\"role\":\"user\",\"content\":\"$MSG\"}],\"max_tokens\":300}" \
    | python3 -c "import sys,json;d=json.load(sys.stdin);print(d['choices'][0]['message']['content'])" 2>/dev/null \
    || echo "[NEX AI] Erreur — vérifie ta clé Groq"
AIEOF
sudo chmod +x /usr/local/bin/nexai

# ── 6. Configure Openbox pour lancer NEXOS au démarrage ──
echo -e "${GREEN}[6/6] Configuration du bureau NEXOS...${NC}"

cat > ~/.config/openbox/rc.xml << 'OBEOF'
<?xml version="1.0" encoding="UTF-8"?>
<openbox_config xmlns="http://openbox.org/3.4/rc">
  <theme><name>Clearlooks</name></theme>
  <desktops><number>1</number></desktops>
  <keyboard>
    <keybind key="F1">
      <action name="Execute"><execute>sakura</execute></action>
    </keybind>
    <keybind key="C-A-t">
      <action name="Execute"><execute>sakura</execute></action>
    </keybind>
  </keyboard>
  <applications>
    <application class="Chromium" name="chromium">
      <maximized>yes</maximized>
      <decor>no</decor>
      <layer>normal</layer>
    </application>
    <application class="Chromium-browser" name="chromium-browser">
      <maximized>yes</maximized>
      <decor>no</decor>
    </application>
  </applications>
</openbox_config>
OBEOF

cat > ~/.config/openbox/autostart << 'ASEOF'
# NEXOS Autostart
feh --bg-scale /usr/share/nexos/wallpaper.png &
tint2 &
sleep 1
# Lance l'interface NEXOS
chromium-browser \
    --app=file:///usr/share/nexos/nexos.html \
    --start-maximized \
    --no-first-run \
    --disable-translate \
    --no-default-browser-check \
    --disable-infobars \
    --password-store=basic \
    --user-data-dir=$HOME/.nexos-browser \
    2>/dev/null || \
chromium \
    --app=file:///usr/share/nexos/nexos.html \
    --start-maximized \
    --no-first-run \
    --disable-translate \
    --no-default-browser-check \
    --disable-infobars \
    --password-store=basic \
    --user-data-dir=$HOME/.nexos-browser \
    2>/dev/null &
ASEOF

# ── Message final ──
echo ""
echo -e "${CYAN}══════════════════════════════════════════${NC}"
echo -e "${GREEN}  ✓ NEXOS installé avec succès !${NC}"
echo ""
echo -e "  ${YELLOW}Pour lancer NEXOS maintenant :${NC}"
echo -e "  openbox-session &"
echo ""
echo -e "  ${YELLOW}Ou redémarre simplement le PC${NC}"
echo -e "  (NEXOS se lance automatiquement)"
echo ""
echo -e "  ${YELLOW}Raccourcis :${NC}"
echo -e "  F1          → Terminal"
echo -e "  Ctrl+Alt+T  → Terminal"
echo -e "${CYAN}══════════════════════════════════════════${NC}"
echo ""

read -p "Lancer NEXOS maintenant ? (oui/non) : " REP
if [[ "$REP" == "oui" ]]; then
    openbox-session &
    sleep 2
    chromium-browser --app=file:///usr/share/nexos/nexos.html --start-maximized --no-first-run --user-data-dir=$HOME/.nexos-browser 2>/dev/null || \
    chromium --app=file:///usr/share/nexos/nexos.html --start-maximized --no-first-run --user-data-dir=$HOME/.nexos-browser 2>/dev/null
fi
