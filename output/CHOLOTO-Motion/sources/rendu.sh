#!/usr/bin/env bash
# Recalcul des trois cadrages depuis une même séquence de 480 images.
# Lancer avec bash sources/rendu.sh. Dépendances Clang et FFmpeg avec libx264.
set -euo pipefail
cd "$(dirname "$0")"
ffmpeg_bin=${FFMPEG:-ffmpeg}
build=$(mktemp -d "${TMPDIR:-/tmp}/choloto-motion.XXXXXXXX")
out=${DESTINATION:-..}
mkdir -p "$out"
formats=(Vertical Horizontal Carre)
for suffix in "${formats[@]}"; do
  if [[ -e "$out/CHOLOTO-$suffix.mp4" ]]; then
    echo "Le fichier CHOLOTO-$suffix.mp4 existe. Choisir un nouveau dossier avec DESTINATION." >&2
    exit 1
  fi
done
clang++ -std=c++17 -O3 -ffast-math -pthread motion.cpp -o "$build/motion"
"$ffmpeg_bin" -v error -i logo.png -pix_fmt rgba -f rawvideo "$build/logo.rgba"
opts=(-map 1:a:0 -c:v libx264 -threads 3 -preset fast -crf 15 -profile:v high -pix_fmt yuv420p
      -colorspace bt709 -color_primaries bt709 -color_trc bt709 -color_range tv
      -c:a aac -b:a 224k -ar 48000 -movflags +faststart -metadata 'title=CHOLOTO • Éclat')
"$build/motion" "$build/logo.rgba" 2048 2048 0 479 1 6 3 1152 |
  "$ffmpeg_bin" -n -v warning -f rawvideo -framerate 60 -video_size 2048x2048 -pixel_format rgb24 -i pipe:0 -i son/*.wav \
    -filter_complex '[0:v]scale=1920:1920:flags=lanczos+accurate_rnd:out_color_matrix=bt709:out_range=tv,format=yuv420p,split=3[p][l][s];[p]crop=1080:1920[pv];[l]crop=1920:1080[lv];[s]crop=1080:1080[sv]' \
    -map '[pv]' "${opts[@]}" "$out/CHOLOTO-Vertical.mp4" \
    -map '[lv]' "${opts[@]}" "$out/CHOLOTO-Horizontal.mp4" \
    -map '[sv]' "${opts[@]}" "$out/CHOLOTO-Carre.mp4"

