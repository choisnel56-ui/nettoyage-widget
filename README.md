# Widget Nettoyage

Widget de bureau pour Windows qui montre l'**espace libre de chaque disque** et permet de **nettoyer d'un clic** la corbeille et les fichiers inutiles de Windows.

![Widget Nettoyage](docs/screenshots/nettoyage.png)

## Fonctions

- Espace libre de chaque disque, avec une barre de remplissage.
- Analyse de la place récupérable, par catégorie :

| Catégorie | Ce qui est supprimé | Administrateur requis |
|---|---|---|
| Corbeille | Tout son contenu | non |
| Fichiers temporaires | `%TEMP%`, fichiers de plus de 24 h | non |
| Temporaires de Windows | `C:\Windows\Temp`, fichiers de plus de 24 h | oui |
| Cache de Windows Update | Mises à jour déjà téléchargées | oui |
| Cache d'optimisation de distribution | Cache de partage des mises à jour | oui |
| Rapports d'erreurs et journaux | Fichiers de plus de 7 jours | oui |

- Chaque catégorie peut être cochée ou décochée, et le choix est retenu.
- Bouton **Nettoyer**, puis affichage de la place libérée et de la date du dernier nettoyage.
- Toujours au premier plan, si vous le voulez. On le déplace à la souris. Clic droit : analyser, premier plan, réduire, quitter.

Sans droits administrateur, les catégories marquées d'un bouclier ne sont pas mesurées (« ? ») et ne sont pas nettoyées.

## Prérequis

- Windows 10 ou 11, avec Windows PowerShell 5.1 (présent par défaut).

## Utilisation

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -STA -File NettoyageWidget.ps1
```

**Lancement automatique à l'ouverture de session :** créez un raccourci avec cette commande dans le dossier Démarrage. Pour l'ouvrir, faites `Win+R`, tapez `shell:startup`, puis validez.

## Fichiers

| Fichier | Rôle |
|---|---|
| `NettoyageWidget.ps1` | Le widget (interface WPF) |
| `Nettoyage.ps1` | Analyse (`-Mode Scan`) et nettoyage (`-Mode Clean`) des catégories, appelé par le widget |
| `icon.ico` | Icône du raccourci |

Les réglages sont enregistrés dans `%APPDATA%\NettoyageWidget\settings.json`.

## Technologies

- PowerShell 5.1 + WPF (XAML)

## Licence

Distribué sous licence [MIT](LICENSE) : vous pouvez utiliser, copier, modifier et redistribuer ce code librement, à condition de conserver la mention de copyright et le texte de la licence. Le logiciel est fourni « tel quel », sans garantie.
