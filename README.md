# Veille Tech 📡

Appli Flutter Android de veille technologique : pour chaque langage que tu suis,
elle récupère les publications récentes (Hacker News, DEV.to, releases GitHub,
et recherche Google via Gemini) puis une IA **gratuite** (Google Gemini) les trie
par catégorie : nouveautés & versions, bonnes pratiques, outils, sécurité, tendances…

Tout est configurable dans l'appli : langages, mots-clés, tag DEV.to, dépôt GitHub
suivi, catégories, période (7/14/30 jours) et modèle d'IA.

---

## 1. Clé IA gratuite (2 min)

1. Va sur https://aistudio.google.com/apikey avec ton compte Google.
2. « Create API key » → copie la clé.
3. Dans l'appli : ⚙️ Réglages → colle la clé.

Pas de carte bancaire. L'offre gratuite a des limites par minute et par jour
(largement suffisant pour une veille perso). Note : en gratuit, Google peut
utiliser les requêtes pour améliorer ses produits — n'y mets rien de confidentiel.

---

## 2. Installer l'appli sur ton Android (gratuit)

### Option A — avec Flutter sur ton PC (le plus rapide si Flutter est installé)

```bash
cd veille_tech
flutter create --org com.lorenzo --project-name veille_tech --platforms android .
# supprime test/widget_test.dart s'il vient d'être créé (il ne sert à rien ici)
flutter pub get
```

Puis, téléphone branché en USB avec le **débogage USB** activé :

```bash
flutter run --release
```

Ou pour juste générer l'APK :

```bash
flutter build apk --release
```

L'APK est dans `build/app/outputs/flutter-apk/app-release.apk` → copie-le sur le
téléphone et ouvre-le.

### Option B — sans rien installer : GitHub Actions compile l'APK pour toi

1. Crée un dépôt sur GitHub (privé ou public) et pousse le dossier :
   ```bash
   cd veille_tech
   git init && git add . && git commit -m "Veille Tech"
   git branch -M main
   git remote add origin https://github.com/TON_PSEUDO/veille-tech.git
   git push -u origin main
   ```
2. Onglet **Actions** du dépôt : le workflow « Build APK » se lance tout seul
   (~5-8 min).
3. Onglet **Releases** (à droite sur la page du dépôt) → télécharge
   `VeilleTech.apk` directement depuis ton téléphone (connecté à GitHub si le
   dépôt est privé).

### Installer l'APK sur le téléphone

- Ouvre le fichier `.apk` téléchargé.
- Android demande d'autoriser « Installer des applis inconnues » pour ton
  navigateur / gestionnaire de fichiers → autorise.
- Sur Xiaomi/Redmi (HyperOS), si « Protection / analyse » bloque : « Continuer
  l'installation » ou désactive temporairement la vérification.
- Si Play Protect affiche un avertissement : « Plus de détails » → « Installer
  quand même » (normal pour une appli perso non publiée sur le Play Store).

### Mises à jour

Chaque push sur `main` génère une nouvelle release. Si Android refuse la mise à
jour (« conflit de signature »), c'est que la clé de signature a changé :
désinstalle puis réinstalle, **ou** rends la clé fixe :

- Sur ton PC, ta clé debug existe souvent déjà (si tu as déjà lancé un projet Android) :
  `%USERPROFILE%\.android\debug.keystore`
- En PowerShell, copie-la en base64 :
  ```powershell
  [Convert]::ToBase64String([IO.File]::ReadAllBytes("$env:USERPROFILE\.android\debug.keystore")) | Set-Clipboard
  ```
- GitHub → ton dépôt → Settings → Secrets and variables → Actions →
  New repository secret : nom `DEBUG_KEYSTORE_B64`, colle la valeur.

---

## 3. Utilisation

- Accueil : la liste de tes sujets. Appuie sur un sujet → « Générer la veille ».
- Tire vers le bas (ou 🔄) pour actualiser.
- Chaque élément a une importance (haute / moyenne / basse) et un lien vers la source.
- « Sources analysées » montre exactement ce que l'IA a lu.
- Les veilles sont gardées en cache sur le téléphone (pas de quota consommé pour les relire).

### Modèles

| Modèle | Remarque |
|---|---|
| `gemini-2.5-flash` | Recommandé : recherche Google incluse dans l'offre gratuite |
| `gemini-2.5-flash-lite` | Plus rapide, plus léger |
| `gemini-3.5-flash` | Plus récent, mais la recherche Google n'est pas gratuite → l'appli s'en passe automatiquement |

Si un modèle disparaît un jour (Google en retire régulièrement), choisis-en un
autre dans les réglages ou ajoute son identifiant dans `lib/storage.dart`.

---

## Structure

```
lib/
  main.dart                    point d'entrée + thème
  models.dart                  Language, SourceArticle, Report…
  storage.dart                 état + sauvegarde (shared_preferences), valeurs par défaut
  utils.dart                   dates, ouverture de liens, dialogue texte
  services/
    sources_service.dart       Hacker News (Algolia), DEV.to, releases GitHub
    gemini_service.dart        appel REST à l'API Gemini (+ recherche Google)
    veille_service.dart        construction du prompt + lecture du JSON renvoyé
  screens/
    home_screen.dart           liste des sujets
    language_screen.dart       veille d'un sujet par catégorie
    settings_screen.dart       clé, modèle, période, catégories, langages
    language_edit_dialog.dart  ajout / modif d'un sujet
android/app/src/main/AndroidManifest.xml   permission INTERNET + nom de l'appli
.github/workflows/build-apk.yml            compilation gratuite de l'APK
```

La clé API est stockée uniquement sur ton téléphone et envoyée seulement à Google.
