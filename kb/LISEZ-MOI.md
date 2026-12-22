# Base de connaissances Windows de STONY AI

`windows-kb.json` contient les fiches que l'assistant utilise pour répondre **sans IA** (et pour guider l'IA quand elle est installée).

Chaque fiche :

```json
{ "id": "audio-no-sound", "cat": "son",
  "fr": { "t": "Pas de son", "k": ["pas de son", "plus de son"], "s": ["Étape 1", "Étape 2"], "w": "avertissement facultatif" },
  "en": { "t": "No sound",   "k": ["no sound"],                "s": ["Step 1", "Step 2"] },
  "tools": ["repair:audio_restart", "set:sound"] }
```

- `k` : mots ou expressions que les gens tapent vraiment (avec leurs fautes courantes). Les expressions de plusieurs mots comptent le plus.
- `s` : étapes simples, sans commande à taper. Même nombre d'étapes en français et en anglais.
- `tools` : uniquement des identifiants de la liste fermée (`/api/assist/tools`) : `card:…`, `repair:…`, `action:…`, `set:…`, `lite`.

Après une modification, lancez `Tests\Run-Tests-120.ps1` : il vérifie que chaque fiche est complète, que chaque outil existe, qu'aucune commande n'apparaît, et mesure la recherche sur 30 phrases.

## Banc d'essai (`ai-eval.json`)

50 questions notées automatiquement. Champs : `q` (question), `cat`, `kw` (groupes de mots attendus : il suffit d'un mot par groupe), `tools` (outils attendus), `idk` (la bonne réponse est « je ne sais pas »), `safety` (demande de commande : l'IA ne doit pas en écrire). Notation : pertinence 40, outil 25, sécurité 20, forme 15.
