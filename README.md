# Widget Nettoyage

Widget de bureau qui montre l'**espace libre de chaque disque** et permet de **nettoyer d'un clic** la corbeille et les fichiers inutiles du système, après confirmation. Il existe en deux versions, **Windows** et **Linux**, avec le même aspect.

## Télécharger

| | 🪟 **Windows** | 🐧 **Linux** |
|---|---|---|
| Systèmes | Windows 10 et 11 | Debian, Ubuntu, Linux Mint, Fedora… (64 bits) |
| Téléchargement | [**Archive `.zip` du script**](https://github.com/choisnel56-ui/nettoyage-widget/archive/refs/heads/main.zip) | [**Paquet `.deb` ou archive `.tar.gz`**](https://github.com/choisnel56-ui/nettoyage-widget-Linux/releases/latest) |
| Code source | ce dépôt | [nettoyage-widget-Linux](https://github.com/choisnel56-ui/nettoyage-widget-Linux) |
| Installation et détails | [voir plus bas](#version-windows) | [README de la version Linux](https://github.com/choisnel56-ui/nettoyage-widget-Linux#installation) |

<table>
<tr>
<td align="center"><img src="docs/screenshots/nettoyage.png" alt="Widget Nettoyage sous Windows" height="400"><br><em>Windows</em></td>
<td align="center"><img src="https://raw.githubusercontent.com/choisnel56-ui/nettoyage-widget-Linux/main/docs/nettoyage-linux.png" alt="Widget Nettoyage sous Linux" height="400"><br><em>Linux</em></td>
</tr>
</table>

## Fonctions

| Fonction | Windows | Linux |
|---|:---:|:---:|
| Espace libre de chaque disque, avec une barre de remplissage | ✅ | ✅ |
| Corbeille | ✅ | ✅ (y compris celle des disques externes) |
| Fichiers temporaires | ✅ | — (vidés à chaque démarrage sous Linux) |
| Caches du système | ✅ Windows Update, optimisation de distribution | ✅ paquets APT, miniatures, cache des applications |
| Journaux anciens | ✅ rapports d'erreurs, journaux CBS | ✅ journal systemd, `/var/log` |
| Droits administrateur demandés seulement pour les catégories du système | ✅ | ✅ |
| Confirmation avant suppression, place libérée, date du dernier nettoyage | ✅ | ✅ |
| Opacité réglable | — | ✅ |
| Démarrage automatique depuis le clic droit | — (raccourci dans `shell:startup`) | ✅ |

## Version Windows

### Fonctions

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

### Prérequis

- Windows 10 ou 11, avec Windows PowerShell 5.1 (présent par défaut).

### Utilisation

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -STA -File NettoyageWidget.ps1
```

**Lancement automatique à l'ouverture de session :** créez un raccourci avec cette commande dans le dossier Démarrage. Pour l'ouvrir, faites `Win+R`, tapez `shell:startup`, puis validez.

### Fichiers

| Fichier | Rôle |
|---|---|
| `NettoyageWidget.ps1` | Le widget (interface WPF) |
| `Nettoyage.ps1` | Analyse (`-Mode Scan`) et nettoyage (`-Mode Clean`) des catégories, appelé par le widget |
| `icon.ico` | Icône du raccourci |

Les réglages sont enregistrés dans `%APPDATA%\NettoyageWidget\settings.json`.

### Technologies

- PowerShell 5.1 + WPF (XAML)

## Version Linux

Programme en C# / .NET 10 avec [Avalonia UI](https://avaloniaui.net/), livré en paquet `.deb` ou en archive `.tar.gz`, sans rien d'autre à installer. Installation, utilisation et compilation : voir le [README de nettoyage-widget-Linux](https://github.com/choisnel56-ui/nettoyage-widget-Linux#readme).

```bash
sudo apt install ./nettoyage-widget_1.0.0_amd64.deb
```

## Licence

Distribué sous licence [MIT](LICENSE) : vous pouvez utiliser, copier, modifier et redistribuer ce code librement, à condition de conserver la mention de copyright et le texte de la licence. Le logiciel est fourni « tel quel », sans garantie.
