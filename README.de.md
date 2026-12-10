# HTML to MP4 workshop

[English](README.md) · [简体中文](README.zh-CN.md) · Deutsch

Ich zeichne einen Punkt, der sich auf einer Acht bewegt. Ein Quadrat blinkt jede halbe Sekunde. Beim Export der Szene füge ich bei jedem Blinken einen kurzen Ton hinzu. Ich prüfe den fertigen Film, weil auch ein vollständiger Satz Frames ein stummes MP4 ergeben kann.

## Vorschau und Export

Für eine stumme Vorschau öffne ich `scene.html` im Browser und bewege den Zeitregler.

Für den Export nutze ich Node.js 20 oder neuer und FFmpeg mit den Encodern libx264 und AAC im PATH. Die in `package.json` aufgeführten Pakete installiere ich mit npm im Repository-Verzeichnis. Alternativ kann ich `NODE_PATH` auf ein vorhandenes Verzeichnis mit diesen Paketen zeigen lassen.

Der Renderer versucht zuerst das Chromium von Playwright. Dafür brauche ich den Chromium-Build zur installierten Playwright-Version. Fehlt diese ausführbare Datei oder blockiert die macOS-Sandbox den Start, kann der Renderer das optionale Paket `@napi-rs/canvas` nutzen, um dieselbe Szene zu zeichnen.

Ich führe das im Repository-Verzeichnis in einer POSIX-kompatiblen Shell aus. Es legt ein neues temporäres Verzeichnis an und gibt den Speicherort des Films aus, wenn das Encoding erfolgreich war.

```sh
work=$(mktemp -d) &&
work=$(CDPATH= cd -P "$work" && pwd -P) &&
node render.mjs "$work/frames" &&
sh encode.sh "$work/frames" 20 "$work/orbit.mp4" &&
printf '%s\n' "$work/orbit.mp4"
```

Der Film ist 640 mal 360 Pixel groß, mit H.264-Video und Mono-AAC-Audio. Bei 20 fps decken die 200 Frames zehn Sekunden ab. Der letzte Frame beginnt bei 9.95 Sekunden. Für jeden Export verwende ich ein neues Frame-Verzeichnis und einen neuen Dateinamen für den Film.

## Testen

```sh
./tests/run.sh
```

Für die Medienprüfungen nutze ich Python 3.9 oder neuer und ffprobe. Mit `PYTHON` lässt sich der Interpreter wählen. Für jeden verfügbaren Renderer erzeugen die Tests einen einsekündigen Clip mit 8 fps, prüfen die Spuren und messen nach dem Dekodieren das Blinken und die Töne. Danach entfernen die Tests das Audio aus einer Kopie und verlangen, dass der Verifier die fehlende Spur meldet. Ein gespeicherter Bericht nur mit Video spielt denselben Fehlerfall allein mit Python durch.

An den Skip-Meldungen sehe ich, welche Prüfungen nicht verfügbar waren. Die Notizen zur Verifikation enthalten den gespeicherten Fehlerfall und Befehle zum Prüfen des zehnsekündigen Films. [Verification and playback notes](verify.md)
