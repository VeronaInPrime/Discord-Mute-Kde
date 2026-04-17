#!/bin/bash

# Caminho do arquivo de estado
STATE_FILE="/tmp/discord_muted_state"

# --- Parte 1: Muta/desmuta microfone (só em X11) ---
if [ "$XDG_SESSION_TYPE" = "x11" ]; then
    # Usa o atalho padrão do Discord:
    xdotool key --clearmodifiers 2>/dev/null
fi

# --- Parte 2: Encontrar streams de áudio do Discord ---
get_discord_inputs() {
    pactl list sink-inputs 2>/dev/null | awk '
    BEGIN { id = ""; app = ""; bin = ""; }
    /^Sink Input / {
        if (id != "" && (app ~ /Discord/ || bin ~ /Discord/)) {
            print id;
        }
        id = ""; app = ""; bin = "";
        gsub(/[^0-9]/, "", $3); id = $3;
    }
    /application\.name = / {
        gsub(/"/, "", $0);
        split($0, a, " = ");
        app = a[2];
    }
    /application\.process\.binary = / {
        gsub(/"/, "", $0);
        split($0, a, " = ");
        bin = a[2];
    }
    END {
        if (id != "" && (app ~ /Discord/ || bin ~ /Discord/)) {
            print id;
        }
    }'
}

INPUTS=$(get_discord_inputs)

if [ -z "$INPUTS" ]; then
    # Nada encontrado – sair sem erro
    exit 0
fi

# --- Parte 3: Alternar mute com base no estado salvo ---
if [ -f "$STATE_FILE" ]; then
    MUTED=$(cat "$STATE_FILE")
else
    # Tenta ler o estado real do primeiro stream
    FIRST=$(echo "$INPUTS" | head -n1)
    CURRENT_MUTE=$(pactl get-sink-input-mute "$FIRST" 2>/dev/null || echo "no")
    if [ "$CURRENT_MUTE" = "yes" ]; then
        MUTED="1"
    else
        MUTED="0"
    fi
fi

# Aplicar novo estado
if [ "$MUTED" = "1" ]; then
    # Desmutar todos os streams do Discord
    for ID in $INPUTS; do
        pactl set-sink-input-mute "$ID" false 2>/dev/null
    done
    echo "0" > "$STATE_FILE"
else
    # Mutar todos os streams do Discord
    for ID in $INPUTS; do
        pactl set-sink-input-mute "$ID" true 2>/dev/null
    done
    echo "1" > "$STATE_FILE"
fi
