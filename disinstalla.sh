#!/bin/bash
# Chiude Riquadri e la sposta nel Cestino. Per non lasciare l'avvio automatico, prima spegnilo dal menu (tasto destro su un riquadro).
pkill -x Riquadri
mv "$HOME/Applications/Riquadri.app" "$HOME/.Trash/" 2>/dev/null
echo "✓ Tolta (è nel Cestino)."
